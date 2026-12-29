class_name Backdrop
extends Control
## Screen background: a dusk-sea gradient with slow wave lines low on the screen.
## The waves hold still when reduce motion is on.

var tint: Color = Ui.BG_TOP:
	set(v):
		tint = v
		queue_redraw()
var waves: bool = true
## Fills the screen in place of the gradient when set.
var picture: Texture2D:
	set(v):
		picture = v
		queue_redraw()
## The middle of the picture sits this far down the screen, clear of the title and the buttons.
const PICTURE_Y: float = 0.41
var _t: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if waves and picture == null and not Save.reduce_motion():
		_t += delta
		queue_redraw()


func _draw() -> void:
	if picture != null:
		_draw_picture()
		return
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


## Covers the screen with the picture, then fades it into the background colour under the
## buttons and darkens the sky a little behind the title.
func _draw_picture() -> void:
	var art: Vector2 = picture.get_size()
	var k: float = maxf(size.x / art.x, size.y / art.y)
	var shown: Vector2 = art * k
	draw_rect(Rect2(Vector2.ZERO, size), Ui.BG)
	draw_texture_rect(picture, Rect2(Vector2((size.x - shown.x) * 0.5, minf(size.y * PICTURE_Y - shown.y * 0.5, 0.0)), shown), false)
	_fade(0.0, 0.3, 0.45, 0.0)
	_fade(0.5, 0.85, 0.0, 1.0)
	draw_rect(Rect2(0, size.y * 0.85, size.x, size.y * 0.15), Ui.BG)


func _fade(from: float, to: float, a0: float, a1: float) -> void:
	var top: float = size.y * from
	var bottom: float = size.y * to
	var c0: Color = Color(Ui.BG, a0)
	var c1: Color = Color(Ui.BG, a1)
	draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(size.x, top), Vector2(size.x, bottom), Vector2(0, bottom)]),
			PackedColorArray([c0, c0, c1, c1]))
