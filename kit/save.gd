extends Node
## Versioned JSON save in user://save.json. Keys are free-form per game.
##
## Version 1 held stars, sound and haptics. Version 2 adds reduce_motion, patterns,
## tips_seen and last_level. Version 3 adds crews, the crew picked for each beach.
## Version 4 adds xp, earned by each unit kind. Version 5 adds shells, power_levels and
## power_pick for tide powers. Version 6 adds daily_day, daily_streak, daily_pick and tide_best.
## Version 7 adds show_plan and match, the beach in play when the game was closed.
## Older saves are migrated on load and keep their stars.

signal changed

const DEFAULT_PATH: String = "user://save.json"
const VERSION: int = 7

var path: String = DEFAULT_PATH
var data: Dictionary = {}


func _ready() -> void:
	load_data()


static func defaults() -> Dictionary:
	return {
		"version": VERSION,
		"stars": {},
		"sound": true,
		"haptics": true,
		"reduce_motion": false,
		"patterns": false,
		"simple_board": false,
		"tips_seen": [],
		"last_level": 0,
		"crews": {},
		"xp": {},
		"shells": 0,
		"power_levels": {},
		"power_pick": [],
		"daily_day": -1,
		"daily_streak": 0,
		"tide_best": 0,
		"daily_pick": {},
		"show_plan": true,
		"match": {},
	}


func load_data() -> void:
	data = defaults()
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		data = migrate(parsed)


## Brings a saved dictionary from any older version up to VERSION.
static func migrate(old: Dictionary) -> Dictionary:
	var out: Dictionary = defaults()
	var from: int = int(old.get("version", 1))
	for key: Variant in old:
		if out.has(key):
			out[key] = old[key]
	if not (out["stars"] is Dictionary):
		out["stars"] = {}
	if not (out["tips_seen"] is Array):
		out["tips_seen"] = []
	if not (out["crews"] is Dictionary):
		out["crews"] = {}
	if not (out["xp"] is Dictionary):
		out["xp"] = {}
	if not (out["power_levels"] is Dictionary):
		out["power_levels"] = {}
	if not (out["power_pick"] is Array):
		out["power_pick"] = []
	out["shells"] = maxi(0, int(out["shells"])) if (out["shells"] is int or out["shells"] is float) else 0
	if from < 2:
		# Version 1 had no last level. Point it at the first beach not yet won.
		var stars_by_level: Dictionary = out["stars"]
		var next: int = 0
		while int(stars_by_level.get(str(next), 0)) > 0:
			next += 1
		out["last_level"] = next
	if not (out["daily_pick"] is Dictionary):
		out["daily_pick"] = {}
	if not (out["match"] is Dictionary):
		out["match"] = {}
	for key: String in ["daily_day", "daily_streak", "tide_best"]:
		var v: Variant = out[key]
		out[key] = int(v) if (v is int or v is float) else int(defaults()[key])
	out["version"] = VERSION
	return out


func flush() -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("Save: cannot write %s" % path)
		return
	f.store_string(JSON.stringify(data))
	f.close()
	changed.emit()


func get_value(key: String, fallback: Variant = null) -> Variant:
	return data.get(key, fallback)


func set_value(key: String, value: Variant) -> void:
	data[key] = value
	flush()


func stars(level: int) -> int:
	var all: Dictionary = data.get("stars", {})
	return int(all.get(str(level), 0))


func set_stars(level: int, value: int) -> void:
	var all: Dictionary = data.get("stars", {})
	if value > stars(level):
		all[str(level)] = value
		data["stars"] = all
		flush()


func total_stars() -> int:
	var total: int = 0
	var all: Dictionary = data.get("stars", {})
	for v: Variant in all.values():
		total += int(v)
	return total


func is_unlocked(level: int) -> bool:
	return level == 0 or stars(level - 1) > 0


func cleared(level: int) -> bool:
	return stars(level) > 0


## The beach Continue opens: the last one played, unless it is won and the next is open.
func continue_level(count: int) -> int:
	var at: int = clampi(int(data.get("last_level", 0)), 0, maxi(count - 1, 0))
	while cleared(at) and at + 1 < count and is_unlocked(at + 1):
		at += 1
	return at


func set_last_level(level: int) -> void:
	if int(data.get("last_level", -1)) != level:
		set_value("last_level", level)


## Unit kinds picked for a beach's starting tiles, or empty for the beach's own crew.
func crew(level: int) -> Array:
	var all: Dictionary = data.get("crews", {})
	var v: Variant = all.get(str(level), [])
	var out: Array = []
	if v is Array:
		for k: Variant in v:
			out.append(int(k))
	return out


func set_crew(level: int, kinds: Array) -> void:
	var all: Dictionary = data.get("crews", {})
	all[str(level)] = kinds.duplicate()
	data["crews"] = all
	flush()


