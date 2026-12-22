extends GutTest
## A match picked up from the save file has to be the match that was left.

const TEST_PATH: String = "user://test_resume_save.json"

var _old_path: String
var _old_data: Dictionary


func before_each() -> void:
	_old_path = Save.path
	_old_data = Save.data.duplicate(true)
	Save.path = TEST_PATH
	Save.data = Save.defaults()
	Save.data["sound"] = false
	Save.data["haptics"] = false
	Save.data["reduce_motion"] = true


func after_each() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	Save.path = _old_path
	Save.data = _old_data


func _main() -> Shell:
	var m: Shell = load("res://main.tscn").instantiate()
	add_child_autofree(m)
	return m


func _through_json(b: TideBoard) -> TideBoard:
	return TideBoard.from_dict(JSON.parse_string(JSON.stringify(b.to_dict())))


func test_a_board_survives_the_save_file() -> void:
	for i: int in [4, 60, 106, 118, 123]:
		var b: TideBoard = TideCampaign.build(i, [], {TideUnit.Kind.GRUNT: 3, TideUnit.Kind.PELICAN: 2})
		b.charges = {"surge": 2}
		b.tide_mods = {2: 1}
		TideAi.play_turn(b, TideUnit.PLAYER, 1)
		b.end_turn()
		TideAi.play_turn(b, TideUnit.ENEMY, 1)
		b.end_turn()
		if b.state != TideBoard.State.PLAYING:
			continue
		var back: TideBoard = _through_json(b)
		assert_not_null(back, "beach %d" % (i + 1))
		assert_eq(back.to_dict(), b.to_dict())
		assert_eq(TideForecast.make(back, 1), TideForecast.make(b, 1), "it plays on the same way")
		assert_eq(back.lost_count(TideUnit.PLAYER), b.lost_count(TideUnit.PLAYER))


func test_bad_saves_are_turned_down() -> void:
	var good: Dictionary = TideCampaign.build(4).to_dict()
	assert_null(TideBoard.from_dict({}))
	for key: String in ["heights", "units", "schedule", "start", "charges", "round"]:
		var bad: Dictionary = good.duplicate(true)
		bad.erase(key)
		assert_null(TideBoard.from_dict(bad), key)
	var short: Dictionary = good.duplicate(true)
	(short["heights"] as Array).pop_back()
	assert_null(TideBoard.from_dict(short))


func test_leaving_a_beach_keeps_it_for_later() -> void:
	var m: Shell = _main()
	m.start_game(4)
	var v: TideView = m._game
	assert_eq(m.resume_label(), "", "nothing played yet")
	v._tap_cell(v.board.side_units(TideUnit.PLAYER)[0].cell)
	v._tap_cell(v._reach[0])
	var left: Dictionary = v.board.to_dict()
	m.show_title()
	Save.load_data()
	assert_eq(m.resume_label(), "5")
	m.resume_match()
	assert_eq((m._game as TideView).board.to_dict(), left)


func test_a_finished_beach_is_not_offered_again() -> void:
	var m: Shell = _main()
	m.start_game(4)
	var v: TideView = m._game
	v.progressed.emit(v.board)
	assert_eq(m.resume_label(), "5")
	m._on_finished(false, 0, "")
	assert_eq(m.resume_label(), "")


func test_a_rising_tide_run_keeps_its_wave() -> void:
	for i: int in 12:
		Save.data["stars"][str(i)] = 3
	var m: Shell = _main()
	m.start_rising()
	var run_seed: int = m._run_seed
	m._on_finished(true, 3, "")
	m.show_title()
	assert_eq(m.resume_label(), Strings.RISING)
	m.resume_match()
	assert_eq(m._run, "rising")
	assert_eq(m._wave, 1)
	assert_eq(m._run_seed, run_seed)
	assert_eq(m._level, TideDaily.rising_level(run_seed, 1, Save.cleared))
