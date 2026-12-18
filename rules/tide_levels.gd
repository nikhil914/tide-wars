class_name TideLevels
extends RefCounted
## Hand-made beaches. Map rows use 0-3 for sand height and # for rock.
## Unit rows use g, r, n, c, p, f, m, w for the player's grunt, ram, runner, crab, pelican,
## puffer, mudskipper and walrus
## and the same letters in capitals for the enemy's.

const LEVELS: Array[Dictionary] = [
	{
		"name": "Wet Feet",
		"hint": "Tap a unit, tap a tile to walk, then tap a foe next to you to shove it into the sea.",
		"tide": [0],
		"rounds": 8,
		"skill": 0,
		"map": [
			"0000000",
			"0111110",
			"0112110",
			"0111110",
			"0111110",
			"0111110",
			"0112110",
			"0111110",
			"0000000",
		],
		"units": [
			".......",
			".......",
			"..G.G..",
			".......",
			".......",
			".......",
			"..g.g..",
			"...g...",
			".......",
		],
	},
	{
		"name": "Turning Tide",
		"hint": "The tide rises every few rounds. Watch the counter and be on high sand before the flats go under.",
		"tide": [0, 0, 1, 1],
		"rounds": 8,
		"skill": 0,
		"map": [
			"0000000",
			"0111110",
			"0111110",
			"0111110",
			"0112110",
			"0122210",
			"0123210",
			"0122210",
			"0000000",
		],
		"units": [
			".......",
			".......",
			"...G...",
			".G...G.",
			".......",
			".......",
			"..g.g..",
			"...g...",
			".......",
		],
	},
	{
		"name": "Battering Surf",
		"hint": "Rams walk one tile but shove two, and a shove only ever slides a ram one tile.",
		"tide": [0, 0, 1, 1, 1, 0],
		"rounds": 9,
		"skill": 0,
		"map": [
			"0000000",
			"0111110",
			"0111110",
			"0112110",
			"0122210",
			"0122210",
			"0112110",
			"0111110",
			"0000000",
		],
		"units": [
			".......",
			".......",
			"..GRG..",
			".......",
			".......",
			".......",
			"..grg..",
			".......",
			".......",
		],
	},
	{
		"name": "Sandpipers",
		"hint": "Runners cover three tiles a turn. Send them after a foe stranded at the waterline.",
		"tide": [0, 0, 1, 1, 1, 0],
		"rounds": 9,
		"skill": 1,
		"map": [
			"0000000",
			"0111110",
			"0111110",
			"0111110",
			"0111110",
			"0112110",
			"0122210",
			"0123210",
			"0122210",
			"0000000",
		],
		"units": [
			".......",
			".G.G.G.",
			"...G...",
			".......",
			".......",
			".......",
			".......",
			".n.g.n.",
			".......",
			".......",
		],
	},
	{
		"name": "Breakwater",
		"hint": "Rocks never flood and stop a shove dead. Keep one at your back and nobody can push you in.",
		"tide": [0, 0, 0, 1, 1, 1],
		"rounds": 10,
		"skill": 1,
		"map": [
			"0000000",
			"0111110",
			"0#121#0",
			"0122210",
			"0#222#0",
			"0122210",
			"0#121#0",
			"0111110",
			"0000000",
		],
		"units": [
			".......",
			".......",
			"..GRG..",
			".......",
			".......",
			".......",
			"..grg..",
			"...n...",
			".......",
		],
	},
	{
		"name": "Spring Tide",
		"hint": "This tide climbs twice. Only the tallest dunes stay dry, so claim them early.",
		"tide": [0, 0, 1, 1, 2, 2],
		"rounds": 8,
		"skill": 1,
		"map": [
			"0000000",
			"0111110",
			"0122210",
			"0123210",
			"0133310",
			"0123210",
			"0122210",
			"0111110",
			"0000000",
		],
		"units": [
			".......",
			".......",
			".G.R.N.",
			".......",
			".......",
			".......",
			".g.r.n.",
			"...g...",
			".......",
		],
	},
	{
		"name": "Ebb and Flow",
		"hint": "What the sea takes it gives back. Hold the peaks while the water is high, then strike as it falls.",
		"tide": [0, 0, 1, 2, 1, 0, 0],
		"rounds": 12,
		"skill": 1,
		"map": [
			"0000000",
			"0133310",
			"0122210",
			"0112110",
			"0121210",
			"0112110",
			"0122210",
			"0133310",
			"0000000",
		],
		"units": [
			".......",
			"..G.G..",
			".N...R.",
			".......",
			".......",
			".......",
			".r.g.n.",
			"...g...",
			".......",
		],
	},
	{
		"name": "Gull Point",
		"hint": "Everything at once. Count the rounds and let the sea do half the work.",
		"tide": [0, 0, 1, 2, 2, 1, 0],
		"rounds": 12,
		"skill": 1,
		"map": [
			"0000000",
			"0113110",
			"0122210",
			"0#121#0",
			"0112110",
			"0121210",
			"0#222#0",
			"0122210",
			"0133310",
			"0000000",
		],
		"units": [
			".......",
			"..G.G..",
			".N.R...",
			".......",
			".......",
			".......",
			".......",
			"..g.g..",
			".n.r.n.",
			".......",
		],
	},
]

const KINDS: Dictionary = {
	"g": TideUnit.Kind.GRUNT, "r": TideUnit.Kind.RAM, "n": TideUnit.Kind.RUNNER,
	"c": TideUnit.Kind.CRAB, "p": TideUnit.Kind.PELICAN, "f": TideUnit.Kind.PUFFER,
	"m": TideUnit.Kind.MUDSKIPPER, "w": TideUnit.Kind.WALRUS,
}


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
