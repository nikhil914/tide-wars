class_name Critters
extends RefCounted
## The beach animals, modelled in soft clay: the Grunt is an otter, the Ram a turtle and
## the Runner a sandpiper. Crabs, Pelicans, Puffers, Mudskippers and Walruses are
## themselves; the Puffer rides in a bucket of water. Your crew wears straw sun hats; the
## rival crew has fin crests and frowning brows.
##
## Each animal is three meshes, so the stage can move the head and limbs on their
## own: "body", "limbs" and "head". The model stands about 1 unit tall, facing +Z, with its
## feet at the origin. Meshes carry their colours as vertex colours, so one material per
## unit covers all three parts.

const CREAM: Color = Color("#fff1d6")
const INK: Color = Color("#1a1c26")
const STRAW: Color = Color("#ffd166")
const CREST: Color = Color("#e6e2ff")
const SKIN_MINE: Color = Color("#9fd28a")
const SKIN_RIVAL: Color = Color("#7fa08a")
const SHANKS: Color = Color("#3a2b22")

## Where each head turns from, in model space.
const HEAD_AT: Dictionary = {
	TideUnit.Kind.GRUNT: Vector3(0.0, 0.62, 0.02),
	TideUnit.Kind.RAM: Vector3(0.0, 0.34, 0.3),
	TideUnit.Kind.RUNNER: Vector3(0.0, 0.66, 0.06),
	TideUnit.Kind.CRAB: Vector3(0.0, 0.36, 0.08),
	TideUnit.Kind.PELICAN: Vector3(0.0, 0.7, 0.04),
	TideUnit.Kind.PUFFER: Vector3(0.0, 0.5, 0.0),
	TideUnit.Kind.MUDSKIPPER: Vector3(0.0, 0.32, 0.14),
	TideUnit.Kind.WALRUS: Vector3(0.0, 0.56, 0.12),
}
const TUSK: Color = Color("#fffaf0")
## Baked clay files in view/crew/ are named after the animal.
const FILE_NAMES: Dictionary = {
	TideUnit.Kind.GRUNT: "otter", TideUnit.Kind.RAM: "turtle", TideUnit.Kind.RUNNER: "sandpiper",
	TideUnit.Kind.CRAB: "crab", TideUnit.Kind.PELICAN: "pelican", TideUnit.Kind.PUFFER: "puffer",
	TideUnit.Kind.MUDSKIPPER: "mudskipper", TideUnit.Kind.WALRUS: "walrus",
}

static var _cache: Dictionary = {}


## A new animal. mat is shared by its three parts.
static func build(kind: TideUnit.Kind, side: int, striped: bool, mat: Material) -> Node3D:
	var parts: Dictionary = meshes(kind, side, striped)
	var root: Node3D = Node3D.new()
	for name: String in ["body", "limbs", "head"]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = name.capitalize()
		mi.mesh = parts[name]
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if name == "head":
			mi.position = HEAD_AT[kind]
		root.add_child(mi)
	return root


## Soft clay material that takes colour from the meshes, with a gentle rim of light.
static func skin() -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.roughness = 0.62
	m.metallic_specular = 0.35
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.4
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	return m


## Sets how see-through and how dark one unit's material is.
static func tint(m: StandardMaterial3D, alpha: float, shade: float) -> void:
	m.albedo_color = Color(shade, shade, shade, alpha)


