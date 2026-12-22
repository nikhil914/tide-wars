class_name BoardStage2D
extends BoardStage
## The flat beach: tiles, tide and units drawn as flat shapes.

var _cell: float = 60.0
var _origin: Vector2 = Vector2.ZERO
var _panel: StyleBoxFlat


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


func _draw() -> void:
	var grid: Rect2 = Rect2(_origin, Vector2(view.board.w, view.board.h) * _cell)
	draw_rect(Rect2(Vector2.ZERO, size), TideView.SEA_DEEP.darkened(0.35))
	draw_style_box(_panel, grid.grow(_cell * 0.2))
	var k: float = _tide_k()
	var lvl: int = view.board.tide()
	var warn: bool = view.board.state == TideBoard.State.PLAYING
	for y: int in view.board.h:
		for x: int in view.board.w:
			var cell: Vector2i = Vector2i(x, y)
			var h: int = shown_height(cell)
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
	if idle:
		for c: Vector2i in view.power_tiles():
			var pr: Rect2 = Rect2(_origin + Vector2(c) * _cell, Vector2(_cell, _cell)).grow(-_cell * 0.1)
			draw_rect(pr, Color(Ui.WARN, 0.16 + 0.1 * _pulse(2.4)))
			draw_rect(pr, Color(Ui.WARN, 0.8), false, maxf(2.0, _cell * 0.03))
	for su: TideUnit in view.board.units:
		if su.alive and view.board.shielded(su):
			draw_arc(_unit_px(Vector2(su.cell)), _cell * 0.5, 0.0, TAU, 32, Ui.WARN, maxf(2.0, _cell * 0.05))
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
			if view.leaps().has(c):
				draw_arc(_unit_px(Vector2(c)), _cell * 0.16, 0.0, TAU, 24, Color(1, 1, 1, 0.85), maxf(2.0, _cell * 0.04))
			else:
				draw_circle(_unit_px(Vector2(c)), _cell * 0.08, Color(1, 1, 1, 0.8))
		draw_arc(_unit_px(Vector2(view.selected().cell)), _cell * 0.47, 0.0, TAU, 32, Color.WHITE, _cell * 0.05)
		for c: Vector2i in view.piles():
			_draw_pile(c)
	_draw_plan()
	_draw_units()
	_draw_plan_losses()
	if idle and view.selected() != null:
		for t: Dictionary in view.targets():
			_draw_target(t)
			for m: Dictionary in t["line"]:
				_draw_target(m)
		for t: TideUnit in view.pulls():
			_draw_pull(t)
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
		var pose: Dictionary = unit_pose(u, idx)
		if not pose["show"]:
			continue
		var ground: Vector2 = _unit_px(pose["pos"]) + Vector2(float(pose["shake"]) * _cell, 0.0)
		_draw_unit(u, ground, pose["alpha"], pose["scale"], pose["dim"], pose["squash"], float(pose["lift"]) * _cell)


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
		TideUnit.Kind.CRAB:
			var body: PackedVector2Array = oval(z, r * 1.3, r * 0.78)
			draw_colored_polygon(oval(z, r * 1.3 + o, r * 0.78 + o), ink)
			draw_colored_polygon(body, col)
			for sx: float in [-1.0, 1.0]:
				draw_circle(z + Vector2(sx * r * 0.42, -r * 0.2), r * 0.15, mark)
		TideUnit.Kind.PELICAN:
			var tri: PackedVector2Array = PackedVector2Array([z + Vector2(0, -r * 1.25), z + Vector2(r * 1.1, r * 0.85), z + Vector2(-r * 1.1, r * 0.85)])
			var tri_out: PackedVector2Array = PackedVector2Array([z + Vector2(0, -r * 1.25 - o * 2.0), z + Vector2(r * 1.1 + o * 1.7, r * 0.85 + o), z + Vector2(-r * 1.1 - o * 1.7, r * 0.85 + o)])
			draw_colored_polygon(tri_out, ink)
			draw_colored_polygon(tri, col)
			draw_rect(Rect2(z + Vector2(-r * 0.4, r * 0.05), Vector2(r * 0.8, r * 0.22)), mark)
		TideUnit.Kind.PUFFER:
			var puff: float = 0.82 if view.board.resting(u) else 1.0
			draw_colored_polygon(spiky(z, r * 1.15 * puff + o, r * 0.85 * puff + o), ink)
			draw_colored_polygon(spiky(z, r * 1.15 * puff, r * 0.85 * puff), col)
			draw_circle(z, r * 0.24 * puff, mark)
		TideUnit.Kind.MUDSKIPPER:
			var st: Vector2 = z + Vector2(0, r * 0.1)
			draw_colored_polygon(star(st, r * 1.3 + o * 1.8, r * 0.62 + o), ink)
			draw_colored_polygon(star(st, r * 1.3, r * 0.62), col)
			draw_circle(st, r * 0.22, mark)
		TideUnit.Kind.WALRUS:
			var big: float = r * 1.18
			draw_circle(z, big + o, ink)
			draw_circle(z, big, col)
			var tw: float = maxf(2.0, _cell * 0.05)
			for sx: float in [-1.0, 1.0]:
				draw_line(z + Vector2(sx * r * 0.3, r * 0.15), z + Vector2(sx * r * 0.36, r * 0.85), Color(TideView.TUSK, alpha), tw * 1.4)
			draw_circle(z + Vector2(0, -r * 0.1), r * 0.2, mark)
	if u.kind == TideUnit.Kind.PELICAN:
		for i: int in u.piles:
			draw_circle(z + Vector2((i - 1) * r * 0.5, r * 1.35), r * 0.14, Color(TideView.SAND[2], alpha))
	if not mine and Save.patterns():
		var sw: float = maxf(2.0, _cell * 0.03)
		for i: int in 3:
			var off: float = (i - 1) * r * 0.42
			draw_line(z + Vector2(-r * 0.45 + off, r * 0.45), z + Vector2(r * 0.05 + off, -r * 0.45), Color(TideView.ENEMY_MARK, 0.75 * alpha), sw)
	draw_set_transform(Vector2.ZERO)


