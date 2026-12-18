extends SceneTree
## Builds the beaches after the eight hand-made ones and writes rules/tide_campaign_data.gd.
##
##   godot --headless --path . -s tools/make_campaign.gd -- --from 9 --to 100 --out /tmp/part.jsonl
##   godot --headless --path . -s tools/make_campaign.gd -- --merge /tmp/a.jsonl /tmp/b.jsonl
##   godot --headless --path . -s tools/make_campaign.gd -- --append /tmp/new.jsonl
##
## Level numbers here count from 1, like the beach map. Each beach is drawn from a fixed
## seed, so the same command always gives the same beaches. A candidate is only kept when
## the rival's own logic, playing your side, wins it; when most shuffled-order runs win it;
## and when doing nothing loses it. Of the keepers, the one closest to the beach's place on
## the difficulty curve is chosen. Chapter themes, names and tips are written out below.

const SHUFFLED: int = 12
const KEEP: int = 6
## Beaches (counted from 1) where the first few keepers landed far from the curve,
## so the tool looks at more of them.
const LOOK_HARDER: Array[int] = [48, 54, 58, 63, 65, 69, 70, 84, 89, 95, 96, 97, 99]
const TRIES: int = 400

const NAMES: Dictionary = {
	2: ["Split Sands", "Ford Crossing", "Narrow Gut", "Twin Bars", "Salt Creek", "Herring Run", "Mudflat Ford", "Sandbar Sound"],
	3: ["Low Road", "Island Hop", "Pilgrim's Path", "Stepping Stones", "Drowned Lane", "Holy Isle", "Tombolo", "Seal Crossing"],
	4: ["Chalk Cove", "Smugglers' Steps", "Gannet Ledge", "High Shelf", "Crab Ladder", "Kittiwake Cliff", "The Overhang", "Lookout Bluff"],
	5: ["Groyne Row", "Stone Teeth", "Harbour Wall", "Mole End", "Rubble Reef", "Bollard Beach", "Jetty Gap", "The Breakers"],
	6: ["Whitecaps", "Slapping Water", "Chop and Change", "Short Swell", "Tide Race", "Skipping Stones", "Rip Current", "Squall Line"],
	7: ["Full Moon", "King Tide", "Silver Flood", "Harvest Moon", "Perigee", "High Water Mark", "Moonrise Bar", "Lunar Flats"],
	8: ["Long Strand", "Dunlin Flats", "Plover Run", "Curlew Sands", "Redshank Reach", "Godwit Bay", "Turnstone Point", "Sanderling Shore"],
	9: ["Thin Line", "Holdfast", "Hundred Gulls", "Odds Against", "Shield Wall", "Rearguard", "Hold the Dune", "Last Stand"],
	10: ["Gale Warning", "Spindrift", "Black Squall", "Wave Wall", "Thunder Beach", "Breaking Point", "Storm Surge", "Eye of the Storm"],
	11: ["Anvil Point", "Bulwark", "Hammerhead", "Ironstone Bay", "Ramparts", "Granite Ledge", "Steel Sands", "Iron Reef"],
	12: ["Driftwood Bay", "Lantern Rock", "Saltmarsh", "Wreckers' Cove", "Shingle Street", "Grey Seal Bay", "Ghost Pier", "Last Light"],
	13: ["Lighthouse Steps", "Corsair's Cove", "The Far Shore", "Last Tide"],
	14: [
		"Rock Pool", "Hermit Cove", "Pincer Point", "Sidestep Sands",
		"Pelican Perch", "Sandcastle", "Dune Builders", "Spade and Bucket",
		"Puffer Shallows", "Prickly Bay", "Bubble Reef", "Blowfish Bar",
	],
	15: [
		"Mudflat Hop", "Skimming Shoals", "Leapfrog Lagoon", "Splash Landing",
		"Walrus Rock", "Tusk Point", "Belly Flop Bay", "Domino Shore",
		"Haul-Out", "Low Water Mark", "Grand Tide Pool", "Full Crew",
	],
}

