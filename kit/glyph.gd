class_name Glyph
extends Control
## Small line icons drawn in code, so no icon font or image files are needed.

var icon: String = "":
	set(v):
		icon = v
		queue_redraw()
var color: Color = Ui.TEXT
var dim: bool = false
## Fraction of the smaller side the icon fills.
var fill: float = 0.42


func _draw() -> void:
	var s: float = minf(size.x, size.y) * fill
	var c: Vector2 = size * 0.5
	var col: Color = Color(color, 0.45 if dim else 1.0)
	var w: float = maxf(3.0, s * 0.16)
	Glyph.paint(self, icon, c, s, col, w)


## Draws icon centred on c inside a box of half-size s.
static func paint(ci: CanvasItem, name: String, c: Vector2, s: float, col: Color, w: float) -> void:
	match name:
		"back":
			ci.draw_polyline(_pts(c, s, [Vector2(0.35, -0.8), Vector2(-0.45, 0.0), Vector2(0.35, 0.8)]), col, w, true)
		"next", "play":
			if name == "play":
				ci.draw_colored_polygon(_pts(c, s, [Vector2(-0.5, -0.85), Vector2(0.85, 0.0), Vector2(-0.5, 0.85)]), col)
			else:
				ci.draw_polyline(_pts(c, s, [Vector2(-0.35, -0.8), Vector2(0.45, 0.0), Vector2(-0.35, 0.8)]), col, w, true)
		"undo":
			ci.draw_arc(c + Vector2(0.1, 0.15) * s, s * 0.62, -PI * 0.95, PI * 0.55, 18, col, w, true)
			ci.draw_colored_polygon(_pts(c, s, [Vector2(-0.95, -0.45), Vector2(-0.2, -0.2), Vector2(-0.75, 0.35)]), col)
		"retry":
			ci.draw_arc(c, s * 0.72, -PI * 0.35, PI * 1.45, 22, col, w, true)
			var tip: Vector2 = c + Vector2(cos(-PI * 0.35), sin(-PI * 0.35)) * s * 0.72
			ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-0.38, -0.32) * s, tip + Vector2(0.34, -0.12) * s, tip + Vector2(-0.12, 0.42) * s]), col)
		"wait":
			ci.draw_arc(c, s * 0.8, 0.0, TAU, 28, col, w, true)
			ci.draw_line(c, c + Vector2(0, -0.5) * s, col, w, true)
			ci.draw_line(c, c + Vector2(0.38, 0.2) * s, col, w, true)
		"end":
			ci.draw_line(c + Vector2(-0.55, -0.85) * s, c + Vector2(-0.55, 0.9) * s, col, w, true)
			ci.draw_colored_polygon(_pts(c, s, [Vector2(-0.5, -0.85), Vector2(0.75, -0.45), Vector2(-0.5, -0.05)]), col)
		"gear":
			for i: int in 8:
				var a: float = i * TAU / 8.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * s * 0.5, c + Vector2(cos(a), sin(a)) * s * 0.92, col, w * 1.3)
			ci.draw_circle(c, s * 0.62, col)
			ci.draw_circle(c, s * 0.26, _hole(ci))
		"help":
			ci.draw_arc(c + Vector2(0, -0.32) * s, s * 0.38, PI * 1.05, PI * 2.4, 16, col, w, true)
			ci.draw_line(c + Vector2(0.06, 0.02) * s, c + Vector2(0.0, 0.32) * s, col, w, true)
			ci.draw_circle(c + Vector2(0, 0.72) * s, w * 0.75, col)
		"lock":
			ci.draw_arc(c + Vector2(0, -0.2) * s, s * 0.42, PI, TAU, 14, col, w, true)
			ci.draw_line(c + Vector2(-0.42, -0.2) * s, c + Vector2(-0.42, 0.05) * s, col, w)
			ci.draw_line(c + Vector2(0.42, -0.2) * s, c + Vector2(0.42, 0.05) * s, col, w)
			ci.draw_rect(Rect2(c + Vector2(-0.68, 0.0) * s, Vector2(1.36, 0.95) * s), col)
		"map":
			ci.draw_polyline(_pts(c, s, [Vector2(-0.85, -0.6), Vector2(-0.3, -0.85), Vector2(0.3, -0.6), Vector2(0.85, -0.85), Vector2(0.85, 0.6), Vector2(0.3, 0.85), Vector2(-0.3, 0.6), Vector2(-0.85, 0.85), Vector2(-0.85, -0.6)]), col, w * 0.8, true)
			ci.draw_line(c + Vector2(-0.3, -0.85) * s, c + Vector2(-0.3, 0.6) * s, col, w * 0.8)
			ci.draw_line(c + Vector2(0.3, -0.6) * s, c + Vector2(0.3, 0.85) * s, col, w * 0.8)
		"close":
			ci.draw_line(c + Vector2(-0.6, -0.6) * s, c + Vector2(0.6, 0.6) * s, col, w, true)
			ci.draw_line(c + Vector2(0.6, -0.6) * s, c + Vector2(-0.6, 0.6) * s, col, w, true)
		"eye", "eye_off":
			var lid: PackedVector2Array = PackedVector2Array()
			for i: int in 25:
				var a: float = i * TAU / 24.0
				lid.append(c + Vector2(cos(a), sin(a) * 0.58 * absf(sin(a)) ** 0.35) * s)
			ci.draw_polyline(lid, col, w * 0.8, true)
			ci.draw_circle(c, s * 0.28, col)
			if name == "eye_off":
				ci.draw_line(c + Vector2(-0.75, 0.75) * s, c + Vector2(0.75, -0.75) * s, col, w, true)
		"pull":
			ci.draw_line(c + Vector2(0.85, 0.0) * s, c + Vector2(-0.4, 0.0) * s, col, w, true)
			ci.draw_colored_polygon(_pts(c, s, [Vector2(-0.9, 0.0), Vector2(-0.3, -0.5), Vector2(-0.3, 0.5)]), col)
			ci.draw_arc(c + Vector2(0.55, 0.0) * s, s * 0.35, -PI * 0.5, PI * 0.5, 10, col, w, true)
		"pile":
			ci.draw_colored_polygon(_pts(c, s, [Vector2(-0.9, 0.85), Vector2(0.0, 0.2), Vector2(0.9, 0.85)]), col)
			ci.draw_line(c + Vector2(0.0, 0.0) * s, c + Vector2(0.0, -0.75) * s, col, w, true)
			ci.draw_colored_polygon(_pts(c, s, [Vector2(0.0, -0.95), Vector2(-0.4, -0.45), Vector2(0.4, -0.45)]), col)
		"burst":
			for i: int in 8:
				var a: float = i * TAU / 8.0
				var d: Vector2 = Vector2(cos(a), sin(a))
				ci.draw_line(c + d * s * 0.45, c + d * s * 0.92, col, w, true)
			ci.draw_circle(c, s * 0.3, col)
		"wave":
			for row: int in 2:
				var pts: PackedVector2Array = PackedVector2Array()
				for i: int in 13:
					var f: float = i / 12.0
					pts.append(c + Vector2(-0.9 + f * 1.8, -0.25 + row * 0.55 + sin(f * TAU * 1.5) * 0.18) * s)
				ci.draw_polyline(pts, col, w * 0.8, true)


static func _pts(c: Vector2, s: float, raw: Array[Vector2]) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in raw:
		out.append(c + p * s)
	return out


## Colour used to punch the hole in the gear, matching the button behind it.
static func _hole(ci: CanvasItem) -> Color:
	var b: Control = ci.get_parent() as Control
	if b is Button and (b as Button).theme_type_variation == "":
		return Ui.PRIMARY
	return Ui.SECONDARY
