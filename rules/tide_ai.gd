class_name TideAi
extends RefCounted
## Greedy rival. For each unit it tries every tile it can reach and every shove from there,
## scores the result and keeps the best. Skill 0 ignores threats, 1 avoids obvious ones.

const DROWN: float = 1000.0
const DOOMED: float = 900.0
const THREAT: float = 300.0
const HEIGHT: float = 20.0
const DIST: float = 10.0
const SHOVE_DOWN: float = 30.0


## Best single action for one of side's units that has not acted yet.
## Returns {"unit": TideUnit, "move": Vector2i, "target": TideUnit or null}, or {} when all are done.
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
	return best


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
	if target != null:
		result = board.push(u, target)
	u.acted = true
	return result


static func _score(b: TideBoard, u: TideUnit, pushed: TideUnit, skill: int) -> float:
	var foe: int = 1 - u.side
	var s: float = DROWN * (b.lost_count(foe) - b.lost_count(u.side))
	if b.state == TideBoard.State.WON or b.state == TideBoard.State.LOST:
		return s
	# The enemy moves last, so whatever it leaves on a flooding tile drowns before anyone can react.
	var last: bool = u.side == TideUnit.ENEMY
	if b.floods_next(u.cell):
		s -= DOOMED if last else DOOMED * 0.5
	if pushed != null and pushed.alive and b.floods_next(pushed.cell):
		s += DOOMED if last else DOOMED * 0.15
	s += HEIGHT * mini(b.height_at(u.cell), 3)
	var nearest: int = 99
	for o: TideUnit in b.side_units(foe):
		var d: int = absi(o.cell.x - u.cell.x) + absi(o.cell.y - u.cell.y)
		nearest = mini(nearest, d)
	s -= DIST * nearest
	if skill >= 1 and _threatened(b, u):
		s -= THREAT
	return s


## True if some foe could walk next to u on its next turn and shove it into the water.
static func _threatened(b: TideBoard, u: TideUnit) -> bool:
	for o: TideUnit in b.side_units(1 - u.side):
		var ghost: TideUnit = o.copy()
		ghost.moved = false
		ghost.acted = false
		var spots: Array[Vector2i] = [o.cell]
		spots.append_array(b.reachable(ghost))
		for dir: Vector2i in TideBoard.DIRS:
			var stand: Vector2i = u.cell - dir
			if not spots.has(stand):
				continue
			ghost.cell = stand
			if b.preview_push(ghost, u)["drowned"]:
				return true
	return false
