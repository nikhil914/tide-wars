class_name ToggleRow
extends Button
## Full-width settings row with a switch on the right, bound to a saved bool.

var key: String = ""
var _knob: float = 0.0


func setup(text_value: String, save_key: String) -> ToggleRow:
	key = save_key
	text = text_value
	toggle_mode = true
	theme_type_variation = "SecondaryButton"
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	custom_minimum_size = Vector2(0, Ui.BUTTON_H)
	accessibility_name = text_value
	set_pressed_no_signal(bool(Save.get_value(key, false)))
	_knob = 1.0 if button_pressed else 0.0
	toggled.connect(func(on: bool) -> void:
		Save.set_value(key, on)
		Sfx.play("tap")
		Sfx.tick()
		_animate(on))
	return self


func _animate(on: bool) -> void:
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void:
		_knob = v
		queue_redraw(), _knob, 1.0 if on else 0.0, Ui.motion(Ui.FAST))


func _draw() -> void:
	var w: float = 128.0
	var h: float = 68.0
	var r: Rect2 = Rect2(size.x - w - Ui.S3, (size.y - h) * 0.5, w, h)
	var on_col: Color = Ui.PRIMARY
	draw_style_box(Ui.box(Ui.SURFACE.lerp(on_col, _knob), int(h * 0.5)), r)
	var c: Vector2 = Vector2(lerpf(r.position.x + h * 0.5, r.end.x - h * 0.5, _knob), r.get_center().y)
	draw_circle(c, h * 0.38, Ui.TEXT)
	# Shape cue as well as colour: a tick when on, a bar when off.
	if _knob > 0.5:
		draw_polyline(PackedVector2Array([c + Vector2(-11, 0), c + Vector2(-3, 9), c + Vector2(12, -9)]), Ui.PRIMARY_INK, 5.0, true)
	else:
		draw_line(c + Vector2(-10, 0), c + Vector2(10, 0), Ui.SURFACE_HI, 5.0)
