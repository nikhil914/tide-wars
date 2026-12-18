class_name Critters
extends RefCounted
## The beach animals, built in code from simple shapes: the Grunt is an otter, the Ram a
## turtle and the Runner a sandpiper. Crabs, Pelicans, Puffers, Mudskippers and Walruses are
## themselves; the Puffer rides in a bucket of water. Your crew wears straw sun hats; the rival crew has
## spiky fin crests and frowning brows.
##
## Each animal is three merged meshes, so the stage can move the head and limbs on their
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
const OUTLINE: float = 0.035

## Where each head turns from, in model space.
const HEAD_AT: Dictionary = {
	TideUnit.Kind.GRUNT: Vector3(0.0, 0.64, 0.02),
	TideUnit.Kind.RAM: Vector3(0.0, 0.34, 0.3),
	TideUnit.Kind.RUNNER: Vector3(0.0, 0.66, 0.06),
	TideUnit.Kind.CRAB: Vector3(0.0, 0.36, 0.08),
	TideUnit.Kind.PELICAN: Vector3(0.0, 0.7, 0.04),
	TideUnit.Kind.PUFFER: Vector3(0.0, 0.5, 0.0),
	TideUnit.Kind.MUDSKIPPER: Vector3(0.0, 0.3, 0.12),
	TideUnit.Kind.WALRUS: Vector3(0.0, 0.56, 0.12),
}
const TUSK: Color = Color("#fffaf0")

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


## Toon material that takes colour from the meshes, with a dark ink outline pass.
static func skin() -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.6
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	var line: StandardMaterial3D = StandardMaterial3D.new()
	line.albedo_color = INK
	line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line.cull_mode = BaseMaterial3D.CULL_FRONT
	line.grow = true
	line.grow_amount = OUTLINE
	m.next_pass = line
	return m


## Sets how see-through and how dark one unit's material is.
## The outline fades much faster: seen through a half see-through body, it reads as a dark blot.
static func tint(m: StandardMaterial3D, alpha: float, shade: float) -> void:
	m.albedo_color = Color(shade, shade, shade, alpha)
	(m.next_pass as StandardMaterial3D).albedo_color = Color(INK, alpha * alpha * alpha * alpha)


