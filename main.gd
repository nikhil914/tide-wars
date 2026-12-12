extends Shell


func app_title() -> String:
	return "Tide Wars"


func tagline() -> String:
	return "Shove the enemy into the sea before the tide takes you."


func accent() -> Color:
	return Color("#2b8fd6")


func level_count() -> int:
	return TideLevels.count()


func level_name(level: int) -> String:
	return TideLevels.level_name(level)


func make_game(level: int) -> Control:
	var view: TideView = TideView.new()
	view.setup(level)
	return view