## The first tip of each chapter teaches its new idea and shows on the chapter's first beach.
const TIPS: Dictionary = {
	2: [
		"A channel of sea cuts this beach in two. Cross at the ford, and shove anyone standing beside the water straight in.",
		"Fords are low sand. When the tide rises they flood, and whoever is standing on one is swept away.",
		"A foe on the bank of a channel needs only one shove. Walk round to the dry side of it first.",
		"Don't wait with your back to the water unless a friend guards the other side.",
	],
	3: [
		"Two islands, joined by a low causeway. Cross while the tide is out, or let the tide cut the enemy off.",
		"When the causeway floods, nobody crosses. Count the rounds before you commit.",
		"A unit still on the causeway when the tide rises is lost. Make sure it's theirs.",
		"Your island is safe ground. If the clock allows, let them come to you.",
	],
	4: [
		"Units climb only one step at a time. A cliff two steps high can't be climbed, and nobody can be shoved up it.",
		"A shove can send a unit down a cliff but never up one. Hold the top and push them over the edge.",
		"The sand under a cliff is the lowest ground, so it floods first. Push foes down when the tide is in.",
		"Find the ramp before you march. The long way round may be the only way up.",
	],
	5: [
		"Rocks everywhere. A shove stops dead against stone, so a rock at your back is armour.",
		"Rams dig in and only ever slide one tile. Walk them to the waterline before you push.",
		"Use the rocks to funnel the enemy into one lane, then shove down it.",
		"A rock only guards one side. Watch your flanks.",
	],
	6: [
		"Here the tide turns every round or two. Check the tide counter before every move.",
		"Low sand that is dry now may be sea after this round. Don't end a turn standing on it.",
		"A quick tide falls just as fast. Sometimes waiting one round opens the way.",
		"The enemy moves just before the tide turns. Leave foes on sand that is about to flood.",
	],
	7: [
		"Spring tides climb two steps. At the peak only the high dunes stay dry, so plan where you'll be standing.",
		"At high water the beach shrinks to a few islands, and fights there are short.",
		"Middle sand floods at the peak. Get off it a round early.",
		"After the peak the water falls back. Strike as the sand comes back.",
	],
	8: [
		"Wide beaches and fast Runners. A Runner covers three tiles, so it can strike from far away and get out again.",
		"Runners are quick but light. One shove moves them as far as any unit.",
		"On a big beach the clock matters. Don't spend rounds walking in circles.",
		"Keep slow units on high ground and let your Runners hunt.",
	],
	9: [
		"They have more units than you. Pick fights where the tide helps you, not them.",
		"Fight from the edge of high ground so every shove counts.",
		"Losing a unit costs a star, not the beach. Trade when it wins you the fight.",
		"Let the tide thin their numbers before you close in.",
	],
	10: [
		"A storm is driving the sea in fast and high. Fewer rounds, bigger tides. Move with purpose.",
		"Every round counts here. A shove can sometimes wait; the walk can't.",
		"High water comes quickly. Hold the highest dune you can reach.",
		"When the water drops, the beach opens up. Be ready to charge.",
	],
	11: [
		"Walls of Rams on rocky ground. Rams barely budge, so push them only when the sea is one step away.",
		"A Ram can't be shoved up a step. Get above it first.",
		"Two shoves in a row finish a Ram. Line up a second unit before the first one pushes.",
		"Rams walk one tile a turn. Outpace them and fight where you choose.",
	],
	12: [
		"Everything you've learned, on the toughest beaches yet. Read the tide, take the high ground and let the sea do half the work.",
		"Before you move, look at where the next tide will reach, then at where the enemy wants to go.",
		"Two units working together beat three working alone. Push, then finish.",
		"Rocks, cliffs and channels all stop a shove. Use them on your side, not theirs.",
	],
	13: [
		"The last beaches. Every trick of the sea is here, and the rival plays its best.",
		"Count the rounds, count the tides, then strike.",
		"The tide takes the careless. Make sure that's them.",
		"One last beach. Win it and every shore is yours.",
	],
	# One tip per beach: four for each new unit, the first teaching it.
	14: [
		"New friends in the rock pools. Crabs can't shove, but they pull: tap a unit next to your Crab and it steps back, dragging that unit into the tile it left.",
		"Pull a foe off high ground and onto low sand, then let the tide or a friend finish it.",
		"Crabs pull friends too. Drag one off sand that is about to flood.",
		"The enemy has Crabs now. Don't stand next to one with sea at your back.",
		"Pelicans can't shove either. Tap a tile next to your Pelican to pile sand on it, three times a beach. Raise a ford, or lift a friend above the tide.",
		"A pile of sand can bridge a channel before the tide comes in.",
		"Piling under a friend lifts it too. Save your piles for when the tide climbs.",
		"Their Pelicans build as well. Watch the dunes change.",
		"Puffers shove like a Grunt, and they can burst: select one and press Burst to shove every unit next to it one tile, yours too. Then it rests a round.",
		"Walk a Puffer into a crowd at the water's edge, then burst.",
		"A burst hits friends as hard as foes. Step your own units away first.",
		"Their Puffers burst too. Never stand next to one by the water.",
	],
	15: [
		"Mudskippers leap: tap a lit tile two steps away in a straight line to jump over a unit, a rock or the water. They land on dry sand at any height.",
		"Leap a channel to reach a foe the others can't, or hop clear of a trap.",
		"Their Mudskippers leap too. A channel won't keep them away.",
		"A Mudskipper can still shove after a leap, so land next to a foe and push.",
		"A Walrus shoves the whole line: the unit it hits and every unit behind it move one tile. The one at the front can go into the sea.",
		"Two foes in a row by the water? One Walrus shove takes both.",
		"Their Walruses shove lines too. Don't queue up at the edge, even behind a friend.",
		"A rock or a steep step at the far end stops the whole line.",
		"Every new unit is on the beach now. Mix their powers.",
		"Pull a foe into line with a Crab, then let a Walrus send the line.",
		"A Mudskipper can leap onto sand a Pelican just piled.",
		"Last of the new beaches. Use everything you have.",
	],
}

