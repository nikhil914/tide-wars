class_name TideView
extends Control
## Draws the beach and runs a match: player taps, the rival's turn and the tide.
## Every board tile also has an invisible button, so screen readers, keyboards and
## D-pads can play the same way a finger does.

signal finished(won: bool, stars: int, text: String)

enum Phase { PLAYER, ENEMY, OVER }

const HUD_H: float = 196.0
const STEP_TIME: float = 0.13
const BUMP_TIME: float = 0.18
const AI_DELAY: float = 0.4
const TIDE_TIME: float = 0.8
const FADE_TIME: float = 0.5
const SPLASH_TIME: float = 0.6
const END_DELAY: float = 0.9
const LAND_TIME: float = 0.22
const BONK_TIME: float = 0.24
const BANNER_TIME: float = 1.5
const HOP: float = 0.14

const SEA: Color = Color("#1d6aa5")
const SEA_DEEP: Color = Color("#0d365c")
const SHALLOW: Color = Color("#3c9fd4")
const SAND: Array[Color] = [Color("#c39858"), Color("#d9b676"), Color("#f0d79e")]
const ROCK: Color = Color("#6f737d")
const WARN: Color = Ui.WARN
const FOAM: Color = Color(1.0, 1.0, 1.0, 0.18)
const PLAYER_COL: Color = Color("#ff7a59")
const ENEMY_COL: Color = Color("#5a4bc2")
const ENEMY_MARK: Color = Color("#e6e2ff")
const INK: Color = Color("#1a1c26")

var board: TideBoard
var level: int = 0
var _skill: int = 0
var _tip: String = ""
var _start_player: int = 0
var _phase: Phase = Phase.PLAYER
var _cell: float = 60.0
var _origin: Vector2 = Vector2.ZERO
var _panel: StyleBoxFlat
var _sel: TideUnit = null
var _reach: Array[Vector2i] = []
var _targets: Array[Dictionary] = []
var _inspect: TideUnit = null
var _inspect_reach: Array[Vector2i] = []
var _slides: Array[Dictionary] = []
var _fades: Array[Dictionary] = []
var _splashes: Array[Dictionary] = []
var _tide_from: int = 0
var _tide_t: float = TIDE_TIME
var _ai_t: float = 0.0
var _end_t: float = -1.0
var _undo: Array[TideBoard] = []
var _land: Dictionary = {}
var _bonk: Dictionary = {}
var _clock: float = 0.0
var _banner: String = ""
var _banner_t: float = BANNER_TIME
var _last_loss: Dictionary = {}
var _round_text: String = ""
var _tide_text: String = ""
var _pointer_on: bool = false
var _undo_btn: Button
var _wait_btn: Button
var _end_btn: Button
var _cells: Array[Button] = []
var _live: Label
var _coach: PanelContainer
var _coach_text: Label


func setup(p_level: int) -> void:
	level = p_level
	board = TideCampaign.build(level)
	_skill = TideCampaign.skill(level)
	_tip = TideCampaign.hint(level)
	_start_player = board.side_units(TideUnit.PLAYER).size()
	_tide_from = board.tide()
	_pointer_on = level == 0 and not Save.tip_seen("pointer")
	mouse_filter = Control.MOUSE_FILTER_STOP
	_refresh_hud()


func _ready() -> void:
	accessibility_name = Strings.BOARD_A11Y % [board.w, board.h]
	for y: int in board.h:
		for x: int in board.w:
			_cells.append(_make_cell_button(Vector2i(x, y)))
	var bar: HBoxContainer = Ui.hbox(Ui.S2)
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_undo_btn = Ui.icon_button("undo", Strings.UNDO, _on_undo)
	_wait_btn = Ui.wide_icon_button("wait", Strings.WAIT, _on_wait, "SecondaryButton")
	_wait_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_end_btn = Ui.wide_icon_button("end", Strings.END_TURN, _end_player_turn)
	_end_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_end_btn.size_flags_stretch_ratio = 1.3
	bar.add_child(_undo_btn)
	bar.add_child(_wait_btn)
	bar.add_child(_end_btn)
	add_child(bar)
	_live = Label.new()
	_live.accessibility_live = DisplayServer.LIVE_POLITE
	_live.self_modulate = Color(1, 1, 1, 0)
	_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_live.size = Vector2(1, 1)
	add_child(_live)
	if not Save.tip_seen(_tip_id()):
		_show_coach()
	resized.connect(_layout)
	_layout()
	_refresh_buttons()
	_refresh_a11y()
	_announce_turn()


func _tip_id() -> String:
	return TideCampaign.tip_id(level)


# Layout

