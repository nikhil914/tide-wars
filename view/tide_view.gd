class_name TideView
extends Control
## Runs a match: player taps, the rival's turn and the tide. BoardStage2D draws the beach.
## Every board tile also has an invisible button, so screen readers, keyboards and
## D-pads can play the same way a finger does.

signal finished(won: bool, stars: int, text: String)
## The match moved on and it is the player's turn, so this is a good point to save it.
signal progressed(board: TideBoard)

enum Phase { PLAYER, ENEMY, OVER }

const HUD_H: float = 196.0
const AI_DELAY: float = 0.4
const END_DELAY: float = 0.9
const BANNER_TIME: float = 1.5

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
const PULL_COL: Color = Color("#7fe8d4")
## Walrus tusks on the flat board.
const TUSK: Color = Color("#fff6e0")
const PILE_COL: Color = Color("#ffe2a0")
## The rival's plan: walks, and shoves that don't end in the sea.
const PLAN_COL: Color = Color("#c9a8ff")
const PLAN_HIT_COL: Color = Color("#ff9d4d")
const PLAN_TIP_ID: String = "plan"

var board: TideBoard
var level: int = 0
var _skill: int = 0
var _tip: String = ""
var _start_player: int = 0
var _phase: Phase = Phase.PLAYER
var _sel: TideUnit = null
var _reach: Array[Vector2i] = []
var _leaps: Array[Vector2i] = []
var _targets: Array[Dictionary] = []
var _inspect: TideUnit = null
## Units the selected Crab can pull, and tiles the selected Pelican can pile sand on.
var _pulls: Array[TideUnit] = []
var _piles: Array[Vector2i] = []
## "pull" or "pile" while the player is choosing where a power goes, else "".
var _mode: String = ""
var _power_btn: Button
## Tide power button and the row of powers it opens.
var _tide_btn: Button
var _tide_row: HBoxContainer
## Tide power waiting for a tile or unit to be tapped, and where it can go.
var _power: String = ""
var _power_cells: Array[Vector2i] = []
var _inspect_reach: Array[Vector2i] = []
var _ai_t: float = 0.0
var _end_t: float = -1.0
var _undo: Array[TideBoard] = []
var _stage: BoardStage
var _clock: float = 0.0
var _banner: String = ""
var _banner_t: float = BANNER_TIME
var _last_loss: Dictionary = {}
var _round_text: String = ""
var _tide_text: String = ""
var _pointer_on: bool = false
## The rival's plan for the board as it stands, from TideForecast, or empty while it isn't known.
## Worked out on another thread, since a crowded beach can take longer than a frame.
var _plan: Dictionary = {}
var _plan_stale: bool = true
var _plan_task: int = -1
var _plan_out: Dictionary = {}
var _plan_btn: Button
var _power_row: HBoxContainer
var _undo_btn: Button
var _wait_btn: Button
var _end_btn: Button
var _cells: Array[Button] = []
var _live: Label
var _coach: PanelContainer
var _coach_text: Label
var _coach_id: String = ""


## The crew saved for this beach, if it is still allowed; empty means the beach's own crew.
static func picked_crew(lvl: int) -> Array:
	if not TideSquad.can_pick(lvl):
		return []
	var crew: Array = Save.crew(lvl)
	if crew.is_empty() or not TideSquad.is_valid(lvl, crew, TideSquad.unlocked(lvl, Save.cleared)):
		return []
	return crew


## tide_offset raises the beach's tide for Rising Tide waves.
func setup(p_level: int, tide_offset: int = 0) -> void:
	level = p_level
	board = TideCampaign.build(level, picked_crew(level), Save.ranks())
	TideDaily.raise_schedule(board, tide_offset)
	for p: String in TidePowers.loadout(level, Save.power_pick()):
		board.charges[p] = Save.power_level(p)
	_skill = TideCampaign.skill(level)
	_tip = TideCampaign.hint(level)
	_start_player = board.side_units(TideUnit.PLAYER).size()
	_pointer_on = level == 0 and not Save.tip_seen("pointer")
	mouse_filter = Control.MOUSE_FILTER_STOP
	_refresh_hud()


## Picks up a saved match in place of a fresh board. Call between setup and adding the view.
func resume(saved: TideBoard) -> void:
	board = saved
	_start_player = board.start_count(TideUnit.PLAYER)
	_refresh_hud()