## What each chapter is built from. Terrain: channel, causeway, cliffs, rocks, pools.
## Tides: low (to 1), quick (turns every round or two), spring (to 2).
const THEMES: Dictionary = {
	2: {"terrain": ["channel"], "tides": ["low"], "kinds": "ggrn", "size": [7, 9]},
	3: {"terrain": ["causeway"], "tides": ["low"], "kinds": "ggrn", "size": [7, 10]},
	4: {"terrain": ["cliffs"], "tides": ["low"], "kinds": "ggrn", "size": [7, 10]},
	5: {"terrain": ["rocks"], "tides": ["low"], "kinds": "grrn", "size": [7, 10]},
	6: {"terrain": ["channel", "rocks", "pools", "cliffs"], "tides": ["quick"], "kinds": "ggrn", "size": [7, 10]},
	7: {"terrain": ["cliffs", "rocks", "pools", "channel"], "tides": ["spring"], "kinds": "ggrn", "size": [7, 10]},
	8: {"terrain": ["channel", "rocks", "pools", "causeway"], "tides": ["low", "quick", "spring"], "kinds": "gnnn", "size": [9, 11]},
	9: {"terrain": ["rocks", "cliffs", "pools", "channel"], "tides": ["low", "quick", "spring"], "kinds": "ggrn", "size": [8, 10], "extra": 2},
	10: {"terrain": ["pools", "rocks", "channel", "cliffs"], "tides": ["spring", "quick"], "kinds": "ggrnn", "size": [8, 10], "tight": true},
	11: {"terrain": ["rocks", "cliffs"], "tides": ["low", "spring", "quick"], "kinds": "grrr", "size": [8, 10]},
	12: {"terrain": ["channel", "causeway", "cliffs", "rocks", "pools"], "tides": ["low", "quick", "spring"], "kinds": "ggrnn", "size": [8, 11], "extra": 1},
	13: {"terrain": ["channel", "cliffs", "rocks", "pools"], "tides": ["quick", "spring"], "kinds": "ggrrnn", "size": [9, 11], "extra": 1, "tight": true},
	# Four beaches for each new unit. Your side gets it from the first; theirs from the third.
	14: {
		"terrain": ["channel", "pools", "rocks", "causeway"], "tides": ["low", "quick"], "kinds": "ggrn", "size": [7, 10],
		"blocks": [{"kinds": "ggcn", "new": "c"}, {"kinds": "ggpr", "new": "p"}, {"kinds": "ggfn", "new": "f"}],
	},
	15: {
		"terrain": ["channel", "causeway", "pools", "cliffs"], "tides": ["low", "quick", "spring"], "kinds": "ggrn", "size": [7, 10],
		"blocks": [{"kinds": "ggmn", "new": "m"}, {"kinds": "ggwr", "new": "w"}, {"kinds": "gmwcpf", "new": "w"}],
	},
}

