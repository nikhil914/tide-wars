class_name TideView
extends Control
## Draws the beach and runs a match: player taps, the rival's turn and the tide.

signal finished(won: bool, stars: int, text: String)

enum Phase { PLAYER, ENEMY, OVER }

const HUD_H: float = 150.0
const HINT_H: float = 100.0
const STEP_TIME: float = 0.13
const BUMP_TIME: float = 0.18
const AI_DELAY: float = 0.4
const TIDE_TIME: float = 0.8
const FADE_TIME: float = 0.5
const SPLASH_TIME: float = 0.6
const END_DELAY: float = 0.7

const SEA: Color = Color("#1d6aa5")
const SEA_DEEP: Color = Color("#0d365c")
const SHALLOW: Color = Color("#3c9fd4")
const SAND: Array[Color] = [Color("#c39858"), Color("#d9b676"), Color("#f0d79e")]
const ROCK: Color = Color("#6f737d")
const WARN: Color = Color("#8fe3ff")
const FOAM: Color = Color(1.0, 1.0, 1.0, 0.18)
const PLAYER_COL: Color = Color("#ff7a59")
const ENEMY_COL: Color = Color("#5a4bc2")
const ENEMY_MARK: Color = Color("#e6e2ff")
const INK: Color = Color("#1a1c26")

var board: TideBoard
var _skill: int = 0
var _hint: String = ""
var _start_player: int = 0
var _phase: Phase = Phase.PLAYER
var _cell: float = 60.0
var _origin: Vector2 = Vector2.ZERO
var _panel: StyleBoxFlat
var _sel: TideUnit = null
var _reach: Array[Vector2i] = []
var _targets: Array[Dictionary] = []
var _slides: Array[Dictionary] = []
var _fades: Array[Dictionary] = []
var _splashes: Array[Dictionary] = []
var _tide_from: int = 0
var _tide_t: float = TIDE_TIME
var _ai_t: float = 0.0
var _end_t: float = -1.0
var _auto_end: bool = false
var _round_text: String = ""
var _tide_text: String = ""
var _wait_btn: Button
var _end_btn: Button


func setup(level: int) -> void:
	board = TideLevels.build(level)
	_skill = TideLevels.skill(level)
	_hint = TideLevels.hint(level)
	_start_player = board.side_units(TideUnit.PLAYER).size()
	_tide_from = board.tide()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_refresh_hud()


func _ready() -> void:
	var bar: HBoxContainer = Ui.hbox()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_wait_btn = Ui.button("Wait", _on_wait)
	_wait_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_end_btn = Ui.button("End turn", _end_player_turn)
	_end_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_wait_btn)
	bar.add_child(_end_btn)
	add_child(bar)
	resized.connect(_layout)
	_layout()
	_refresh_buttons()


func _layout() -> void:
	var top: float = HUD_H + HINT_H
	var area: Rect2 = Rect2(0, top, size.x, size.y - top - Ui.BUTTON_H - Ui.GAP * 2)
	_cell = maxf(8.0, minf(area.size.x / (board.w + 0.4), area.size.y / (board.h + 0.4)))
	var used: Vector2 = Vector2(board.w, board.h) * _cell
	_origin = area.position + (area.size - used) * 0.5
	_panel = Ui.box(SEA_DEEP.darkened(0.25), int(_cell * 0.3))
	queue_redraw()


func _refresh_hud() -> void:
	_round_text = "Round %d / %d" % [mini(board.round_no, board.max_rounds), board.max_rounds]
	var k: int = board.rounds_to_change()
	if k == 0:
		_tide_text = "Tide %d" % board.tide()
	else:
		var rises: bool = board.tide_on(board.round_no + k) > board.tide()
		_tide_text = "Tide %d  ·  %s in %d" % [board.tide(), "rises" if rises else "falls", k]


func _refresh_buttons() -> void:
	if _wait_btn == null:
		return
	var idle: bool = _phase == Phase.PLAYER and not _animating()
	_wait_btn.disabled = not idle or _sel == null
	_end_btn.disabled = not idle


