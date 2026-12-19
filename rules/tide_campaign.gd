class_name TideCampaign
extends RefCounted
## The full run of beaches, in the order they are played.
##
## The first eight are the hand-made beaches in TideLevels. The rest come from
## TideCampaignData, which tools/make_campaign.gd writes and checks. Level indexes never
## move, so stars saved for a beach stay with that beach.

## [name, first level, level count, tint]. The chapters cover every level in order.
const CHAPTERS: Array = [
	["Calm Shallows", 0, 4, Color("#13324a")],
	["Rough Water", 4, 4, Color("#2a2550")],
	["Tidal Channels", 8, 8, Color("#123b46")],
	["Causeways", 16, 8, Color("#233a2b")],
	["Cliff Coves", 24, 8, Color("#3a2c23")],
	["Breakwater Bay", 32, 8, Color("#2a3140")],
	["Choppy Bay", 40, 8, Color("#14334f")],
	["Moon Tides", 48, 8, Color("#2c2a4e")],
	["Sandpiper Coast", 56, 8, Color("#3b3322")],
	["Outnumbered", 64, 8, Color("#40232b")],
	["Storm Surge", 72, 8, Color("#1f2b3d")],
	["Iron Reef", 80, 8, Color("#2f3033")],
	["The Long Ebb", 88, 8, Color("#16363a")],
	["The Last Tide", 96, 4, Color("#3d2440")],
	["Rock Pools", 100, 12, Color("#173e3a")],
	["Mudflats", 112, 12, Color("#2e2a1f")],
]


static func count() -> int:
	return TideLevels.count() + TideCampaignData.LEVELS.size()


static func is_hand_made(i: int) -> bool:
	return i < TideLevels.count()


## The level definition in the same shape TideLevels uses.
static func def(i: int) -> Dictionary:
	if is_hand_made(i):
		return TideLevels.LEVELS[i]
	return TideCampaignData.LEVELS[i - TideLevels.count()]


static func level_name(i: int) -> String:
	return def(i)["name"]


static func hint(i: int) -> String:
	return def(i)["hint"]


static func skill(i: int) -> int:
	return def(i)["skill"]


## Seen-tip key for the coach card. Many later beaches share a tip, so they share a key
## and the card only shows once. The hand-made beaches keep their old keys.
static func tip_id(i: int) -> String:
	if is_hand_made(i):
		return "level_%d" % i
	return "tip_%s" % hint(i).md5_text().substr(0, 10)


static func chapter_of(i: int) -> int:
	for c: int in CHAPTERS.size():
		var ch: Array = CHAPTERS[c]
		if i >= int(ch[1]) and i < int(ch[1]) + int(ch[2]):
			return c
	return CHAPTERS.size() - 1


## The beach as laid out, with the player's picked crew on its starting tiles when one is given
## and the player's units at their kinds' ranks ({kind: rank}).
static func build(i: int, crew: Array = [], ranks: Dictionary = {}) -> TideBoard:
	if is_hand_made(i):
		return TideLevels.build(i)
	var board: TideBoard = build_def(def(i))
	if not crew.is_empty():
		TideSquad.apply(board, crew)
	for u: TideUnit in board.units:
		if u.side == TideUnit.PLAYER:
			u.set_rank(int(ranks.get(int(u.kind), 1)))
	return board


## Same layout rules as TideLevels.build, for any level dictionary.
static func build_def(d: Dictionary) -> TideBoard:
	var rows: Array = d["map"]
	var board: TideBoard = TideBoard.new(str(rows[0]).length(), rows.size())
	for y: int in board.h:
		var row: String = rows[y]
		for x: int in board.w:
			var ch: String = row[x]
			board.set_height(Vector2i(x, y), TideBoard.ROCK if ch == "#" else int(ch))
	var tide: Array[int] = []
	for t: Variant in d["tide"]:
		tide.append(int(t))
	board.schedule = tide
	board.max_rounds = d["rounds"]
	var unit_rows: Array = d["units"]
	for y: int in unit_rows.size():
		var row: String = unit_rows[y]
		for x: int in row.length():
			var ch: String = row[x]
			var key: String = ch.to_lower()
			if TideLevels.KINDS.has(key):
				var side: int = TideUnit.PLAYER if ch == key else TideUnit.ENEMY
				board.add(TideUnit.new(TideLevels.KINDS[key], side, Vector2i(x, y)))
	return board
