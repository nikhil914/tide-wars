class_name BoardStage
extends Control
## The beach as TideView sees it: where tiles are on screen, and the motion of units,
## splashes and the tide. BoardStage2D and BoardStage3D draw it.
##
## The match screen owns the rules, input, undo and HUD. It tells the stage what happened
## (walk, shove, bonk, drown, tide change) and asks it where tiles are on screen and
## whether anything is still moving. Everything a stage draws, it reads from the view.

## A shoved unit has finished sliding into the sea.
signal sank(unit: TideUnit, at: Vector2)
## A pile of sand has just landed on cell.
signal piled(cell: Vector2i)

const STEP_TIME: float = 0.13
const BUMP_TIME: float = 0.18
const TIDE_TIME: float = 0.8
const FADE_TIME: float = 0.5
const SPLASH_TIME: float = 0.6
const LAND_TIME: float = 0.22
const BONK_TIME: float = 0.24
const HOP: float = 0.14
const PULL_TIME: float = 0.26
const BURST_TIME: float = 0.32
const LEAP_TIME: float = 0.4
## How high a Mudskipper leap arcs, in tile widths.
const LEAP_HOP: float = 0.55

var view: TideView
var _slides: Array[Dictionary] = []
var _fades: Array[Dictionary] = []
var _splashes: Array[Dictionary] = []
var _tide_from: int = 0
var _tide_t: float = TIDE_TIME
var _land: Dictionary = {}
var _bonk: Dictionary = {}
var _clock: float = 0.0
## Sand a Pelican is piling: {"cell", "t"}. The tile shows its old height until t reaches 0.
var _piling: Array[Dictionary] = []


func _init(p_view: TideView) -> void:
	view = p_view
	_tide_from = view.board.tide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Drawn before the match screen, so the HUD and its glow stay on top.
	show_behind_parent = true
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Fits the board into area, the part of the screen between the HUD and the buttons.
func layout(_area: Rect2) -> void:
	pass


## Screen rectangle over a tile, for its accessibility button.
func cell_rect(_cell_pos: Vector2i) -> Rect2:
	return Rect2()


## The tile under a point on screen. It may be out of bounds.
func cell_at(_pos: Vector2) -> Vector2i:
	return Vector2i(-1, -1)


## The middle of the board on screen, for overlays such as the tide banner.
func board_center() -> Vector2:
	return Vector2.ZERO


func busy() -> bool:
	return not _slides.is_empty() or not _fades.is_empty() or not _splashes.is_empty() or _tide_t < TIDE_TIME or not _piling.is_empty()


## Hops a unit along pts, one tile per step. A two-tile jump is a Mudskipper's leap.
## Returns how long the walk takes.
func walk(u: TideUnit, pts: PackedVector2Array, sfx: String = "") -> float:
	var leap: bool = pts.size() == 2 and pts[0].distance_to(pts[1]) > 1.5
	var dur: float = LEAP_TIME if leap else STEP_TIME * (pts.size() - 1)
	var s: Dictionary = _add_slide(u, pts, dur, 0.0, false)
	s["hop"] = true
	s["sfx"] = "leap" if leap else sfx
	if leap:
		s["act"] = "leap"
		s["dir"] = (pts[1] - pts[0]).normalized()
	return dur


func shove(u: TideUnit, target: TideUnit, from: Vector2i, res: Dictionary, delay: float) -> void:
	_shove_fx(u, target, from, res, delay)


## A Crab steps back and drags target into the tile it left. res comes from TideBoard.pull.
func pull(u: TideUnit, target: TideUnit, res: Dictionary, delay: float) -> void:
	var crab: Dictionary = _add_slide(u, PackedVector2Array([Vector2(res["crab_from"]), Vector2(res["crab_to"])]), PULL_TIME, delay, false)
	crab["act"] = "pull"
	crab["sfx"] = "pull"
	crab["dir"] = Vector2(res["from"] - res["crab_from"])
	var dragged: Dictionary = _add_slide(target, PackedVector2Array([Vector2(res["from"]), Vector2(res["to"])]), PULL_TIME, delay + 0.04, false)
	dragged["act"] = "pulled"
	dragged["dir"] = Vector2(res["to"] - res["from"])


## A Pelican scoops sand onto cell, which rises one step as the scoop lands.
func pile(u: TideUnit, cell: Vector2i, delay: float) -> void:
	var at: Vector2 = Vector2(u.cell)
	var dir: Vector2 = Vector2(cell - u.cell)
	var scoop: Dictionary = _add_slide(u, PackedVector2Array([at, at + dir * 0.25, at]), BUMP_TIME * 1.4, delay, false)
	scoop["act"] = "pile"
	scoop["sfx"] = "pile"
	scoop["dir"] = dir
	_piling.append({"cell": cell, "t": -delay - BUMP_TIME * 0.7})


