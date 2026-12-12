class_name TideLevels
extends RefCounted
## Hand-made beaches. Map rows use 0-3 for sand height and # for rock.
## Unit rows use g, r, n for the player's grunt, ram and runner and G, R, N for the enemy's.

const LEVELS: Array[Dictionary] = [
	{
		"name": "Low Tide",
		"hint": "Tap a unit, tap a tile to walk, then tap a foe next to you to shove it into the sea.",
		"tide": [0, 0, 0, 1, 1, 1],
		"rounds": 10,
		"skill": 0,
		"map": [
			"0000000",
			"0111110",
			"0122210",
			"0122210",
			"0111110",
			"0122210",
			"0122210",
			"0111110",
			"0000000",
		],
		"units": [
			".......",
			".G...G.",
			".......",
			".......",
			".......",
			".......",
			"..g.g..",
			".......",
			".......",
		],
	},
]

const KINDS: Dictionary = {"g": TideUnit.Kind.GRUNT, "r": TideUnit.Kind.RAM, "n": TideUnit.Kind.RUNNER}


static func count() -> int:
	return LEVELS.size()


static func level_name(i: int) -> String:
	return LEVELS[i]["name"]


static func hint(i: int) -> String:
	return LEVELS[i]["hint"]


static func skill(i: int) -> int:
	return LEVELS[i]["skill"]


static func build(i: int) -> TideBoard:
	var def: Dictionary = LEVELS[i]
	var rows: Array = def["map"]
	var board: TideBoard = TideBoard.new(str(rows[0]).length(), rows.size())
	for y: int in board.h:
		var row: String = rows[y]
		for x: int in board.w:
			var ch: String = row[x]
			board.set_height(Vector2i(x, y), TideBoard.ROCK if ch == "#" else int(ch))
	var tide: Array[int] = []
	for t: Variant in def["tide"]:
		tide.append(int(t))
	board.schedule = tide
	board.max_rounds = def["rounds"]
	var unit_rows: Array = def["units"]
	for y: int in unit_rows.size():
		var row: String = unit_rows[y]
		for x: int in row.length():
			var ch: String = row[x]
			var key: String = ch.to_lower()
			if KINDS.has(key):
				var side: int = TideUnit.PLAYER if ch == key else TideUnit.ENEMY
				board.add(TideUnit.new(KINDS[key], side, Vector2i(x, y)))
	return board