const TIDES: Dictionary = {
	"low": [[0, 0, 1, 1], [0, 0, 1, 1, 1, 0], [0, 0, 0, 1, 1, 1], [0, 1, 1, 0], [0, 0, 1]],
	"quick": [[0, 1], [0, 1, 1], [0, 0, 1], [0, 1, 1, 0, 1], [0, 1, 0, 1, 1, 0]],
	"spring": [[0, 0, 1, 1, 2, 2], [0, 1, 2, 2, 1, 0], [0, 0, 1, 2, 2, 1, 0], [0, 1, 2, 1], [0, 0, 1, 2, 1]],
}


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--merge"):
		_merge(args.slice(args.find("--merge") + 1), false)
		quit(0)
		return
	if args.has("--append"):
		_merge(args.slice(args.find("--append") + 1), true)
		quit(0)
		return
	var from: int = int(_arg(args, "--from", "9"))
	var to: int = int(_arg(args, "--to", "100"))
	var out: String = _arg(args, "--out", "")
	var f: FileAccess = null
	if out != "":
		f = FileAccess.open(out, FileAccess.WRITE)
	for n: int in range(from, to + 1):
		var d: Dictionary = make_level(n - 1)
		if f != null:
			# One beach per line, written as it is found, so a long run can be split or resumed.
			f.store_line(JSON.stringify(d))
			f.flush()
		print("%3d %-18s ch%-2d target %.2f got %.2f  win %d/%d  rounds %d/%d  units %d v %d  skill %d" % [
			n, d["name"], TideCampaign.chapter_of(n - 1), d["_target"], d["_score"], d["_wins"], SHUFFLED,
			d["_rounds"], d["rounds"], d["_mine"], d["_theirs"], d["skill"]])
	if f != null:
		f.close()
	quit(0)


static func _arg(args: PackedStringArray, key: String, fallback: String) -> String:
	var at: int = args.find(key)
	return args[at + 1] if at >= 0 and at + 1 < args.size() else fallback


## Where the beach sits on the curve, 0 easy to 1 hard. It climbs across the game and
## within each chapter, and dips at the start of a chapter while the new idea is learned.
static func target(i: int) -> float:
	var c: int = TideCampaign.chapter_of(i)
	var ch: Array = TideCampaign.CHAPTERS[c]
	var p: int = i - int(ch[1])
	if THEMES[c].has("blocks"):
		# A new unit every four beaches, so the curve starts low again each time.
		return 0.22 + 0.12 * float(p % 4) - (0.06 if p % 4 == 0 else 0.0)
	var g: float = float(i - 8) / 91.0
	var t: float = 0.2 + 0.42 * g + 0.12 * float(p) / float(maxi(int(ch[2]) - 1, 1))
	if p == 0:
		t -= 0.08
	return clampf(t, 0.08, 0.8)


