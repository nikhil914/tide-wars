class_name Clay
extends RefCounted
## Builds smooth "clay" meshes from shapes melted into each other, meshed with surface
## nets. Slow (a second or two per part), so tools/bake_crew.gd runs it ahead of time and
## the game loads the results.
##
## A shape's colour is a paint slot rather than a real colour: Critters.SLOT_* weights in
## the vertex colour, so one baked mesh serves both crews and is painted when loaded.

var parts: Array[Dictionary] = []


## Ellipsoid (radii r) at c, rotated by basis, blended with smoothing k.
func blob(c: Vector3, r: Vector3, col: Color, k: float = 0.06, rot: Vector3 = Vector3.ZERO) -> void:
	parts.append({"t": 0, "c": c, "r": r, "col": col, "k": k, "b": Basis.from_euler(rot * PI / 180.0).inverse()})


## Capsule from a to b with radius r.
func stick(a: Vector3, b: Vector3, r: float, col: Color, k: float = 0.05) -> void:
	parts.append({"t": 1, "a": a, "b2": b, "r": r, "col": col, "k": k})


## Rounded cone from a (radius ra) to b (radius rb).
func cone(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, k: float = 0.04) -> void:
	parts.append({"t": 2, "a": a, "b2": b, "ra": ra, "rb": rb, "col": col, "k": k})


func _d(p: Vector3, q: Dictionary) -> float:
	match int(q["t"]):
		0:
			var l: Vector3 = (q["b"] as Basis) * (p - (q["c"] as Vector3))
			var r: Vector3 = q["r"]
			var k0: float = (l / r).length()
			var k1: float = (l / (r * r)).length()
			return k0 * (k0 - 1.0) / maxf(k1, 1e-6)
		1:
			var a: Vector3 = q["a"]
			var ba: Vector3 = (q["b2"] as Vector3) - a
			var h: float = clampf((p - a).dot(ba) / ba.dot(ba), 0.0, 1.0)
			return (p - a - ba * h).length() - float(q["r"])
		_:
			var a2: Vector3 = q["a"]
			var ba2: Vector3 = (q["b2"] as Vector3) - a2
			var h2: float = clampf((p - a2).dot(ba2) / ba2.dot(ba2), 0.0, 1.0)
			return (p - a2 - ba2 * h2).length() - lerpf(float(q["ra"]), float(q["rb"]), h2)


## Distance and colour at p.
func sample(p: Vector3) -> Array:
	var d: float = 1e9
	var col: Color = Color.WHITE
	var first: bool = true
	for q: Dictionary in parts:
		var e: float = _d(p, q)
		if first:
			d = e
			col = q["col"]
			first = false
			continue
		var k: float = q["k"]
		var h: float = clampf(0.5 + 0.5 * (e - d) / maxf(k, 1e-5), 0.0, 1.0)
		var nd: float = lerpf(e, d, h) - k * h * (1.0 - h)
		# Colour follows whichever shape is nearer, with a soft seam.
		var w: float = clampf(0.5 + 0.5 * (d - e) / maxf(k * 0.6, 0.025), 0.0, 1.0)
		col = col.lerp(q["col"], w)
		d = nd
	return [d, col]


