class_name TideUnit
extends RefCounted
## One soldier on the beach. Units only leave the board by ending up in the water.

enum Kind { GRUNT, RAM, RUNNER, CRAB, PELICAN, PUFFER, MUDSKIPPER, WALRUS }

const PLAYER: int = 0
const ENEMY: int = 1

## Tiles a unit may walk in one turn.
const MOVE: Dictionary = {
	Kind.GRUNT: 2, Kind.RAM: 1, Kind.RUNNER: 3, Kind.CRAB: 2, Kind.PELICAN: 2, Kind.PUFFER: 1,
	Kind.MUDSKIPPER: 2, Kind.WALRUS: 1,
}
## Tiles a shove sends the target. Crabs and Pelicans don't shove; they have powers instead.
const FORCE: Dictionary = {
	Kind.GRUNT: 1, Kind.RAM: 2, Kind.RUNNER: 1, Kind.CRAB: 0, Kind.PELICAN: 0, Kind.PUFFER: 1,
	Kind.MUDSKIPPER: 1, Kind.WALRUS: 1,
}
const NAMES: Dictionary = {
	Kind.GRUNT: "Grunt", Kind.RAM: "Ram", Kind.RUNNER: "Runner",
	Kind.CRAB: "Crab", Kind.PELICAN: "Pelican", Kind.PUFFER: "Puffer",
	Kind.MUDSKIPPER: "Mudskipper", Kind.WALRUS: "Walrus",
}
## Sand a Pelican can pile in one match.
const PILES: int = 3

var kind: Kind
var side: int
var cell: Vector2i
var alive: bool = true
var moved: bool = false
var acted: bool = false
## Piles of sand a Pelican has left.
var piles: int = 0
## Round a Puffer last burst in, or -9 if it never has. It rests for the round after.
var burst_round: int = -9
## Round a Shell Shield was put on this unit, or -9. Shoves can't move it that round.
var shield_round: int = -9
## Rank of this unit's kind in the player's crew; perks come from TideRanks.
var rank: int = 1


func _init(p_kind: Kind, p_side: int, p_cell: Vector2i) -> void:
	kind = p_kind
	side = p_side
	cell = p_cell
	if kind == Kind.PELICAN:
		piles = PILES


## Sets the rank and the sand a Pelican starts with at that rank.
func set_rank(r: int) -> void:
	rank = clampi(r, 1, TideRanks.MAX_RANK)
	if kind == Kind.PELICAN:
		piles = PILES + perk_count("pile")


func perk_count(perk: String) -> int:
	return 0 if rank <= 1 else TideRanks.count(kind, rank, perk)


func move_range() -> int:
	return MOVE[kind] + perk_count("move")


func force() -> int:
	var base: int = FORCE[kind]
	return base + perk_count("force") if base > 0 else 0


## Rams dig in: any shove moves them one tile at most.
func max_slide() -> int:
	if perk_count("anchor") > 0:
		return 0
	return 1 if kind == Kind.RAM or perk_count("steady") > 0 else 99


func done() -> bool:
	return not alive or acted


func copy() -> TideUnit:
	var u: TideUnit = TideUnit.new(kind, side, cell)
	u.alive = alive
	u.moved = moved
	u.acted = acted
	u.piles = piles
	u.burst_round = burst_round
	u.rank = rank
	u.shield_round = shield_round
	return u