## {"body", "limbs", "head"}: ArrayMeshes, built once per kind, side and pattern.
static func meshes(kind: TideUnit.Kind, side: int, striped: bool) -> Dictionary:
	var key: String = "%d-%d-%s" % [kind, side, striped]
	if _cache.has(key):
		return _cache[key]
	var mine: bool = side == TideUnit.PLAYER
	var body: _Batch = _Batch.new()
	var limbs: _Batch = _Batch.new()
	var head: _Batch = _Batch.new()
	head.shift = HEAD_AT[kind]
	var c: Color = TideView.PLAYER_COL if mine else TideView.ENEMY_COL
	var dark: Color = c.darkened(0.3)
	match kind:
		TideUnit.Kind.GRUNT:
			body.add(_capsule(0.24, 0.62), c, Vector3(0, 0.33, 0))
			body.add(_sphere(0.17), CREAM, Vector3(0, 0.27, 0.12), Vector3(1, 1.3, 0.6))
			body.add(_sphere(0.09), dark, Vector3(0, 0.12, -0.24), Vector3(1.2, 0.6, 1.6))
			for sx: float in [-1.0, 1.0]:
				limbs.add(_capsule(0.06, 0.24), dark, Vector3(sx * 0.25, 0.36, 0.06), Vector3.ONE, Vector3(20, 0, sx * 25))
				limbs.add(_sphere(0.07), dark, Vector3(sx * 0.1, 0.04, 0.08), Vector3(1, 0.6, 1.3))
				head.add(_sphere(0.06), dark, Vector3(sx * 0.16, 0.8, -0.02))
			head.add(_sphere(0.2), c, Vector3(0, 0.66, 0.02))
			head.add(_sphere(0.1), CREAM, Vector3(0, 0.6, 0.17), Vector3(1.3, 0.8, 0.8))
			head.add(_sphere(0.035), INK, Vector3(0, 0.63, 0.25))
			_eyes(head, Vector3(0, 0.71, 0.16), 0.08, 0.045, not mine)
			_topper(head, Vector3(0, 0.84, 0), mine, 0.95)
			if striped:
				_scarf(body, Vector3(0, 0.52, 0.0), 0.2)
		TideUnit.Kind.RAM:
			var skin_col: Color = SKIN_MINE if mine else SKIN_RIVAL
			body.add(_sphere(0.36), dark, Vector3(0, 0.3, -0.04), Vector3(1.05, 0.62, 1.0))
			body.add(_box(Vector3(0.62, 0.2, 0.58)), c, Vector3(0, 0.38, -0.04))
			body.add(_box(Vector3(0.36, 0.08, 0.34)), c.lightened(0.15), Vector3(0, 0.5, -0.04))
			_topper(body, Vector3(0, 0.55, -0.04), mine, 0.9)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					limbs.add(_cyl(0.07, 0.08, 0.18), skin_col, Vector3(sx * 0.27, 0.09, sz * 0.22))
			limbs.add(_sphere(0.06), skin_col, Vector3(0, 0.2, -0.36), Vector3(0.8, 0.6, 1.4))
			head.add(_sphere(0.17), skin_col, Vector3(0, 0.36, 0.36))
			_eyes(head, Vector3(0, 0.42, 0.49), 0.07, 0.04, not mine)
			if striped:
				_scarf(body, Vector3(0, 0.33, 0.27), 0.14)
		TideUnit.Kind.CRAB:
			body.add(_sphere(0.3), c, Vector3(0, 0.24, 0), Vector3(1.25, 0.6, 0.9))
			_topper(body, Vector3(0, 0.4, -0.08), mine, 0.8)
			for sx: float in [-1.0, 1.0]:
				limbs.add(_sphere(0.13), dark, Vector3(sx * 0.42, 0.34, 0.12), Vector3(1.1, 0.9, 1))
				limbs.add(_cyl(0.0, 0.07, 0.16, 6), dark, Vector3(sx * 0.46, 0.47, 0.16), Vector3.ONE, Vector3(0, 0, -sx * 20))
				for k: int in 3:
					limbs.add(_cyl(0.02, 0.025, 0.2, 6), dark, Vector3(sx * (0.28 + k * 0.05), 0.08, -0.12 + k * 0.1), Vector3.ONE, Vector3(0, 0, sx * 50))
				head.add(_cyl(0.02, 0.02, 0.14, 6), dark, Vector3(sx * 0.08, 0.44, 0.08))
			_eyes(head, Vector3(0, 0.53, 0.1), 0.08, 0.05, not mine)
			if striped:
				_scarf(body, Vector3(0, 0.3, 0.0), 0.3)
		TideUnit.Kind.PELICAN:
			body.add(_capsule(0.22, 0.6), c, Vector3(0, 0.33, -0.04))
			body.add(_sphere(0.17), CREAM, Vector3(0, 0.3, 0.1), Vector3(1, 1.3, 0.6))
			for sx: float in [-1.0, 1.0]:
				limbs.add(_sphere(0.12), dark, Vector3(sx * 0.22, 0.38, -0.06), Vector3(0.5, 1.3, 1.1), Vector3(0, 0, sx * 15))
				limbs.add(_box(Vector3(0.07, 0.03, 0.12)), STRAW.darkened(0.3), Vector3(sx * 0.09, 0.015, 0.05))
			var bill: Color = STRAW.darkened(0.1) if mine else Color("#c99a4a")
			head.add(_sphere(0.15), CREAM if mine else Color("#c9c2ee"), Vector3(0, 0.72, 0.0))
			head.add(_box(Vector3(0.12, 0.06, 0.42)), bill, Vector3(0, 0.68, 0.3))
			head.add(_sphere(0.1), bill.darkened(0.12), Vector3(0, 0.6, 0.3), Vector3(0.6, 0.8, 1.8))
			_eyes(head, Vector3(0, 0.77, 0.11), 0.07, 0.035, not mine)
			_topper(head, Vector3(0, 0.85, 0), mine, 0.8)
			if striped:
				_scarf(body, Vector3(0, 0.58, -0.02), 0.17)
		TideUnit.Kind.PUFFER:
			body.add(_cyl(0.27, 0.22, 0.3), Color("#cfd6dc") if mine else Color("#7b8190"), Vector3(0, 0.15, 0))
			body.add(_cyl(0.25, 0.25, 0.03), Color("#8fe3ff"), Vector3(0, 0.29, 0))
			for sx: float in [-1.0, 1.0]:
				limbs.add(_cyl(0.0, 0.07, 0.12, 4), dark, Vector3(sx * 0.27, 0.48, 0.02), Vector3(1, 1, 0.4), Vector3(0, 0, -sx * 70))
			head.add(_sphere(0.25), c, Vector3(0, 0.5, 0))
			head.add(_sphere(0.16), CREAM, Vector3(0, 0.44, 0.12), Vector3(1.1, 0.9, 0.7))
			for i: int in 10:
				var a: float = i * TAU / 10.0
				var d: Vector3 = Vector3(cos(a), 0.25 * sin(a * 2.0), sin(a))
				var tilt: Basis = Basis(Quaternion(Vector3.UP, d.normalized()))
				head.add(_cyl(0.0, 0.035, 0.12, 4), CREAM, Vector3(0, 0.52, 0) + d * 0.26, Vector3.ONE, tilt.get_euler() * (180.0 / PI))
			_eyes(head, Vector3(0, 0.6, 0.2), 0.09, 0.05, not mine)
			_topper(head, Vector3(0, 0.74, 0), mine, 0.8)
			if striped:
				_scarf(body, Vector3(0, 0.27, 0.0), 0.27)
		TideUnit.Kind.MUDSKIPPER:
			# Low and long, with eyes on top and a fin along its back.
			body.add(_sphere(0.22), c, Vector3(0, 0.22, 0), Vector3(1.0, 0.8, 1.5))
			body.add(_sphere(0.14), CREAM, Vector3(0, 0.15, 0.12), Vector3(1.2, 0.7, 1.2))
			body.add(_cyl(0.0, 0.16, 0.24, 4), dark, Vector3(0, 0.22, -0.38), Vector3(0.3, 1, 1), Vector3(-90, 0, 0))
			body.add(_cyl(0.0, 0.14, 0.2, 4), dark, Vector3(0, 0.4, -0.1), Vector3(0.3, 1, 1.4))
			for sx: float in [-1.0, 1.0]:
				limbs.add(_sphere(0.08), dark, Vector3(sx * 0.2, 0.08, 0.18), Vector3(1.2, 0.5, 1))
			_eyes(head, Vector3(0, 0.44, 0.16), 0.09, 0.075, not mine)
			_topper(head, Vector3(0, 0.52, 0.04), mine, 0.65)
			if striped:
				_scarf(body, Vector3(0, 0.24, 0.0), 0.24)
		TideUnit.Kind.WALRUS:
			body.add(_sphere(0.34), c, Vector3(0, 0.32, 0), Vector3(1.15, 0.95, 1.0))
			for sx: float in [-1.0, 1.0]:
				limbs.add(_sphere(0.11), dark, Vector3(sx * 0.36, 0.1, 0.12), Vector3(1.2, 0.45, 1.2))
				head.add(_sphere(0.09), CREAM, Vector3(sx * 0.07, 0.52, 0.29))
				head.add(_cyl(0.0, 0.03, 0.2, 6), TUSK, Vector3(sx * 0.07, 0.39, 0.33), Vector3.ONE, Vector3(180, 0, 0))
			head.add(_sphere(0.22), c, Vector3(0, 0.6, 0.12))
			head.add(_sphere(0.04), INK, Vector3(0, 0.6, 0.33))
			_eyes(head, Vector3(0, 0.69, 0.27), 0.09, 0.035, not mine)
			_topper(head, Vector3(0, 0.79, 0.08), mine, 0.95)
			if striped:
				_scarf(body, Vector3(0, 0.5, 0.05), 0.3)
		_:
			for sx: float in [-1.0, 1.0]:
				limbs.add(_cyl(0.022, 0.022, 0.34, 6), SHANKS, Vector3(sx * 0.07, 0.17, 0))
				limbs.add(_box(Vector3(0.05, 0.02, 0.12)), SHANKS, Vector3(sx * 0.07, 0.01, 0.04))
			body.add(_sphere(0.21), c, Vector3(0, 0.48, 0), Vector3(1.0, 0.85, 1.15), Vector3(-10, 0, 0))
			body.add(_sphere(0.15), CREAM, Vector3(0, 0.43, 0.1), Vector3(1, 1, 0.8))
			body.add(_cyl(0.0, 0.09, 0.2, 4), dark, Vector3(0, 0.5, -0.27), Vector3(1, 1, 0.4), Vector3(-70, 0, 0))
			head.add(_sphere(0.13), c, Vector3(0, 0.7, 0.08))
			head.add(_cyl(0.0, 0.035, 0.3, 6), INK, Vector3(0.0, 0.66, 0.32), Vector3.ONE, Vector3(80, 0, 0))
			_eyes(head, Vector3(0, 0.74, 0.17), 0.06, 0.035, not mine)
			_topper(head, Vector3(0, 0.82, 0.06), mine, 0.75)
			if striped:
				_scarf(body, Vector3(0, 0.6, 0.06), 0.13)
	var out: Dictionary = {"body": body.mesh(), "limbs": limbs.mesh(), "head": head.mesh()}
	_cache[key] = out
	return out


