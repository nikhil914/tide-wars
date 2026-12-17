class_name Portraits
extends RefCounted
## Small pictures of the beach animals for the HUD and the help sheet. Each one is drawn
## once into its own off-screen viewport and kept for the rest of the run.

const SIZE: int = 128
const FRAMES: int = 4

static var _views: Dictionary = {}


static func texture(kind: TideUnit.Kind, side: int) -> Texture2D:
	var striped: bool = side == TideUnit.ENEMY and Save.patterns()
	var key: String = "%d-%d-%s" % [kind, side, striped]
	if _views.has(key):
		return (_views[key] as SubViewport).get_texture()
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.05
	# Looks slightly down at the middle of the animal, about half a unit up.
	cam.position = Vector3(0, 0.5 + 3.0 * tan(deg_to_rad(8.0)), 3.0)
	cam.rotation_degrees = Vector3(-8, 0, 0)
	vp.add_child(cam)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	vp.add_child(sun)
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#8fa6c8")
	env.environment.ambient_light_energy = 0.7
	vp.add_child(env)
	var model: Node3D = Critters.build(kind, side, striped, Critters.skin())
	model.rotation_degrees.y = 22.0
	vp.add_child(model)
	_views[key] = vp
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child.call_deferred(vp)
	_freeze_later(vp, tree)
	return vp.get_texture()


## Draws a few frames, then stops: the picture never changes, so the texture keeps it.
static func _freeze_later(vp: SubViewport, tree: SceneTree) -> void:
	for i: int in FRAMES:
		await tree.process_frame
	if is_instance_valid(vp):
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
