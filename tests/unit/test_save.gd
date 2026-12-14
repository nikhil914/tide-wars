extends GutTest

const TEST_PATH: String = "user://test_save.json"

var _old_path: String
var _old_data: Dictionary


func before_each() -> void:
	_old_path = Save.path
	_old_data = Save.data.duplicate(true)
	Save.path = TEST_PATH
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	Save.load_data()


func after_each() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	Save.path = _old_path
	Save.data = _old_data


func test_fresh_save_has_defaults() -> void:
	assert_eq(Save.data["version"], Save.VERSION)
	assert_eq(Save.total_stars(), 0)
	assert_true(Save.sound_on())
	assert_false(Save.reduce_motion())
	assert_eq(Save.continue_level(8), 0)


func test_version_one_save_keeps_stars_and_points_at_next_beach() -> void:
	var out: Dictionary = Save.migrate({"stars": {"0": 3, "1": 2}, "sound": false, "haptics": true})
	assert_eq(out["version"], Save.VERSION)
	assert_eq(out["stars"], {"0": 3, "1": 2})
	assert_false(out["sound"])
	assert_eq(out["last_level"], 2)
	assert_eq(out["tips_seen"], [])
	assert_false(out["reduce_motion"])


func test_migrate_repairs_bad_types() -> void:
	var out: Dictionary = Save.migrate({"version": 2, "stars": "oops", "tips_seen": 5, "last_level": 3})
	assert_eq(out["stars"], {})
	assert_eq(out["tips_seen"], [])
	assert_eq(out["last_level"], 3)


func test_saved_file_survives_reload() -> void:
	Save.set_stars(0, 2)
	Save.mark_tip("level_0")
	Save.load_data()
	assert_eq(Save.stars(0), 2)
	assert_true(Save.tip_seen("level_0"))


func test_stars_only_go_up() -> void:
	Save.set_stars(0, 2)
	Save.set_stars(0, 1)
	assert_eq(Save.stars(0), 2)
	Save.set_stars(0, 3)
	assert_eq(Save.stars(0), 3)


func test_next_beach_unlocks_after_a_win() -> void:
	assert_true(Save.is_unlocked(0))
	assert_false(Save.is_unlocked(1))
	Save.set_stars(0, 1)
	assert_true(Save.is_unlocked(1))
	assert_false(Save.is_unlocked(2))


func test_continue_moves_past_won_beaches() -> void:
	Save.set_stars(0, 3)
	Save.set_stars(1, 1)
	Save.set_last_level(0)
	assert_eq(Save.continue_level(8), 2)
	Save.set_last_level(1)
	assert_eq(Save.continue_level(8), 2)


func test_continue_stays_on_unwon_beach() -> void:
	Save.set_stars(0, 3)
	Save.set_last_level(1)
	assert_eq(Save.continue_level(8), 1)


func test_continue_stops_at_last_beach() -> void:
	for i: int in 8:
		Save.set_stars(i, 3)
	Save.set_last_level(7)
	assert_eq(Save.continue_level(8), 7)


func test_tips_reset() -> void:
	Save.mark_tip("pointer")
	Save.mark_tip("pointer")
	assert_eq((Save.data["tips_seen"] as Array).size(), 1)
	Save.reset_tips()
	assert_false(Save.tip_seen("pointer"))
