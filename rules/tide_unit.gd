class_name TideUnit
extends RefCounted
## One soldier on the beach. Units only leave the board by ending up in the water.

enum Kind { GRUNT, RAM, RUNNER }

const PLAYER: int = 0
const ENEMY: int = 1

## Tiles a unit may walk in one turn.
const MOVE: Dictionary = {Kind.GRUNT: 2, Kind.RAM: 1, Kind.RUNNER: 3}
## Tiles a shove sends the target.
const FORCE: Dictionary = {Kind.GRUNT: 1, Kind.RAM: 2, Kind.RUNNER: 1}
const NAMES: Dictionary = {Kind.GRUNT: "Grunt", Kind.RAM: "Ram", Kind.RUNNER: "Runner"}

var kind: Kind
var side: int
var cell: Vector2i
var alive: bool = true
var moved: bool = false
var acted: bool = false


func _init(p_kind: Kind, p_side: int, p_cell: Vector2i) -> void:
	kind = p_kind
	side = p_side
	cell = p_cell


func move_range() -> int:
	return MOVE[kind]


func force() -> int:
	return FORCE[kind]


## Rams dig in: any shove moves them one tile at most.
func max_slide() -> int:
	return 1 if kind == Kind.RAM else 99


func done() -> bool:
	return not alive or acted


func copy() -> TideUnit:
	var u: TideUnit = TideUnit.new(kind, side, cell)
	u.alive = alive
	u.moved = moved
	u.acted = acted
	return u