func _layout() -> void:
	var top: float = HUD_H
	if _coach != null:
		# Give the wrapping text its real width first, or it measures one word per line.
		_coach_text.custom_minimum_size.x = maxf(200.0, size.x - 420.0)
		_coach.size = Vector2(size.x, 0)
		_coach.position = Vector2(0, HUD_H)
		top += _coach.get_combined_minimum_size().y + Ui.S2
	var area: Rect2 = Rect2(0, top, size.x, size.y - top - Ui.BUTTON_H - Ui.S3)
	_cell = maxf(8.0, minf(area.size.x / (board.w + 0.3), area.size.y / (board.h + 0.3)))
	var used: Vector2 = Vector2(board.w, board.h) * _cell
	_origin = area.position + (area.size - used) * 0.5
	_panel = Ui.box(SEA_DEEP.darkened(0.25), int(_cell * 0.3))
	for i: int in _cells.size():
		var c: Vector2i = _cell_of(i)
		_cells[i].position = _origin + Vector2(c) * _cell
		_cells[i].size = Vector2(_cell, _cell)
	queue_redraw()


func _cell_of(i: int) -> Vector2i:
	return Vector2i(i % board.w, int(float(i) / board.w))


func _make_cell_button(cell: Vector2i) -> Button:
	var b: Button = Button.new()
	b.flat = true
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.focus_mode = Control.FOCUS_ALL
	var empty: StyleBoxEmpty = StyleBoxEmpty.new()
	for s: String in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(s, empty)
	var ring: StyleBoxFlat = Ui.box(Color(0, 0, 0, 0), 12)
	ring.border_color = Ui.TEXT
	ring.set_border_width_all(6)
	b.add_theme_stylebox_override("focus", ring)
	b.pressed.connect(func() -> void: _tap_cell(cell))
	add_child(b)
	return b


func _show_coach() -> void:
	_coach = Ui.panel(Color(Ui.SURFACE, 0.94), Ui.RADIUS)
	var row: HBoxContainer = Ui.hbox(Ui.S2)
	_coach_text = Ui.label(_tip, Ui.FONT_SMALL, Ui.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	_coach_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_coach_text)
	var ok: Button = Ui.button(Strings.HINT_DISMISS, _dismiss_coach, 0.0, "SecondaryButton")
	ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ok)
	_coach.add_child(row)
	add_child(_coach)
	_coach_text.custom_minimum_size.x = maxf(200.0, size.x - 420.0)
	# The card shrinks only when asked, so lay out again once the text has wrapped.
	_coach.minimum_size_changed.connect(_layout, CONNECT_DEFERRED)
	_coach.modulate.a = 0.0
	create_tween().tween_property(_coach, "modulate:a", 1.0, Ui.motion(Ui.BASE))


func _dismiss_coach() -> void:
	if _coach == null:
		return
	Save.mark_tip(_tip_id())
	_coach.queue_free()
	_coach = null
	_layout()


# HUD and state text

func _refresh_hud() -> void:
	_round_text = Strings.ROUND % [mini(board.round_no, board.max_rounds), board.max_rounds]
	var k: int = board.rounds_to_change()
	if k == 0:
		_tide_text = Strings.TIDE_STEADY % board.tide()
	else:
		var rises: bool = board.tide_on(board.round_no + k) > board.tide()
		if k == 1:
			_tide_text = (Strings.TIDE_RISES_NOW if rises else Strings.TIDE_FALLS_NOW) % board.tide()
		else:
			_tide_text = (Strings.TIDE_RISES_IN if rises else Strings.TIDE_FALLS_IN) % [board.tide(), k]


func _refresh_buttons() -> void:
	if _wait_btn == null:
		return
	var idle: bool = _idle()
	_wait_btn.disabled = not idle or _sel == null
	_end_btn.disabled = not idle
	_undo_btn.disabled = not idle or _undo.is_empty()


func _idle() -> bool:
	return _phase == Phase.PLAYER and not _animating() and board.state == TideBoard.State.PLAYING


func _announce(text: String) -> void:
	if _live != null:
		_live.text = text


func _announce_turn() -> void:
	if _phase == Phase.PLAYER:
		_announce(Strings.TURN_A11Y % [Strings.YOUR_TURN, _round_text, _tide_text])
	elif _phase == Phase.ENEMY:
		_announce(Strings.ENEMY_TURN)


func _refresh_a11y() -> void:
	for i: int in _cells.size():
		var c: Vector2i = _cell_of(i)
		_cells[i].accessibility_name = Strings.CELL_A11Y % [c.y + 1, c.x + 1, _describe(c)]