func _exit_tree() -> void:
	if _plan_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_plan_task)
		_plan_task = -1


func _ready() -> void:
	accessibility_name = Strings.BOARD_A11Y % [board.w, board.h]
	_stage = BoardStage2D.new(self) if Save.simple_board() else BoardStage3D.new(self)
	# The beach and sea run edge to edge, under the top bar and this screen's own HUD.
	_stage.z_index = -1
	_stage.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.sank.connect(func(u: TideUnit, at: Vector2) -> void: _drown_fx(u, at, 0.0, "shove"))
	add_child(_stage)
	for y: int in board.h:
		for x: int in board.w:
			_cells.append(_make_cell_button(Vector2i(x, y)))
	var bar: HBoxContainer = Ui.hbox(Ui.S2)
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_undo_btn = Ui.icon_button("undo", Strings.UNDO, _on_undo)
	# With a Tide button in the bar as well, Wait has to give up its label to fit.
	if board.charges.is_empty():
		_wait_btn = Ui.wide_icon_button("wait", Strings.WAIT, _on_wait, "SecondaryButton")
		_wait_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		_wait_btn = Ui.icon_button("wait", Strings.WAIT, _on_wait)
	if _can_plan():
		_plan_btn = Ui.icon_button("eye", Strings.PLAN_HIDE, _toggle_plan)
	_power_btn = Ui.wide_icon_button("burst", Strings.BURST, _on_power, "SecondaryButton")
	_power_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_power_btn.visible = false
	_end_btn = Ui.wide_icon_button("end", Strings.END_TURN, _end_player_turn)
	_end_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_end_btn.size_flags_stretch_ratio = 1.3
	bar.add_child(_undo_btn)
	if _plan_btn != null:
		bar.add_child(_plan_btn)
	bar.add_child(_wait_btn)
	_power_row = _row_above_bar()
	_power_row.add_child(_power_btn)
	add_child(_power_row)
	if not board.charges.is_empty():
		_tide_btn = Ui.wide_icon_button("wave", Strings.TIDE, _toggle_tide, "SecondaryButton")
		_tide_btn.accessibility_name = Strings.TIDE_A11Y
		_tide_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(_tide_btn)
		_tide_row = _row_above_bar()
		_tide_row.visible = false
		add_child(_tide_row)
	bar.add_child(_end_btn)
	add_child(bar)
	_live = Label.new()
	_live.accessibility_live = DisplayServer.LIVE_POLITE
	_live.self_modulate = Color(1, 1, 1, 0)
	_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_live.size = Vector2(1, 1)
	add_child(_live)
	_next_coach()
	item_rect_changed.connect(_layout)
	_layout()
	_refresh_buttons()
	_refresh_a11y()
	_announce_turn()


