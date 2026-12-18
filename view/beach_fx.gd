class_name BeachFx
extends Node3D
## Small touches on the 3D beach: water drops, sand puffs and foam, shells on the sand and
## gulls overhead. Drops, puffs and foam share one multimesh, so they cost a single draw
## call however many are in the air.

const MAX_BITS: int = 160
const GRAVITY: float = 5.5
const SAND_PUFF: Color = Color("#f3dcae")
const DROP: Color = Color("#e8fbff")
const FOAM: Color = Color(1, 1, 1, 0.85)
const SHELL_COLS: Array[Color] = [Color("#ffe7d6"), Color("#ffc7b8"), Color("#f6efe3")]
## Seconds between gull passes, and how long one pass takes.
const GULL_EVERY: float = 11.0
const GULL_TIME: float = 5.0

var _bits: Array[Dictionary] = []
var _mm: MultiMesh
var _shells: MultiMeshInstance3D
var _gulls: Array[Node3D] = []
var _wings: Array[Node3D] = []
var _gull_clock: float = 6.0
var _gull_pass: int = -1
var _gull_path: Array[Vector3] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 11
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = ball
	_mm.instance_count = MAX_BITS
	_mm.visible_instance_count = 0
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.render_priority = 3
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	for i: int in 2:
		var g: Node3D = _make_gull()
		g.visible = false
		add_child(g)
		_gulls.append(g)


## Water thrown up where a unit goes under.
func splash(at: Vector3, still: bool) -> void:
	var n: int = 3 if still else 16
	for i: int in n:
		var ang: float = i * TAU / n + _rng.randf() * 0.4
		var out: float = _rng.randf_range(0.6, 1.3)
		var v: Vector3 = Vector3(cos(ang) * out, _rng.randf_range(1.6, 2.6), sin(ang) * out)
		_add(at, v, _rng.randf_range(0.08, 0.13), DROP, 0.7, true)


## Sand kicked up at a unit's feet. dir points the way it was moving.
func dust(at: Vector3, dir: Vector3, n: int) -> void:
	for i: int in n:
		var side: Vector3 = Vector3(-dir.z, 0, dir.x) * _rng.randf_range(-0.6, 0.6)
		var v: Vector3 = (-dir * 0.5 + side + Vector3(0, _rng.randf_range(0.3, 0.6), 0)) * 0.8
		_add(at + Vector3(0, 0.03, 0), v, _rng.randf_range(0.07, 0.11), SAND_PUFF, 0.45, false)


## A flat patch of foam left on the water.
func foam(at: Vector3) -> void:
	_add(at, Vector3.ZERO, _rng.randf_range(0.08, 0.13), FOAM, 0.9, false, true)


func clear() -> void:
	_bits.clear()
	_mm.visible_instance_count = 0


func busy() -> bool:
	return not _bits.is_empty()


## A few shells on dry sand, placed the same way every time a beach is played.
func place_shells(board: TideBoard, spot: Callable, seed_value: int) -> void:
	if _shells != null:
		_shells.queue_free()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var xforms: Array[Transform3D] = []
	var cols: Array[Color] = []
	for y: int in board.h:
		for x: int in board.w:
			var c: Vector2i = Vector2i(x, y)
			if board.height_at(c) < 1 or board.height_at(c) == TideBoard.ROCK or rng.randf() > 0.22:
				continue
			var corner: Vector3 = Vector3(rng.randf_range(-0.36, 0.36), 0.0, rng.randf_range(-0.36, 0.36))
			if absf(corner.x) < 0.22 and absf(corner.z) < 0.22:
				corner.x = 0.3 * signf(corner.x + 0.01)
			var at: Vector3 = spot.call(Vector2(c)) + corner + Vector3(0, 0.012, 0)
			var basis: Basis = Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(0.09, 0.03, 0.07))
			xforms.append(Transform3D(basis, at))
			cols.append(SHELL_COLS[rng.randi() % SHELL_COLS.size()])
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _mm.mesh
	mm.instance_count = xforms.size()
	for i: int in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, cols[i])
	_shells = MultiMeshInstance3D.new()
	_shells.multimesh = mm
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_shells.material_override = m
	_shells.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shells)


## Gulls cross from one side of the board to the other, high over the beach.
func set_gull_path(from: Vector3, to: Vector3) -> void:
	_gull_path = [from, to]


func advance(delta: float, still: bool) -> void:
	_step_bits(delta)
	_step_gulls(delta, still)