func _describe(c: Vector2i) -> String:
	var parts: Array[String] = []
	var h: int = board.height_at(c)
	if h == TideBoard.ROCK:
		parts.append(Strings.GROUND_ROCK)
	elif board.is_flooded(c):
		parts.append(Strings.GROUND_SEA)
	else:
		parts.append(Strings.GROUND_SAND[clampi(h, 1, 3)])
		if board.floods_next(c):
			parts.append(Strings.FLOODS_NEXT)
	var u: TideUnit = board.unit_at(c)
	if u != null:
		var kind: String = TideUnit.NAMES[u.kind]
		parts.append((Strings.YOUR_UNIT if u.side == TideUnit.PLAYER else Strings.ENEMY_UNIT) % kind)
		if u == _sel:
			parts.append(Strings.SELECTED)
		elif u.side == TideUnit.PLAYER and _finished_unit(u):
			parts.append(Strings.UNIT_DONE)
	if _sel != null:
		if _reach.has(c):
			parts.append(Strings.CAN_WALK)
		for t: Dictionary in _targets:
			if (t["unit"] as TideUnit).cell == c:
				var path: Array[Vector2i] = t["path"]
				if t["drowned"]:
					parts.append(Strings.CAN_SHOVE_SEA)
				elif path.size() <= 1:
					parts.append(Strings.CAN_SHOVE_ONE if path.size() == 1 else Strings.CAN_SHOVE_STUCK)
				else:
					parts.append(Strings.CAN_SHOVE % path.size())
	return ", ".join(parts)


# Input

func _gui_input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var cell: Vector2i = Vector2i(((mb.position - _origin) / _cell).floor())
	if not board.in_bounds(cell):
		return
	accept_event()
	_tap_cell(cell)


func _tap_cell(cell: Vector2i) -> void:
	if not _idle():
		return
	var u: TideUnit = board.unit_at(cell)
	if _sel != null:
		if _reach.has(cell):
			_walk(_sel, cell)
			return
		for t: Dictionary in _targets:
			var target: TideUnit = t["unit"]
			if target.cell == cell:
				_shove(_sel, target)
				return
		if u == _sel:
			_select(null)
			return
		if u != null and u.side == TideUnit.ENEMY:
			# An enemy out of reach: say no with the selected unit.
			_bonk_unit(_sel)
			return
	if u != null and u.side == TideUnit.PLAYER:
		if _finished_unit(u):
			_bonk_unit(u)
			return
		Sfx.play("select")
		Sfx.tick()
		_select(u)
		return
	if u != null and u.side == TideUnit.ENEMY:
		Sfx.play("tap")
		_select(null)
		_inspect = u
		var ghost: TideUnit = u.copy()
		ghost.moved = false
		ghost.acted = false
		_inspect_reach = board.reachable(ghost)
		queue_redraw()
		return
	_select(null)


func _bonk_unit(u: TideUnit) -> void:
	_bonk[u] = 0.0
	Sfx.play("bonk")
	Sfx.reject()
	queue_redraw()


func _select(u: TideUnit) -> void:
	_sel = u
	_inspect = null
	_inspect_reach.clear()
	_reach.clear()
	_targets.clear()
	if u != null:
		_reach = board.reachable(u)
		for t: TideUnit in _foe_targets(u):
			var prev: Dictionary = board.preview_push(u, t)
			_targets.append({"unit": t, "path": prev["path"], "drowned": prev["drowned"]})
	_refresh_buttons()
	_refresh_a11y()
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


# Player actions

func _walk(u: TideUnit, cell: Vector2i) -> void:
	var pts: PackedVector2Array = _walk_path(u, cell)
	var snapshot: TideBoard = board.copy()
	if not board.move(u, cell):
		return
	_undo.append(snapshot)
	Sfx.play("step")
	Sfx.tick()
	var s: Dictionary = _add_slide(u, pts, STEP_TIME * (pts.size() - 1), 0.0, false)
	s["hop"] = true
	_select(u if not _foe_targets(u).is_empty() else null)
	_after_action()


func _shove(u: TideUnit, target: TideUnit) -> void:
	var from: Vector2i = target.cell
	var snapshot: TideBoard = board.copy()
	var res: Dictionary = board.push(u, target)
	if res.is_empty():
		return
	_undo.append(snapshot)
	if _pointer_on:
		_pointer_on = false
		Save.mark_tip("pointer")
	_shove_fx(u, target, from, res, 0.0)
	_select(null)
	_after_action()


func _on_wait() -> void:
	if _sel == null or not _idle():
		return
	_undo.append(board.copy())
	_sel.acted = true
	_select(null)
	_after_action()


func _on_undo() -> void:
	if _undo.is_empty() or not _idle():
		return
	board = _undo.pop_back()
	_land.clear()
	_bonk.clear()
	Sfx.play("undo")
	_select(null)
	_after_action()