func _row_above_bar() -> HBoxContainer:
	var row: HBoxContainer = Ui.hbox(Ui.S2)
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.offset_bottom = -(Ui.BUTTON_H + Ui.S2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row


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
	var below: float = Ui.BUTTON_H + Ui.S3
	# Pull and Pile are aimed while their button shows, so the board keeps clear of that row.
	for u: TideUnit in board.units:
		if u.side == TideUnit.PLAYER and u.kind in [TideUnit.Kind.CRAB, TideUnit.Kind.PELICAN, TideUnit.Kind.PUFFER]:
			below = Ui.BUTTON_H * 2.0 + Ui.S2 + Ui.S3
			break
	var screen: Rect2 = get_viewport_rect()
	_stage.position = screen.position - global_position
	_stage.size = screen.size
	_stage.layout(Rect2(Vector2(0, top) - _stage.position, Vector2(size.x, size.y - top - below)))
	for i: int in _cells.size():
		var r: Rect2 = _stage.cell_rect(_cell_of(i))
		_cells[i].position = r.position + _stage.position
		_cells[i].size = r.size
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


## Shows the first tip not read yet: this beach's own, then how to read the rival's plan.
func _next_coach() -> void:
	if not Save.tip_seen(_tip_id()):
		_show_coach(_tip, _tip_id())
	elif _can_plan() and not Save.tip_seen(PLAN_TIP_ID):
		_show_coach(Strings.PLAN_TIP, PLAN_TIP_ID)


func _show_coach(text: String, id: String) -> void:
	_coach_id = id
	_coach = Ui.panel(Color(Ui.SURFACE, 0.94), Ui.RADIUS)
	var row: HBoxContainer = Ui.hbox(Ui.S2)
	_coach_text = Ui.label(text, Ui.FONT_SMALL, Ui.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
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
	Save.mark_tip(_coach_id)
	_coach.queue_free()
	_coach = null
	_next_coach()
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
	_refresh_power()
	if _plan_btn != null:
		var on: bool = Save.show_plan()
		_plan_btn.accessibility_name = _plan_name()
		_plan_btn.tooltip_text = Strings.PLAN_HIDE if on else Strings.PLAN_SHOW
		for c: Node in _plan_btn.get_children():
			if c is Glyph:
				(c as Glyph).color = PLAN_COL if on else Ui.MUTED
				(c as Glyph).icon = "eye" if on else "eye_off"
	if _tide_btn != null:
		var left: int = 0
		for p: String in board.charges:
			left += int(board.charges[p])
		_tide_btn.disabled = not idle or left == 0
		_tide_btn.theme_type_variation = "" if _power != "" or _tide_row.visible else "SecondaryButton"
		if not idle:
			_tide_row.visible = false


## The power button shows only while a Crab, Pelican or Puffer that can use its power is selected.
func _refresh_power() -> void:
	var name: String = ""
	var icon: String = ""
	if _idle() and _sel != null:
		match _sel.kind:
			TideUnit.Kind.CRAB:
				if not _pulls.is_empty():
					name = Strings.PULL
					icon = "pull"
			TideUnit.Kind.PELICAN:
				if not _piles.is_empty():
					name = Strings.PILE
					icon = "pile"
			TideUnit.Kind.PUFFER:
				if board.can_burst(_sel):
					name = Strings.BURST
					icon = "burst"
	_power_btn.visible = name != ""
	if name == "":
		return
	_power_btn.text = "      " + name
	_power_btn.accessibility_name = name
	for c: Node in _power_btn.get_children():
		if c is Glyph:
			(c as Glyph).icon = icon
	# Lit while the player is choosing where the pull or pile goes.
	_power_btn.theme_type_variation = "" if _mode != "" else "SecondaryButton"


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
		if u.kind == TideUnit.Kind.PELICAN:
			parts.append(Strings.PILES_LEFT % u.piles)
		elif board.resting(u):
			parts.append(Strings.RESTING)
		if board.shielded(u):
			parts.append(Strings.SHIELDED)
		if u == _sel:
			parts.append(Strings.SELECTED)
		elif u.side == TideUnit.PLAYER and _finished_unit(u):
			parts.append(Strings.UNIT_DONE)
	parts.append_array(_describe_plan(u))
	if _power_cells.has(c):
		parts.append(Strings.POWER_TARGET % Strings.POWER_NAMES[_power])
	if _sel != null:
		if leaps().has(c):
			parts.append(Strings.CAN_LEAP)
		elif reach().has(c):
			parts.append(Strings.CAN_WALK)
		if piles().has(c):
			parts.append(Strings.CAN_PILE)
		if u != null and pulls().has(u):
			parts.append(Strings.CAN_PULL)
		for t: Dictionary in targets():
			if (t["unit"] as TideUnit).cell == c:
				var path: Array[Vector2i] = t["path"]
				if t["drowned"]:
					parts.append(Strings.CAN_SHOVE_SEA)
				elif path.size() <= 1:
					parts.append(Strings.CAN_SHOVE_ONE if path.size() == 1 else Strings.CAN_SHOVE_STUCK)
				else:
					parts.append(Strings.CAN_SHOVE % path.size())
				var line: Array = t["line"]
				if not line.is_empty():
					parts.append(Strings.SHOVES_LINE % (line.size() + 1))
	return ", ".join(parts)


# The rival's plan

## Beach 1 teaches tapping and shoving on its own; the plan joins in from beach 2.
func _can_plan() -> bool:
	return level > 0


func _toggle_plan() -> void:
	Save.set_value("show_plan", not Save.show_plan())
	Sfx.play("tap")
	_plan_changed()
	_refresh_buttons()
	_refresh_a11y()


## The board is not what the plan was made for any more.
func _plan_changed() -> void:
	_plan = {}
	_plan_stale = true
	queue_redraw()


func _tick_plan() -> void:
	if _plan_task >= 0:
		if not WorkerThreadPool.is_task_completed(_plan_task):
			return
		WorkerThreadPool.wait_for_task_completion(_plan_task)
		_plan_task = -1
		if not _plan_stale:
			_plan = _plan_out.get("plan", {})
			_refresh_buttons()
			_refresh_a11y()
			queue_redraw()
	if not _plan_stale or not _can_plan() or not Save.show_plan():
		return
	if _phase != Phase.PLAYER or board.state != TideBoard.State.PLAYING:
		return
	_plan_stale = false
	var from: TideBoard = board.copy()
	var skill: int = _skill
	var out: Dictionary = {}
	_plan_out = out
	_plan_task = WorkerThreadPool.add_task(func() -> void: out["plan"] = TideForecast.make(from, skill))


func _plan_name() -> String:
	if not Save.show_plan():
		return Strings.PLAN_SHOW
	if _plan.is_empty():
		return Strings.PLAN_HIDE
	var mine: int = 0
	for i: int in _plan["lost"]:
		if board.units[i].side == TideUnit.PLAYER:
			mine += 1
	var what: String = Strings.PLAN_SAFE
	if mine > 0:
		what = Strings.PLAN_LOSS_ONE if mine == 1 else Strings.PLAN_LOSS_MANY % mine
	return "%s. %s" % [what, Strings.PLAN_HIDE]


func _describe_plan(u: TideUnit) -> Array[String]:
	var out: Array[String] = []
	if u == null or _plan.is_empty():
		return out
	var idx: int = board.units.find(u)
	for s: Dictionary in _plan["steps"]:
		var route: Array[Vector2i] = s["route"]
		if s["unit"] == idx and route.size() > 1:
			out.append(Strings.PLAN_WALK % [route.back().y + 1, route.back().x + 1])
		for hit: Dictionary in s["hits"]:
			if hit["unit"] == idx and not out.has(Strings.PLAN_HIT):
				out.append(Strings.PLAN_HIT)
	if (_plan["lost"] as Array).has(idx):
		out.append(Strings.PLAN_LOST)
	return out


# Input

func _gui_input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var cell: Vector2i = _stage.cell_at(mb.position - _stage.position)
	if not board.in_bounds(cell):
		return
	accept_event()
	_tap_cell(cell)


func _tap_cell(cell: Vector2i) -> void:
	if not _idle():
		return
	if _power != "":
		if _power_cells.has(cell):
			_use_power(_power, cell)
		else:
			_cancel_power()
		return
	var u: TideUnit = board.unit_at(cell)
	if _sel != null and _mode != "":
		if _mode == "pile" and _piles.has(cell):
			_pile(_sel, cell)
		elif _mode == "pull" and u != null and _pulls.has(u):
			_pull(_sel, u)
		else:
			_set_mode("")
		return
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
		if u != null and u.side == TideUnit.ENEMY and _pulls.has(u):
			_pull(_sel, u)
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
	_stage.bonk(u)
	Sfx.play("bonk")
	Sfx.reject()


func _select(u: TideUnit) -> void:
	_sel = u
	_mode = ""
	_inspect = null
	_inspect_reach.clear()
	_reach.clear()
	_leaps.clear()
	_targets.clear()
	_pulls.clear()
	_piles.clear()
	if u != null:
		_reach = board.reachable(u)
		for c: Vector2i in _reach:
			if board.is_leap(u, c):
				_leaps.append(c)
		_pulls = board.pull_targets(u)
		_piles = board.pile_tiles(u)
		for t: TideUnit in _foe_targets(u):
			var prev: Dictionary = board.preview_push(u, t)
			_targets.append({"unit": t, "path": prev["path"], "drowned": prev["drowned"], "line": prev["line"]})
	_refresh_buttons()
	_refresh_a11y()
	queue_redraw()


func _foe_targets(u: TideUnit) -> Array[TideUnit]:
	var out: Array[TideUnit] = []
	for t: TideUnit in board.push_targets(u):
		if t.side != u.side:
			out.append(t)
	return out


## A unit that has walked and has nobody to shove and no power to use has nothing left to do.
func _finished_unit(u: TideUnit) -> bool:
	if u.done():
		return true
	if not u.moved:
		return false
	return _foe_targets(u).is_empty() and board.pull_targets(u).is_empty() and board.pile_tiles(u).is_empty() and not board.can_burst(u)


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
	_stage.walk(u, pts)
	_select(u if not _finished_unit(u) else null)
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
	_stage.shove(u, target, from, res, 0.0)
	_select(null)
	_after_action()


func _on_power() -> void:
	if _sel == null or not _idle():
		return
	match _sel.kind:
		TideUnit.Kind.CRAB:
			_set_mode("" if _mode == "pull" else "pull")
		TideUnit.Kind.PELICAN:
			_set_mode("" if _mode == "pile" else "pile")
		TideUnit.Kind.PUFFER:
			_burst(_sel)


func _set_mode(m: String) -> void:
	_mode = m
	if m == "pull":
		_announce(Strings.PICK_PULL)
	elif m == "pile":
		_announce(Strings.PICK_PILE)
	_refresh_buttons()
	_refresh_a11y()
	queue_redraw()


func _pull(u: TideUnit, target: TideUnit) -> void:
	var snapshot: TideBoard = board.copy()
	var res: Dictionary = board.pull(u, target)
	if res.is_empty():
		return
	_undo.append(snapshot)
	Sfx.tick()
	_stage.pull(u, target, res, 0.0)
	_select(null)
	_after_action()


func _pile(u: TideUnit, cell: Vector2i) -> void:
	var snapshot: TideBoard = board.copy()
	if not board.pile(u, cell):
		return
	_undo.append(snapshot)
	Sfx.tick()
	_stage.pile(u, cell, 0.0)
	_select(null)
	_after_action()


func _burst(u: TideUnit) -> void:
	var snapshot: TideBoard = board.copy()
	var hits: Array[Dictionary] = board.burst(u)
	if hits.is_empty():
		return
	_undo.append(snapshot)
	Sfx.buzz(40)
	_stage.burst(u, hits, 0.0)
	_select(null)
	_after_action()


func _toggle_tide() -> void:
	if not _idle():
		return
	var open: bool = not _tide_row.visible and _power == ""
	_select(null)
	_cancel_power()
	_tide_row.visible = open
	if open:
		Ui.clear(_tide_row)
		for p: String in TidePowers.ALL:
			if not board.charges.has(p):
				continue
			var power: String = p
			var left: int = int(board.charges[p])
			var b: Button = Ui.wide_picture_button(TidePowers.picture(p), Strings.POWER_BUTTON % [Strings.POWER_NAMES[p], left], func() -> void: _pick_power(power), "SecondaryButton")
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.tooltip_text = Strings.POWER_TEXT[p]
			b.accessibility_name = "%s, %d. %s" % [Strings.POWER_NAMES[p], left, Strings.POWER_TEXT[p]]
			b.disabled = left <= 0 or (TidePowers.needs_target(p) and TidePowers.targets(board, p).is_empty())
			_tide_row.add_child(b)
		(_tide_row.get_child(0) as Button).grab_focus.call_deferred()
	_refresh_buttons()


func _pick_power(p: String) -> void:
	if not _idle():
		return
	_tide_row.visible = false
	if not TidePowers.needs_target(p):
		_use_power(p, Vector2i(-1, -1))
		return
	_power = p
	_power_cells = TidePowers.targets(board, p)
	_announce(Strings.PICK_POWER[p])
	_refresh_buttons()
	_refresh_a11y()
	queue_redraw()


func _cancel_power() -> void:
	if _power == "":
		return
	_power = ""
	_power_cells.clear()
	_refresh_buttons()
	_refresh_a11y()
	queue_redraw()


func _use_power(p: String, cell: Vector2i) -> void:
	var snapshot: TideBoard = board.copy()
	var res: Dictionary = TidePowers.use(board, p, cell)
	_power = ""
	_power_cells.clear()
	if res.is_empty():
		_refresh_buttons()
		return
	_undo.append(snapshot)
	match p:
		TidePowers.SANDBAG:
			Sfx.play("pile")
			_stage.raise(cell, 0.0)
		TidePowers.RIPTIDE:
			_stage.drag(res["unit"], res["from"], res["path"], res["drowned"], 0.0)
		TidePowers.SHIELD:
			Sfx.play("select")
		_:
			Sfx.play("tide")
	Sfx.tick()
	_announce(Strings.POWER_USED % Strings.POWER_NAMES[p])
	_refresh_hud()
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
	_refresh_hud()
	_stage.reset_poses()
	Sfx.play("undo")
	_select(null)
	_after_action()


func _after_action() -> void:
	_check_end()
	_plan_changed()
	if _phase == Phase.PLAYER and board.state == TideBoard.State.PLAYING:
		progressed.emit(board)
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
	_plan_changed()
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
	var power: String = str(step.get("power", ""))
	var pts: PackedVector2Array = _walk_path(u, to)
	var from: Vector2i = target.cell if target != null else Vector2i.ZERO
	var res: Dictionary = TideAi.apply(board, step)
	var delay: float = 0.0
	if pts.size() > 1 and (u.cell == to or (power == "pull" and not res.is_empty())):
		delay = _stage.walk(u, pts, "step")
	match power:
		"pull":
			if not res.is_empty():
				_stage.pull(u, target, res, delay)
		"pile":
			if not res.is_empty():
				_stage.pile(u, res["tile"], delay)
		"burst":
			var hits: Array[Dictionary] = []
			hits.assign(res["burst"])
			_stage.burst(u, hits, delay)
		_:
			if target != null and not res.is_empty():
				_stage.shove(u, target, from, res, delay)
	_ai_t = AI_DELAY
	_check_end()
	_refresh_a11y()
	queue_redraw()


func _end_round() -> void:
	var from: int = board.tide()
	var drowned: Array[TideUnit] = board.end_turn()
	_stage.end_round(from)
	if board.tide() != from:
		_banner = Strings.TIDE_ROSE if board.tide() > from else Strings.TIDE_FELL
		_banner_t = 0.0
		Sfx.play("tide")
		_announce(_banner)
	var delay: float = _stage.tide_delay()
	for u: TideUnit in drowned:
		_drown_fx(u, Vector2(u.cell), delay, "tide")
	_phase = Phase.PLAYER
	_plan_changed()
	_refresh_hud()
	_check_end()
	if _phase == Phase.PLAYER:
		progressed.emit(board)
	_refresh_buttons()
	_refresh_a11y()
	if _phase == Phase.PLAYER and _banner_t >= BANNER_TIME:
		_announce_turn()
	queue_redraw()


## Tile-by-tile route for a walk, so slides go around rocks instead of through them.
func _walk_path(u: TideUnit, to: Vector2i) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array([Vector2(u.cell)])
	for c: Vector2i in board.route(u, to):
		pts.append(Vector2(c))
	return pts


# Effects


func _drown_fx(u: TideUnit, at: Vector2, delay: float, cause: String) -> void:
	_stage.drown(u, at, delay)
	var mine: bool = u.side == TideUnit.PLAYER
	if mine:
		_last_loss = {"pos": at, "cause": cause}
	_announce((Strings.LOST_UNIT if mine else Strings.SANK_UNIT) % TideUnit.NAMES[u.kind])


func _animating() -> bool:
	return _stage != null and _stage.busy()


func _process(delta: float) -> void:
	_clock += delta
	var was_animating: bool = _animating()
	_stage.advance(delta)
	_tick_plan()
	if _banner_t < BANNER_TIME:
		_banner_t += delta
		if _banner_t >= BANNER_TIME and _phase == Phase.PLAYER:
			_announce_turn()
	if was_animating and not _animating():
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
	var paid: int = TidePowers.pay(won, Save.stars(level) == 0, board.stars())
	Save.add_shells(paid)
	text += "\n" + Strings.SHELLS_EARNED % paid
	for up: Array in Save.add_xp(TideRanks.earned(board)):
		var kind: int = int(up[0])
		var r: int = int(up[1])
		text += "\n" + Strings.RANK_UP % [TideUnit.NAMES[kind], r, Strings.PERK_TEXT[TideRanks.perk_at(kind, r)]]
	finished.emit(won, board.stars(), text)


# Drawing


func _pulse(speed: float = 3.0) -> float:
	if Save.reduce_motion():
		return 0.6
	return 0.5 + 0.5 * sin(_clock * speed)


func _draw() -> void:
	_draw_hud()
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
	var rw: float = fb.get_string_size(_round_text, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.FONT_SMALL).x + Ui.S3 * 2.0
	draw_style_box(Ui.box(Color(SEA_DEEP, 0.75), 42), Rect2(size.x - rw, 10, rw, 64))
	draw_string(fb, Vector2(size.x - rw + Ui.S3, 56), _round_text, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.FONT_SMALL, Ui.TEXT)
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
			if u.side != side:
				continue
			if Save.simple_board():
				_draw_unit_icon(u.kind, Vector2(x, 140), 15.0, col if u.alive else Color(Ui.SURFACE_HI, 0.9), Color(0, 0, 0, 0))
			else:
				var tint: Color = Color.WHITE if u.alive else Color(0.5, 0.5, 0.55, 0.45)
				draw_texture_rect(Portraits.texture(u.kind, u.side), Rect2(x - 24.0, 116.0, 48.0, 48.0), false, tint)
			x -= 40.0
		x -= 28.0


func _draw_unit_icon(kind: TideUnit.Kind, c: Vector2, r: float, col: Color, _bg: Color) -> void:
	match kind:
		TideUnit.Kind.GRUNT:
			draw_circle(c, r, col)
		TideUnit.Kind.RAM:
			draw_rect(Rect2(c - Vector2(r, r) * 0.9, Vector2(r, r) * 1.8), col)
		TideUnit.Kind.RUNNER:
			draw_colored_polygon(BoardStage2D.diamond(c, r * 1.2), col)
		TideUnit.Kind.CRAB:
			draw_colored_polygon(BoardStage2D.oval(c, r * 1.25, r * 0.75), col)
		TideUnit.Kind.PELICAN:
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.15), c + Vector2(r, r * 0.8), c + Vector2(-r, r * 0.8)]), col)
		TideUnit.Kind.PUFFER:
			draw_colored_polygon(BoardStage2D.spiky(c, r * 1.15, r * 0.8), col)
		TideUnit.Kind.MUDSKIPPER:
			draw_colored_polygon(BoardStage2D.star(c, r * 1.3, r * 0.62), col)
		TideUnit.Kind.WALRUS:
			draw_circle(c, r * 1.15, col)
			for sx: float in [-1.0, 1.0]:
				draw_line(c + Vector2(sx * r * 0.3, r * 0.1), c + Vector2(sx * r * 0.34, r * 0.8), Color(INK, col.a), maxf(1.5, r * 0.2))


