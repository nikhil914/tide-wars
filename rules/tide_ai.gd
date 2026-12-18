class_name TideAi
extends RefCounted
## Greedy rival. For each unit it tries every tile it can reach and every shove from there,
## scores the result and keeps the best. Skill 0 ignores threats; skill 1 avoids obvious ones
## and lines up shoves that a second unit can finish.

const DROWN: float = 1000.0
const DOOMED: float = 900.0
const THREAT: float = 300.0
const HEIGHT: float = 20.0
const DIST: float = 10.0
const SHOVE_DOWN: float = 30.0
const EDGE: float = 40.0
const PIN: float = 70.0
const FOLLOW_UP: float = 600.0
## Getting a friend off sand that is about to flood, or a foe onto it.
const RESCUE: float = 700.0
## Piles and bursts are worth keeping for when they matter.
const POWER_COST: float = 25.0


## Best single action for one of side's units that has not acted yet.
## Returns {"unit": TideUnit, "move": Vector2i, "target": TideUnit or null, "power": String,
## "tile": Vector2i}, or {} when all are done. power is "" for a walk or shove, else "pull",
## "pile" (tile says where) or "burst".
static func next_step(board: TideBoard, side: int, skill: int) -> Dictionary:
	var best: Dictionary = {}
	var best_score: float = -INF
	for u: TideUnit in board.side_units(side):
		if u.done():
			continue
		var plan: Dictionary = best_for(board, u, skill)
		if float(plan["score"]) > best_score:
			best_score = float(plan["score"])
			best = plan
	return best


static func best_for(board: TideBoard, u: TideUnit, skill: int) -> Dictionary:
	var idx: int = board.units.find(u)
	var tiles: Array[Vector2i] = [u.cell]
	if not u.moved:
		tiles.append_array(board.reachable(u))
	var best: Dictionary = {"unit": u, "move": u.cell, "target": null, "score": -INF}
	for tile: Vector2i in tiles:
		var moved: TideBoard = board.copy()
		var mu: TideUnit = moved.units[idx]
		if tile != mu.cell:
			moved.move(mu, tile)
		var s: float = _score(moved, mu, null, skill)
		if s > float(best["score"]):
			best = {"unit": u, "move": tile, "target": null, "score": s}
		for t: TideUnit in moved.push_targets(mu):
			if t.side == u.side:
				continue
			var pushed: TideBoard = moved.copy()
			var pt: TideUnit = pushed.units[moved.units.find(t)]
			var pu: TideUnit = pushed.units[idx]
			var before: int = pushed.height_at(pt.cell)
			pushed.push(pu, pt)
			var drop: float = float(before - pushed.height_at(pt.cell)) if pt.alive else 0.0
			var sp: float = _score(pushed, pu, pt, skill) + drop * SHOVE_DOWN
			if sp > float(best["score"]):
				best = {"unit": u, "move": tile, "target": board.units[moved.units.find(t)], "score": sp}
		if mu.kind == TideUnit.Kind.CRAB or mu.kind == TideUnit.Kind.PELICAN or mu.kind == TideUnit.Kind.PUFFER:
			best = _best_power(board, moved, u, idx, tile, skill, best)
	return best


## Pull, pile or burst options from tile, kept if they beat best.
static func _best_power(board: TideBoard, moved: TideBoard, u: TideUnit, idx: int, tile: Vector2i, skill: int, best: Dictionary) -> Dictionary:
	var mu: TideUnit = moved.units[idx]
	for t: TideUnit in moved.pull_targets(mu):
		var after: TideBoard = moved.copy()
		var ti: int = moved.units.find(t)
		after.pull(after.units[idx], after.units[ti])
		var foe: bool = t.side != u.side
		var s: float = _score(after, after.units[idx], after.units[ti] if foe else null, skill)
		s += _flood_shift(moved, after, u.side)
		if s > float(best["score"]):
			best = {"unit": u, "move": tile, "target": board.units[ti], "power": "pull", "score": s}
	for c: Vector2i in moved.pile_tiles(mu):
		var after2: TideBoard = moved.copy()
		after2.pile(after2.units[idx], c)
		var s2: float = _score(after2, after2.units[idx], null, skill) + _flood_shift(moved, after2, u.side) - POWER_COST
		if s2 > float(best["score"]):
			best = {"unit": u, "move": tile, "target": null, "power": "pile", "tile": c, "score": s2}
	if moved.can_burst(mu):
		var after3: TideBoard = moved.copy()
		after3.burst(after3.units[idx])
		var s3: float = _score(after3, after3.units[idx], null, skill) + _flood_shift(moved, after3, u.side) - POWER_COST
		if s3 > float(best["score"]):
			best = {"unit": u, "move": tile, "target": null, "power": "burst", "score": s3}
	return best


## How a power changed who is left on sand about to flood: friends saved count for,
## foes stranded count for, and the reverse counts against.
static func _flood_shift(before: TideBoard, after: TideBoard, side: int) -> float:
	var s: float = 0.0
	for i: int in after.units.size():
		var a: TideUnit = after.units[i]
		var b: TideUnit = before.units[i]
		if not a.alive or not b.alive:
			continue
		var was: bool = before.floods_next(b.cell)
		var now: bool = after.floods_next(a.cell)
		if was == now:
			continue
		var good: bool = now != (a.side == side)
		s += RESCUE if good else -RESCUE
	return s


