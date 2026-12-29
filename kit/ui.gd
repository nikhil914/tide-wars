class_name Ui
extends RefCounted
## Design tokens, theme and widget helpers shared by every screen.
## Sizes are in viewport pixels on a 1080 wide canvas, roughly 2.5 px per dp on a phone.

# Colour roles. Text colours keep at least 4.5:1 contrast on BG and SURFACE.
const BG: Color = Color("#0e1a26")
const BG_TOP: Color = Color("#13324a")
const SURFACE: Color = Color("#172a3b")
const SURFACE_HI: Color = Color("#22394e")
const PRIMARY: Color = Color("#ff9a5c")
const PRIMARY_INK: Color = Color("#2a1408")
const SECONDARY: Color = Color("#2a4a66")
const TEXT: Color = Color("#f4f1ea")
const MUTED: Color = Color("#a9b8c6")
const GOOD: Color = Color("#5fd48a")
const BAD: Color = Color("#ff6b6b")
const WARN: Color = Color("#8fe3ff")
const GOLD: Color = Color("#ffd166")
const SHADE: Color = Color(0.02, 0.05, 0.09, 0.72)
# Older names, still used by shared widgets.
const PANEL: Color = SURFACE
const PANEL_HI: Color = SURFACE_HI

# Spacing scale.
const S1: int = 8
const S2: int = 16
const S3: int = 24
const S4: int = 40
const S5: int = 64
const GAP: int = S3
const PAD: int = S4

# Radii.
const R_CHIP: int = 20
const RADIUS: int = 32
const R_SHEET: int = 56

# Type scale.
const FONT_SMALL: int = 36
const FONT: int = 44
const FONT_TITLE: int = 56
const FONT_BIG: int = 72
const FONT_HUGE: int = 128

# Touch targets. 132 px is about 52 dp on a typical phone.
const BUTTON_H: int = 132
const ICON_BUTTON: int = 132

# Motion, in seconds.
const FAST: float = 0.12
const BASE: float = 0.22
const SLOW: float = 0.4

const WEIGHT_BODY: int = 500
const WEIGHT_DISPLAY: int = 650

static var _body: Font
static var _display: Font


static func body_font() -> Font:
	if _body == null:
		_body = _weighted(WEIGHT_BODY)
	return _body


static func display_font() -> Font:
	if _display == null:
		_display = _weighted(WEIGHT_DISPLAY)
	return _display


static func _weighted(weight: int) -> Font:
	var v: FontVariation = FontVariation.new()
	v.base_font = load("res://kit/Fredoka.ttf")
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return v


## Animation length after the reduce-motion setting.
static func motion(seconds: float) -> float:
	return seconds * (0.5 if Save.reduce_motion() else 1.0)


static func theme(accent: Color = PRIMARY) -> Theme:
	var t: Theme = Theme.new()
	t.default_font = body_font()
	t.default_font_size = FONT
	t.set_color("font_color", "Label", TEXT)
	_button_styles(t, "Button", accent, PRIMARY_INK)
	t.set_type_variation("SecondaryButton", "Button")
	_button_styles(t, "SecondaryButton", SECONDARY, TEXT)
	t.set_type_variation("GhostButton", "Button")
	_button_styles(t, "GhostButton", Color(0, 0, 0, 0), TEXT)
	t.set_stylebox("panel", "PanelContainer", box(SURFACE))
	return t


static func _button_styles(t: Theme, type: String, fill: Color, ink: Color) -> void:
	var states: Dictionary = {
		"normal": fill,
		"hover": fill.lightened(0.08) if fill.a > 0.0 else Color(1, 1, 1, 0.06),
		"pressed": fill.darkened(0.2) if fill.a > 0.0 else Color(1, 1, 1, 0.12),
		"disabled": Color(SURFACE_HI, 0.6),
	}
	for state: String in states:
		t.set_stylebox(state, type, box(states[state], RADIUS))
	var focus: StyleBoxFlat = box(Color(0, 0, 0, 0), RADIUS + 6)
	focus.border_color = TEXT
	focus.set_border_width_all(6)
	focus.expand_margin_left = 8
	focus.expand_margin_right = 8
	focus.expand_margin_top = 8
	focus.expand_margin_bottom = 8
	t.set_stylebox("focus", type, focus)
	for c: String in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, type, ink)
	t.set_color("font_disabled_color", type, MUTED)
	t.set_font("font", type, display_font())


