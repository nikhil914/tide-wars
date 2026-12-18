extends Node
## Bakes the clay beach animals into view/crew/, three meshes per kind: body, limbs and
## head. Run after changing a shape here:
##   godot --headless --path . -s tools/bake_crew_start.gd
## Pass kind names (otter, turtle, ...) after -- to bake only those.
##
## Shapes are in model space: about 1 unit tall, facing +Z, feet at the origin. The head
## is moved so its pivot, Critters.HEAD_AT, is the origin of the head mesh. Colours are
## paint slots (M main, D dark, C cream, A accent); Critters paints them per crew.

const STEP: float = 0.022
const OUT: String = "res://view/crew/"

const M: Color = Color(1, 0, 0, 0)
const D: Color = Color(0, 1, 0, 0)
const C: Color = Color(0, 0, 1, 0)
const A: Color = Color(0, 0, 0, 1)


func _ready() -> void:
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for kind: int in Critters.FILE_NAMES:
		var name: String = Critters.FILE_NAMES[kind]
		if not only.is_empty() and not only.has(name):
			continue
		var parts: Dictionary = _shapes(kind)
		for part: String in parts:
			var cl: Clay = parts[part]
			var t0: int = Time.get_ticks_msec()
			var box: AABB = cl.bounds(STEP * 2.0)
			var mesh: ArrayMesh = cl.mesh(box.position, box.end, STEP)
			if part == "head":
				mesh = _moved(mesh, -Critters.HEAD_AT[kind])
			var path: String = OUT + "%s_%s.res" % [name, part]
			ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
			print("%s %d verts, %d ms" % [path, mesh.surface_get_array_len(0), Time.get_ticks_msec() - t0])
	get_tree().quit()


func _moved(mesh: ArrayMesh, by: Vector3) -> ArrayMesh:
	var arr: Array = mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i: int in v.size():
		v[i] += by
	arr[Mesh.ARRAY_VERTEX] = v
	var out: ArrayMesh = ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


