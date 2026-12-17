class_name BoardStage2D
extends Control
## Draws the beach for TideView: tiles, tide, units and their motion.
##
## The match screen owns the rules, input, undo and HUD. It tells the stage what happened
## (walk, shove, bonk, drown, tide change) and asks it where tiles are on screen and
## whether anything is still moving. Everything the stage draws, it reads from the view.

## A shoved unit has finished sliding into the sea.
signal sank(unit: TideUnit, at: Vector2)

const STEP_TIME: float = 0.13
const BUMP_TIME: float = 0.18
const TIDE_TIME: float = 0.8
const FADE_TIME: float = 0.5
const SPLASH_TIME: float = 0.6
const LAND_TIME: float = 0.22
const BONK_TIME: float = 0.24
const HOP: float = 0.14

var view: TideView
var _cell: float = 60.0
var _origin: Vector2 = Vector2.ZERO
var _panel: StyleBoxFlat
var _slides: Array[Dictionary] = []
var _fades: Array[Dictionary] = []
var _splashes: Array[Dictionary] = []
var _tide_from: int = 0
var _tide_t: float = TIDE_TIME
var _land: Dictionary = {}
var _bonk: Dictionary = {}
var _clock: float = 0.0


func _init(p_view: TideView) -> void:
	view = p_view
	_tide_from = view.board.tide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Drawn before the match screen, so the HUD and its glow stay on top.
	show_behind_parent = true
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Fits the board into area, keeping tiles square.
func layout(area: Rect2) -> void:
	var b: TideBoard = view.board
	_cell = maxf(8.0, minf(area.size.x / (b.w + 0.3), area.size.y / (b.h + 0.3)))
	var used: Vector2 = Vector2(b.w, b.h) * _cell
	_origin = area.position + (area.size - used) * 0.5
	_panel = Ui.box(TideView.SEA_DEEP.darkened(0.25), int(_cell * 0.3))
	queue_redraw()


## Screen rectangle of a tile, for its accessibility button.
func cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(_origin + Vector2(cell) * _cell, Vector2(_cell, _cell))


## The tile under a point on screen. It may be out of bounds.
func cell_at(pos: Vector2) -> Vector2i:
	return Vector2i(((pos - _origin) / _cell).floor())


## Where the board sits on screen, for overlays such as the banner.
func board_center() -> Vector2:
	return _origin + Vector2(view.board.w, view.board.h) * _cell * 0.5


func busy() -> bool:
	return not _slides.is_empty() or not _fades.is_empty() or not _splashes.is_empty() or _tide_t < TIDE_TIME


## Hops a unit along pts, one tile per step. Returns how long the walk takes.
func walk(u: TideUnit, pts: PackedVector2Array, sfx: String = "") -> float:
	var dur: float = STEP_TIME * (pts.size() - 1)
	var s: Dictionary = _add_slide(u, pts, dur, 0.0, false)
	s["hop"] = true
	s["sfx"] = sfx
	return dur


func shove(u: TideUnit, target: TideUnit, from: Vector2i, res: Dictionary, delay: float) -> void:
	_shove_fx(u, target, from, res, delay)


## A short shake: this unit can't do that.
func bonk(u: TideUnit) -> void:
	_bonk[u] = 0.0
	queue_redraw()


## Fades a unit out where it went under, with a splash.
func drown(u: TideUnit, at: Vector2, delay: float) -> void:
	_fades.append({"unit": u, "pos": at, "t": -delay})
	_splashes.append({"pos": at, "t": -delay, "sfx": "bad" if u.side == TideUnit.PLAYER else "good"})


## The round ended with the tide at from; animates to the board's new level.
func end_round(from: int) -> void:
	_tide_from = from
	if view.board.tide() != from:
		_tide_t = 0.0


## How long to wait before units the tide took start to sink.
func tide_delay() -> float:
	return TIDE_TIME * 0.5 if _tide_t < TIDE_TIME else 0.0


## Drops landing and bonk poses, after the board is swapped for an undo.
func reset_poses() -> void:
	_land.clear()
	_bonk.clear()


## Moves every animation on by delta. Called by the view, once a frame.
func advance(delta: float) -> void:
	_clock += delta
	_tick_poses(delta)
	if busy():
		_step_anims(delta)
	queue_redraw()