func _after_action() -> void:
	_check_end()
	if _phase == Phase.PLAYER and _player_done() and board.state == TideBoard.State.PLAYING:
		_announce(Strings.ALL_MOVED)
	_refresh_buttons()
	_refresh_a11y()
	queue_redraw()


func _check_end() -> void:
	if board.state == TideBoard.State.PLAYING or _phase == Phase.OVER:
		return
	_phase = Phase.OVER
	_end_t = END_DELAY
	_select(null)


func _end_player_turn() -> void:
	if _phase != Phase.PLAYER or board.state != TideBoard.State.PLAYING or _animating():
		return
	_select(null)
	_undo.clear()
	board.end_turn()
	_phase = Phase.ENEMY
	_ai_t = AI_DELAY
	_announce_turn()
	_refresh_buttons()
	queue_redraw()


# Enemy turn and tide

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
		var s: Dictionary = _add_slide(u, pts, delay, 0.0, false)
		s["hop"] = true
		s["sfx"] = "step"
	if target != null and not res.is_empty():
		_shove_fx(u, target, from, res, delay)
	_ai_t = AI_DELAY
	_check_end()
	_refresh_a11y()
	queue_redraw()


func _end_round() -> void:
	_tide_from = board.tide()
	var drowned: Array[TideUnit] = board.end_turn()
	if board.tide() != _tide_from:
		_tide_t = 0.0
		_banner = Strings.TIDE_ROSE if board.tide() > _tide_from else Strings.TIDE_FELL
		_banner_t = 0.0
		Sfx.play("tide")
		_announce(_banner)
	var delay: float = TIDE_TIME * 0.5 if _tide_t < TIDE_TIME else 0.0
	for u: TideUnit in drowned:
		_drown_fx(u, Vector2(u.cell), delay, "tide")
	_phase = Phase.PLAYER
	_refresh_hud()
	_check_end()
	_refresh_buttons()
	_refresh_a11y()
	if _phase == Phase.PLAYER and _banner_t >= BANNER_TIME:
		_announce_turn()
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


# Effects

func _shove_fx(u: TideUnit, target: TideUnit, from: Vector2i, res: Dictionary, delay: float) -> void:
	var dir: Vector2 = Vector2(from - u.cell)
	var at: Vector2 = Vector2(u.cell)
	var lunge: Dictionary = _add_slide(u, PackedVector2Array([at, at + dir * 0.3, at]), BUMP_TIME, delay, false)
	lunge["sfx"] = "shove"
	var path: Array[Vector2i] = res["path"]
	var drown: bool = res["drowned"]
	var start: Vector2 = Vector2(from)
	if path.is_empty():
		_add_slide(target, PackedVector2Array([start, start + dir * 0.12, start]), BUMP_TIME, delay + BUMP_TIME * 0.5, false)
	else:
		var pts: PackedVector2Array = PackedVector2Array([start])
		for c: Vector2i in path:
			pts.append(Vector2(c))
		_add_slide(target, pts, STEP_TIME * 1.4 * path.size(), delay + BUMP_TIME * 0.5, drown)


func _add_slide(u: TideUnit, pts: PackedVector2Array, dur: float, delay: float, drown: bool) -> Dictionary:
	var s: Dictionary = {"unit": u, "pts": pts, "dur": maxf(dur, 0.01), "t": -delay, "drown": drown, "sfx": "", "hop": false}
	_slides.append(s)
	return s


func _drown_fx(u: TideUnit, at: Vector2, delay: float, cause: String) -> void:
	_fades.append({"unit": u, "pos": at, "t": -delay})
	var mine: bool = u.side == TideUnit.PLAYER
	_splashes.append({"pos": at, "t": -delay, "sfx": "bad" if mine else "good"})
	if mine:
		_last_loss = {"pos": at, "cause": cause}
	_announce((Strings.LOST_UNIT if mine else Strings.SANK_UNIT) % TideUnit.NAMES[u.kind])


func _animating() -> bool:
	return not _slides.is_empty() or not _fades.is_empty() or not _splashes.is_empty() or _tide_t < TIDE_TIME


func _process(delta: float) -> void:
	_clock += delta
	_tick_poses(delta)
	if _banner_t < BANNER_TIME:
		_banner_t += delta
		if _banner_t >= BANNER_TIME and _phase == Phase.PLAYER:
			_announce_turn()
	if _animating():
		_step_anims(delta)
		if not _animating():
			_refresh_buttons()
	match _phase:
		Phase.ENEMY:
			if not _animating():
				_ai_t -= delta
				if _ai_t <= 0.0:
					_enemy_step()
		Phase.OVER:
			if not _animating() and _end_t > 0.0:
				_end_t -= delta
				if _end_t <= 0.0:
					_emit_result()
	queue_redraw()