func _shapes(kind: int) -> Dictionary:
	var body: Clay = Clay.new()
	var limbs: Clay = Clay.new()
	var head: Clay = Clay.new()
	match kind:
		TideUnit.Kind.GRUNT:
			# Otter: round body and cream belly, a thick tapering tail, little arms.
			body.blob(Vector3(0, 0.34, 0), Vector3(0.26, 0.32, 0.23), M)
			body.blob(Vector3(0, 0.31, 0.1), Vector3(0.19, 0.23, 0.15), C, 0.03)
			body.cone(Vector3(0, 0.16, -0.17), Vector3(0, 0.05, -0.48), 0.1, 0.035, D, 0.06)
			for sx: float in [-1.0, 1.0]:
				limbs.stick(Vector3(sx * 0.21, 0.48, 0.07), Vector3(sx * 0.12, 0.36, 0.21), 0.055, D, 0.04)
				limbs.blob(Vector3(sx * 0.11, 0.045, 0.07), Vector3(0.085, 0.05, 0.115), D, 0.04)
				head.blob(Vector3(sx * 0.17, 0.86, -0.01), Vector3(0.065, 0.06, 0.045), D, 0.03)
				head.blob(Vector3(sx * 0.15, 0.66, 0.17), Vector3(0.045, 0.03, 0.02), A, 0.01)
			head.blob(Vector3(0, 0.71, 0.03), Vector3(0.24, 0.2, 0.2), M, 0.1)
			head.blob(Vector3(0, 0.64, 0.19), Vector3(0.13, 0.085, 0.085), C, 0.05)
		TideUnit.Kind.RAM:
			# Turtle: domed shell with a rim and a lighter top plate, stubby legs.
			body.blob(Vector3(0, 0.3, -0.04), Vector3(0.36, 0.25, 0.36), M)
			body.blob(Vector3(0, 0.16, -0.04), Vector3(0.4, 0.07, 0.4), D, 0.05)
			body.blob(Vector3(0, 0.44, -0.04), Vector3(0.2, 0.09, 0.2), A, 0.04)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					limbs.blob(Vector3(sx * 0.28, 0.08, sz * 0.23 - 0.03), Vector3(0.085, 0.085, 0.095), A, 0.03)
			limbs.cone(Vector3(0, 0.16, -0.36), Vector3(0, 0.12, -0.46), 0.05, 0.02, A, 0.02)
			head.stick(Vector3(0, 0.27, 0.22), Vector3(0, 0.33, 0.34), 0.085, A, 0.05)
			head.blob(Vector3(0, 0.37, 0.39), Vector3(0.16, 0.14, 0.15), A, 0.05)
		TideUnit.Kind.RUNNER:
			# Sandpiper: plump tilted body on thin legs, short tail and folded wings.
			body.blob(Vector3(0, 0.48, 0), Vector3(0.2, 0.18, 0.25), M, 0.06, Vector3(-10, 0, 0))
			body.blob(Vector3(0, 0.43, 0.08), Vector3(0.15, 0.14, 0.15), C, 0.04)
			body.cone(Vector3(0, 0.5, -0.18), Vector3(0, 0.58, -0.38), 0.09, 0.03, D, 0.04)
			for sx: float in [-1.0, 1.0]:
				body.blob(Vector3(sx * 0.17, 0.5, -0.04), Vector3(0.05, 0.12, 0.19), D, 0.03, Vector3(-12, 0, 0))
				limbs.stick(Vector3(sx * 0.07, 0.36, 0.0), Vector3(sx * 0.07, 0.03, 0.02), 0.022, A, 0.01)
				limbs.blob(Vector3(sx * 0.07, 0.015, 0.06), Vector3(0.035, 0.015, 0.07), A, 0.015)
			head.blob(Vector3(0, 0.7, 0.08), Vector3(0.13, 0.125, 0.13), M)
			head.blob(Vector3(0, 0.66, 0.15), Vector3(0.08, 0.06, 0.06), C, 0.04)
		TideUnit.Kind.CRAB:
			# Crab: wide flat shell, big claws held up, three legs a side, eyes on stalks.
			body.blob(Vector3(0, 0.24, 0), Vector3(0.37, 0.17, 0.27), M)
			body.blob(Vector3(0, 0.2, 0.06), Vector3(0.3, 0.1, 0.2), A, 0.06)
			for sx: float in [-1.0, 1.0]:
				limbs.blob(Vector3(sx * 0.43, 0.34, 0.13), Vector3(0.14, 0.11, 0.12), D, 0.04)
				limbs.cone(Vector3(sx * 0.46, 0.4, 0.17), Vector3(sx * 0.5, 0.55, 0.22), 0.065, 0.02, D, 0.03)
				limbs.stick(Vector3(sx * 0.3, 0.26, 0.08), Vector3(sx * 0.4, 0.32, 0.12), 0.045, D, 0.04)
				for k: int in 3:
					var z: float = -0.12 + k * 0.1
					limbs.stick(Vector3(sx * 0.28, 0.18, z), Vector3(sx * 0.42, 0.04, z - 0.02), 0.025, D, 0.02)
				head.stick(Vector3(sx * 0.08, 0.34, 0.1), Vector3(sx * 0.08, 0.48, 0.1), 0.022, D, 0.01)
		TideUnit.Kind.PELICAN:
			# Pelican: tall pear body with folded wings, a big bill with a pouch.
			body.blob(Vector3(0, 0.36, -0.04), Vector3(0.22, 0.31, 0.22), M)
			body.blob(Vector3(0, 0.32, 0.08), Vector3(0.16, 0.22, 0.14), C, 0.04)
			for sx: float in [-1.0, 1.0]:
				limbs.blob(Vector3(sx * 0.21, 0.4, -0.07), Vector3(0.06, 0.2, 0.15), D, 0.03, Vector3(0, 0, sx * 12))
				limbs.blob(Vector3(sx * 0.09, 0.02, 0.06), Vector3(0.05, 0.02, 0.08), A, 0.02)
			head.blob(Vector3(0, 0.74, 0.0), Vector3(0.15, 0.14, 0.15), M)
			head.cone(Vector3(0, 0.72, 0.12), Vector3(0, 0.72, 0.44), 0.05, 0.028, A, 0.03)
			head.blob(Vector3(0, 0.66, 0.27), Vector3(0.045, 0.05, 0.13), D, 0.03)
		TideUnit.Kind.PUFFER:
			# Puffer: a round fish sitting in a bucket of sea water.
			body.cone(Vector3(0, 0.03, 0), Vector3(0, 0.3, 0), 0.21, 0.26, A, 0.02)
			body.blob(Vector3(0, 0.29, 0), Vector3(0.28, 0.03, 0.28), D, 0.02)
			for sx: float in [-1.0, 1.0]:
				limbs.blob(Vector3(sx * 0.26, 0.48, 0.02), Vector3(0.03, 0.06, 0.08), D, 0.02, Vector3(0, 0, -sx * 40))
			head.blob(Vector3(0, 0.5, 0), Vector3(0.25, 0.24, 0.25), M)
			head.blob(Vector3(0, 0.43, 0.11), Vector3(0.17, 0.13, 0.14), C, 0.05)
			head.blob(Vector3(0, 0.46, 0.25), Vector3(0.05, 0.03, 0.03), D, 0.02)
		TideUnit.Kind.MUDSKIPPER:
			# Mudskipper: long and low, eyes on top, a frilly back fin and a tail fin.
			body.blob(Vector3(0, 0.2, 0.02), Vector3(0.21, 0.17, 0.34), M)
			body.blob(Vector3(0, 0.13, 0.1), Vector3(0.17, 0.08, 0.24), C, 0.05)
			body.blob(Vector3(0, 0.36, -0.08), Vector3(0.025, 0.1, 0.18), D, 0.03)
			body.blob(Vector3(0, 0.2, -0.4), Vector3(0.025, 0.13, 0.1), D, 0.03)
			for i: int in 3:
				body.blob(Vector3((i - 1) * 0.1, 0.33, -0.02 + (i % 2) * 0.1), Vector3(0.035, 0.02, 0.035), A, 0.01)
			for sx: float in [-1.0, 1.0]:
				limbs.blob(Vector3(sx * 0.2, 0.07, 0.17), Vector3(0.09, 0.03, 0.07), D, 0.03, Vector3(0, sx * 25, 0))
				head.blob(Vector3(sx * 0.09, 0.37, 0.16), Vector3(0.08, 0.075, 0.075), M, 0.04)
		TideUnit.Kind.WALRUS:
			# Walrus: one big friendly lump, whiskered muzzle, flippers front and back.
			body.blob(Vector3(0, 0.34, -0.02), Vector3(0.4, 0.34, 0.37), M)
			body.blob(Vector3(0, 0.06, -0.4), Vector3(0.2, 0.04, 0.1), D, 0.06)
			for sx: float in [-1.0, 1.0]:
				limbs.blob(Vector3(sx * 0.37, 0.08, 0.16), Vector3(0.15, 0.045, 0.1), D, 0.05, Vector3(0, sx * 30, 0))
				head.blob(Vector3(sx * 0.08, 0.58, 0.3), Vector3(0.1, 0.08, 0.075), A, 0.03)
			head.blob(Vector3(0, 0.68, 0.12), Vector3(0.26, 0.22, 0.22), M)
	return {"body": body, "limbs": limbs, "head": head}