func _draw() -> void:
	var grid: Rect2 = Rect2(_origin, Vector2(view.board.w, view.board.h) * _cell)
	draw_style_box(_panel, grid.grow(_cell * 0.2))
	var k: float = _tide_k()
	var lvl: int = view.board.tide()
	var warn: bool = view.board.state == TideBoard.State.PLAYING
	for y: int in view.board.h:
		for x: int in view.board.w:
			var cell: Vector2i = Vector2i(x, y)
			var h: int = view.board.height_at(cell)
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
			elif view.board.is_flooded(cell) and (x + y) % 2 == 0:
				var c: Vector2 = r.get_center()
				var drift: float = 0.0 if Save.reduce_motion() else sin(_clock * 1.3 + x + y) * _cell * 0.03
				draw_arc(c + Vector2(-0.1 * _cell + drift, 0.0), _cell * 0.12, PI * 1.15, PI * 1.85, 6, TideView.FOAM, 3.0)
				draw_arc(c + Vector2(0.14 * _cell - drift, 0.18 * _cell), _cell * 0.1, PI * 1.15, PI * 1.85, 6, TideView.FOAM, 3.0)
			if warn and view.board.floods_next(cell):
				_draw_warning(r)
	var idle: bool = view.is_idle()
	if idle and view.inspected() != null and view.inspected().alive:
		for c: Vector2i in view.inspect_reach():
			var ir: Rect2 = Rect2(_origin + Vector2(c) * _cell, Vector2(_cell, _cell)).grow(-_cell * 0.12)
			draw_rect(ir, Color(TideView.ENEMY_MARK, 0.18))
			draw_rect(ir, Color(TideView.ENEMY_MARK, 0.55), false, maxf(2.0, _cell * 0.025))
		draw_arc(_unit_px(Vector2(view.inspected().cell)), _cell * 0.47, 0.0, TAU, 32, TideView.ENEMY_MARK, _cell * 0.04)
	if idle and view.selected() != null:
		for c: Vector2i in view.reach():
			var rr: Rect2 = Rect2(_origin + Vector2(c) * _cell, Vector2(_cell, _cell)).grow(-_cell * 0.06)
			draw_rect(rr, Color(1, 1, 1, 0.16 + 0.08 * _pulse(2.4)))
			draw_circle(_unit_px(Vector2(c)), _cell * 0.08, Color(1, 1, 1, 0.8))
		draw_arc(_unit_px(Vector2(view.selected().cell)), _cell * 0.47, 0.0, TAU, 32, Color.WHITE, _cell * 0.05)
	_draw_units()
	if idle and view.selected() != null:
		for t: Dictionary in view.targets():
			_draw_target(t)
	if view.pointer_on():
		_draw_pointer()
	for p: Dictionary in _splashes:
		_draw_splash(p)
	if view.phase() == TideView.Phase.OVER and view.board.state == TideBoard.State.LOST:
		_draw_cause()
	if view.banner_time() < TideView.BANNER_TIME:
		_draw_banner()


func _draw_banner() -> void:
	var k: float = view.banner_time() / TideView.BANNER_TIME
	var a: float = clampf(minf(k * 6.0, (1.0 - k) * 4.0), 0.0, 1.0)
	var fd: Font = Ui.display_font()
	var w: float = fd.get_string_size(view.banner(), HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.FONT_TITLE).x + Ui.S4 * 2.0
	var c: Vector2 = board_center()
	var r: Rect2 = Rect2(c - Vector2(w * 0.5, 60), Vector2(w, 120))
	draw_style_box(Ui.box(Color(TideView.SEA_DEEP, 0.9 * a), 60), r)
	draw_string(fd, Vector2(r.position.x + Ui.S4, c.y + 20), view.banner(), HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.FONT_TITLE, Color(TideView.WARN, a))


## Level 1 only: a bobbing marker on the next useful tap, until the first shove.
func _draw_pointer() -> void:
	if not view.is_idle():
		return
	var at: Vector2i = Vector2i(-1, -1)
	if view.selected() == null:
		for u: TideUnit in view.board.side_units(TideUnit.PLAYER):
			if not view.is_finished(u):
				at = u.cell
				break
	elif not view.targets().is_empty():
		at = (view.targets()[0]["unit"] as TideUnit).cell
	elif not view.reach().is_empty():
		var best: float = INF
		for c: Vector2i in view.reach():
			for e: TideUnit in view.board.side_units(TideUnit.ENEMY):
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
	if view.board.alive_count(TideUnit.PLAYER) == 0:
		if view.last_loss().has("pos"):
			var p: Vector2 = _px(view.last_loss()["pos"])
			draw_arc(p, _cell * 0.5, 0.0, TAU, 36, Color(Ui.BAD, a), _cell * 0.07, true)
		return
	for u: TideUnit in view.board.side_units(TideUnit.ENEMY):
		draw_arc(_unit_px(Vector2(u.cell)), _cell * 0.5, 0.0, TAU, 36, Color(Ui.GOLD, a), _cell * 0.06, true)


func _draw_warning(r: Rect2) -> void:
	draw_rect(r.grow(-2.0), TideView.WARN, false, maxf(3.0, _cell * 0.04))
	var amp: float = _cell * 0.05
	var drift: float = 0.0 if Save.reduce_motion() else _clock * 2.0
	for row: int in 2:
		var y: float = r.position.y + r.size.y * (0.38 + row * 0.3)
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in 9:
			var f: float = i / 8.0
			pts.append(Vector2(r.position.x + r.size.x * (0.15 + f * 0.7), y + sin(f * TAU * 1.5 + drift) * amp))
		draw_polyline(pts, Color(TideView.WARN, 0.85), maxf(2.0, _cell * 0.035), true)