## Plays a whole turn for side without animation. Used by tests and balance checks.
static func play_turn(board: TideBoard, side: int, skill: int) -> void:
	while board.state == TideBoard.State.PLAYING:
		var step: Dictionary = next_step(board, side, skill)
		if step.is_empty():
			return
		apply(board, step)


static func apply(board: TideBoard, step: Dictionary) -> Dictionary:
	var u: TideUnit = step["unit"]
	var move_to: Vector2i = step["move"]
	if move_to != u.cell:
		board.move(u, move_to)
	var result: Dictionary = {}
	var target: TideUnit = step["target"]
	match str(step.get("power", "")):
		"pull":
			result = board.pull(u, target)
		"pile":
			if board.pile(u, step["tile"]):
				result = {"tile": step["tile"]}
		"burst":
			result = {"burst": board.burst(u)}
		_:
			if target != null:
				result = board.push(u, target)
	u.acted = true
	return result


static func _score(b: TideBoard, u: TideUnit, pushed: TideUnit, skill: int) -> float:
	var foe: int = 1 - u.side
	var s: float = DROWN * (b.lost_count(foe) - b.lost_count(u.side))
	if b.state == TideBoard.State.WON or b.state == TideBoard.State.LOST:
		return s
	# Nobody gets to walk between the end of a unit's own turn and the tide turning,
	# so a unit left on a flooding tile drowns unless a foe happens to shove it clear.
	# A foe the player leaves there still has the enemy turn to walk away.
	var last: bool = u.side == TideUnit.ENEMY
	if b.floods_next(u.cell):
		s -= DOOMED
	if pushed != null and pushed.alive and b.floods_next(pushed.cell):
		s += DOOMED if last else DOOMED * 0.15
	s += HEIGHT * mini(b.height_at(u.cell), 3)
	if _exposed(b, u.cell):
		s -= EDGE
	if pushed != null and pushed.alive and _exposed(b, pushed.cell):
		s += PIN
	var nearest: int = 99
	for o: TideUnit in b.side_units(foe):
		var d: int = absi(o.cell.x - u.cell.x) + absi(o.cell.y - u.cell.y)
		nearest = mini(nearest, d)
	s -= DIST * nearest * _urgency(b, u.side)
	if skill >= 1 and _threatened(b, u):
		s -= THREAT
	if skill >= 1 and pushed != null and pushed.alive and _can_finish(b, u, pushed):
		s += FOLLOW_UP
	return s


## True if another unit on u's side that has not acted yet can shove target into the water.
static func _can_finish(b: TideBoard, u: TideUnit, target: TideUnit) -> bool:
	for f: TideUnit in b.side_units(u.side):
		if f == u or f.done():
			continue
		var spots: Array[Vector2i] = [f.cell]
		if not f.moved:
			spots.append_array(b.reachable(f))
		var ghost: TideUnit = f.copy()
		for dir: Vector2i in TideBoard.DIRS:
			var stand: Vector2i = target.cell - dir
			if not spots.has(stand):
				continue
			ghost.cell = stand
			if b.preview_push(ghost, target)["drowned"]:
				return true
	return false


## The rival is happy to wait out the clock; the player side has to close in as rounds run out.
static func _urgency(b: TideBoard, side: int) -> float:
	if side == TideUnit.ENEMY:
		return 1.0
	return 1.0 + 3.0 * float(b.round_no - 1) / float(maxi(b.max_rounds, 1))


## True if a unit on cell could be shoved straight into the water from the opposite side.
static func _exposed(b: TideBoard, cell: Vector2i) -> bool:
	for dir: Vector2i in TideBoard.DIRS:
		var back: Vector2i = cell - dir
		if b.is_flooded(cell + dir) and b.in_bounds(back) and not b.is_rock(back) and not b.is_flooded(back):
			return true
	return false


## True if some foe could walk next to u on its next turn and shove it into the water.
## The enemy moves just before the tide turns, so a shove onto a tile about to flood counts too.
## The player only gets to answer after the tide has changed, so that check uses the next tide.
static func _threatened(b: TideBoard, u: TideUnit) -> bool:
	var enemy_next: bool = u.side == TideUnit.PLAYER
	var at: TideBoard = b
	if not enemy_next:
		at = b.copy()
		at.round_no += 1
	for o: TideUnit in at.side_units(1 - u.side):
		if at.is_flooded(o.cell):
			continue
		var ghost: TideUnit = o.copy()
		ghost.moved = false
		ghost.acted = false
		var spots: Array[Vector2i] = [o.cell]
		spots.append_array(at.reachable(ghost))
		for dir: Vector2i in TideBoard.DIRS:
			var stand: Vector2i = u.cell - dir
			if not spots.has(stand):
				continue
			ghost.cell = stand
			var shove: Dictionary = at.preview_push(ghost, u)
			if shove["drowned"]:
				return true
			var path: Array[Vector2i] = shove["path"]
			if enemy_next and not path.is_empty() and at.floods_next(path.back()):
				return true
	return false
