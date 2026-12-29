class_name TideBoard
extends RefCounted
## Grid of sand heights, the units on it and the tide. All game rules live here.
##
## A tile is under water when its height is at or below the tide. Height 0 is open sea.
## Anything pushed off the edge of the board lands in the sea.

enum State { PLAYING, WON, LOST }

const ROCK: int = 9
const MAX_CLIMB: int = 1
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

var w: int
var h: int
var heights: PackedInt32Array
var units: Array[TideUnit] = []
## Tide height for each round, repeating.
var schedule: Array[int] = [0]
var round_no: int = 1
var max_rounds: int = 12
var turn: int = TideUnit.PLAYER
var state: State = State.PLAYING
var _start_count: Array[int] = [0, 0]
## Extra tide height by round, from Surge and Ebb.
var tide_mods: Dictionary = {}
## Tide power charges left this beach, by power name.
var charges: Dictionary = {}
## Enemies each player kind sent into the sea, as {kind: count}. Feeds TideRanks.
var credit: Dictionary = {}


func _init(p_w: int, p_h: int) -> void:
	w = p_w
	h = p_h
	heights = PackedInt32Array()
	heights.resize(w * h)


func add(u: TideUnit) -> TideUnit:
	units.append(u)
	_start_count[u.side] += 1
	return u


func set_height(cell: Vector2i, value: int) -> void:
	heights[cell.y * w + cell.x] = value


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < w and cell.y < h


func height_at(cell: Vector2i) -> int:
	return heights[cell.y * w + cell.x] if in_bounds(cell) else -1


func is_rock(cell: Vector2i) -> bool:
	return height_at(cell) == ROCK


func tide() -> int:
	return tide_on(round_no)


func tide_on(r: int) -> int:
	return clampi(schedule[(r - 1) % schedule.size()] + int(tide_mods.get(r, 0)), 0, 3)


func is_flooded(cell: Vector2i, level: int = -1) -> bool:
	if level < 0:
		level = tide()
	if not in_bounds(cell):
		return true
	var height: int = height_at(cell)
	return height != ROCK and height <= level


## Dry now but under water once the next round starts.
func floods_next(cell: Vector2i) -> bool:
	return not is_flooded(cell) and is_flooded(cell, tide_on(round_no + 1))


## Rounds until the tide next changes height, or 0 if it never does.
func rounds_to_change() -> int:
	for k: int in range(1, schedule.size() + 1):
		if tide_on(round_no + k) != tide():
			return k
	return 0


func unit_at(cell: Vector2i) -> TideUnit:
	for u: TideUnit in units:
		if u.alive and u.cell == cell:
			return u
	return null


func alive_count(side: int) -> int:
	var n: int = 0
	for u: TideUnit in units:
		if u.alive and u.side == side:
			n += 1
	return n


func side_units(side: int) -> Array[TideUnit]:
	var out: Array[TideUnit] = []
	for u: TideUnit in units:
		if u.alive and u.side == side:
			out.append(u)
	return out


func can_step(from: Vector2i, to: Vector2i) -> bool:
	if not in_bounds(to) or is_rock(to) or is_flooded(to) or unit_at(to) != null:
		return false
	return height_at(to) - height_at(from) <= MAX_CLIMB


## Tiles the unit can walk to this turn, not counting where it stands.
## A Mudskipper's leaps are included.
func reachable(u: TideUnit) -> Array[Vector2i]:
	var out: Array[Vector2i] = _walkable(u)
	for c: Vector2i in leap_tiles(u):
		if not out.has(c):
			out.append(c)
	return out


func _walkable(u: TideUnit) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not u.alive or u.moved or u.acted:
		return out
	var dist: Dictionary = {u.cell: 0}
	var queue: Array[Vector2i] = [u.cell]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		var d: int = dist[c]
		if d >= u.move_range():
			continue
		for dir: Vector2i in DIRS:
			var n: Vector2i = c + dir
			if dist.has(n) or not can_step(c, n):
				continue
			dist[n] = d + 1
			queue.append(n)
			out.append(n)
	return out


## Tiles a Mudskipper can jump to instead of walking: exactly two tiles in a straight line,
## over anything, onto dry empty sand at any height.
func leap_tiles(u: TideUnit) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not u.alive or u.moved or u.acted or u.kind != TideUnit.Kind.MUDSKIPPER:
		return out
	for dir: Vector2i in DIRS:
		var land: Vector2i = u.cell + dir * 2
		if in_bounds(land) and not is_rock(land) and not is_flooded(land) and unit_at(land) == null:
			out.append(land)
	return out


## True if moving u to cell takes a leap because it can't walk there.
func is_leap(u: TideUnit, cell: Vector2i) -> bool:
	return leap_tiles(u).has(cell) and not _walkable(u).has(cell)


