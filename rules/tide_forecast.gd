class_name TideForecast
extends RefCounted
## What the rival will do if the player ends the turn now. The rival plays without chance, so
## running its turn on a copy of the board gives exactly the turn it is about to play.
## Units are named by their index in board.units, so a forecast can outlive the copy.


## Returns {} when it isn't the player's turn, else:
## "steps": one per enemy that does something, in order: {"unit", "route", "power", "tile", "hits"}.
##   route starts where the unit stands. hits are {"unit", "from", "to", "drowned"}.
## "swept": units the tide takes when the round ends.
## "lost": every unit gone by the start of the next round.
static func make(board: TideBoard, skill: int) -> Dictionary:
	if board.turn != TideUnit.PLAYER or board.state != TideBoard.State.PLAYING:
		return {}
	var b: TideBoard = board.copy()
	b.end_turn()
	var steps: Array[Dictionary] = []
	while b.state == TideBoard.State.PLAYING:
		var step: Dictionary = TideAi.next_step(b, TideUnit.ENEMY, skill)
		if step.is_empty():
			break
		var told: Dictionary = _play(b, step)
		var route: Array[Vector2i] = told["route"]
		if route.size() > 1 or told["power"] != "" or not (told["hits"] as Array).is_empty():
			steps.append(told)
	var swept: Array[int] = []
	if b.state == TideBoard.State.PLAYING:
		for u: TideUnit in b.end_turn():
			swept.append(b.units.find(u))
	var lost: Array[int] = []
	for i: int in b.units.size():
		if board.units[i].alive and not b.units[i].alive:
			lost.append(i)
	return {"steps": steps, "swept": swept, "lost": lost}


## Plays one rival step on b and describes it.
static func _play(b: TideBoard, step: Dictionary) -> Dictionary:
	var u: TideUnit = step["unit"]
	var target: TideUnit = step["target"]
	var power: String = str(step.get("power", ""))
	var route: Array[Vector2i] = [u.cell]
	route.append_array(b.route(u, step["move"]))
	var target_from: Vector2i = target.cell if target != null else Vector2i.ZERO
	var res: Dictionary = TideAi.apply(b, step)
	var hits: Array[Dictionary] = []
	match power:
		"pull":
			if not res.is_empty():
				hits.append(_hit(b, target, res["from"], res["to"], false))
		"burst":
			for h: Dictionary in res["burst"]:
				hits.append(_hit(b, h["unit"], h["from"], _end(h), h["drowned"]))
		"pile":
			pass
		_:
			if target != null and not res.is_empty():
				hits.append(_hit(b, target, target_from, target_from if (res["path"] as Array).is_empty() else (res["path"] as Array).back(), res["drowned"]))
				for m: Dictionary in res["line"]:
					hits.append(_hit(b, m["unit"], m["from"], _end(m), m["drowned"]))
	return {
		"unit": b.units.find(u), "route": route, "power": power,
		"tile": step.get("tile", Vector2i(-1, -1)), "hits": hits,
	}


static func _hit(b: TideBoard, u: TideUnit, from: Vector2i, to: Vector2i, drowned: bool) -> Dictionary:
	return {"unit": b.units.find(u), "from": from, "to": to, "drowned": drowned}


static func _end(hit: Dictionary) -> Vector2i:
	var path: Array = hit["path"]
	return hit["from"] if path.is_empty() else path.back()