static func make_level(i: int) -> Dictionary:
	var c: int = TideCampaign.chapter_of(i)
	var p: int = i - int(TideCampaign.CHAPTERS[c][1])
	var want: float = target(i)
	# The first beach of a chapter teaches, so it must be easy to win. The finale doesn't teach.
	var intro: bool = p == 0 and c < TideCampaign.CHAPTERS.size() - 1
	if THEMES[c].has("blocks"):
		intro = p % 4 == 0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var kept: Array[Dictionary] = []
	var best: Dictionary = {}
	for attempt: int in TRIES:
		rng.seed = hash("tide wars beach %d try %d" % [i, attempt])
		var d: Dictionary = candidate(i, c, p, rng)
		var r: Dictionary = judge(d, intro)
		if r.is_empty():
			continue
		# Leave a few spare rounds past what the bot needs, fewer as the game goes on.
		var spare: int = int(round(lerpf(5.0, 2.0, float(i - 8) / 91.0)))
		var tight: int = maxi(int(r["_rounds"]) + spare, 6)
		if tight < int(d["rounds"]):
			var snug: Dictionary = d.duplicate(true)
			snug["rounds"] = tight
			var rs: Dictionary = judge(snug, intro)
			if not rs.is_empty():
				d = snug
				r = rs
		d.merge(r)
		kept.append(d)
		if best.is_empty() or absf(float(d["_score"]) - want) < absf(float(best["_score"]) - want):
			best = d
		if kept.size() >= (20 if LOOK_HARDER.has(i + 1) else KEEP) or absf(float(best["_score"]) - want) < 0.02:
			break
	if best.is_empty():
		push_error("no playable beach for level %d" % (i + 1))
		return {}
	best["_target"] = want
	best["name"] = NAMES[c][p]
	var tips: Array = TIPS[c]
	if THEMES[c].has("blocks"):
		best["hint"] = tips[p]
	else:
		best["hint"] = tips[0] if p == 0 else tips[1 + (p - 1) % (tips.size() - 1)]
	return best


# --- candidates ---

static func candidate(i: int, c: int, p: int, rng: RandomNumberGenerator) -> Dictionary:
	var theme: Dictionary = THEMES[c]
	var g: float = float(i - 8) / 91.0
	var size: Array = theme["size"]
	var w: int = rng.randi_range(7, int(size[0]))
	var h: int = rng.randi_range(9, int(size[1]))
	var terrains: Array = theme["terrain"]
	var feature: String = terrains[0] if p == 0 or rng.randf() < 0.5 else terrains[rng.randi() % terrains.size()]
	var tide_kinds: Array = theme["tides"]
	var tide_kind: String = tide_kinds[0] if p == 0 else tide_kinds[rng.randi() % tide_kinds.size()]
	var options: Array = TIDES[tide_kind]
	var tide: Array = options[rng.randi() % options.size()]
	var grid: Array[PackedInt32Array] = _dunes(w, h, rng)
	_apply(feature, grid, rng)
	if feature != "rocks" and rng.randf() < 0.25 + 0.3 * g:
		_apply("rocks", grid, rng)
	if not _good_ground(grid, tide, feature):
		return {}
	var mine: int = rng.randi_range(3, 4 if g < 0.5 else 5)
	var theirs: int = mine + int(theme.get("extra", 0)) + (rng.randi_range(-1, 1) if p > 0 else -1)
	theirs = clampi(theirs, 2, 7)
	var kinds: String = theme["kinds"]
	var units: Array[PackedStringArray] = []
	for y: int in h:
		var row: PackedStringArray = []
		row.resize(w)
		row.fill(".")
		units.append(row)
	var their_kinds: String = kinds
	var block: Dictionary = {}
	if theme.has("blocks"):
		block = theme["blocks"][p / 4]
		kinds = block["kinds"]
		their_kinds = kinds if p % 4 >= 2 else theme["kinds"]
	if not _place(grid, units, mine, kinds, false, rng) or not _place(grid, units, theirs, their_kinds, true, rng):
		return {}
	if not block.is_empty():
		_make_one(units, block["new"], rng)
		if p % 4 >= 2:
			_make_one(units, str(block["new"]).to_upper(), rng)
	var rounds: int = rng.randi_range(8, 13)
	if theme.get("tight", false):
		rounds -= 2
	var skill: int = 0 if (c == 2 and p < 4) or (p == 0 and c <= 4) else 1
	if not block.is_empty():
		skill = 0 if p % 4 == 0 else 1
	return {
		"tide": tide.duplicate(),
		"rounds": rounds,
		"skill": skill,
		"map": _map_rows(grid),
		"units": _unit_rows(units),
	}


