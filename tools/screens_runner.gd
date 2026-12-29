extends Node
## Drives the game through each screen and saves a picture of it. Started by tools/screens.gd.

const OUT: String = "res://docs/screenshots/"


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var save: Node = get_node("/root/Save")
	save.path = "user://screens_save.json"
	save.data = save.defaults()
	save.data["stars"] = {"0": 3, "1": 3, "2": 2, "3": 1}
	save.data["last_level"] = 4
	save.data["tips_seen"] = ["level_0", "level_1", "level_2", "pointer", "plan"]
	save.flush()
	var main: Shell = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(0.8)
	await _shot("1-home")

	main.show_levels()
	await _wait(0.6)
	await _shot("2-beaches")

	main.start_game(4)
	await _wait(0.6)
	await _shot("3-game-tip")
	var view: TideView = main._game
	view._dismiss_coach()
	var mine: Array[TideUnit] = view.board.side_units(TideUnit.PLAYER)
	view._tap_cell(mine[0].cell)
	await _wait(0.4)
	await _shot("4-game-move")

	view._select(null)
	view._end_player_turn()
	await _wait(4.0)
	await _shot("21-rival-plan")

	main.start_game(2)
	await _wait(0.3)
	view = main._game
	var u: TideUnit = view.board.side_units(TideUnit.PLAYER)[0]
	view._sel = u
	view._phase = TideView.Phase.OVER
	view.board.state = TideBoard.State.WON
	main._on_finished(true, 2, Strings.WIN_SAVED % [2, 3])
	await _wait(1.4)
	await _shot("5-win")

	main.start_game(1)
	await _wait(0.3)
	view = main._game
	view._phase = TideView.Phase.OVER
	view.board.state = TideBoard.State.LOST
	main._on_finished(false, 0, Strings.LOSE_ROUNDS_MANY % view.board.alive_count(TideUnit.ENEMY))
	await _wait(1.0)
	await _shot("6-fail")

	main.show_settings()
	await _wait(0.4)
	await _shot("7-settings")

	main.start_game(3)
	await _wait(0.3)
	main.show_help(3)
	await _wait(0.6)
	await _shot("8-help")
	main._close_overlay()

	for i: int in 42:
		save.data["stars"][str(i)] = 3 if i % 3 else 2
	save.data["last_level"] = 42
	main.show_levels()
	await _wait(0.6)
	await _shot("9-later-chapters")

	main.start_game(16)
	await _wait(0.6)
	await _shot("10-causeway")

	main.start_game(59)
	await _wait(0.6)
	view = main._game
	view._dismiss_coach()
	await _wait(0.3)
	await _shot("11-big-beach")

	main.start_game(99)
	await _wait(0.6)
	await _shot("12-last-beach")

	save.data["tips_seen"].append("level_106")
	main.start_game(106)
	await _wait(0.6)
	view = main._game
	for p: TideUnit in view.board.side_units(TideUnit.PLAYER):
		if p.kind == TideUnit.Kind.PELICAN:
			view._tap_cell(p.cell)
			break
	view._on_power()
	await _wait(0.6)
	await _shot("13-rock-pools")

	save.data["tips_seen"].append("level_118")
	main.start_game(118)
	await _wait(0.6)
	view = main._game
	for w: TideUnit in view.board.side_units(TideUnit.PLAYER):
		if w.kind == TideUnit.Kind.WALRUS:
			view._tap_cell(w.cell)
			break
	await _wait(0.6)
	await _shot("14-mudflats")

	for i: int in 40:
		save.data["stars"][str(i)] = 2
	save.data["xp"] = {str(TideUnit.Kind.GRUNT): 9, str(TideUnit.Kind.RUNNER): 21}
	main.show_levels()
	main.open_level(40)
	await _wait(0.8)
	var crew: Array = TideSquad.default_crew(40)
	main._swap_crew(40, crew, 0, 1)
	await _wait(0.5)
	await _shot("15-crew")

	save.data["shells"] = 180
	save.data["power_levels"] = {"surge": 2}
	for i: int in 60:
		save.data["stars"][str(i)] = 2
	main.show_levels()
	main.open_level(60)
	await _wait(0.8)
	var holder: Node = main._crew_box
	while holder != null and not (holder is ScrollContainer):
		holder = holder.get_parent()
	if holder != null:
		(holder as ScrollContainer).scroll_vertical = 2000
	await _wait(0.3)
	await _shot("16-powers")
	main._close_overlay()
	main.start_game(60)
	await _wait(0.6)
	view = main._game
	view._dismiss_coach()
	view._toggle_tide()
	await _wait(0.3)
	await _shot("17-tide-row")
	view._pick_power(TidePowers.SANDBAG if view.board.charges.has(TidePowers.SANDBAG) else view.board.charges.keys()[0])
	await _wait(0.4)
	await _shot("18-power-target")

	save.data["daily_streak"] = 3
	save.data["tide_best"] = 7
	main.show_title()
	await _wait(0.6)
	await _shot("19-title-modes")
	save.set_match({"level": 40, "run": "", "wave": 0, "seed": 0, "board": TideCampaign.build(40).to_dict()})
	main.show_title()
	await _wait(0.6)
	await _shot("22-title-resume")
	save.clear_match()
	main.start_rising()
	await _wait(0.4)
	main._on_finished(true, 2, "+10 Shells")
	main._wave = 3
	await _wait(0.6)
	await _shot("20-rising-wave")
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("saved ", name)