func mesh(lo: Vector3, hi: Vector3, step: float) -> ArrayMesh:
	var n: Vector3i = Vector3i(((hi - lo) / step).ceil()) + Vector3i.ONE
	var field: PackedFloat32Array = PackedFloat32Array()
	field.resize(n.x * n.y * n.z)
	for z: int in n.z:
		for y: int in n.y:
			for x: int in n.x:
				var p: Vector3 = lo + Vector3(x, y, z) * step
				field[(z * n.y + y) * n.x + x] = sample(p)[0]
	var vid: Dictionary = {}
	var verts: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()
	var norms: PackedVector3Array = PackedVector3Array()
	for z: int in n.z - 1:
		for y: int in n.y - 1:
			for x: int in n.x - 1:
				var acc: Vector3 = Vector3.ZERO
				var cnt: int = 0
				var neg: int = 0
				var vals: Array[float] = []
				for c: int in 8:
					var o: Vector3i = Vector3i(c & 1, (c >> 1) & 1, (c >> 2) & 1)
					var v: float = field[((z + o.z) * n.y + y + o.y) * n.x + x + o.x]
					vals.append(v)
					if v < 0.0:
						neg += 1
				if neg == 0 or neg == 8:
					continue
				for e: Array in EDGES:
					var va: float = vals[e[0]]
					var vb: float = vals[e[1]]
					if (va < 0.0) == (vb < 0.0):
						continue
					var t: float = va / (va - vb)
					var oa: Vector3 = Vector3(e[0] & 1, (e[0] >> 1) & 1, (e[0] >> 2) & 1)
					var ob: Vector3 = Vector3(e[1] & 1, (e[1] >> 1) & 1, (e[1] >> 2) & 1)
					acc += oa.lerp(ob, t)
					cnt += 1
				var p: Vector3 = lo + (Vector3(x, y, z) + acc / cnt) * step
				vid[Vector3i(x, y, z)] = verts.size()
				verts.append(p)
				var s: Array = sample(p)
				cols.append(s[1])
				var h: float = step * 0.5
				var g: Vector3 = Vector3(
					float(sample(p + Vector3(h, 0, 0))[0]) - float(sample(p - Vector3(h, 0, 0))[0]),
					float(sample(p + Vector3(0, h, 0))[0]) - float(sample(p - Vector3(0, h, 0))[0]),
					float(sample(p + Vector3(0, 0, h))[0]) - float(sample(p - Vector3(0, 0, h))[0]))
				norms.append(g.normalized())
	var idx: PackedInt32Array = PackedInt32Array()
	for key: Vector3i in vid:
		var x: int = key.x
		var y: int = key.y
		var z: int = key.z
		var v0: float = field[(z * n.y + y) * n.x + x]
		# Edges along +x, +y, +z from this corner; each sign change makes a quad.
		for axis: int in 3:
			var d: Vector3i = [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)][axis]
			var q: Vector3i = key + d
			if q.x >= n.x or q.y >= n.y or q.z >= n.z:
				continue
			var v1: float = field[(q.z * n.y + q.y) * n.x + q.x]
			if (v0 < 0.0) == (v1 < 0.0):
				continue
			var u: Vector3i = [Vector3i(0, 1, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 0)][axis]
			var w: Vector3i = [Vector3i(0, 0, 1), Vector3i(1, 0, 0), Vector3i(0, 1, 0)][axis]
			var c0: Vector3i = key
			var c1: Vector3i = key - u
			var c2: Vector3i = key - u - w
			var c3: Vector3i = key - w
			if not (vid.has(c0) and vid.has(c1) and vid.has(c2) and vid.has(c3)):
				continue
			var quad: Array[int] = [vid[c0], vid[c1], vid[c2], vid[c3]]
			if v0 < 0.0:
				quad.reverse()
			idx.append_array([quad[0], quad[1], quad[2], quad[0], quad[2], quad[3]])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


const EDGES: Array = [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]


## A box round every shape, a little loose, to mesh inside.
func bounds(margin: float) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	for q: Dictionary in parts:
		var b: AABB
		match int(q["t"]):
			0:
				var r: Vector3 = q["r"]
				var m: float = maxf(r.x, maxf(r.y, r.z))
				b = AABB(q["c"] - Vector3(m, m, m), Vector3(m, m, m) * 2.0)
			1:
				var rr: float = q["r"]
				b = AABB(q["a"], Vector3.ZERO).expand(q["b2"]).grow(rr)
			_:
				b = AABB(q["a"], Vector3.ZERO).expand(q["b2"]).grow(maxf(float(q["ra"]), float(q["rb"])))
		box = b if first else box.merge(b)
		first = false
	return box.grow(margin)