## A tile raised by Sandbag, with no unit scooping the sand.
func raise(cell: Vector2i, delay: float) -> void:
	_piling.append({"cell": cell, "t": -delay})


## A unit dragged along the sand by Riptide.
func drag(u: TideUnit, from: Vector2i, path: Array[Vector2i], drowned: bool, delay: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array([Vector2(from)])
	for c: Vector2i in path:
		pts.append(Vector2(c))
	var s: Dictionary = _add_slide(u, pts, STEP_TIME * 1.6 * path.size(), delay, drowned)
	s["act"] = "shoved"
	s["dir"] = Vector2(path[0] - from)
	s["sfx"] = "tide"


## A Puffer puffs up and shoves every unit next to it. hits come from TideBoard.burst.
func burst(u: TideUnit, hits: Array[Dictionary], delay: float) -> void:
	var at: Vector2 = Vector2(u.cell)
	var puff: Dictionary = _add_slide(u, PackedVector2Array([at, at]), BURST_TIME, delay, false)
	puff["act"] = "burst"
	puff["sfx"] = "burst"
	for h: Dictionary in hits:
		var target: TideUnit = h["unit"]
		var start: Vector2 = Vector2(h["from"])
		var dir: Vector2 = (start - at).normalized()
		var path: Array[Vector2i] = h["path"]
		var hit: Dictionary
		var when: float = delay + BURST_TIME * 0.45
		if path.is_empty():
			hit = _add_slide(target, PackedVector2Array([start, start + dir * 0.12, start]), BUMP_TIME, when, false)
		else:
			var pts: PackedVector2Array = PackedVector2Array([start])
			for c: Vector2i in path:
				pts.append(Vector2(c))
			hit = _add_slide(target, pts, STEP_TIME * 1.4 * path.size(), when, h["drowned"])
		hit["act"] = "shoved"
		hit["dir"] = dir


## Tile height as drawn: a tile still waiting for its pile of sand shows one step lower.
func shown_height(c: Vector2i) -> int:
	var h: int = view.board.height_at(c)
	for p: Dictionary in _piling:
		if p["cell"] == c and float(p["t"]) < 0.0:
			h -= 1
	return h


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
	_piling.clear()


## Moves every animation on by delta. Called by the view, once a frame.
func advance(delta: float) -> void:
	_clock += delta
	_tick_poses(delta)
	if busy():
		_step_anims(delta)
	queue_redraw()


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


func _add_slide(u: TideUnit, pts: PackedVector2Array, dur: float, delay: float, drown: bool) -> Dictionary:
	var s: Dictionary = {"unit": u, "pts": pts, "dur": maxf(dur, 0.01), "t": -delay, "drown": drown, "sfx": "", "hop": false, "act": ""}
	_slides.append(s)
	return s


func _shove_fx(u: TideUnit, target: TideUnit, from: Vector2i, res: Dictionary, delay: float) -> void:
	var dir: Vector2 = Vector2(from - u.cell)
	var at: Vector2 = Vector2(u.cell)
	var lunge: Dictionary = _add_slide(u, PackedVector2Array([at, at + dir * 0.3, at]), BUMP_TIME, delay, false)
	lunge["sfx"] = "shove"
	lunge["act"] = "shove"
	var path: Array[Vector2i] = res["path"]
	var drown: bool = res["drowned"]
	var start: Vector2 = Vector2(from)
	var hit: Dictionary
	if path.is_empty():
		hit = _add_slide(target, PackedVector2Array([start, start + dir * 0.12, start]), BUMP_TIME, delay + BUMP_TIME * 0.5, false)
	else:
		var pts: PackedVector2Array = PackedVector2Array([start])
		for c: Vector2i in path:
			pts.append(Vector2(c))
		hit = _add_slide(target, pts, STEP_TIME * 1.4 * path.size(), delay + BUMP_TIME * 0.5, drown)
	hit["act"] = "shoved"
	hit["dir"] = dir
	# A Walrus shove carries the whole line along, the far end a moment later.
	var line: Array = res.get("line", [])
	if u.kind == TideUnit.Kind.WALRUS:
		lunge["act"] = "slam"
		lunge["sfx"] = "slam"
	for n: int in line.size():
		var m: Dictionary = line[n]
		var mp: Array[Vector2i] = m["path"]
		var ms: Vector2 = Vector2(m["from"])
		var when: float = delay + BUMP_TIME * 0.5 + 0.05 * (n + 1)
		var mh: Dictionary
		if mp.is_empty():
			mh = _add_slide(m["unit"], PackedVector2Array([ms, ms + dir * 0.12, ms]), BUMP_TIME, when, false)
		else:
			mh = _add_slide(m["unit"], PackedVector2Array([ms, Vector2(mp[0])]), STEP_TIME * 1.4, when, m["drowned"])
		mh["act"] = "shoved"
		mh["dir"] = dir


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
	for i: int in range(_piling.size() - 1, -1, -1):
		var pl: Dictionary = _piling[i]
		var was: float = float(pl["t"])
		pl["t"] = was + delta
		if was < 0.0 and float(pl["t"]) >= 0.0:
			piled.emit(pl["cell"])
		if float(pl["t"]) >= LAND_TIME:
			_piling.remove_at(i)


func _tide_k() -> float:
	var k: float = clampf(_tide_t / TIDE_TIME, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


func _pulse(speed: float = 3.0) -> float:
	if Save.reduce_motion():
		return 0.6
	return 0.5 + 0.5 * sin(_clock * speed)



## Plan marks step back while the player is aiming a unit, so its own marks stand out.
func plan_tint(col: Color) -> Color:
	return Color(col, 0.45 if view.selected() != null else 0.95)


## Where the arrow for a planned shove or pull starts and ends, in tiles. A shove that can't
## move its target gets a short nudge, and one off the board stops just past the edge.
func plan_hit_line(h: Dictionary, by: Vector2i) -> PackedVector2Array:
	var from: Vector2 = Vector2(h["from"])
	var to: Vector2 = Vector2(h["to"])
	if h["from"] == h["to"]:
		to = from + Vector2(h["from"] - by).normalized() * 0.4
	elif not view.board.in_bounds(h["to"]):
		to -= (to - from).normalized() * 0.4
	return PackedVector2Array([from, to])


## Units the plan would cost either side, ringed where they stand now: [{"cell", "color"}].
func plan_losses() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in view.plan().get("lost", []):
		var u: TideUnit = view.board.units[i]
		out.append({"cell": u.cell, "color": Ui.BAD if u.side == TideUnit.PLAYER else Ui.GOLD})
	return out


## How unit u looks this frame. "pos" is in tiles; "lift" and "shake" are in tile widths.
## "show" is false once a unit has gone and finished fading.
func unit_pose(u: TideUnit, idx: int) -> Dictionary:
	var pose: Dictionary = {"show": true, "pos": Vector2(u.cell), "alpha": 1.0, "scale": 1.0, "lift": 0.0, "squash": Vector2.ONE, "shake": 0.0, "dim": false}
	var s: Dictionary = _slide_of(u)
	if not s.is_empty():
		pose["pos"] = _slide_pos(s)
		if s["hop"] and not Save.reduce_motion():
			var pts: PackedVector2Array = s["pts"]
			var k: float = clampf(float(s["t"]) / float(s["dur"]), 0.0, 1.0) * (pts.size() - 1)
			pose["lift"] = sin(minf(k, 0.999) * PI) * LEAP_HOP if s["act"] == "leap" else sin(fmod(k, 1.0) * PI) * HOP
			pose["squash"] = Vector2(0.94, 1.07)
	else:
		var f: Dictionary = _fade_of(u)
		if not f.is_empty():
			var fk: float = clampf(float(f["t"]) / FADE_TIME, 0.0, 1.0)
			pose["pos"] = f["pos"]
			pose["alpha"] = 1.0 - fk
			pose["scale"] = 1.0 - fk * 0.5
		elif not u.alive:
			pose["show"] = false
			return pose
	if not Save.reduce_motion():
		if _land.has(u):
			var lk: float = clampf(float(_land[u]) / LAND_TIME, 0.0, 1.0)
			var amt: float = sin(lk * PI) * 0.16
			pose["squash"] = Vector2(1.0 + amt, 1.0 - amt)
		elif s.is_empty() and u.alive:
			var br: float = sin(_clock * 2.4 + idx * 1.7) * 0.022
			pose["squash"] = Vector2(1.0 - br * 0.5, 1.0 + br)
		if u == view.selected() and view.is_idle():
			pose["lift"] = float(pose["lift"]) + 0.05
	if _bonk.has(u):
		var bk: float = clampf(float(_bonk[u]) / BONK_TIME, 0.0, 1.0)
		var amp: float = 0.03 if Save.reduce_motion() else 0.07
		pose["shake"] = sin(bk * TAU * 3.0) * amp * (1.0 - bk)
	pose["dim"] = u.alive and u.side == view.board.turn and view.phase() != TideView.Phase.OVER and view.is_finished(u)
	return pose
