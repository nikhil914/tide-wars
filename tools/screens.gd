extends SceneTree
## Renders store and review screenshots into docs/screenshots/.
## Needs a display: xvfb-run godot --path . -s tools/screens.gd
## Uses its own save file, so real progress is left alone.


func _initialize() -> void:
	# The runner is loaded after start-up so the Save and Sfx autoloads exist when it compiles.
	_start.call_deferred()


func _start() -> void:
	root.add_child(load("res://tools/screens_runner.gd").new())
