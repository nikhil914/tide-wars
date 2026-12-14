class_name LevelMap
extends Control
## Winding path of level nodes, grouped into chapters. Locked nodes show a lock,
## won nodes show their stars and the next beach to play pulses gently.

signal picked(level: int)

const NODE: float = 168.0
const ROW: float = 300.0
const HEADER: float = 170.0
const SWAY: Array[float] = [0.5, 0.78, 0.5, 0.22]

var count: int = 0
## Each entry: {"name": String, "first": int, "count": int, "tint": Color}
var chapters: Array[Dictionary] = []
var current: int = 0
var _centres: Array[Vector2] = []
var _headers: Array[Dictionary] = []
var _buttons: Array[Button] = []
var _t: float = 0.0


func build() -> void:
	for b: Button in _buttons:
		b.queue_free()
	_buttons.clear()
	for i: int in count:
		var b: Button = Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_ALL
		b.custom_minimum_size = Vector2(NODE, NODE)
		b.size = Vector2(NODE, NODE)
		var empty: StyleBoxEmpty = StyleBoxEmpty.new()
		for s: String in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(s, empty)
		var ring: StyleBoxFlat = Ui.box(Color(0, 0, 0, 0), int(NODE))
		ring.border_color = Ui.TEXT
		ring.set_border_width_all(6)
		ring.expand_margin_left = 10
		ring.expand_margin_right = 10
		ring.expand_margin_top = 10
		ring.expand_margin_bottom = 10
		b.add_theme_stylebox_override("focus", ring)
		var open: bool = Save.is_unlocked(i)
		b.disabled = not open
		b.accessibility_name = (Strings.LEVEL_A11Y % [i + 1, _name_of(i), Save.stars(i)]) if open else (Strings.LEVEL_A11Y_LOCKED % (i + 1))
		var idx: int = i
		b.pressed.connect(func() -> void:
			Sfx.play("select")
			Sfx.tick()
			picked.emit(idx))
		add_child(b)
		_buttons.append(b)
	resized.connect(_layout)
	_layout()


func focus_current() -> void:
	if current < _buttons.size():
		_buttons[current].grab_focus()


func centre_of(level: int) -> Vector2:
	return _centres[level] if level < _centres.size() else Vector2.ZERO


var level_names: Array[String] = []


func _name_of(i: int) -> String:
	return level_names[i] if i < level_names.size() else ""


func _layout() -> void:
	_centres.clear()
	_headers.clear()
	var y: float = Ui.S3
	var row: int = 0
	for ch: Dictionary in chapters:
		_headers.append({"y": y, "ch": ch})
		y += HEADER
		for k: int in int(ch["count"]):
			var x: float = size.x * SWAY[row % SWAY.size()]
			_centres.append(Vector2(x, y + NODE * 0.5))
			y += ROW
			row += 1
	custom_minimum_size = Vector2(0, y)
	for i: int in mini(_buttons.size(), _centres.size()):
		_buttons[i].position = _centres[i] - Vector2(NODE, NODE) * 0.5
	queue_redraw()


func _process(delta: float) -> void:
	if not Save.reduce_motion():
		_t += delta
		queue_redraw()


func _draw() -> void:
	var font: Font = Ui.display_font()
	for i: int in range(1, _centres.size()):
		_dotted(_centres[i - 1], _centres[i], Save.cleared(i - 1))
	for h: Dictionary in _headers:
		var ch: Dictionary = h["ch"]
		var y: float = h["y"]
		var first: int = ch["first"]
		var n: int = ch["count"]
		var done: int = 0
		for i: int in range(first, first + n):
			if Save.cleared(i):
				done += 1
		var band: Rect2 = Rect2(0, y, size.x, HEADER - Ui.S3)
		draw_style_box(Ui.box(Ui.BG.lerp(ch["tint"] as Color, 0.7), Ui.RADIUS), band)
		draw_string(font, Vector2(Ui.S4, y + 70), str(ch["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.FONT_TITLE, Ui.TEXT)
		draw_string(Ui.body_font(), Vector2(Ui.S4, y + 122), Strings.CHAPTER_PROGRESS % [done, n], HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.FONT_SMALL, Ui.MUTED)
		Glyph.paint(self, "wave", Vector2(size.x - 100, y + HEADER * 0.42), 46.0, Color(Ui.WARN, 0.6), 7.0)
	for i: int in _centres.size():
		_draw_node(i, _centres[i], font)


func _dotted(a: Vector2, b: Vector2, lit: bool) -> void:
	var col: Color = Color(Ui.GOLD, 0.8) if lit else Color(Ui.MUTED, 0.35)
	var dist: float = a.distance_to(b)
	var steps: int = int(dist / 34.0)
	for k: int in range(2, steps - 1):
		var p: Vector2 = a.lerp(b, float(k) / steps)
		p.x += sin(float(k) / steps * PI) * 40.0 * signf(b.x - a.x)
		draw_circle(p, 7.0, col)


func _draw_node(i: int, c: Vector2, font: Font) -> void:
	var open: bool = Save.is_unlocked(i)
	var stars: int = Save.stars(i)
	var r: float = NODE * 0.5
	draw_circle(c + Vector2(0, 10), r, Color(0, 0, 0, 0.3))
	if i == current and open:
		var pulse: float = 0.5 + 0.5 * sin(_t * 2.6)
		draw_arc(c, r + 14.0 + pulse * 10.0, 0.0, TAU, 48, Color(Ui.PRIMARY, 0.35 + 0.35 * pulse), 8.0, true)
	if not open:
		draw_circle(c, r, Ui.SURFACE)
		draw_arc(c, r - 4.0, 0.0, TAU, 40, Color(Ui.MUTED, 0.4), 4.0, true)
		Glyph.paint(self, "lock", c, 34.0, Color(Ui.MUTED, 0.8), 8.0)
		return
	var fill: Color = Ui.PRIMARY if i == current else (Color("#e9c88d") if stars > 0 else Ui.SURFACE_HI)
	draw_circle(c, r, fill.darkened(0.3))
	draw_circle(c - Vector2(0, 8), r - 6.0, fill)
	if stars == 3:
		draw_arc(c - Vector2(0, 8), r - 6.0, 0.0, TAU, 48, Ui.GOLD, 8.0, true)
	var ink: Color = Ui.PRIMARY_INK if (i == current or stars > 0) else Ui.TEXT
	var txt: String = str(i + 1)
	var fs: int = Ui.FONT_BIG
	var w: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, c + Vector2(-w * 0.5, fs * 0.28), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	for k: int in 3:
		var sp: Vector2 = c + Vector2((k - 1) * 46.0, r + 30.0 - (8.0 if k == 1 else 0.0))
		draw_colored_polygon(StarRow.star_points(sp, 22.0), Ui.GOLD if k < stars else Color(Ui.SURFACE_HI, 0.9))
	var name_txt: String = _name_of(i)
	if name_txt != "":
		var side: float = 1.0 if c.x < size.x * 0.5 else -1.0
		var nw: float = Ui.body_font().get_string_size(name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.FONT_SMALL).x
		var nx: float = c.x + side * (r + Ui.S4 + 8.0) - (nw if side < 0.0 else 0.0)
		nx = clampf(nx, Ui.S2, size.x - nw - Ui.S2)
		draw_string(Ui.body_font(), Vector2(nx, c.y + 12), name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.FONT_SMALL, Ui.TEXT if open else Ui.MUTED)
