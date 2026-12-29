extends GutTest


func test_text_colours_meet_contrast() -> void:
	for bg: Color in [Ui.BG, Ui.SURFACE, Ui.SURFACE_HI]:
		assert_gt(Ui.contrast(Ui.TEXT, bg), 4.5, "text on %s" % bg)
		assert_gt(Ui.contrast(Ui.MUTED, bg), 4.5, "muted text on %s" % bg)
	assert_gt(Ui.contrast(Ui.PRIMARY_INK, Ui.PRIMARY), 4.5, "primary button label")
	assert_gt(Ui.contrast(Ui.TEXT, Ui.SECONDARY), 4.5, "secondary button label")
	assert_gt(Ui.contrast(Ui.GOLD, Ui.SURFACE), 3.0, "gold stars")


func test_every_sound_is_built() -> void:
	for n: String in ["tap", "select", "step", "shove", "bonk", "undo", "splash", "tide",
			"good", "bad", "star1", "star2", "star3", "win", "lose", "sheet"]:
		assert_true(Sfx.has(n), n)


func test_every_level_has_tip_and_name_text() -> void:
	for i: int in TideLevels.count():
		assert_ne(TideLevels.hint(i), "", "hint %d" % i)
		assert_ne(TideLevels.level_name(i), "", "name %d" % i)


func test_help_cards_have_titles_and_text() -> void:
	assert_gt(Strings.HELP_CARDS.size(), 3)
	for card: Dictionary in Strings.HELP_CARDS:
		assert_ne(str(card.get("title", "")), "")
		assert_ne(str(card.get("text", "")), "")


func test_every_named_picture_loads() -> void:
	var names: Array[String] = ["title-scene", "shell", "badge-daily", "badge-rising", "result-win", "result-lose", "help-shove", "help-tide"]
	for p: String in TidePowers.ALL:
		names.append(TidePowers.picture(p))
	for n: String in names:
		assert_true(ResourceLoader.exists("res://art/%s.webp" % n), n)
		assert_not_null(Art.texture(n), n)


func test_help_pictures_match_a_card() -> void:
	var main: Script = load("res://main.gd")
	var titles: Array[String] = []
	for card: Dictionary in Strings.HELP_CARDS:
		titles.append(str(card["title"]))
	for title: String in main.HELP_ART:
		assert_has(titles, title)
