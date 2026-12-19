class_name TideSquad
extends RefCounted
## Picking the crew for a beach. The beach keeps its starting tiles; the player chooses which
## unlocked kind stands on each one, within a points budget of the beach's own crew plus one.
## The hand-made teaching beaches keep their fixed crews.

const COST: Dictionary = {
	TideUnit.Kind.GRUNT: 1, TideUnit.Kind.RAM: 2, TideUnit.Kind.RUNNER: 1, TideUnit.Kind.CRAB: 2,
	TideUnit.Kind.PELICAN: 2, TideUnit.Kind.PUFFER: 2, TideUnit.Kind.MUDSKIPPER: 2,
	TideUnit.Kind.WALRUS: 3,
}
## Points on top of the beach's own crew, so every beach leaves room for one trade up.
const SPARE: int = 1
## Order kinds are offered in when cycling a slot.
const ORDER: Array[TideUnit.Kind] = [
	TideUnit.Kind.GRUNT, TideUnit.Kind.RUNNER, TideUnit.Kind.RAM, TideUnit.Kind.CRAB,
	TideUnit.Kind.PELICAN, TideUnit.Kind.PUFFER, TideUnit.Kind.MUDSKIPPER, TideUnit.Kind.WALRUS,
]


static func can_pick(level: int) -> bool:
	return level >= 0 and level < TideCampaign.count() and not TideCampaign.is_hand_made(level)


## The beach's own crew, one kind per starting tile, in reading order.
static func default_crew(level: int) -> Array[int]:
	var out: Array[int] = []
	for row: Variant in TideCampaign.def(level)["units"]:
		var s: String = row
		for x: int in s.length():
			var ch: String = s[x]
			if TideLevels.KINDS.has(ch):
				out.append(int(TideLevels.KINDS[ch]))
	return out


static func cost(crew: Array) -> int:
	var total: int = 0
	for k: Variant in crew:
		total += int(COST[int(k)])
	return total


static func budget(level: int) -> int:
	return cost(default_crew(level)) + SPARE


## Kinds the player may field here: every kind that was in the player's crew on a beach
## already won, plus the kinds this beach starts with. won is a Callable(level) -> bool.
static func unlocked(level: int, won: Callable) -> Array[int]:
	var seen: Dictionary = {}
	for k: int in default_crew(level):
		seen[k] = true
	for i: int in TideCampaign.count():
		if won.call(i):
			for k: int in default_crew(i):
				seen[k] = true
	var out: Array[int] = []
	for k: TideUnit.Kind in ORDER:
		if seen.has(int(k)):
			out.append(int(k))
	return out


## True if the crew fills every tile with an allowed kind within the budget.
static func is_valid(level: int, crew: Array, allowed: Array[int]) -> bool:
	if crew.size() != default_crew(level).size():
		return false
	for k: Variant in crew:
		if not allowed.has(int(k)):
			return false
	return cost(crew) <= budget(level)


## Puts the crew on the board's player tiles, in the same reading order as default_crew.
static func apply(board: TideBoard, crew: Array) -> void:
	var at: int = 0
	for i: int in board.units.size():
		var u: TideUnit = board.units[i]
		if u.side != TideUnit.PLAYER:
			continue
		if at < crew.size():
			board.units[i] = TideUnit.new(int(crew[at]) as TideUnit.Kind, TideUnit.PLAYER, u.cell)
		at += 1


## The next allowed kind after k, going forward or back.
static func cycle(k: int, allowed: Array[int], step: int) -> int:
	if allowed.is_empty():
		return k
	var i: int = allowed.find(k)
	if i < 0:
		return allowed[0]
	return allowed[posmod(i + step, allowed.size())]