## {"body", "limbs", "head"}: ArrayMeshes, built once per kind, side and pattern. The
## soft clay shapes are baked ahead of time (tools/bake_crew.gd) and painted here; eyes,
## hats, crests, beaks and tusks are added as crisp shapes on top.
static func meshes(kind: TideUnit.Kind, side: int, striped: bool) -> Dictionary:
	var key: String = "%d-%d-%s" % [kind, side, striped]
	if _cache.has(key):
		return _cache[key]
	var mine: bool = side == TideUnit.PLAYER
	var body: _Batch = _Batch.new()
	var limbs: _Batch = _Batch.new()
	var head: _Batch = _Batch.new()
	head.shift = HEAD_AT[kind]
	match kind:
		TideUnit.Kind.GRUNT:
			head.add(_sphere(0.032), INK, Vector3(0, 0.675, 0.275), Vector3(1.3, 0.9, 1))
			_eyes(head, Vector3(0, 0.75, 0.2), 0.095, 0.042, not mine)
			_topper(head, Vector3(0, 0.89, -0.01), mine, 1.0)
			if striped:
				_scarf(body, Vector3(0, 0.56, 0.0), 0.2)
		TideUnit.Kind.RAM:
			_eyes(head, Vector3(0, 0.42, 0.5), 0.075, 0.035, not mine)
			_topper(body, Vector3(0, 0.52, -0.04), mine, 0.95)
			if striped:
				_scarf(body, Vector3(0, 0.26, 0.3), 0.12)
		TideUnit.Kind.RUNNER:
			head.add(_cyl(0.0, 0.03, 0.3, 10), INK, Vector3(0.0, 0.67, 0.33), Vector3.ONE, Vector3(84, 0, 0))
			_eyes(head, Vector3(0, 0.74, 0.17), 0.065, 0.032, not mine)
			_topper(head, Vector3(0, 0.81, 0.06), mine, 0.75)
			if striped:
				_scarf(body, Vector3(0, 0.6, 0.06), 0.13)
		TideUnit.Kind.CRAB:
			for sx: float in [-1.0, 1.0]:
				head.add(_sphere(0.05), CREAM, Vector3(sx * 0.08, 0.52, 0.1))
			_eyes(head, Vector3(0, 0.53, 0.13), 0.08, 0.03, not mine)
			_topper(body, Vector3(0, 0.4, -0.14), mine, 0.72)
			if striped:
				_scarf(body, Vector3(0, 0.3, 0.0), 0.3)
		TideUnit.Kind.PELICAN:
			_eyes(head, Vector3(0, 0.78, 0.11), 0.075, 0.034, not mine)
			_topper(head, Vector3(0, 0.87, 0), mine, 0.8)
			if striped:
				_scarf(body, Vector3(0, 0.6, -0.02), 0.17)
		TideUnit.Kind.PUFFER:
			body.add(_cyl(0.235, 0.235, 0.02, 24), Color("#8fe3ff"), Vector3(0, 0.29, 0))
			for i: int in 12:
				var a: float = i * TAU / 12.0
				var d: Vector3 = Vector3(cos(a), 0.3 * sin(a * 2.0), sin(a))
				var tilt: Basis = Basis(Quaternion(Vector3.UP, d.normalized()))
				head.add(_cyl(0.0, 0.03, 0.1, 6), CREAM, Vector3(0, 0.52, 0) + d * 0.25, Vector3.ONE, tilt.get_euler() * (180.0 / PI))
			_eyes(head, Vector3(0, 0.6, 0.19), 0.1, 0.045, not mine)
			_topper(head, Vector3(0, 0.73, 0), mine, 0.8)
			if striped:
				_scarf(body, Vector3(0, 0.22, 0.0), 0.25)
		TideUnit.Kind.MUDSKIPPER:
			_eyes(head, Vector3(0, 0.41, 0.21), 0.09, 0.05, not mine)
			_topper(head, Vector3(0, 0.46, 0.02), mine, 0.6)
			if striped:
				_scarf(body, Vector3(0, 0.22, 0.02), 0.24)
		TideUnit.Kind.WALRUS:
			head.add(_sphere(0.035), INK, Vector3(0, 0.64, 0.37), Vector3(1.3, 0.9, 1))
			for sx: float in [-1.0, 1.0]:
				head.add(_cyl(0.03, 0.006, 0.22, 12), TUSK, Vector3(sx * 0.08, 0.46, 0.34), Vector3.ONE, Vector3(10, 0, 0))
			_eyes(head, Vector3(0, 0.75, 0.28), 0.1, 0.038, not mine)
			_topper(head, Vector3(0, 0.87, 0.08), mine, 1.05)
			if striped:
				_scarf(body, Vector3(0, 0.52, 0.05), 0.3)
	var out: Dictionary = {}
	for part: String in ["body", "limbs", "head"]:
		var extra: _Batch = {"body": body, "limbs": limbs, "head": head}[part]
		out[part] = _painted(kind, side, part, extra)
	_cache[key] = out
	return out


## The paint for each slot of a baked part: main, dark, cream and an accent.
static func palette(kind: TideUnit.Kind, side: int, part: String) -> Array[Color]:
	var mine: bool = side == TideUnit.PLAYER
	var c: Color = TideView.PLAYER_COL if mine else TideView.ENEMY_COL
	var dark: Color = c.darkened(0.28)
	var accent: Color = c.lightened(0.3)
	match kind:
		TideUnit.Kind.GRUNT:
			accent = Color("#ff9e8a") if mine else Color("#a593f0")
		TideUnit.Kind.RAM:
			accent = c.lightened(0.18) if part == "body" else (SKIN_MINE if mine else SKIN_RIVAL)
		TideUnit.Kind.RUNNER:
			accent = SHANKS
		TideUnit.Kind.PELICAN:
			if part == "head":
				var bill: Color = STRAW.darkened(0.1) if mine else Color("#c99a4a")
				return [CREAM if mine else Color("#c9c2ee"), bill.darkened(0.15), CREAM, bill]
			accent = STRAW.darkened(0.3)
		TideUnit.Kind.PUFFER:
			var bucket: Color = Color("#cfd6dc") if mine else Color("#7b8190")
			if part == "body":
				return [c, bucket.darkened(0.2), CREAM, bucket]
		TideUnit.Kind.WALRUS:
			accent = c.lightened(0.35)
	return [c, dark, CREAM, accent]