func _tick_poses(delta: float) -> void:
	for d: Dictionary in [_land, _bonk]:
		for u: Variant in d.keys():
			d[u] = float(d[u]) + delta
			if float(d[u]) > maxf(LAND_TIME, BONK_TIME):
				d.erase(u)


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
			var pts: PackedVector2Array = s["pts"]
			if s["drown"]:
				_drown_fx(s["unit"], pts[pts.size() - 1], 0.0, "shove")
			elif pts.size() > 2 or s["hop"]:
				_land[s["unit"]] = 0.0
	for i: int in range(_fades.size() - 1, -1, -1):
		var f: Dictionary = _fades[i]
		f["t"] = float(f["t"]) + delta
		if float(f["t"]) >= FADE_TIME:
			_fades.remove_at(i)
	for i: int in range(_splashes.size() - 1, -1, -1):
		var p: Dictionary = _splashes[i]
		p["t"] = float(p["t"]) + delta
		if float(p["t"]) >= 0.0 and p["sfx"] != "":
			Sfx.play("splash")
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
		text = Strings.WIN_SAVED % [board.alive_count(TideUnit.PLAYER), _start_player]
	elif board.alive_count(TideUnit.PLAYER) == 0:
		text = Strings.LOSE_TIDE if _last_loss.get("cause", "") == "tide" else Strings.LOSE_SHOVED
	else:
		var left: int = board.alive_count(TideUnit.ENEMY)
		text = Strings.LOSE_ROUNDS_ONE if left == 1 else Strings.LOSE_ROUNDS_MANY % left
	finished.emit(won, board.stars(), text)


# Drawing helpers