## XP a unit kind has earned across all beaches.
func xp(kind: int) -> int:
	var all: Dictionary = data.get("xp", {})
	return int(all.get(str(kind), 0))


func rank(kind: int) -> int:
	return TideRanks.rank_for(xp(kind))


## Rank of every kind, as {kind: rank}.
func ranks() -> Dictionary:
	var out: Dictionary = {}
	for k: int in TideRanks.PERKS:
		out[k] = rank(k)
	return out


## Adds XP per kind ({kind: amount}). Returns [[kind, new rank], ...] for every rank gained.
func add_xp(gained: Dictionary) -> Array:
	var ups: Array = []
	if gained.is_empty():
		return ups
	var all: Dictionary = data.get("xp", {})
	for k: Variant in gained:
		var kind: int = int(k)
		var before: int = rank(kind)
		all[str(kind)] = xp(kind) + int(gained[k])
		data["xp"] = all
		for r: int in range(before + 1, rank(kind) + 1):
			ups.append([kind, r])
	flush()
	return ups


func shells() -> int:
	return int(data.get("shells", 0))


func add_shells(n: int) -> void:
	set_value("shells", maxi(0, shells() + n))


## Level of a tide power, 1 to TidePowers.MAX_LEVEL.
func power_level(p: String) -> int:
	var all: Dictionary = data.get("power_levels", {})
	return clampi(int(all.get(p, 1)), 1, TidePowers.MAX_LEVEL)


## Buys the next level of a power with Shells. False if it is at the top or Shells are short.
func upgrade_power(p: String) -> bool:
	var lvl: int = power_level(p)
	var cost: int = TidePowers.upgrade_cost(lvl)
	if lvl >= TidePowers.MAX_LEVEL or shells() < cost:
		return false
	var all: Dictionary = data.get("power_levels", {})
	all[p] = lvl + 1
	data["power_levels"] = all
	data["shells"] = shells() - cost
	flush()
	return true


func power_pick() -> Array:
	var v: Variant = data.get("power_pick", [])
	return (v as Array).duplicate() if v is Array else []


func set_power_pick(picked: Array) -> void:
	set_value("power_pick", picked.duplicate())


## Records a daily beach win today. Returns the Shells it paid, or 0 if today's was already won.
func win_daily(day: int) -> int:
	var last: int = int(data.get("daily_day", -1))
	if last == day:
		return 0
	var streak: int = TideDaily.streak_after(last, int(data.get("daily_streak", 0)), day)
	data["daily_day"] = day
	data["daily_streak"] = streak
	var paid: int = TideDaily.daily_pay(streak)
	data["shells"] = shells() + paid
	flush()
	return paid


## The daily beach for a day, picked once by pick (Callable() -> int) and kept all day.
func daily_level(day: int, pick: Callable) -> int:
	var saved: Variant = data.get("daily_pick", {})
	if saved is Dictionary and int((saved as Dictionary).get("day", -1)) == day:
		return int((saved as Dictionary).get("level", 0))
	var lvl: int = pick.call()
	set_value("daily_pick", {"day": day, "level": lvl})
	return lvl


func daily_done(day: int) -> bool:
	return int(data.get("daily_day", -1)) == day


func daily_streak() -> int:
	return int(data.get("daily_streak", 0))


func tide_best() -> int:
	return int(data.get("tide_best", 0))


func note_tide_wave(waves: int) -> void:
	if waves > tide_best():
		set_value("tide_best", waves)


## The unfinished match, or empty. The game decides what goes in it.
func saved_match() -> Dictionary:
	var v: Variant = data.get("match", {})
	return v if v is Dictionary else {}


func set_match(m: Dictionary) -> void:
	set_value("match", m)


func clear_match() -> void:
	if not saved_match().is_empty():
		set_value("match", {})


func show_plan() -> bool:
	return bool(data.get("show_plan", true))


func sound_on() -> bool:
	return bool(data.get("sound", true))


func haptics_on() -> bool:
	return bool(data.get("haptics", true))


func reduce_motion() -> bool:
	return bool(data.get("reduce_motion", false))


func patterns() -> bool:
	return bool(data.get("patterns", false))


## The flat board from the first release, for slower phones or anyone who prefers it.
func simple_board() -> bool:
	return bool(data.get("simple_board", false))


func tip_seen(id: String) -> bool:
	var seen: Array = data.get("tips_seen", [])
	return seen.has(id)


func mark_tip(id: String) -> void:
	var seen: Array = data.get("tips_seen", [])
	if not seen.has(id):
		seen.append(id)
		set_value("tips_seen", seen)


func reset_tips() -> void:
	set_value("tips_seen", [])