func _gui_input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if _phase != Phase.PLAYER or _animating() or board.state != TideBoard.State.PLAYING:
		return
	accept_event()
	var cell: Vector2i = Vector2i(((mb.position - _origin) / _cell).floor())
	if _sel != null:
		if _reach.has(cell):
			_walk(_sel, cell)
			return
		for t: Dictionary in _targets:
			var target: TideUnit = t["unit"]
			if target.cell == cell:
				_shove(_sel, target)
				return
	var u: TideUnit = board.unit_at(cell)
	if u != null and u != _sel and u.side == TideUnit.PLAYER and not _finished_unit(u):
		Sfx.play("tap")
		_select(u)
	else:
		_select(null)


func _select(u: TideUnit) -> void:
	_sel = u
	_reach.clear()
	_targets.clear()
	if u != null:
		_reach = board.reachable(u)
		for t: TideUnit in _foe_targets(u):
			var prev: Dictionary = board.preview_push(u, t)
			_targets.append({"unit": t, "path": prev["path"], "drowned": prev["drowned"]})
	_refresh_buttons()
	queue_redraw()


func _foe_targets(u: TideUnit) -> Array[TideUnit]:
	var out: Array[TideUnit] = []
	for t: TideUnit in board.push_targets(u):
		if t.side != u.side:
			out.append(t)
	return out


## A unit that has walked and has nobody to shove has nothing left to do.
func _finished_unit(u: TideUnit) -> bool:
	return u.done() or (u.moved and _foe_targets(u).is_empty())


func _player_done() -> bool:
	for u: TideUnit in board.side_units(TideUnit.PLAYER):
		if not _finished_unit(u):
			return false
	return true


func _walk(u: TideUnit, cell: Vector2i) -> void:
	var pts: PackedVector2Array = _walk_path(u, cell)
	if not board.move(u, cell):
		return
	Sfx.play("tap")
	_add_slide(u, pts, STEP_TIME * (pts.size() - 1), 0.0, false)
	_select(u if not _foe_targets(u).is_empty() else null)
	_after_action()


func _shove(u: TideUnit, target: TideUnit) -> void:
	var from: Vector2i = target.cell
	var res: Dictionary = board.push(u, target)
	if res.is_empty():
		return
	_shove_fx(u, target, from, res, 0.0)
	_select(null)
	_after_action()


func _on_wait() -> void:
	if _sel == null or _phase != Phase.PLAYER or _animating():
		return
	_sel.acted = true
	_select(null)
	_after_action()


func _after_action() -> void:
	_check_end()
	if _phase == Phase.PLAYER and _player_done():
		_auto_end = true
	_refresh_buttons()
	queue_redraw()


func _check_end() -> void:
	if board.state == TideBoard.State.PLAYING or _phase == Phase.OVER:
		return
	_phase = Phase.OVER
	_end_t = END_DELAY
	_auto_end = false
	_select(null)


func _end_player_turn() -> void:
	if _phase != Phase.PLAYER or board.state != TideBoard.State.PLAYING:
		return
	_auto_end = false
	_select(null)
	board.end_turn()
	_phase = Phase.ENEMY
	_ai_t = AI_DELAY
	_refresh_buttons()
	queue_redraw()


func _enemy_step() -> void:
	if board.state != TideBoard.State.PLAYING:
		_check_end()
		return
	var step: Dictionary = TideAi.next_step(board, TideUnit.ENEMY, _skill)
	if step.is_empty():
		_end_round()
		return
	var u: TideUnit = step["unit"]
	var to: Vector2i = step["move"]
	var target: TideUnit = step["target"]
	var pts: PackedVector2Array = _walk_path(u, to)
	var from: Vector2i = target.cell if target != null else Vector2i.ZERO
	var res: Dictionary = TideAi.apply(board, step)
	var delay: float = 0.0
	if pts.size() > 1 and u.cell == to:
		delay = STEP_TIME * (pts.size() - 1)
		_add_slide(u, pts, delay, 0.0, false)
	if target != null and not res.is_empty():
		_shove_fx(u, target, from, res, delay)
	_ai_t = AI_DELAY
	_check_end()
	queue_redraw()


func _end_round() -> void:
	_tide_from = board.tide()
	var drowned: Array[TideUnit] = board.end_turn()
	if board.tide() != _tide_from:
		_tide_t = 0.0
	var delay: float = TIDE_TIME * 0.5 if _tide_t < TIDE_TIME else 0.0
	for u: TideUnit in drowned:
		_drown_fx(u, Vector2(u.cell), delay)
	_phase = Phase.PLAYER
	_refresh_hud()
	_check_end()
	_refresh_buttons()
	queue_redraw()