static func box(color: Color, radius: int = RADIUS) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 10
	sb.content_margin_left = S3
	sb.content_margin_right = S3
	sb.content_margin_top = S2
	sb.content_margin_bottom = S2
	return sb


## Text button. kind is "", "SecondaryButton" or "GhostButton".
static func button(text: String, on_press: Callable, min_w: float = 0.0, kind: String = "") -> Button:
	var b: Button = Button.new()
	b.text = text
	b.theme_type_variation = kind
	b.custom_minimum_size = Vector2(min_w, BUTTON_H)
	b.pressed.connect(func() -> void:
		Sfx.play("tap")
		Sfx.tick()
		on_press.call())
	return b


## Square button showing a drawn icon. The name is read out by screen readers.
static func icon_button(icon: String, name: String, on_press: Callable, kind: String = "SecondaryButton") -> Button:
	var b: Button = button("", on_press, ICON_BUTTON, kind)
	b.custom_minimum_size = Vector2(ICON_BUTTON, ICON_BUTTON)
	b.tooltip_text = name
	b.accessibility_name = name
	var glyph: Glyph = Glyph.new()
	glyph.icon = icon
	glyph.set_anchors_preset(Control.PRESET_FULL_RECT)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.color = PRIMARY_INK if kind == "" else TEXT
	b.add_child(glyph)
	_track_disabled(b, glyph)
	return b


## Wide button with an icon in front of its text.
static func wide_icon_button(icon: String, text: String, on_press: Callable, kind: String = "") -> Button:
	var b: Button = button(text, on_press, 0.0, kind)
	b.add_theme_constant_override("h_separation", S2)
	var glyph: Glyph = Glyph.new()
	glyph.icon = icon
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.color = PRIMARY_INK if kind == "" else TEXT
	glyph.size = Vector2(64, 64)
	b.add_child(glyph)
	b.text = "      " + text
	b.resized.connect(func() -> void:
		var f: Font = display_font()
		var w: float = f.get_string_size(b.text.strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT).x
		glyph.position = Vector2((b.size.x - w) * 0.5 - glyph.size.x - 4.0, (b.size.y - glyph.size.y) * 0.5))
	_track_disabled(b, glyph)
	return b


## Wide button with a picture from art/ in front of its text.
static func wide_picture_button(art: String, text: String, on_press: Callable, kind: String = "") -> Button:
	var b: Button = button(text, on_press, 0.0, kind)
	var pic: TextureRect = Art.pic(art, 88.0)
	b.add_child(pic)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = "           " + text
	b.resized.connect(func() -> void:
		pic.position = Vector2(S2, (b.size.y - pic.size.y) * 0.5))
	return b


static func _track_disabled(b: Button, glyph: Glyph) -> void:
	b.draw.connect(func() -> void:
		if glyph.dim != b.disabled:
			glyph.dim = b.disabled
			glyph.queue_redraw())


static func label(text: String, size: int = FONT, color: Color = TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## Heading in the display weight.
static func title(text: String, size: int = FONT_BIG, color: Color = TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l: Label = label(text, size, color, align)
	l.add_theme_font_override("font", display_font())
	return l


static func panel(color: Color = SURFACE, radius: int = RADIUS) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(color, radius))
	return p


static func vbox(gap_px: int = GAP) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", gap_px)
	return v


static func hbox(gap_px: int = GAP) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", gap_px)
	return h


static func margin(child: Control, pad: int = PAD) -> MarginContainer:
	var m: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, pad)
	m.add_child(child)
	return m


static func spacer() -> Control:
	var c: Control = Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func gap(h: float) -> Control:
	var c: Control = Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func stars(n: int, size: float = 56.0, of: int = 3) -> StarRow:
	var row: StarRow = StarRow.new()
	row.filled = n
	row.total = of
	row.star_size = size
	row.custom_minimum_size = Vector2(size * of * 1.15, size)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row


static func clear(node: Node) -> void:
	for c: Node in node.get_children():
		node.remove_child(c)
		c.queue_free()


## WCAG contrast ratio between two colours.
static func contrast(a: Color, b: Color) -> float:
	var la: float = _lum(a)
	var lb: float = _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _lum(c: Color) -> float:
	var ch: Array[float] = []
	for v: float in [c.r, c.g, c.b]:
		ch.append(v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4))
	return 0.2126 * ch[0] + 0.7152 * ch[1] + 0.0722 * ch[2]