## Rolling dunes, mirrored left to right, with open sea all round the edge.
static func _dunes(w: int, h: int, rng: RandomNumberGenerator) -> Array[PackedInt32Array]:
	var grid: Array[PackedInt32Array] = []
	for y: int in h:
		var row: PackedInt32Array = []
		row.resize(w)
		row.fill(1)
		grid.append(row)
	var hills: int = rng.randi_range(2, 4)
	for k: int in hills:
		var cx: float = rng.randf_range(1.0, (w - 1) * 0.5)
		var cy: float = rng.randf_range(1.0, h - 2.0)
		var peak: int = 3 if rng.randf() < 0.45 else 2
		var spread: float = rng.randf_range(0.9, 2.2)
		for y: int in h:
			for x: int in w:
				var dx: float = minf(absf(x - cx), absf((w - 1 - x) - cx))
				var dist: float = sqrt(dx * dx + (y - cy) * (y - cy)) / spread
				var v: int = peak - int(floor(dist))
				if v > grid[y][x]:
					grid[y][x] = v
	if rng.randf() < 0.5:
		# Half the beaches give both armies the same ground.
		for y: int in range(h / 2, h):
			grid[y] = grid[h - 1 - y].duplicate()
	_edge(grid)
	return grid


static func _edge(grid: Array[PackedInt32Array]) -> void:
	var h: int = grid.size()
	var w: int = grid[0].size()
	for y: int in h:
		for x: int in w:
			if x == 0 or y == 0 or x == w - 1 or y == h - 1:
				grid[y][x] = 0


static func _set_both(grid: Array[PackedInt32Array], x: int, y: int, v: int) -> void:
	var w: int = grid[0].size()
	grid[y][x] = v
	grid[y][w - 1 - x] = v


static func _apply(feature: String, grid: Array[PackedInt32Array], rng: RandomNumberGenerator) -> void:
	var h: int = grid.size()
	var w: int = grid[0].size()
	var mid: int = h / 2 + rng.randi_range(-1, 0)
	match feature:
		"channel":
			# A strip of sea across the middle with one or two fords of low sand.
			for x: int in range(1, w - 1):
				grid[mid][x] = 0
			var ford: int = rng.randi_range(1, (w - 1) / 2)
			_set_both(grid, ford, mid, 1)
			if rng.randf() < 0.4:
				var far: int = rng.randi_range(1, (w - 1) / 2)
				_set_both(grid, far, mid, 1)
		"causeway":
			# Two islands with only low sand between them, and sea beside that.
			for y: int in range(mid - 1, mid + 1):
				for x: int in range(1, w - 1):
					grid[y][x] = 0
			var lane: int = rng.randi_range(1, (w - 1) / 2)
			_set_both(grid, lane, mid - 1, 1)
			_set_both(grid, lane, mid, 1)
			for y: int in range(1, h - 1):
				for x: int in range(1, w - 1):
					if absi(y - mid) >= 2 and grid[y][x] > 0:
						grid[y][x] = mini(grid[y][x] + 1, 3)
		"cliffs":
			# A high shelf with a sheer drop to low sand and a single ramp.
			for y: int in h:
				for x: int in w:
					grid[y][x] = mini(grid[y][x], 2)
			var top: int = rng.randi_range(2, h - 5)
			var cx: int = rng.randi_range(1, (w - 1) / 2 - 1)
			for y: int in range(top, top + 2):
				for x: int in range(cx, cx + 2):
					_set_both(grid, x, y, 3)
			for y: int in range(top - 1, top + 3):
				for x: int in range(cx - 1, cx + 3):
					if y >= 1 and y < h - 1 and x >= 1 and x < w - 1 and grid[y][x] != 3:
						_set_both(grid, x, y, 1)
			var ramp_y: int = top - 1 if rng.randf() < 0.5 else top + 2
			if ramp_y >= 1 and ramp_y < h - 1:
				_set_both(grid, cx, ramp_y, 2)
		"rocks":
			var n: int = rng.randi_range(1, 3)
			for k: int in n:
				_set_both(grid, rng.randi_range(1, (w - 1) / 2), rng.randi_range(2, h - 3), TideBoard.ROCK)
		"pools":
			var n: int = rng.randi_range(1, 3)
			for k: int in n:
				_set_both(grid, rng.randi_range(1, (w - 1) / 2), rng.randi_range(2, h - 3), 0)
	_edge(grid)


