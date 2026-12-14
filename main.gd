extends Shell

const LEVELS_PER_CHAPTER: int = 4


func app_title() -> String:
	return "Tide Wars"


func tagline() -> String:
	return Strings.TAGLINE


func accent() -> Color:
	return Ui.PRIMARY


func level_count() -> int:
	return TideLevels.count()


func level_name(level: int) -> String:
	return TideLevels.level_name(level)


func level_tip(level: int) -> String:
	return TideLevels.hint(level) if level >= 0 and level < level_count() else ""


## Two stretches of coast: four calm beaches that teach, then four with rougher water.
func chapters() -> Array[Dictionary]:
	var names: Array[String] = ["Calm Shallows", "Rough Water"]
	var tints: Array[Color] = [Color("#13324a"), Color("#2a2550")]
	var out: Array[Dictionary] = []
	var first: int = 0
	var i: int = 0
	while first < level_count():
		var n: int = mini(LEVELS_PER_CHAPTER, level_count() - first)
		out.append({"name": names[mini(i, names.size() - 1)], "first": first, "count": n, "tint": tints[mini(i, tints.size() - 1)]})
		first += n
		i += 1
	return out


func help_cards() -> Array[Dictionary]:
	return Strings.HELP_CARDS


func credits() -> Array:
	return [
		["Game, art and sound", "Made for Tide Wars. Every picture is drawn in code and every sound is generated when the game starts.", "Same licence as the game"],
		["Fredoka typeface", "The Fredoka Project Authors", "SIL Open Font License 1.1"],
		["Godot Engine", "Juan Linietsky, Ariel Manzur and contributors", "MIT licence"],
	]


func make_game(level: int) -> Control:
	var view: TideView = TideView.new()
	view.setup(level)
	return view