# What the board stage reads

func selected() -> TideUnit:
	return _sel


## Tiles the selected unit can walk to. Hidden while a pull or pile is being placed.
func reach() -> Array[Vector2i]:
	var none: Array[Vector2i] = []
	return _reach if _mode == "" else none


## Tiles in reach() that the selected Mudskipper has to leap to.
func leaps() -> Array[Vector2i]:
	var none: Array[Vector2i] = []
	return _leaps if _mode == "" else none


## Enemies the selected unit can shove: {"unit", "path", "drowned", "line"}. line holds the
## units a Walrus shoves along behind the target, in the same shape.
func targets() -> Array[Dictionary]:
	var none: Array[Dictionary] = []
	return _targets if _mode == "" else none


## Units the selected Crab can pull: foes always, friends once Pull is pressed.
func pulls() -> Array[TideUnit]:
	var out: Array[TideUnit] = []
	for t: TideUnit in _pulls:
		if _mode == "pull" or t.side != _sel.side:
			out.append(t)
	return out


## Tiles the selected Pelican can pile sand on, once Pile is pressed.
func piles() -> Array[Vector2i]:
	var none: Array[Vector2i] = []
	return _piles if _mode == "pile" else none


## Tiles a tide power can go on while one is waiting for a tap.
func power_tiles() -> Array[Vector2i]:
	return _power_cells


## The enemy tapped for a look at its range, or null.
func inspected() -> TideUnit:
	return _inspect


func inspect_reach() -> Array[Vector2i]:
	return _inspect_reach


func is_idle() -> bool:
	return _idle()


func is_finished(u: TideUnit) -> bool:
	return _finished_unit(u)


## The rival's plan while the board is still and it can be read, else empty.
func plan() -> Dictionary:
	return _plan if _idle() and _power == "" and _mode == "" else {}


func pointer_on() -> bool:
	return _pointer_on


func phase() -> Phase:
	return _phase


## Where and how the player's last unit was lost: {"pos", "cause"}, or empty.
func last_loss() -> Dictionary:
	return _last_loss


func banner() -> String:
	return _banner


func banner_time() -> float:
	return _banner_t
