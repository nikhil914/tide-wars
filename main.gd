extends Shell


func app_title() -> String:
	return "Tide Wars"


func tagline() -> String:
	return Strings.TAGLINE


func accent() -> Color:
	return Ui.PRIMARY


func level_count() -> int:
	return TideCampaign.count()


func level_name(level: int) -> String:
	return TideCampaign.level_name(level)


func level_tip(level: int) -> String:
	return TideCampaign.hint(level) if level >= 0 and level < level_count() else ""


## Stretches of coast, each bringing one new kind of beach or tide.
func chapters() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ch: Array in TideCampaign.CHAPTERS:
		out.append({"name": ch[0], "first": ch[1], "count": ch[2], "tint": ch[3]})
	return out


func help_cards() -> Array[Dictionary]:
	if Save.simple_board():
		return Strings.HELP_CARDS
	var out: Array[Dictionary] = []
	for card: Dictionary in Strings.HELP_CARDS:
		if card["title"] == Strings.POWERS_TITLE or card["title"] == Strings.MUDFLAT_TITLE:
			var kinds: Array[TideUnit.Kind] = [TideUnit.Kind.CRAB, TideUnit.Kind.PELICAN, TideUnit.Kind.PUFFER]
			if card["title"] == Strings.MUDFLAT_TITLE:
				kinds = [TideUnit.Kind.MUDSKIPPER, TideUnit.Kind.WALRUS]
			var extra: Array[Texture2D] = []
			for kind: TideUnit.Kind in kinds:
				extra.append(Portraits.texture(kind, TideUnit.PLAYER))
			out.append({"title": card["title"], "text": card["text"], "pics": extra})
			continue
		if card["title"] != "Units":
			out.append(card)
			continue
		var pics: Array[Texture2D] = []
		for side: int in [TideUnit.PLAYER, TideUnit.ENEMY]:
			for kind: TideUnit.Kind in [TideUnit.Kind.GRUNT, TideUnit.Kind.RAM, TideUnit.Kind.RUNNER]:
				pics.append(Portraits.texture(kind, side))
		out.append({"title": card["title"], "text": Strings.UNITS_3D, "pics": pics})
	return out


func credits() -> Array:
	return [
		["Game, art and sound", "Made for Tide Wars. Every picture is drawn in code and every sound is generated when the game starts.", "Same licence as the game"],
		["Fredoka typeface", "The Fredoka Project Authors", "SIL Open Font License 1.1"],
		["Godot Engine", "Juan Linietsky, Ariel Manzur and contributors", "MIT licence"],
	]


func game_fills_screen() -> bool:
	return true


func make_game(level: int) -> Control:
	var view: TideView = TideView.new()
	view.setup(level)
	return view
