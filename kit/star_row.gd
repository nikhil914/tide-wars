class_name StarRow
extends Control
## Row of drawn stars, so no font needs star glyphs.

var filled: int = 0:
	set(v):
		filled = v
		queue_redraw()
var total: int = 3
var star_size: float = 56.0


func _draw() -> void:
	var step: float = size.x / float(total)
	for i: int in total:
		var c: Vector2 = Vector2(step * (i + 0.5), size.y * 0.5)
		var col: Color = Ui.GOLD if i < filled else Ui.PANEL_HI
		draw_colored_polygon(star_points(c, star_size * 0.5), col)


static func star_points(center: Vector2, r: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for k: int in 10:
		var rr: float = r if k % 2 == 0 else r * 0.45
		var a: float = -PI / 2.0 + k * PI / 5.0
		pts.append(center + Vector2(cos(a), sin(a)) * rr)
	return pts
