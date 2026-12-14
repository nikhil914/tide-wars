class_name Backdrop
extends Control
## Screen background: a dusk-sea gradient with slow wave lines low on the screen.
## The waves hold still when reduce motion is on.

var tint: Color = Ui.BG_TOP:
	set(v):
		tint = v
		queue_redraw()
var waves: bool = true
var _t: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if waves and not Save.reduce_motion():
		_t += delta
		queue_redraw()


func _draw() -> void:
	var bands: int = 24
	for i: int in bands:
		var k: float = float(i) / bands
		var r: Rect2 = Rect2(0, size.y * k, size.x, size.y / bands + 1.0)
		draw_rect(r, tint.lerp(Ui.BG, smoothstep(0.0, 0.75, k)))
	if not waves:
		return
	for row: int in 4:
		var y: float = size.y * (0.7 + row * 0.07)
		var amp: float = 10.0 + row * 4.0
		var pts: PackedVector2Array = PackedVector2Array()
		var steps: int = 32
		for i: int in steps + 1:
			var x: float = size.x * i / steps
			pts.append(Vector2(x, y + sin(x * 0.006 + _t * (0.5 + row * 0.15) + row) * amp))
		draw_polyline(pts, Color(Ui.WARN, 0.05 + row * 0.015), 4.0, true)
