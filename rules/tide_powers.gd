class_name TidePowers
extends RefCounted
## Tide powers: the player's own pull on the sea. Each opens with a chapter, takes no unit's
## turn, and has charges per beach equal to its level (1 to 3). Levels are bought with Shells,
## which every beach pays. The player brings up to PICK of the opened powers into a beach.

const SURGE: String = "surge"
const EBB: String = "ebb"
const SANDBAG: String = "sandbag"
const RIPTIDE: String = "riptide"
const SHIELD: String = "shield"

const ALL: Array[String] = [SURGE, EBB, SANDBAG, RIPTIDE, SHIELD]
## Chapter index each power opens in (Tidal Channels is chapter index 2, beach 9).
const CHAPTER: Dictionary = {SURGE: 2, EBB: 3, SANDBAG: 4, RIPTIDE: 6, SHIELD: 8}
const PICK: int = 2
const MAX_LEVEL: int = 3
## Shells to reach levels 2 and 3.
const COST: Array[int] = [0, 100, 250]

## Shells a finished beach pays.
const PAY_FIRST: int = 40
const PAY_STAR: int = 10
const PAY_REPLAY: int = 10
const PAY_LOSS: int = 5


## Name of the power's picture in art/.
static func picture(p: String) -> String:
	return "power-" + p


## Powers open on a beach, in ALL order.
static func opened(level: int) -> Array[String]:
	var out: Array[String] = []
	if not TideSquad.can_pick(level):
		return out
	for p: String in ALL:
		var ch: Array = TideCampaign.CHAPTERS[CHAPTER[p]]
		if level >= int(ch[1]):
			out.append(p)
	return out


## Powers to bring: the saved pick where still open, topped up with the newest open ones.
static func loadout(level: int, picked: Array) -> Array[String]:
	var open: Array[String] = opened(level)
	var out: Array[String] = []
	for p: Variant in picked:
		if open.has(str(p)) and not out.has(str(p)) and out.size() < PICK:
			out.append(str(p))
	for i: int in range(open.size() - 1, -1, -1):
		if out.size() >= PICK:
			break
		if not out.has(open[i]):
			out.append(open[i])
	return out


static func pay(won: bool, first_clear: bool, stars: int) -> int:
	if not won:
		return PAY_LOSS
	return PAY_FIRST + PAY_STAR * stars if first_clear else PAY_REPLAY


static func upgrade_cost(current_level: int) -> int:
	return COST[current_level] if current_level < MAX_LEVEL else 0


## True when the power needs a tile or unit picked on the board.
static func needs_target(p: String) -> bool:
	return p == SANDBAG or p == RIPTIDE or p == SHIELD


## Tiles or units' tiles the power can go on now. Empty for powers that need no target.
static func targets(board: TideBoard, p: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	match p:
		SANDBAG:
			for y: int in board.h:
				for x: int in board.w:
					var c: Vector2i = Vector2i(x, y)
					if not board.is_rock(c) and board.height_at(c) < 3:
						out.append(c)
		RIPTIDE:
			for u: TideUnit in board.side_units(TideUnit.ENEMY):
				if not riptide_path(board, u).is_empty():
					out.append(u.cell)
		SHIELD:
			for u: TideUnit in board.side_units(TideUnit.PLAYER):
				if not board.shielded(u):
					out.append(u.cell)
	return out


## Where Riptide drags an enemy: one tile toward its lowest neighbour, the sea beyond the
## edge counting lowest. Empty when that tile is rock, taken, too high or no lower.
static func riptide_path(board: TideBoard, u: TideUnit) -> Array[Vector2i]:
	var best: Vector2i = u.cell
	var best_h: int = board.height_at(u.cell)
	for dir: Vector2i in TideBoard.DIRS:
		var n: Vector2i = u.cell + dir
		var h: int = -1 if not board.in_bounds(n) else board.height_at(n)
		if h == TideBoard.ROCK or (board.in_bounds(n) and board.unit_at(n) != null):
			continue
		if h < best_h:
			best = n
			best_h = h
	var out: Array[Vector2i] = []
	if best != u.cell:
		out.append(best)
	return out


## Uses a power. Returns {} if it can't be used, else what happened for the view:
## {"power", "cell", "unit", "from", "path", "drowned"}.
static func use(board: TideBoard, p: String, cell: Vector2i = Vector2i(-1, -1)) -> Dictionary:
	if board.turn != TideUnit.PLAYER or board.state != TideBoard.State.PLAYING:
		return {}
	if int(board.charges.get(p, 0)) <= 0:
		return {}
	if needs_target(p) and not targets(board, p).has(cell):
		return {}
	var out: Dictionary = {"power": p, "cell": cell}
	match p:
		SURGE:
			board.tide_mods[board.round_no + 1] = int(board.tide_mods.get(board.round_no + 1, 0)) + 1
		EBB:
			board.tide_mods[board.round_no + 1] = int(board.tide_mods.get(board.round_no + 1, 0)) - 1
		SANDBAG:
			board.set_height(cell, board.height_at(cell) + 1)
		RIPTIDE:
			var u: TideUnit = board.unit_at(cell)
			var path: Array[Vector2i] = riptide_path(board, u)
			out["unit"] = u
			out["from"] = u.cell
			out["path"] = path
			u.cell = path.back()
			out["drowned"] = board.is_flooded(u.cell)
			if out["drowned"]:
				u.alive = false
		SHIELD:
			var su: TideUnit = board.unit_at(cell)
			su.shield_round = board.round_no
			out["unit"] = su
	board.charges[p] = int(board.charges[p]) - 1
	board.check_state()
	return out