func _tide_k() -> float:
	var k: float = clampf(_tide_t / TIDE_TIME, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


func _tile_colour(h: int, lvl: int) -> Color:
	if h == TideBoard.ROCK:
		return ROCK
	if h <= lvl:
		return SEA.lerp(SHALLOW, h * 0.3).lerp(SEA_DEEP, (lvl - h) * 0.25)
	return SAND[clampi(h, 1, 3) - 1]


func _edge(h: int, lvl: int) -> float:
	if h == TideBoard.ROCK:
		return _cell * 0.14
	if h <= lvl:
		return 0.0
	return _cell * 0.045 * h


func _edge_now(h: int) -> float:
	return lerpf(_edge(h, _tide_from), _edge(h, board.tide()), _tide_k())


func _px(p: Vector2) -> Vector2:
	return _origin + (p + Vector2(0.5, 0.5)) * _cell


func _unit_px(p: Vector2) -> Vector2:
	var cell: Vector2i = Vector2i(p.round())
	return _px(p) - Vector2(0.0, _edge_now(board.height_at(cell)) * 0.5)


func _pulse(speed: float = 3.0) -> float:
	if Save.reduce_motion():
		return 0.6
	return 0.5 + 0.5 * sin(_clock * speed)


func _draw() -> void:
	var grid: Rect2 = Rect2(_origin, Vector2(board.w, board.h) * _cell)
	draw_style_box(_panel, grid.grow(_cell * 0.2))
	var k: float = _tide_k()
	var lvl: int = board.tide()
	var warn: bool = board.state == TideBoard.State.PLAYING
	for y: int in board.h:
		for x: int in board.w:
			var cell: Vector2i = Vector2i(x, y)
			var h: int = board.height_at(cell)
			var r: Rect2 = Rect2(_origin + Vector2(x, y) * _cell, Vector2(_cell, _cell)).grow(-1.5)
			var col: Color = _tile_colour(h, _tide_from).lerp(_tile_colour(h, lvl), k)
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
				var drift: float = 0.0 if Save.reduce_motion() else sin(_clock * 1.3 + x + y) * _cell * 0.03
				draw_arc(c + Vector2(-0.1 * _cell + drift, 0.0), _cell * 0.12, PI * 1.15, PI * 1.85, 6, FOAM, 3.0)
				draw_arc(c + Vector2(0.14 * _cell - drift, 0.18 * _cell), _cell * 0.1, PI * 1.15, PI * 1.85, 6, FOAM, 3.0)
			if warn and board.floods_next(cell):
				_draw_warning(r)
	var idle: bool = _idle()
	if idle and _inspect != null and _inspect.alive:
		for c: Vector2i in _inspect_reach:
			var ir: Rect2 = Rect2(_origin + Vector2(c) * _cell, Vector2(_cell, _cell)).grow(-_cell * 0.12)
			draw_rect(ir, Color(ENEMY_MARK, 0.18))
			draw_rect(ir, Color(ENEMY_MARK, 0.55), false, maxf(2.0, _cell * 0.025))
		draw_arc(_unit_px(Vector2(_inspect.cell)), _cell * 0.47, 0.0, TAU, 32, ENEMY_MARK, _cell * 0.04)
	if idle and _sel != null:
		for c: Vector2i in _reach:
			var rr: Rect2 = Rect2(_origin + Vector2(c) * _cell, Vector2(_cell, _cell)).grow(-_cell * 0.06)
			draw_rect(rr, Color(1, 1, 1, 0.16 + 0.08 * _pulse(2.4)))
			draw_circle(_unit_px(Vector2(c)), _cell * 0.08, Color(1, 1, 1, 0.8))
		draw_arc(_unit_px(Vector2(_sel.cell)), _cell * 0.47, 0.0, TAU, 32, Color.WHITE, _cell * 0.05)
	_draw_units()
	if idle and _sel != null:
		for t: Dictionary in _targets:
			_draw_target(t)
	if _pointer_on:
		_draw_pointer()
	for p: Dictionary in _splashes:
		_draw_splash(p)
	if _phase == Phase.OVER and board.state == TideBoard.State.LOST:
		_draw_cause()
	_draw_hud()
	if _banner_t < BANNER_TIME:
		_draw_banner()
	if _phase == Phase.PLAYER and _idle() and _player_done():
		var er: Rect2 = Rect2(_end_btn.position + _end_btn.get_parent_control().position, _end_btn.size)
		var g: float = 10.0 + 10.0 * _pulse(4.0)
		draw_style_box(Ui.box(Color(Ui.PRIMARY, 0.35 * _pulse(4.0) + 0.1), Ui.RADIUS + int(g)), er.grow(g))


func _draw_hud() -> void:
	var fd: Font = Ui.display_font()
	var fb: Font = Ui.body_font()
	if _phase != Phase.OVER:
		var mine: bool = board.turn == TideUnit.PLAYER
		var txt: String = Strings.YOUR_TURN if mine else Strings.ENEMY_TURN
		var fill: Color = PLAYER_COL if mine else ENEMY_COL
		var ink: Color = Ui.PRIMARY_INK if mine else Ui.TEXT
		var w: float = fd.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.FONT).x + Ui.S3 * 2.0 + 56.0
		var pill: Rect2 = Rect2(0, 0, w, 84)
		draw_style_box(Ui.box(fill, 42), pill)
		_draw_unit_icon(TideUnit.Kind.GRUNT, Vector2(Ui.S3 + 22.0, 42.0), 18.0, ink, fill)
		draw_string(fd, Vector2(Ui.S3 + 56.0, 57.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.FONT, ink)
	draw_string(fb, Vector2(0, 56), _round_text, HORIZONTAL_ALIGNMENT_RIGHT, size.x, Ui.FONT_SMALL, Ui.MUTED)
	var card: Rect2 = Rect2(0, 100, size.x, 80)
	draw_style_box(Ui.box(Color(SEA_DEEP, 0.75), Ui.R_CHIP), card)
	for i: int in 3:
		var on: bool = i < board.tide()
		draw_rect(Rect2(Ui.S3, 158 - i * 20, 46, 14), SHALLOW if on else Color(Ui.SURFACE_HI, 0.9))
	draw_string(fb, Vector2(Ui.S3 + 66.0, 152.0), _tide_text, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.FONT_SMALL, WARN)
	var x: float = size.x - Ui.S3 - 16.0
	for side: int in [TideUnit.ENEMY, TideUnit.PLAYER]:
		var col: Color = ENEMY_COL.lightened(0.25) if side == TideUnit.ENEMY else PLAYER_COL
		for u: TideUnit in board.units:
			if u.side == side:
				_draw_unit_icon(u.kind, Vector2(x, 140), 15.0, col if u.alive else Color(Ui.SURFACE_HI, 0.9), Color(0, 0, 0, 0))
				x -= 40.0
		x -= 28.0


func _draw_unit_icon(kind: TideUnit.Kind, c: Vector2, r: float, col: Color, _bg: Color) -> void:
	match kind:
		TideUnit.Kind.GRUNT:
			draw_circle(c, r, col)
		TideUnit.Kind.RAM:
			draw_rect(Rect2(c - Vector2(r, r) * 0.9, Vector2(r, r) * 1.8), col)
		TideUnit.Kind.RUNNER:
			draw_colored_polygon(_diamond(c, r * 1.2), col)


func _draw_banner() -> void:
	var k: float = _banner_t / BANNER_TIME
	var a: float = clampf(minf(k * 6.0, (1.0 - k) * 4.0), 0.0, 1.0)
	var fd: Font = Ui.display_font()
	var w: float = fd.get_string_size(_banner, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.FONT_TITLE).x + Ui.S4 * 2.0
	var c: Vector2 = _origin + Vector2(board.w, board.h) * _cell * 0.5
	var r: Rect2 = Rect2(c - Vector2(w * 0.5, 60), Vector2(w, 120))
	draw_style_box(Ui.box(Color(SEA_DEEP, 0.9 * a), 60), r)
	draw_string(fd, Vector2(r.position.x + Ui.S4, c.y + 20), _banner, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.FONT_TITLE, Color(WARN, a))


## Level 1 only: a bobbing marker on the next useful tap, until the first shove.
func _draw_pointer() -> void:
	if not _idle():
		return
	var at: Vector2i = Vector2i(-1, -1)
	if _sel == null:
		for u: TideUnit in board.side_units(TideUnit.PLAYER):
			if not _finished_unit(u):
				at = u.cell
				break
	elif not _targets.is_empty():
		at = (_targets[0]["unit"] as TideUnit).cell
	elif not _reach.is_empty():
		var best: float = INF
		for c: Vector2i in _reach:
			for e: TideUnit in board.side_units(TideUnit.ENEMY):
				var d: float = Vector2(c - e.cell).length()
				if d < best:
					best = d
					at = c
	if at.x < 0:
		return
	var p: Vector2 = _unit_px(Vector2(at))
	var bob: float = _pulse(5.0) * _cell * 0.12
	draw_arc(p, _cell * (0.5 + 0.06 * _pulse(5.0)), 0.0, TAU, 36, Color(Ui.GOLD, 0.9), _cell * 0.05, true)
	var tip: Vector2 = p - Vector2(0, _cell * 0.55 + bob)
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-_cell * 0.18, -_cell * 0.26), tip + Vector2(_cell * 0.18, -_cell * 0.26)]), Ui.GOLD)