static func _painted(kind: TideUnit.Kind, side: int, part: String, extra: _Batch) -> ArrayMesh:
	var baked: ArrayMesh = load("res://view/crew/%s_%s.res" % [FILE_NAMES[kind], part])
	var arr: Array = baked.surface_get_arrays(0)
	var pal: Array[Color] = palette(kind, side, part)
	var slots: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var cols: PackedColorArray = PackedColorArray()
	cols.resize(slots.size())
	for i: int in slots.size():
		var w: Color = slots[i]
		var sum: float = maxf(w.r + w.g + w.b + w.a, 0.001)
		var col: Color = pal[0] * w.r + pal[1] * w.g + pal[2] * w.b + pal[3] * w.a
		cols[i] = Color(col.r / sum, col.g / sum, col.b / sum, 1.0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var base: int = verts.size()
	verts.append_array(extra.verts)
	normals.append_array(extra.normals)
	cols.append_array(extra.colors)
	for i: int in extra.indices:
		indices.append(base + i)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_INDEX] = indices
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return m


## Glossy dark eyes with a white glint; the rival crew frowns.
static func _eyes(b: _Batch, at: Vector3, gap: float, r: float, angry: bool) -> void:
	for sx: float in [-1.0, 1.0]:
		var e: Vector3 = at + Vector3(sx * gap, 0, 0)
		b.add(_sphere(r), INK, e, Vector3(1, 1.2, 0.8))
		b.add(_sphere(r * 0.34), Color.WHITE, e + Vector3(sx * r * 0.25 - r * 0.1, r * 0.45, r * 0.62))
		if angry:
			b.add(_box(Vector3(r * 2.6, r * 0.55, r * 0.6)), INK, e + Vector3(0, r * 1.35, r * 0.2), Vector3.ONE, Vector3(0, 0, sx * 23.0))


## A round straw sun hat for your crew, a spiky fin crest for the rival crew.
static func _topper(b: _Batch, at: Vector3, mine: bool, size: float) -> void:
	if mine:
		b.add(_cyl(0.27 * size, 0.29 * size, 0.025, 32), STRAW, at)
		b.add(_sphere(0.15 * size), STRAW, at + Vector3(0, 0.03, 0), Vector3(1, 0.75, 1))
		b.add(_cyl(0.152 * size, 0.155 * size, 0.035, 32), TideView.PLAYER_COL.darkened(0.15), at + Vector3(0, 0.03, 0))
	else:
		for i: int in 3:
			var x: float = (i - 1) * 0.1 * size
			var hgt: float = (0.24 if i == 1 else 0.16) * size
			b.add(_cyl(0.0, 0.06 * size, hgt, 16), CREST, at + Vector3(x, hgt * 0.45, 0), Vector3(1, 1, 0.5), Vector3(0, 0, -x * 115.0))


## Striped scarf for the rival crew, when the extra shape cues setting is on.
static func _scarf(b: _Batch, at: Vector3, r: float) -> void:
	var n: int = 10
	for i: int in n:
		var a: float = i * TAU / n
		var p: Vector3 = at + Vector3(sin(a), 0, cos(a)) * r
		var col: Color = Color.WHITE if i % 2 == 0 else INK
		b.add(_box(Vector3(r * 0.7, 0.07, 0.05)), col, p, Vector3.ONE, Vector3(0, rad_to_deg(a), 0))


static func _sphere(r: float) -> SphereMesh:
	var s: SphereMesh = SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 20
	s.rings = 10
	return s


static func _capsule(r: float, h: float) -> CapsuleMesh:
	var c: CapsuleMesh = CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 14
	c.rings = 4
	return c


static func _cyl(top: float, bottom: float, h: float, seg: int = 12) -> CylinderMesh:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _box(s: Vector3) -> BoxMesh:
	var b: BoxMesh = BoxMesh.new()
	b.size = s
	return b


## Shapes merged into one mesh, each with its own colour.
class _Batch:
	var shift: Vector3 = Vector3.ZERO
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()

	func add(shape: PrimitiveMesh, col: Color, pos: Vector3, scl: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> void:
		var arr: Array = shape.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var basis: Basis = Basis.from_euler(rot * (PI / 180.0)) * Basis.from_scale(scl)
		var xf: Transform3D = Transform3D(basis, pos - shift)
		var nb: Basis = basis.inverse().transposed()
		var base: int = verts.size()
		for i: int in v.size():
			verts.append(xf * v[i])
			normals.append((nb * n[i]).normalized())
			colors.append(col)
		for i: int in idx:
			indices.append(base + i)

	func mesh() -> ArrayMesh:
		var m: ArrayMesh = ArrayMesh.new()
		if verts.is_empty():
			return m
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = normals
		arr[Mesh.ARRAY_COLOR] = colors
		arr[Mesh.ARRAY_INDEX] = indices
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m