## Tile-by-tile route for a walk, so slides go around rocks instead of through them.
func _walk_path(u: TideUnit, to: Vector2i) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array([Vector2(u.cell)])
	if to == u.cell:
		return pts
	var allowed: Array[Vector2i] = board.reachable(u)
	var prev: Dictionary = {u.cell: u.cell}
	var queue: Array[Vector2i] = [u.cell]
	while not queue.is_empty() and not prev.has(to):
		var c: Vector2i = queue.pop_front()
		for dir: Vector2i in TideBoard.DIRS:
			var n: Vector2i = c + dir
			if not prev.has(n) and allowed.has(n) and board.can_step(c, n):
				prev[n] = c
				queue.append(n)
	if not prev.has(to):
		pts.append(Vector2(to))
		return pts
	var route: Array[Vector2i] = []
	var at: Vector2i = to
	while at != u.cell:
		route.push_front(at)
		at = prev[at]
	for c: Vector2i in route:
		pts.append(Vector2(c))
	return pts


func _shove_fx(u: TideUnit, target: TideUnit, from: Vector2i, res: Dictionary, delay: float) -> void:
	var dir: Vector2 = Vector2(from - u.cell)
	var at: Vector2 = Vector2(u.cell)
	_add_slide(u, PackedVector2Array([at, at + dir * 0.3, at]), BUMP_TIME, delay, false)
	var path: Array[Vector2i] = res["path"]
	var drown: bool = res["drowned"]
	var start: Vector2 = Vector2(from)
	var s: Dictionary
	if path.is_empty():
		s = _add_slide(target, PackedVector2Array([start, start + dir * 0.12, start]), BUMP_TIME, delay + BUMP_TIME * 0.5, false)
	else:
		var pts: PackedVector2Array = PackedVector2Array([start])
		for c: Vector2i in path:
			pts.append(Vector2(c))
		s = _add_slide(target, pts, STEP_TIME * 1.4 * path.size(), delay + BUMP_TIME * 0.5, drown)
	if not drown:
		s["sfx"] = "tap"


func _add_slide(u: TideUnit, pts: PackedVector2Array, dur: float, delay: float, drown: bool) -> Dictionary:
	var s: Dictionary = {"unit": u, "pts": pts, "dur": maxf(dur, 0.01), "t": -delay, "drown": drown, "sfx": ""}
	_slides.append(s)
	return s


func _drown_fx(u: TideUnit, at: Vector2, delay: float) -> void:
	_fades.append({"unit": u, "pos": at, "t": -delay})
	_splashes.append({"pos": at, "t": -delay, "sfx": "good" if u.side == TideUnit.ENEMY else "bad"})


func _animating() -> bool:
	return not _slides.is_empty() or not _fades.is_empty() or not _splashes.is_empty() or _tide_t < TIDE_TIME


func _process(delta: float) -> void:
	if _animating():
		_step_anims(delta)
		queue_redraw()
		if _animating():
			return
		_refresh_buttons()
	match _phase:
		Phase.PLAYER:
			if _auto_end:
				_end_player_turn()
		Phase.ENEMY:
			_ai_t -= delta
			if _ai_t <= 0.0:
				_enemy_step()
		Phase.OVER:
			if _end_t > 0.0:
				_end_t -= delta
				if _end_t <= 0.0:
					_emit_result()


func _step_anims(delta: float) -> void:
	for i: int in range(_slides.size() - 1, -1, -1):
		var s: Dictionary = _slides[i]
		var t: float = float(s["t"]) + delta
		s["t"] = t
		if t >= 0.0 and s["sfx"] != "":
			Sfx.play(s["sfx"])
			Sfx.buzz(20)
			s["sfx"] = ""
		if t >= float(s["dur"]):
			_slides.remove_at(i)
			if s["drown"]:
				var pts: PackedVector2Array = s["pts"]
				_drown_fx(s["unit"], pts[pts.size() - 1], 0.0)
	for i: int in range(_fades.size() - 1, -1, -1):
		var f: Dictionary = _fades[i]
		f["t"] = float(f["t"]) + delta
		if float(f["t"]) >= FADE_TIME:
			_fades.remove_at(i)
	for i: int in range(_splashes.size() - 1, -1, -1):
		var p: Dictionary = _splashes[i]
		p["t"] = float(p["t"]) + delta
		if float(p["t"]) >= 0.0 and p["sfx"] != "":
			Sfx.play(p["sfx"])
			Sfx.buzz(40)
			p["sfx"] = ""
		if float(p["t"]) >= SPLASH_TIME:
			_splashes.remove_at(i)
	if _tide_t < TIDE_TIME:
		_tide_t += delta