func _draw_units() -> void:
	var idx: int = 0
	for u: TideUnit in view.board.units:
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
			if u == view.selected() and view.is_idle():
				lift += _cell * 0.05
		if _bonk.has(u):
			var bk: float = clampf(float(_bonk[u]) / BONK_TIME, 0.0, 1.0)
			var amp: float = 0.03 if Save.reduce_motion() else 0.07
			offset.x = sin(bk * TAU * 3.0) * amp * _cell * (1.0 - bk)
		var dim: bool = u.alive and u.side == view.board.turn and view.phase() != TideView.Phase.OVER and view.is_finished(u)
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
	var col: Color = Color(TideView.PLAYER_COL if mine else TideView.ENEMY_COL, alpha)
	# Player units carry a dark outline, enemy units a light one, so the sides differ in more than hue.
	var ink: Color = Color(TideView.INK if mine else TideView.ENEMY_MARK, alpha)
	var mark: Color = Color(TideView.INK if mine else TideView.ENEMY_MARK, alpha)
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
			draw_colored_polygon(diamond(z, d + o * 1.4), ink)
			draw_colored_polygon(diamond(z, d), col)
			var w: float = r * 0.36
			draw_polyline(PackedVector2Array([z + Vector2(-w, w * 0.4), z + Vector2(0, -w * 0.6), z + Vector2(w, w * 0.4)]), mark, maxf(2.0, _cell * 0.05))
	if not mine and Save.patterns():
		var sw: float = maxf(2.0, _cell * 0.03)
		for i: int in 3:
			var off: float = (i - 1) * r * 0.42
			draw_line(z + Vector2(-r * 0.45 + off, r * 0.45), z + Vector2(r * 0.05 + off, -r * 0.45), Color(TideView.ENEMY_MARK, 0.75 * alpha), sw)
	draw_set_transform(Vector2.ZERO)


static func diamond(c: Vector2, d: float) -> PackedVector2Array:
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
	var dir: Vector2 = Vector2(target.cell - view.selected().cell)
	var last: Vector2i = path[path.size() - 1]
	var land: Vector2 = Vector2(last)
	if not view.board.in_bounds(last):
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
	draw_arc(c, _cell * (0.1 + 0.35 * k), 0.0, TAU, 24, Color(TideView.WARN, 1.0 - k), _cell * 0.04 * (1.0 - k) + 1.0)
	var drops: int = 3 if Save.reduce_motion() else 8
	for i: int in drops:
		var ang: float = i * TAU / drops + 0.4
		var off: Vector2 = Vector2(cos(ang), sin(ang)) * _cell * (0.15 + 0.55 * k) - Vector2(0.0, _cell * 0.5 * k * (1.0 - k))
		draw_circle(c + off, _cell * 0.05 * (1.0 - k), col)


func _add_slide(u: TideUnit, pts: PackedVector2Array, dur: float, delay: float, drown: bool) -> Dictionary:
	var s: Dictionary = {"unit": u, "pts": pts, "dur": maxf(dur, 0.01), "t": -delay, "drown": drown, "sfx": "", "hop": false}
	_slides.append(s)
	return s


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
				sank.emit(s["unit"], pts[pts.size() - 1])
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


func _tide_k() -> float:
	var k: float = clampf(_tide_t / TIDE_TIME, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


func _tile_colour(h: int, lvl: int) -> Color:
	if h == TideBoard.ROCK:
		return TideView.ROCK
	if h <= lvl:
		return TideView.SEA.lerp(TideView.SHALLOW, h * 0.3).lerp(TideView.SEA_DEEP, (lvl - h) * 0.25)
	return TideView.SAND[clampi(h, 1, 3) - 1]


func _edge(h: int, lvl: int) -> float:
	if h == TideBoard.ROCK:
		return _cell * 0.14
	if h <= lvl:
		return 0.0
	return _cell * 0.045 * h


func _edge_now(h: int) -> float:
	return lerpf(_edge(h, _tide_from), _edge(h, view.board.tide()), _tide_k())


func _px(p: Vector2) -> Vector2:
	return _origin + (p + Vector2(0.5, 0.5)) * _cell


func _unit_px(p: Vector2) -> Vector2:
	var cell: Vector2i = Vector2i(p.round())
	return _px(p) - Vector2(0.0, _edge_now(view.board.height_at(cell)) * 0.5)


func _pulse(speed: float = 3.0) -> float:
	if Save.reduce_motion():
		return 0.6
	return 0.5 + 0.5 * sin(_clock * speed)