static func oval(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 20:
		var a: float = i * TAU / 20.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


## A ball with eight spikes, for the Puffer.
static func spiky(c: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 16:
		var a: float = i * TAU / 16.0 - PI * 0.5
		pts.append(c + Vector2(cos(a), sin(a)) * (outer if i % 2 == 0 else inner))
	return pts


## A five-pointed star, for the Mudskipper.
static func star(c: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 10:
		var a: float = i * TAU / 10.0 - PI * 0.5
		pts.append(c + Vector2(cos(a), sin(a)) * (outer if i % 2 == 0 else inner))
	return pts


static func diamond(c: Vector2, d: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)])


## The rival's walks, shoves and powers, under the units.
func _draw_plan() -> void:
	var plan: Dictionary = view.plan()
	if plan.is_empty():
		return
	for s: Dictionary in plan["steps"]:
		var route: Array[Vector2i] = s["route"]
		for i: int in range(1, route.size()):
			_draw_plan_arrow(Vector2(route[i - 1]), Vector2(route[i]), plan_tint(TideView.PLAN_COL), i == route.size() - 1)
		if s["power"] == "pile":
			draw_rect(Rect2(_origin + Vector2(s["tile"]) * _cell, Vector2(_cell, _cell)).grow(-_cell * 0.14), plan_tint(TideView.PLAN_COL), false, _cell * 0.05)
		elif s["power"] == "burst":
			draw_arc(_unit_px(Vector2(route.back())), _cell * 0.44, 0.0, TAU, 32, plan_tint(TideView.PLAN_HIT_COL), _cell * 0.05)
		for h: Dictionary in s["hits"]:
			var line: PackedVector2Array = plan_hit_line(h, route.back())
			_draw_plan_arrow(line[0], line[1], plan_tint(Ui.BAD if h["drowned"] else TideView.PLAN_HIT_COL), true)


func _draw_plan_losses() -> void:
	for l: Dictionary in plan_losses():
		draw_arc(_unit_px(Vector2(l["cell"])), _cell * (0.46 + 0.03 * _pulse(4.0)), 0.0, TAU, 32, plan_tint(l["color"]), _cell * 0.06)


func _draw_plan_arrow(from: Vector2, to: Vector2, col: Color, head: bool) -> void:
	var a: Vector2 = _unit_px(from)
	var b: Vector2 = _unit_px(to)
	if a.distance_to(b) < 1.0:
		return
	var dir: Vector2 = (b - a).normalized()
	var tip: float = _cell * 0.24
	draw_line(a, b - dir * tip * 0.8 if head else b, col, _cell * 0.09)
	if head:
		var side: Vector2 = Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([b, b - dir * tip + side * tip * 0.75, b - dir * tip - side * tip * 0.75]), col)


func _draw_target(t: Dictionary) -> void:
	var target: TideUnit = t["unit"]
	var path: Array[Vector2i] = t["path"]
	var drown: bool = t["drowned"]
	var col: Color = Ui.BAD if drown else Ui.GOLD
	var a: Vector2 = _unit_px(Vector2(target.cell))
	draw_arc(a, _cell * (0.46 + 0.03 * _pulse(4.0)), 0.0, TAU, 32, col, _cell * 0.05)
	if path.is_empty():
		return
	var dir: Vector2 = Vector2(target.cell - view.selected().cell).normalized()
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


## A unit the selected Crab can pull: a ring, and an arrow back toward the Crab.
func _draw_pull(t: TideUnit) -> void:
	var col: Color = TideView.PULL_COL
	var a: Vector2 = _unit_px(Vector2(t.cell))
	draw_arc(a, _cell * (0.46 + 0.03 * _pulse(4.0)), 0.0, TAU, 32, col, _cell * 0.05)
	var dir: Vector2 = Vector2(view.selected().cell - t.cell)
	var b: Vector2 = a + dir * _cell * 0.62
	var side: Vector2 = Vector2(-dir.y, dir.x)
	var head: float = _cell * 0.2
	draw_line(a + dir * _cell * 0.3, b - dir * head * 0.8, col, _cell * 0.06)
	draw_colored_polygon(PackedVector2Array([b, b - dir * head + side * head * 0.75, b - dir * head - side * head * 0.75]), col)


## A tile the selected Pelican can pile sand on.
func _draw_pile(c: Vector2i) -> void:
	var r: Rect2 = Rect2(_origin + Vector2(c) * _cell, Vector2(_cell, _cell)).grow(-_cell * 0.08)
	draw_rect(r, Color(TideView.PILE_COL, 0.22 + 0.12 * _pulse(2.4)))
	draw_rect(r, TideView.PILE_COL, false, maxf(2.0, _cell * 0.04))
	var m: Vector2 = r.get_center()
	var hw: float = _cell * 0.16
	draw_colored_polygon(PackedVector2Array([m + Vector2(0, -hw * 1.4), m + Vector2(hw, 0), m + Vector2(-hw, 0)]), TideView.PILE_COL)
	draw_rect(Rect2(m + Vector2(-hw * 0.35, 0), Vector2(hw * 0.7, hw)), TideView.PILE_COL)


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
	return _px(p) - Vector2(0.0, _edge_now(shown_height(cell)) * 0.5)