func _emit_result() -> void:
	var won: bool = board.state == TideBoard.State.WON
	var text: String
	if won:
		text = "Units saved: %d of %d" % [board.alive_count(TideUnit.PLAYER), _start_player]
	elif board.alive_count(TideUnit.PLAYER) == 0:
		text = "The tide took your army."
	else:
		text = "Out of rounds."
	finished.emit(won, board.stars(), text)


func _tide_k() -> float:
	var k: float = clampf(_tide_t / TIDE_TIME, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


func _tile_colour(h: int, level: int) -> Color:
	if h == TideBoard.ROCK:
		return ROCK
	if h <= level:
		return SEA.lerp(SHALLOW, h * 0.3).lerp(SEA_DEEP, (level - h) * 0.25)
	return SAND[clampi(h, 1, 3) - 1]


func _edge(h: int, level: int) -> float:
	if h == TideBoard.ROCK:
		return _cell * 0.14
	if h <= level:
		return 0.0
	return _cell * 0.045 * h


func _edge_now(h: int) -> float:
	return lerpf(_edge(h, _tide_from), _edge(h, board.tide()), _tide_k())


func _px(p: Vector2) -> Vector2:
	return _origin + (p + Vector2(0.5, 0.5)) * _cell


func _unit_px(p: Vector2) -> Vector2:
	var cell: Vector2i = Vector2i(p.round())
	return _px(p) - Vector2(0.0, _edge_now(board.height_at(cell)) * 0.5)


func _draw() -> void:
	_draw_hud()
	var grid: Rect2 = Rect2(_origin, Vector2(board.w, board.h) * _cell)
	draw_style_box(_panel, grid.grow(_cell * 0.2))
	var k: float = _tide_k()
	var level: int = board.tide()
	var warn: bool = board.state == TideBoard.State.PLAYING
	for y: int in board.h:
		for x: int in board.w:
			var cell: Vector2i = Vector2i(x, y)
			var h: int = board.height_at(cell)
			var r: Rect2 = Rect2(_origin + Vector2(x, y) * _cell, Vector2(_cell, _cell)).grow(-1.5)
			var col: Color = _tile_colour(h, _tide_from).lerp(_tile_colour(h, level), k)
			var edge: float = _edge_now(h)
			if edge > 0.5:
				draw_rect(r, col.darkened(0.35))
				r.size.y -= edge
			draw_rect(r, col)
			if h == TideBoard.ROCK:
				draw_circle(r.get_center() + Vector2(-0.15, 0.1) * _cell, _cell * 0.12, col.darkened(0.15))
				draw_circle(r.get_center() + Vector2(0.18, -0.12) * _cell, _cell * 0.08, col.lightened(0.12))
			elif board.is_flooded(cell) and (x + y) % 2 == 0:
				var c: Vector2 = r.get_center()
				draw_arc(c + Vector2(-0.1, 0.0) * _cell, _cell * 0.12, PI * 1.15, PI * 1.85, 6, FOAM, 3.0)
				draw_arc(c + Vector2(0.14, 0.18) * _cell, _cell * 0.1, PI * 1.15, PI * 1.85, 6, FOAM, 3.0)
			if warn and board.floods_next(cell):
				_draw_warning(r)
	var idle: bool = _phase == Phase.PLAYER and not _animating()
	if idle and _sel != null:
		for c: Vector2i in _reach:
			var rr: Rect2 = Rect2(_origin + Vector2(c) * _cell, Vector2(_cell, _cell)).grow(-_cell * 0.06)
			draw_rect(rr, Color(1, 1, 1, 0.2))
			draw_circle(_unit_px(Vector2(c)), _cell * 0.08, Color(1, 1, 1, 0.75))
		draw_arc(_unit_px(Vector2(_sel.cell)), _cell * 0.47, 0.0, TAU, 32, Color.WHITE, _cell * 0.05)
	_draw_units()
	if idle and _sel != null:
		for t: Dictionary in _targets:
			_draw_target(t)
	for p: Dictionary in _splashes:
		_draw_splash(p)


func _draw_hud() -> void:
	var font: Font = get_theme_default_font()
	draw_string(font, Vector2(0, 56), _round_text, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.FONT, Ui.TEXT)
	var mine: bool = board.turn == TideUnit.PLAYER
	var turn_text: String = "" if _phase == Phase.OVER else ("Your turn" if mine else "Enemy turn")
	var turn_col: Color = PLAYER_COL if mine else ENEMY_COL.lightened(0.35)
	draw_string(font, Vector2(0, 56), turn_text, HORIZONTAL_ALIGNMENT_RIGHT, size.x, Ui.FONT, turn_col)
	for i: int in 3:
		draw_rect(Rect2(4, 128 - i * 18, 44, 13), SHALLOW if i < board.tide() else Ui.PANEL_HI)
	draw_string(font, Vector2(64, 128), _tide_text, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.FONT_SMALL, WARN)
	var x: float = size.x - 18.0
	for side: int in [TideUnit.ENEMY, TideUnit.PLAYER]:
		var col: Color = ENEMY_COL.lightened(0.2) if side == TideUnit.ENEMY else PLAYER_COL
		for u: TideUnit in board.units:
			if u.side == side:
				draw_circle(Vector2(x, 116), 13.0, col if u.alive else Ui.PANEL_HI)
				x -= 34.0
		x -= 26.0
	draw_multiline_string(font, Vector2(0, HUD_H + 30), _hint, HORIZONTAL_ALIGNMENT_CENTER, size.x, Ui.FONT_SMALL, 2, Ui.MUTED)


func _draw_warning(r: Rect2) -> void:
	draw_rect(r.grow(-2.0), WARN, false, maxf(3.0, _cell * 0.04))
	var amp: float = _cell * 0.05
	for row: int in 2:
		var y: float = r.position.y + r.size.y * (0.38 + row * 0.3)
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in 9:
			var f: float = i / 8.0
			pts.append(Vector2(r.position.x + r.size.x * (0.15 + f * 0.7), y + sin(f * TAU * 1.5) * amp))
		draw_polyline(pts, Color(WARN, 0.85), maxf(2.0, _cell * 0.035), true)


func _draw_units() -> void:
	for u: TideUnit in board.units:
		var p: Vector2
		var alpha: float = 1.0
		var sc: float = 1.0
		var s: Dictionary = _slide_of(u)
		if not s.is_empty():
			p = _slide_pos(s)
		else:
			var f: Dictionary = _fade_of(u)
			if not f.is_empty():
				var k: float = clampf(float(f["t"]) / FADE_TIME, 0.0, 1.0)
				p = f["pos"]
				alpha = 1.0 - k
				sc = 1.0 - k * 0.5
			elif u.alive:
				p = Vector2(u.cell)
			else:
				continue
		var dim: bool = u.alive and u.side == board.turn and _phase != Phase.OVER and _finished_unit(u)
		_draw_unit(u, _unit_px(p), alpha, sc, dim)


func _slide_of(u: TideUnit) -> Dictionary:
	for s: Dictionary in _slides:
		if s["unit"] == u:
			return s
	return {}


func _fade_of(u: TideUnit) -> Dictionary:
	for f: Dictionary in _fades:
		if f["unit"] == u:
			return f
	return {}


func _slide_pos(s: Dictionary) -> Vector2:
	var pts: PackedVector2Array = s["pts"]
	if pts.size() == 1:
		return pts[0]
	var k: float = clampf(float(s["t"]) / float(s["dur"]), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var f: float = k * (pts.size() - 1)
	var i: int = mini(int(f), pts.size() - 2)
	return pts[i].lerp(pts[i + 1], f - i)


func _draw_unit(u: TideUnit, c: Vector2, alpha: float, sc: float, dim: bool) -> void:
	var mine: bool = u.side == TideUnit.PLAYER
	if dim:
		alpha *= 0.5
	var col: Color = Color(PLAYER_COL if mine else ENEMY_COL, alpha)
	var ink: Color = Color(INK, alpha)
	var mark: Color = Color(INK if mine else ENEMY_MARK, alpha)
	var r: float = _cell * 0.32 * sc
	var o: float = maxf(2.0, _cell * 0.04)
	draw_circle(c + Vector2(0.0, r * 0.55), r * 0.95, Color(0, 0, 0, 0.22 * alpha))
	match u.kind:
		TideUnit.Kind.GRUNT:
			draw_circle(c, r + o, ink)
			draw_circle(c, r, col)
			draw_circle(c, r * 0.26, mark)
		TideUnit.Kind.RAM:
			var half: Vector2 = Vector2(r, r) * 0.98
			draw_rect(Rect2(c - half, half * 2.0).grow(o), ink)
			draw_rect(Rect2(c - half, half * 2.0), col)
			draw_rect(Rect2(c + Vector2(-half.x, half.y * 0.45), Vector2(half.x * 2.0, half.y * 0.55)), col.darkened(0.25))
			var bar: Vector2 = Vector2(r * 0.16, r * 0.7)
			draw_rect(Rect2(c + Vector2(-r * 0.42, -r * 0.55), bar), mark)
			draw_rect(Rect2(c + Vector2(r * 0.26, -r * 0.55), bar), mark)
		TideUnit.Kind.RUNNER:
			var d: float = r * 1.22
			draw_colored_polygon(_diamond(c, d + o * 1.4), ink)
			draw_colored_polygon(_diamond(c, d), col)
			var w: float = r * 0.36
			draw_polyline(PackedVector2Array([c + Vector2(-w, w * 0.4), c + Vector2(0, -w * 0.6), c + Vector2(w, w * 0.4)]), mark, maxf(2.0, _cell * 0.05))


func _diamond(c: Vector2, d: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)])


