extends SceneTree
## Starts tools/bake_crew.gd once the autoloads it needs are up.


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	root.add_child(load("res://tools/bake_crew.gd").new())