## After a loss, rings what caused it: the last place a unit fell in, or the enemies left.
func _draw_cause() -> void:
	var a: float = 0.5 + 0.5 * _pulse(3.0)
	if board.alive_count(TideUnit.PLAYER) == 0:
		if _last_loss.has("pos"):
			var p: Vector2 = _px(_last_loss["pos"])
			draw_arc(p, _cell * 0.5, 0.0, TAU, 36, Color(Ui.BAD, a), _cell * 0.07, true)
		return
	for u: TideUnit in board.side_units(TideUnit.ENEMY):
		draw_arc(_unit_px(Vector2(u.cell)), _cell * 0.5, 0.0, TAU, 36, Color(Ui.GOLD, a), _cell * 0.06, true)


func _draw_warning(r: Rect2) -> void:
	draw_rect(r.grow(-2.0), WARN, false, maxf(3.0, _cell * 0.04))
	var amp: float = _cell * 0.05
	var drift: float = 0.0 if Save.reduce_motion() else _clock * 2.0
	for row: int in 2:
		var y: float = r.position.y + r.size.y * (0.38 + row * 0.3)
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in 9:
			var f: float = i / 8.0
			pts.append(Vector2(r.position.x + r.size.x * (0.15 + f * 0.7), y + sin(f * TAU * 1.5 + drift) * amp))
		draw_polyline(pts, Color(WARN, 0.85), maxf(2.0, _cell * 0.035), true)


func _draw_units() -> void:
	var idx: int = 0
	for u: TideUnit in board.units:
		idx += 1
		var p: Vector2
		var alpha: float = 1.0
		var sc: float = 1.0
		var lift: float = 0.0
		var squash: Vector2 = Vector2.ONE
		var s: Dictionary = _slide_of(u)
		if not s.is_empty():
			p = _slide_pos(s)
			if s["hop"] and not Save.reduce_motion():
				var pts: PackedVector2Array = s["pts"]
				var k: float = clampf(float(s["t"]) / float(s["dur"]), 0.0, 1.0) * (pts.size() - 1)
				lift = sin(fmod(k, 1.0) * PI) * HOP * _cell
				squash = Vector2(0.94, 1.07)
		else:
			var f: Dictionary = _fade_of(u)
			if not f.is_empty():
				var fk: float = clampf(float(f["t"]) / FADE_TIME, 0.0, 1.0)
				p = f["pos"]
				alpha = 1.0 - fk
				sc = 1.0 - fk * 0.5
			elif u.alive:
				p = Vector2(u.cell)
			else:
				continue
		var offset: Vector2 = Vector2.ZERO
		if not Save.reduce_motion():
			if _land.has(u):
				var lk: float = clampf(float(_land[u]) / LAND_TIME, 0.0, 1.0)
				var amt: float = sin(lk * PI) * 0.16
				squash = Vector2(1.0 + amt, 1.0 - amt)
			elif s.is_empty() and u.alive:
				var br: float = sin(_clock * 2.4 + idx * 1.7) * 0.022
				squash = Vector2(1.0 - br * 0.5, 1.0 + br)
			if u == _sel and _idle():
				lift += _cell * 0.05
		if _bonk.has(u):
			var bk: float = clampf(float(_bonk[u]) / BONK_TIME, 0.0, 1.0)
			var amp: float = 0.03 if Save.reduce_motion() else 0.07
			offset.x = sin(bk * TAU * 3.0) * amp * _cell * (1.0 - bk)
		var dim: bool = u.alive and u.side == board.turn and _phase != Phase.OVER and _finished_unit(u)
		_draw_unit(u, _unit_px(p) + offset, alpha, sc, dim, squash, lift)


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


