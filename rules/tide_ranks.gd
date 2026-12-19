class_name TideRanks
extends RefCounted
## Unit kinds grow with use. Each kind in the player's crew earns XP: 1 for every enemy it
## sends into the sea and 1 for every one of it still standing on a beach won. At set XP a
## kind reaches the next rank and gains that rank's perk for good. Ranks count only on the
## beaches where the crew is picked, so the teaching beaches play as written. Enemies stay
## at rank 1.

const MAX_RANK: int = 4
## XP needed for ranks 1 to 4.
const XP_FOR: Array[int] = [0, 6, 18, 40]

## Perks, by kind, gained at ranks 2, 3 and 4:
## move: +1 tile of walking. force: +1 tile of shove. steady: shoves move it 1 tile at most.
## anchor: shoves don't move it (a Walrus line still does). pile: +1 pile of sand per beach.
## quick: a Puffer needs no rest round after a burst.
const PERKS: Dictionary = {
	TideUnit.Kind.GRUNT: ["move", "force", "steady"],
	TideUnit.Kind.RAM: ["move", "force", "anchor"],
	TideUnit.Kind.RUNNER: ["steady", "force", "move"],
	TideUnit.Kind.CRAB: ["move", "steady", "move"],
	TideUnit.Kind.PELICAN: ["pile", "move", "pile"],
	TideUnit.Kind.PUFFER: ["move", "quick", "steady"],
	TideUnit.Kind.MUDSKIPPER: ["move", "steady", "force"],
	TideUnit.Kind.WALRUS: ["move", "steady", "move"],
}


static func rank_for(xp: int) -> int:
	var r: int = 1
	for i: int in XP_FOR.size():
		if xp >= XP_FOR[i]:
			r = i + 1
	return mini(r, MAX_RANK)


## XP still needed for the next rank, or 0 at the top rank.
static func xp_to_next(xp: int) -> int:
	var r: int = rank_for(xp)
	return 0 if r >= MAX_RANK else XP_FOR[r] - xp


## Perks a kind has at a rank, oldest first.
static func perks(kind: int, rank: int) -> Array[String]:
	var out: Array[String] = []
	var list: Array = PERKS.get(kind, [])
	for i: int in mini(rank - 1, list.size()):
		out.append(str(list[i]))
	return out


## The perk a kind gains on reaching rank, or "" for rank 1.
static func perk_at(kind: int, rank: int) -> String:
	var list: Array = PERKS.get(kind, [])
	var i: int = rank - 2
	return str(list[i]) if i >= 0 and i < list.size() else ""


static func count(kind: int, rank: int, perk: String) -> int:
	return perks(kind, rank).count(perk)


## XP each player kind earned on a finished beach, as {kind: xp}.
static func earned(board: TideBoard) -> Dictionary:
	var out: Dictionary = board.credit.duplicate()
	if board.state == TideBoard.State.WON:
		for u: TideUnit in board.side_units(TideUnit.PLAYER):
			if u.alive:
				out[int(u.kind)] = int(out.get(int(u.kind), 0)) + 1
	return out