func _draw_target(t: Dictionary) -> void:
	var target: TideUnit = t["unit"]
	var path: Array[Vector2i] = t["path"]
	var drown: bool = t["drowned"]
	var col: Color = Ui.BAD if drown else Ui.GOLD
	var a: Vector2 = _unit_px(Vector2(target.cell))
	draw_arc(a, _cell * 0.46, 0.0, TAU, 32, col, _cell * 0.05)
	if path.is_empty():
		return
	var dir: Vector2 = Vector2(target.cell - _sel.cell)
	var last: Vector2i = path[path.size() - 1]
	var land: Vector2 = Vector2(last)
	if not board.in_bounds(last):
		land -= dir * 0.45
	var b: Vector2 = _unit_px(land)
	var side: Vector2 = Vector2(-dir.y, dir.x)
	var head: float = _cell * 0.24
	draw_line(a + dir * _cell * 0.48, b - dir * head * 0.8, col, _cell * 0.07)
	draw_colored_polygon(PackedVector2Array([b, b - dir * head + side * head * 0.75, b - dir * head - side * head * 0.75]), col)
	if drown:
		draw_arc(b, _cell * 0.2, 0.0, TAU, 20, col, _cell * 0.035)


func _draw_splash(p: Dictionary) -> void:
	var t: float = float(p["t"])
	if t < 0.0:
		return
	var k: float = clampf(t / SPLASH_TIME, 0.0, 1.0)
	var c: Vector2 = _px(p["pos"])
	var col: Color = Color(1, 1, 1, 1.0 - k)
	draw_arc(c, _cell * (0.2 + 0.6 * k), 0.0, TAU, 32, col, _cell * 0.06 * (1.0 - k) + 1.0)
	draw_arc(c, _cell * (0.1 + 0.35 * k), 0.0, TAU, 24, Color(WARN, 1.0 - k), _cell * 0.04 * (1.0 - k) + 1.0)
	for i: int in 6:
		var ang: float = i * TAU / 6.0 + 0.4
		var off: Vector2 = Vector2(cos(ang), sin(ang)) * _cell * (0.15 + 0.5 * k) - Vector2(0.0, _cell * 0.4 * k * (1.0 - k))
		draw_circle(c + off, _cell * 0.05 * (1.0 - k), col)