func _draw_unit(u: TideUnit, ground: Vector2, alpha: float, sc: float, dim: bool, squash: Vector2, lift: float) -> void:
	var mine: bool = u.side == TideUnit.PLAYER
	if dim:
		alpha *= 0.5
	var col: Color = Color(PLAYER_COL if mine else ENEMY_COL, alpha)
	# Player units carry a dark outline, enemy units a light one, so the sides differ in more than hue.
	var ink: Color = Color(INK if mine else ENEMY_MARK, alpha)
	var mark: Color = Color(INK if mine else ENEMY_MARK, alpha)
	var r: float = _cell * 0.32 * sc
	var o: float = maxf(2.0, _cell * 0.04)
	var shadow: float = 1.0 - clampf(lift / (_cell * 0.3), 0.0, 0.5)
	draw_circle(ground + Vector2(0.0, r * 0.55), r * 0.95 * shadow, Color(0, 0, 0, 0.22 * alpha))
	var c: Vector2 = ground - Vector2(0, lift)
	# Squash around the unit's feet so it stays planted.
	draw_set_transform(c + Vector2(0, r), 0.0, squash)
	var z: Vector2 = Vector2(0, -r)
	match u.kind:
		TideUnit.Kind.GRUNT:
			draw_circle(z, r + o, ink)
			draw_circle(z, r, col)
			draw_circle(z, r * 0.26, mark)
		TideUnit.Kind.RAM:
			var half: Vector2 = Vector2(r, r) * 0.98
			draw_rect(Rect2(z - half, half * 2.0).grow(o), ink)
			draw_rect(Rect2(z - half, half * 2.0), col)
			draw_rect(Rect2(z + Vector2(-half.x, half.y * 0.45), Vector2(half.x * 2.0, half.y * 0.55)), col.darkened(0.25))
			var bar: Vector2 = Vector2(r * 0.16, r * 0.7)
			draw_rect(Rect2(z + Vector2(-r * 0.42, -r * 0.55), bar), mark)
			draw_rect(Rect2(z + Vector2(r * 0.26, -r * 0.55), bar), mark)
		TideUnit.Kind.RUNNER:
			var d: float = r * 1.22
			draw_colored_polygon(_diamond(z, d + o * 1.4), ink)
			draw_colored_polygon(_diamond(z, d), col)
			var w: float = r * 0.36
			draw_polyline(PackedVector2Array([z + Vector2(-w, w * 0.4), z + Vector2(0, -w * 0.6), z + Vector2(w, w * 0.4)]), mark, maxf(2.0, _cell * 0.05))
	if not mine and Save.patterns():
		var sw: float = maxf(2.0, _cell * 0.03)
		for i: int in 3:
			var off: float = (i - 1) * r * 0.42
			draw_line(z + Vector2(-r * 0.45 + off, r * 0.45), z + Vector2(r * 0.05 + off, -r * 0.45), Color(ENEMY_MARK, 0.75 * alpha), sw)
	draw_set_transform(Vector2.ZERO)


func _diamond(c: Vector2, d: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)])


func _draw_target(t: Dictionary) -> void:
	var target: TideUnit = t["unit"]
	var path: Array[Vector2i] = t["path"]
	var drown: bool = t["drowned"]
	var col: Color = Ui.BAD if drown else Ui.GOLD
	var a: Vector2 = _unit_px(Vector2(target.cell))
	draw_arc(a, _cell * (0.46 + 0.03 * _pulse(4.0)), 0.0, TAU, 32, col, _cell * 0.05)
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
	var drops: int = 3 if Save.reduce_motion() else 8
	for i: int in drops:
		var ang: float = i * TAU / drops + 0.4
		var off: Vector2 = Vector2(cos(ang), sin(ang)) * _cell * (0.15 + 0.55 * k) - Vector2(0.0, _cell * 0.5 * k * (1.0 - k))
		draw_circle(c + off, _cell * 0.05 * (1.0 - k), col)