static func _eyes(b: _Batch, at: Vector3, gap: float, r: float, angry: bool) -> void:
	for sx: float in [-1.0, 1.0]:
		var e: Vector3 = at + Vector3(sx * gap, 0, 0)
		b.add(_sphere(r), Color.WHITE, e, Vector3(1, 1.15, 0.6))
		b.add(_sphere(r * 0.55), INK, e + Vector3(0, -r * 0.1, r * 0.45), Vector3(1, 1.2, 0.5))
		if angry:
			b.add(_box(Vector3(r * 2.4, r * 0.5, r * 0.4)), INK, e + Vector3(0, r * 1.15, r * 0.3), Vector3.ONE, Vector3(0, 0, sx * 22.0))


## A round straw sun hat for your crew, a spiky fin crest for the rival crew.
static func _topper(b: _Batch, at: Vector3, mine: bool, size: float) -> void:
	if mine:
		b.add(_cyl(0.25 * size, 0.27 * size, 0.035), STRAW, at)
		b.add(_sphere(0.14 * size), STRAW, at + Vector3(0, 0.03, 0), Vector3(1, 0.7, 1))
		b.add(_cyl(0.145 * size, 0.145 * size, 0.04), TideView.PLAYER_COL.darkened(0.25), at + Vector3(0, 0.04, 0))
	else:
		for i: int in 3:
			var x: float = (i - 1) * 0.11 * size
			var hgt: float = (0.26 if i == 1 else 0.18) * size
			b.add(_cyl(0.0, 0.06 * size, hgt, 4), CREST, at + Vector3(x, hgt * 0.5, 0), Vector3(1, 1, 0.45), Vector3(0, 0, -x * 120.0))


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
	s.radial_segments = 14
	s.rings = 7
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