func _add(at: Vector3, v: Vector3, size: float, col: Color, life: float, falls: bool, flat: bool = false) -> void:
	if _bits.size() >= MAX_BITS:
		_bits.remove_at(0)
	_bits.append({"p": at, "v": v, "size": size, "col": col, "life": life, "age": 0.0, "falls": falls, "flat": flat})


func _step_bits(delta: float) -> void:
	var n: int = 0
	for i: int in range(_bits.size() - 1, -1, -1):
		var b: Dictionary = _bits[i]
		var age: float = float(b["age"]) + delta
		if age >= float(b["life"]):
			_bits.remove_at(i)
			continue
		b["age"] = age
		var v: Vector3 = b["v"]
		if b["falls"]:
			v.y -= GRAVITY * delta
		else:
			v *= maxf(0.0, 1.0 - delta * 3.0)
		b["v"] = v
		b["p"] = Vector3(b["p"]) + v * delta
	for b: Dictionary in _bits:
		var k: float = float(b["age"]) / float(b["life"])
		var s: float = float(b["size"])
		var scl: Vector3
		if b["flat"]:
			scl = Vector3(s, 0.01, s) * (1.0 + k * 1.5)
		elif b["falls"]:
			scl = Vector3.ONE * s * (1.0 - k * 0.5)
		else:
			scl = Vector3.ONE * s * (1.0 + k * 1.8)
		var col: Color = b["col"]
		col.a *= 1.0 - k * k
		_mm.set_instance_transform(n, Transform3D(Basis.from_scale(scl), b["p"]))
		_mm.set_instance_color(n, col)
		n += 1
	_mm.visible_instance_count = n


func _step_gulls(delta: float, still: bool) -> void:
	if still or _gull_path.size() < 2:
		for g: Node3D in _gulls:
			g.visible = false
		return
	_gull_clock += delta
	var t: float = fmod(_gull_clock, GULL_EVERY)
	var flying: bool = t < GULL_TIME
	var pass_no: int = int(_gull_clock / GULL_EVERY)
	if flying and pass_no != _gull_pass:
		_gull_pass = pass_no
		# Every other pass, a short call; often enough to notice, rarely enough not to nag.
		if pass_no % 2 == 1:
			Sfx.play("gull", _rng.randf_range(0.9, 1.1))
	var from: Vector3 = _gull_path[0]
	var to: Vector3 = _gull_path[1]
	var heading: float = atan2(to.x - from.x, to.z - from.z)
	for i: int in _gulls.size():
		var g: Node3D = _gulls[i]
		g.visible = flying
		if not flying:
			continue
		var k: float = (t - i * 0.35) / GULL_TIME
		var at: Vector3 = from.lerp(to, k) + Vector3(0.6 * i, 0.25 * i + sin(_gull_clock * 1.3 + i) * 0.1, -0.5 * i)
		g.position = at
		g.rotation.y = heading
		var flap: float = sin(_gull_clock * 9.0 + i * 1.7) * 0.5
		_wings[i * 2].rotation.z = flap
		_wings[i * 2 + 1].rotation.z = -flap


func _make_gull() -> Node3D:
	var root: Node3D = Node3D.new()
	var white: StandardMaterial3D = StandardMaterial3D.new()
	white.albedo_color = Color("#f7f7f2")
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var tip: StandardMaterial3D = StandardMaterial3D.new()
	tip.albedo_color = Color("#3d4250")
	tip.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var body: MeshInstance3D = MeshInstance3D.new()
	var bm: SphereMesh = SphereMesh.new()
	bm.radius = 0.07
	bm.height = 0.14
	bm.radial_segments = 8
	bm.rings = 4
	body.mesh = bm
	body.scale = Vector3(1, 0.8, 2.0)
	body.material_override = white
	root.add_child(body)
	for sx: float in [-1.0, 1.0]:
		var pivot: Node3D = Node3D.new()
		root.add_child(pivot)
		var wing: MeshInstance3D = MeshInstance3D.new()
		var wm: BoxMesh = BoxMesh.new()
		wm.size = Vector3(0.3, 0.012, 0.1)
		wing.mesh = wm
		wing.position = Vector3(sx * 0.16, 0, 0)
		wing.material_override = white
		pivot.add_child(wing)
		var end: MeshInstance3D = MeshInstance3D.new()
		var em: BoxMesh = BoxMesh.new()
		em.size = Vector3(0.08, 0.014, 0.08)
		end.mesh = em
		end.position = Vector3(sx * 0.3, 0, -0.01)
		end.material_override = tip
		pivot.add_child(end)
		_wings.append(pivot)
	return root