## The tide has to matter without drowning the whole beach, and a cliff beach needs cliffs.
static func _good_ground(grid: Array[PackedInt32Array], tide: Array, feature: String) -> bool:
	var peak: int = 0
	for t: Variant in tide:
		peak = maxi(peak, int(t))
	var sand: int = 0
	var flooded: int = 0
	var cliffs: int = 0
	var h: int = grid.size()
	var w: int = grid[0].size()
	for y: int in range(1, h - 1):
		for x: int in range(1, w - 1):
			var v: int = grid[y][x]
			if v < 1 or v > 3:
				continue
			sand += 1
			if v <= peak:
				flooded += 1
			for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var n: int = grid[y + step.y][x + step.x]
				if n >= 1 and n <= 3 and absi(n - v) >= 2:
					cliffs += 1
	var share: float = float(flooded) / float(maxi(sand, 1))
	# On a causeway beach the islands stay dry on purpose; only the crossing floods.
	if share < (0.04 if feature == "causeway" else 0.2) or share > 0.75:
		return false
	return feature != "cliffs" or cliffs >= 4


## Puts count units on dry sand in the side's home rows.
static func _place(grid: Array[PackedInt32Array], units: Array[PackedStringArray], count: int,
		kinds: String, enemy: bool, rng: RandomNumberGenerator) -> bool:
	var h: int = grid.size()
	var w: int = grid[0].size()
	var spots: Array[Vector2i] = []
	var rows: Array = range(1, 4) if enemy else range(h - 4, h - 1)
	for y: int in rows:
		for x: int in range(1, w - 1):
			var v: int = grid[y][x]
			if v >= 1 and v <= 3 and units[y][x] == ".":
				spots.append(Vector2i(x, y))
	if spots.size() < count:
		return false
	for k: int in count:
		var at: int = rng.randi() % spots.size()
		var cell: Vector2i = spots[at]
		spots.remove_at(at)
		var ch: String = kinds[rng.randi() % kinds.length()]
		units[cell.y][cell.x] = ch.to_upper() if enemy else ch
	return true


## Makes sure the side that letter belongs to has at least one unit of that kind.
static func _make_one(units: Array[PackedStringArray], letter: String, rng: RandomNumberGenerator) -> void:
	var enemy: bool = letter == letter.to_upper()
	var mine: Array[Vector2i] = []
	for y: int in units.size():
		for x: int in units[y].size():
			var ch: String = units[y][x]
			if ch == letter:
				return
			if ch != "." and (ch == ch.to_upper()) == enemy:
				mine.append(Vector2i(x, y))
	var at: Vector2i = mine[rng.randi() % mine.size()]
	units[at.y][at.x] = letter


static func _map_rows(grid: Array[PackedInt32Array]) -> Array:
	var out: Array = []
	for row: PackedInt32Array in grid:
		var s: String = ""
		for v: int in row:
			s += "#" if v == TideBoard.ROCK else str(v)
		out.append(s)
	return out


static func _unit_rows(units: Array[PackedStringArray]) -> Array:
	var out: Array = []
	for row: PackedStringArray in units:
		out.append("".join(row))
	return out


# --- judging ---

