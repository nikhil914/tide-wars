extends Node
## Versioned JSON save in user://save.json. Keys are free-form per game.

signal changed

const PATH: String = "user://save.json"
const VERSION: int = 1

var data: Dictionary = {}


func _ready() -> void:
	load_data()


func load_data() -> void:
	data = {"version": VERSION, "stars": {}, "sound": true, "haptics": true}
	if not FileAccess.file_exists(PATH):
		return
	var text: String = FileAccess.get_file_as_string(PATH)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		var d: Dictionary = parsed
		data.merge(d, true)
	data["version"] = VERSION


func flush() -> void:
	var f: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Save: cannot write %s" % PATH)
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


func sound_on() -> bool:
	return bool(data.get("sound", true))


func haptics_on() -> bool:
	return bool(data.get("haptics", true))
