class_name Confetti
extends Control
## One overlay layer of short-lived paper bits for a win. Pooled: at most MAX at once.

const MAX: int = 40
const LIFE: float = 1.2
const COLOURS: Array[Color] = [Color("#ffd166"), Color("#ff9a5c"), Color("#8fe3ff"), Color("#5fd48a"), Color("#f4f1ea")]

var _bits: Array[Dictionary] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for i: int in MAX:
		_bits.append({"t": LIFE})


func burst(from: Vector2, count: int = MAX) -> void:
	if Save.reduce_motion():
		count = int(count / 3.0)
	var n: int = 0
	for b: Dictionary in _bits:
		if n >= count:
			break
		if float(b["t"]) < LIFE:
			continue
		var a: float = _rng.randf_range(-PI * 0.9, -PI * 0.1)
		var speed: float = _rng.randf_range(700.0, 1500.0)
		b["t"] = 0.0
		b["p"] = from
		b["v"] = Vector2(cos(a), sin(a)) * speed
		b["r"] = _rng.randf_range(0.0, TAU)
		b["spin"] = _rng.randf_range(-9.0, 9.0)
		b["c"] = COLOURS[n % COLOURS.size()]
		b["s"] = _rng.randf_range(14.0, 24.0)
		n += 1
	set_process(true)


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	var live: bool = false
	for b: Dictionary in _bits:
		var t: float = float(b["t"])
		if t >= LIFE:
			continue
		live = true
		b["t"] = t + delta
		var v: Vector2 = b["v"]
		v.y += 2200.0 * delta
		v *= 1.0 - 1.6 * delta
		b["v"] = v
		b["p"] = (b["p"] as Vector2) + v * delta
		b["r"] = float(b["r"]) + float(b["spin"]) * delta
	queue_redraw()
	if not live:
		set_process(false)


func _draw() -> void:
	for b: Dictionary in _bits:
		var t: float = float(b["t"])
		if t >= LIFE:
			continue
		var k: float = t / LIFE
		var col: Color = Color(b["c"] as Color, 1.0 - k * k)
		var s: float = float(b["s"])
		draw_set_transform(b["p"], float(b["r"]), Vector2(1.0, absf(cos(float(b["r"]) * 1.7)) * 0.8 + 0.2))
		draw_rect(Rect2(-s * 0.5, -s * 0.3, s, s * 0.6), col)
	draw_set_transform(Vector2.ZERO)
