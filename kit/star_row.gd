class_name StarRow
extends Control
## Row of drawn stars, so no font needs star glyphs.

var filled: int = 0:
	set(v):
		filled = v
		queue_redraw()
var total: int = 3
var star_size: float = 56.0
var _scale: Array[float] = [1.0, 1.0, 1.0, 1.0, 1.0]


## Grows star k past full size and lets it settle, for the moment it is earned.
func pop(k: int) -> void:
	if k >= _scale.size():
		return
	var tw: Tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void:
		_scale[k] = v
		queue_redraw(), 1.6 if not Save.reduce_motion() else 1.15, 1.0, Ui.motion(0.3))


func _draw() -> void:
	var step: float = size.x / float(total)
	for i: int in total:
		var c: Vector2 = Vector2(step * (i + 0.5), size.y * 0.5)
		var col: Color = Ui.GOLD if i < filled else Ui.SURFACE_HI
		var sc: float = _scale[i] if i < _scale.size() else 1.0
		draw_colored_polygon(star_points(c, star_size * 0.5 * sc), col)


static func star_points(center: Vector2, r: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for k: int in 10:
		var rr: float = r if k % 2 == 0 else r * 0.45
		var a: float = -PI / 2.0 + k * PI / 5.0
		pts.append(center + Vector2(cos(a), sin(a)) * rr)
	return pts