## Empty when the beach is unfair or broken, else its numbers and a difficulty score.
static func judge(d: Dictionary, intro: bool) -> Dictionary:
	if d.is_empty():
		return {}
	var board: TideBoard = TideCampaign.build_def(d)
	for u: TideUnit in board.units:
		if board.is_flooded(u.cell):
			return {}
	if play(d, "pass", 0)["won"]:
		return {}
	var bot: Dictionary = play(d, "bot", 0)
	if not bot["won"] or int(bot["rounds"]) < 3:
		return {}
	var wins: int = 0
	var lost: int = 0
	var start: int = int(bot["start"])
	for s: int in range(1, SHUFFLED + 1):
		var r: Dictionary = play(d, "bot", s)
		if r["won"]:
			wins += 1
			lost += int(r["lost"])
	var rate: float = float(wins) / SHUFFLED
	if rate < (0.8 if intro else 0.5):
		return {}
	var lost_share: float = float(lost) / float(maxi(wins * start, 1))
	var clock: float = float(bot["rounds"]) / float(d["rounds"])
	return {
		"_score": 0.45 * (1.0 - rate) + 0.3 * lost_share + 0.25 * clock,
		"_wins": wins,
		"_rounds": bot["rounds"],
		"_mine": start,
		"_theirs": board.alive_count(TideUnit.ENEMY),
	}


## mode "bot" plays the player side with the rival's own logic, "pass" ends every player turn.
static func play(d: Dictionary, mode: String, run_seed: int) -> Dictionary:
	var b: TideBoard = TideCampaign.build_def(d)
	var start: int = b.alive_count(TideUnit.PLAYER)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = run_seed
	while b.state == TideBoard.State.PLAYING:
		if mode == "bot":
			if run_seed == 0:
				TideAi.play_turn(b, TideUnit.PLAYER, 1)
			else:
				_shuffled_turn(b, rng)
		b.end_turn()
		if b.state != TideBoard.State.PLAYING:
			break
		TideAi.play_turn(b, TideUnit.ENEMY, int(d["skill"]))
		b.end_turn()
	return {
		"won": b.state == TideBoard.State.WON,
		"rounds": mini(b.round_no, b.max_rounds),
		"start": start,
		"lost": b.lost_count(TideUnit.PLAYER),
	}


static func _shuffled_turn(b: TideBoard, rng: RandomNumberGenerator) -> void:
	var order: Array[TideUnit] = b.side_units(TideUnit.PLAYER)
	for i: int in range(order.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: TideUnit = order[i]
		order[i] = order[j]
		order[j] = tmp
	for u: TideUnit in order:
		if b.state != TideBoard.State.PLAYING:
			return
		if u.done():
			continue
		TideAi.apply(b, TideAi.best_for(b, u, 1))


# --- writing ---

## With keep, the beaches already in the data file stay and the new ones go after them.
static func _merge(files: PackedStringArray, keep: bool) -> void:
	var all: Array = []
	if keep:
		for d: Dictionary in TideCampaignData.LEVELS:
			all.append(d)
	for path: String in files:
		for line: String in FileAccess.get_file_as_string(path).split("\n", false):
			all.append(JSON.parse_string(line))
	var lines: PackedStringArray = [
		"class_name TideCampaignData",
		"extends RefCounted",
		"## Beaches 9 to %d, written by tools/make_campaign.gd. Same shape as TideLevels." % (all.size() + 8),
		"## Regenerate them with that tool rather than editing by hand, or check any hand edit",
		"## with tools/balance.gd.",
		"",
		"const LEVELS: Array[Dictionary] = [",
	]
	for d: Dictionary in all:
		lines.append("\t{")
		lines.append("\t\t\"name\": %s," % JSON.stringify(d["name"]))
		lines.append("\t\t\"hint\": %s," % JSON.stringify(d["hint"]))
		var tide: PackedStringArray = []
		for t: Variant in d["tide"]:
			tide.append(str(int(t)))
		lines.append("\t\t\"tide\": [%s]," % ", ".join(tide))
		lines.append("\t\t\"rounds\": %d," % int(d["rounds"]))
		lines.append("\t\t\"skill\": %d," % int(d["skill"]))
		for key: String in ["map", "units"]:
			lines.append("\t\t\"%s\": [" % key)
			for row: Variant in d[key]:
				lines.append("\t\t\t\"%s\"," % str(row))
			lines.append("\t\t],")
		lines.append("\t},")
	lines.append("]")
	var f: FileAccess = FileAccess.open("res://rules/tide_campaign_data.gd", FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	print("wrote %d beaches" % all.size())
