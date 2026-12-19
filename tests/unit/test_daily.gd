extends GutTest

const TEST_PATH: String = "user://test_daily_save.json"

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


func _none(_i: int) -> bool:
	return false


func _upto_20(i: int) -> bool:
	return i <= 20


func test_day_numbers_count_whole_days() -> void:
	var a: int = TideDaily.day_number({"year": 2026, "month": 12, "day": 31})
	var b: int = TideDaily.day_number({"year": 2027, "month": 1, "day": 1})
	assert_eq(b - a, 1)
	assert_eq(TideDaily.day_number({"year": 1970, "month": 1, "day": 2}), 1)


func test_modes_open_after_winning_beach_nine() -> void:
	assert_false(TideDaily.is_open(_none))
	assert_false(TideDaily.is_open(func(i: int) -> bool: return i < TideLevels.count()))
	assert_true(TideDaily.is_open(_upto_20))


func test_the_daily_beach_is_fixed_for_a_day_and_open() -> void:
	for day: int in range(20000, 20040):
		var lvl: int = TideDaily.daily_level(day, 30)
		assert_true(lvl >= TideLevels.count() and lvl <= 30, "day %d gave %d" % [day, lvl])
		assert_eq(TideDaily.daily_level(day, 30), lvl)
	var seen: Dictionary = {}
	for day: int in range(20000, 20040):
		seen[TideDaily.daily_level(day, 30)] = true
	assert_gt(seen.size(), 5, "days give different beaches")


func test_streaks_grow_on_back_to_back_days_and_reset_after_a_gap() -> void:
	assert_eq(TideDaily.streak_after(-1, 0, 100), 1)
	assert_eq(TideDaily.streak_after(99, 3, 100), 4)
	assert_eq(TideDaily.streak_after(100, 4, 100), 4)
	assert_eq(TideDaily.streak_after(97, 6, 100), 1)
	assert_eq(TideDaily.daily_pay(1), 60)
	assert_eq(TideDaily.daily_pay(3), 80)
	assert_eq(TideDaily.daily_pay(30), 100)


func test_a_daily_win_pays_once_a_day() -> void:
	assert_eq(Save.win_daily(100), 60)
	assert_eq(Save.win_daily(100), 0)
	assert_eq(Save.win_daily(101), 70)
	assert_eq(Save.daily_streak(), 2)
	assert_eq(Save.shells(), 130)
	assert_true(Save.daily_done(101))
	assert_eq(Save.win_daily(105), 60)
	assert_eq(Save.daily_streak(), 1)


func test_the_daily_pick_is_saved_for_the_day() -> void:
	var calls: Array[int] = [0]
	var pick: Callable = func() -> int:
		calls[0] += 1
		return 12
	assert_eq(Save.daily_level(50, pick), 12)
	assert_eq(Save.daily_level(50, func() -> int: return 99), 12)
	assert_eq(calls[0], 1)
	assert_eq(Save.daily_level(51, func() -> int: return 14), 14)


func test_rising_tide_draws_from_won_beaches_and_climbs() -> void:
	for wave: int in 12:
		var lvl: int = TideDaily.rising_level(7, wave, _upto_20)
		assert_true(lvl >= TideLevels.count() and lvl <= 20)
	assert_eq(TideDaily.rising_offset(0), 0)
	assert_eq(TideDaily.rising_offset(2), 0)
	assert_eq(TideDaily.rising_offset(3), 1)
	assert_eq(TideDaily.rising_offset(6), 2)
	assert_eq(TideDaily.rising_offset(60), TideDaily.RISE_CAP)


func test_raising_the_schedule_never_floods_the_top_sand() -> void:
	var b: TideBoard = TideCampaign.build(TideLevels.count())
	var before: Array[int] = b.schedule.duplicate()
	TideDaily.raise_schedule(b, 2)
	for i: int in before.size():
		assert_eq(b.schedule[i], maxi(before[i], mini(before[i] + 2, 2)))
		assert_true(b.schedule[i] <= 2 or b.schedule[i] == before[i])


func test_best_wave_only_goes_up() -> void:
	Save.note_tide_wave(4)
	Save.note_tide_wave(2)
	assert_eq(Save.tide_best(), 4)


func test_version_five_save_gets_daily_fields() -> void:
	var out: Dictionary = Save.migrate({"version": 5, "shells": 40, "tide_best": "x"})
	assert_eq(out["daily_day"], -1)
	assert_eq(out["daily_streak"], 0)
	assert_eq(out["tide_best"], 0)
	assert_eq(out["daily_pick"], {})
	assert_eq(out["shells"], 40)


func test_title_shows_the_modes_once_open_and_a_rising_run_plays() -> void:
	for i: int in 12:
		Save.data["stars"][str(i)] = 1
	var main: Node = load("res://main.tscn").instantiate()
	add_child_autofree(main)
	await wait_physics_frames(2)
	main.show_title()
	await wait_physics_frames(1)
	var names: Array[String] = []
	for b: Node in main.find_children("*", "Button", true, false):
		names.append((b as Button).text.strip_edges())
	assert_has(names, Strings.DAILY)
	assert_has(names, Strings.RISING)
	main.start_rising()
	await wait_physics_frames(2)
	assert_eq(main._screen, "game")
	assert_eq(main._run, "rising")
	main._on_finished(true, 2, "")
	await wait_physics_frames(2)
	assert_eq(main._wave, 1)
	assert_eq(Save.tide_best(), 1)
	main._on_finished(false, 0, "")
	await wait_physics_frames(2)
	assert_eq(Save.tide_best(), 1)