## Tiles u passes through to reach to, ending there, so a walk goes around rocks. Just to
## for a leap, and empty when u stays put.
func route(u: TideUnit, to: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if to == u.cell:
		return out
	var allowed: Array[Vector2i] = reachable(u)
	var prev: Dictionary = {u.cell: u.cell}
	var queue: Array[Vector2i] = [u.cell]
	while not queue.is_empty() and not prev.has(to):
		var c: Vector2i = queue.pop_front()
		for dir: Vector2i in DIRS:
			var n: Vector2i = c + dir
			if not prev.has(n) and allowed.has(n) and can_step(c, n):
				prev[n] = c
				queue.append(n)
	if not prev.has(to):
		out.append(to)
		return out
	var at: Vector2i = to
	while at != u.cell:
		out.push_front(at)
		at = prev[at]
	return out


func move(u: TideUnit, to: Vector2i) -> bool:
	if u.side != turn or state != State.PLAYING or not reachable(u).has(to):
		return false
	u.cell = to
	u.moved = true
	return true


## Units standing next to u that it can shove this turn. Crabs and Pelicans don't shove.
func push_targets(u: TideUnit) -> Array[TideUnit]:
	var out: Array[TideUnit] = []
	if not u.alive or u.acted or u.force() == 0:
		return out
	for dir: Vector2i in DIRS:
		var t: TideUnit = unit_at(u.cell + dir)
		if t != null:
			out.append(t)
	return out


## Where a shove would send target, without changing anything.
## Returns {"path": tiles passed through, "drowned": bool, "line": [...]}. line lists the
## units behind the target that a Walrus shoves along with it, each as
## {"unit", "from", "path", "drowned"}; it is empty for everyone else.
func preview_push(pusher: TideUnit, target: TideUnit) -> Dictionary:
	var dir: Vector2i = target.cell - pusher.cell
	if pusher.kind == TideUnit.Kind.WALRUS:
		return _preview_line(target, dir)
	var steps: int = 0 if shielded(target) else mini(pusher.force(), target.max_slide())
	var path: Array[Vector2i] = []
	var at: Vector2i = target.cell
	for i: int in steps:
		var next: Vector2i = at + dir
		if not in_bounds(next):
			path.append(next)
			return {"path": path, "drowned": true, "line": []}
		if is_rock(next) or unit_at(next) != null or height_at(next) - height_at(at) > MAX_CLIMB:
			break
		at = next
		path.append(at)
		if is_flooded(at):
			return {"path": path, "drowned": true, "line": []}
	return {"path": path, "drowned": false, "line": []}


## A Walrus shoves the target and every unit lined up behind it one tile. A rock or a climb
## too steep for any of them stops the whole line; the one at the front can go off the edge.
func _preview_line(target: TideUnit, dir: Vector2i) -> Dictionary:
	var chain: Array[TideUnit] = [target]
	var at: Vector2i = target.cell + dir
	while in_bounds(at) and unit_at(at) != null:
		chain.append(unit_at(at))
		at += dir
	var blocked: bool = in_bounds(at) and (is_rock(at) or height_at(at) - height_at(at - dir) > MAX_CLIMB)
	for i: int in chain.size() - 1:
		if height_at(chain[i + 1].cell) - height_at(chain[i].cell) > MAX_CLIMB:
			blocked = true
	for t: TideUnit in chain:
		if shielded(t):
			blocked = true
	var moves: Array[Dictionary] = []
	for t: TideUnit in chain:
		var path: Array[Vector2i] = []
		var drowned: bool = false
		if not blocked:
			var to: Vector2i = t.cell + dir
			path.append(to)
			drowned = not in_bounds(to) or is_flooded(to)
		moves.append({"unit": t, "from": t.cell, "path": path, "drowned": drowned})
	var head: Dictionary = moves.pop_front()
	return {"path": head["path"], "drowned": head["drowned"], "line": moves}


func push(pusher: TideUnit, target: TideUnit) -> Dictionary:
	if pusher.side != turn or state != State.PLAYING or not push_targets(pusher).has(target):
		return {}
	var result: Dictionary = preview_push(pusher, target)
	var line: Array = result["line"]
	for i: int in range(line.size() - 1, -1, -1):
		var m: Dictionary = line[i]
		var mt: TideUnit = m["unit"]
		var mp: Array[Vector2i] = m["path"]
		if not mp.is_empty():
			mt.cell = mp.back()
		if m["drowned"]:
			mt.alive = false
			_credit(pusher, mt)
	var path: Array[Vector2i] = result["path"]
	if not path.is_empty():
		target.cell = path.back()
	if result["drowned"]:
		target.alive = false
		_credit(pusher, target)
	pusher.moved = true
	pusher.acted = true
	_check_state()
	return result


## Units next to a Crab that it can pull this turn, friend or foe. The Crab steps back one
## tile and drags the unit into the tile it left, so the tile behind the Crab must be one it
## could walk onto, and the drag can't haul a unit up more than one step.
func pull_targets(u: TideUnit) -> Array[TideUnit]:
	var out: Array[TideUnit] = []
	if not u.alive or u.acted or u.kind != TideUnit.Kind.CRAB:
		return out
	for dir: Vector2i in DIRS:
		var t: TideUnit = unit_at(u.cell + dir)
		if t != null and can_step(u.cell, u.cell - dir) and height_at(u.cell) - height_at(t.cell) <= MAX_CLIMB:
			out.append(t)
	return out


## Returns {"crab_from", "crab_to", "from", "to"}, or {} if the pull isn't allowed.
func pull(u: TideUnit, target: TideUnit) -> Dictionary:
	if u.side != turn or state != State.PLAYING or not pull_targets(u).has(target):
		return {}
	var from: Vector2i = u.cell
	var back: Vector2i = from - (target.cell - from)
	var result: Dictionary = {"crab_from": from, "crab_to": back, "from": target.cell, "to": from}
	u.cell = back
	target.cell = from
	u.moved = true
	u.acted = true
	_check_state()
	return result


## Tiles next to a Pelican that it can raise by one step: sea or sand below the top, never rock.
## A unit standing there is lifted with it.
func pile_tiles(u: TideUnit) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not u.alive or u.acted or u.kind != TideUnit.Kind.PELICAN or u.piles <= 0:
		return out
	for dir: Vector2i in DIRS:
		var c: Vector2i = u.cell + dir
		if in_bounds(c) and not is_rock(c) and height_at(c) < 3:
			out.append(c)
	return out


func pile(u: TideUnit, cell: Vector2i) -> bool:
	if u.side != turn or state != State.PLAYING or not pile_tiles(u).has(cell):
		return false
	set_height(cell, height_at(cell) + 1)
	u.piles -= 1
	u.moved = true
	u.acted = true
	_check_state()
	return true


## True if a Puffer can burst now: it has a neighbour and didn't burst last round.
func can_burst(u: TideUnit) -> bool:
	if not u.alive or u.acted or u.kind != TideUnit.Kind.PUFFER or resting(u):
		return false
	for dir: Vector2i in DIRS:
		if unit_at(u.cell + dir) != null:
			return true
	return false


## A Puffer that burst this round or last is still deflated.
func resting(u: TideUnit) -> bool:
	var rest: int = 0 if u.perk_count("quick") > 0 else 1
	return u.kind == TideUnit.Kind.PUFFER and round_no <= u.burst_round + rest


## Every unit next to the Puffer, friend or foe, is shoved one tile straight away.
## Returns one {"unit", "from", "path", "drowned"} per unit hit, or [] if it can't burst.
func burst(u: TideUnit) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if u.side != turn or state != State.PLAYING or not can_burst(u):
		return out
	var hit: Array[TideUnit] = []
	for dir: Vector2i in DIRS:
		var t: TideUnit = unit_at(u.cell + dir)
		if t != null:
			hit.append(t)
	for t: TideUnit in hit:
		var res: Dictionary = preview_push(u, t)
		var path: Array[Vector2i] = res["path"]
		out.append({"unit": t, "from": t.cell, "path": path, "drowned": res["drowned"]})
		if not path.is_empty():
			t.cell = path.back()
		if res["drowned"]:
			t.alive = false
			_credit(u, t)
	u.burst_round = round_no
	u.moved = true
	u.acted = true
	_check_state()
	return out


## Hands the turn over. After the enemy moves the round ends and the tide changes.
## Returns the units the tide took.
func end_turn() -> Array[TideUnit]:
	var drowned: Array[TideUnit] = []
	if state != State.PLAYING:
		return drowned
	if turn == TideUnit.PLAYER:
		turn = TideUnit.ENEMY
	else:
		round_no += 1
		for u: TideUnit in units:
			if u.alive and is_flooded(u.cell):
				u.alive = false
				drowned.append(u)
		turn = TideUnit.PLAYER
	for u: TideUnit in units:
		if u.side == turn:
			u.moved = false
			u.acted = false
	_check_state()
	if state == State.PLAYING and round_no > max_rounds:
		state = State.LOST
	return drowned


func rounds_left() -> int:
	return max_rounds - round_no + 1


func lost_count(side: int) -> int:
	return _start_count[side] - alive_count(side)


func stars() -> int:
	if state != State.WON:
		return 0
	return clampi(3 - lost_count(TideUnit.PLAYER), 1, 3)


func start_count(side: int) -> int:
	return _start_count[side]


## The match as plain values for the save file. Only taken on the player's turn.
func to_dict() -> Dictionary:
	var unit_rows: Array = []
	for u: TideUnit in units:
		unit_rows.append([int(u.kind), u.side, u.cell.x, u.cell.y, int(u.alive), int(u.moved),
			int(u.acted), u.piles, u.burst_round, u.shield_round, u.rank])
	return {
		"w": w, "h": h, "heights": Array(heights), "units": unit_rows, "schedule": Array(schedule),
		"round": round_no, "rounds": max_rounds, "start": Array(_start_count),
		"mods": _pairs(tide_mods), "charges": charges.duplicate(), "credit": _pairs(credit),
	}


## The board to_dict described, or null if the saved values don't make a playable one.
static func from_dict(d: Dictionary) -> TideBoard:
	for key: String in ["w", "h", "round", "rounds"]:
		if not (d.get(key) is float or d.get(key) is int) or int(d[key]) < 1:
			return null
	for key: String in ["heights", "units", "schedule", "start", "mods", "credit"]:
		if not (d.get(key) is Array):
			return null
	var b: TideBoard = TideBoard.new(int(d["w"]), int(d["h"]))
	var saved: Array = d["heights"]
	if saved.size() != b.w * b.h or (d["start"] as Array).size() != 2 or (d["schedule"] as Array).is_empty() or not (d.get("charges") is Dictionary):
		return null
	for i: int in saved.size():
		b.heights[i] = int(saved[i])
	for row: Variant in d["units"]:
		if not (row is Array) or (row as Array).size() != 11 or not TideUnit.NAMES.has(int(row[0])):
			return null
		var u: TideUnit = TideUnit.new(int(row[0]) as TideUnit.Kind, clampi(int(row[1]), 0, 1), Vector2i(int(row[2]), int(row[3])))
		u.alive = int(row[4]) == 1
		u.moved = int(row[5]) == 1
		u.acted = int(row[6]) == 1
		u.piles = int(row[7])
		u.burst_round = int(row[8])
		u.shield_round = int(row[9])
		u.rank = clampi(int(row[10]), 1, TideRanks.MAX_RANK)
		b.units.append(u)
	b.schedule.clear()
	for t: Variant in d["schedule"]:
		b.schedule.append(int(t))
	b.round_no = int(d["round"])
	b.max_rounds = int(d["rounds"])
	for side: int in 2:
		b._start_count[side] = int(d["start"][side])
	b.tide_mods = _from_pairs(d["mods"])
	b.credit = _from_pairs(d["credit"])
	for p: Variant in d["charges"]:
		b.charges[str(p)] = int(d["charges"][p])
	if b.alive_count(TideUnit.PLAYER) == 0 or b.alive_count(TideUnit.ENEMY) == 0 or b.round_no > b.max_rounds:
		return null
	return b


## JSON turns number keys into text, so number-keyed dictionaries are saved as pairs.
static func _pairs(d: Dictionary) -> Array:
	var out: Array = []
	for k: Variant in d:
		out.append([int(k), int(d[k])])
	return out


static func _from_pairs(rows: Array) -> Dictionary:
	var out: Dictionary = {}
	for row: Variant in rows:
		if row is Array and (row as Array).size() == 2:
			out[int(row[0])] = int(row[1])
	return out


func copy() -> TideBoard:
	var b: TideBoard = TideBoard.new(w, h)
	b.heights = heights.duplicate()
	for u: TideUnit in units:
		b.units.append(u.copy())
	b.schedule = schedule.duplicate()
	b.round_no = round_no
	b.max_rounds = max_rounds
	b.turn = turn
	b.state = state
	b._start_count = _start_count.duplicate()
	b.credit = credit.duplicate()
	b.tide_mods = tide_mods.duplicate()
	b.charges = charges.duplicate()
	return b


## A unit under a Shell Shield this round.
func shielded(u: TideUnit) -> bool:
	return u.shield_round == round_no


func check_state() -> void:
	_check_state()


func _credit(by: TideUnit, lost: TideUnit) -> void:
	if by.side == TideUnit.PLAYER and lost.side == TideUnit.ENEMY:
		credit[int(by.kind)] = int(credit.get(int(by.kind), 0)) + 1


func _check_state() -> void:
	if state != State.PLAYING:
		return
	# When the tide takes the last of both armies at once, nobody is left to claim the beach.
	if alive_count(TideUnit.PLAYER) == 0:
		state = State.LOST
	elif alive_count(TideUnit.ENEMY) == 0:
		state = State.WON
