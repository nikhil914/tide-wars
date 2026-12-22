extends GutTest

const TEST_PATH: String = "user://test_save.json"
const NOW: int = 1800000000
const DAY: int = 86400


class FakePlay:
	extends RefCounted

	signal update_found(state: String, version: int, priority: int, flexible: bool, immediate: bool)
	signal update_progress(state: String)

	var calls: Array = []

	func check() -> void:
		calls.append("check")

	func start(immediate: bool) -> void:
		calls.append("immediate" if immediate else "flexible")

	func complete() -> void:
		calls.append("complete")

	func find(priority: int = 0, version: int = 11600, state: String = "available") -> void:
		update_found.emit(state, version, priority, true, true)


var _old_path: String
var _old_data: Dictionary
var _play: FakePlay
var _updater: PlayUpdater


func before_each() -> void:
	_old_path = Save.path
	_old_data = Save.data.duplicate(true)
	Save.path = TEST_PATH
	Save.data = Save.defaults()
	_play = FakePlay.new()
	_updater = PlayUpdater.new(_play)


func after_each() -> void:
	# Lets sheets take focus before the scene goes away.
	await get_tree().process_frame
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	Save.path = _old_path
	Save.data = _old_data


func _home() -> Shell:
	var main: Shell = load("res://main.tscn").instantiate()
	add_child_autofree(main)
	main._updates = _updater
	_updater.changed.connect(main._offer_update)
	return main


func _press(main: Shell, text: String) -> void:
	for b: Node in main._overlay.find_children("*", "Button", true, false):
		if (b as Button).text == text:
			(b as Button).pressed.emit()
			return
	fail_test("no %s button" % text)


func test_no_store_means_no_updates() -> void:
	var none: AppUpdater = AppUpdater.create()
	none.check()
	none.start()
	none.restart()
	assert_eq(none.state, AppUpdater.State.NONE)


func test_later_hides_a_version_for_three_days() -> void:
	assert_true(Save.update_due(11600, NOW))
	Save.put_off_update(11600, NOW)
	assert_false(Save.update_due(11600, NOW))
	assert_false(Save.update_due(11600, NOW + 3 * DAY - 1))
	assert_true(Save.update_due(11600, NOW + 3 * DAY))


func test_newer_version_ignores_later() -> void:
	Save.put_off_update(11600, NOW)
	assert_true(Save.update_due(11601, NOW + 1))
	assert_true(Save.update_due(11700, NOW + 1))
	assert_false(Save.update_due(11599, NOW + 1))


func test_version_codes_order_minor_ten_after_nine() -> void:
	assert_true(AppUpdater.is_due(11000, 10900, NOW, NOW), "1.10.0 is newer than 1.9.0")


func test_clock_set_back_shows_the_update() -> void:
	Save.put_off_update(11600, NOW)
	assert_true(Save.update_due(11600, NOW - DAY))


func test_later_survives_reload() -> void:
	Save.put_off_update(11600, NOW)
	Save.load_data()
	assert_false(Save.update_due(11600, NOW + DAY))


func test_immediate_needs_priority_four_and_permission() -> void:
	for priority: int in 6:
		assert_eq(AppUpdater.wants_immediate(priority, true), priority >= 4, "priority %d" % priority)
		assert_false(AppUpdater.wants_immediate(priority, false))


func test_priority_picks_the_flow() -> void:
	_play.find(3)
	_updater.start()
	_play.find(4)
	_updater.start()
	_play.update_found.emit("available", 11600, 5, true, false)
	_updater.start()
	assert_eq(_play.calls, ["flexible", "immediate", "flexible"])


func test_update_that_may_not_start_is_ignored() -> void:
	_play.update_found.emit("available", 11600, 0, false, true)
	assert_eq(_updater.state, AppUpdater.State.NONE)


func test_download_goes_from_available_to_ready() -> void:
	_play.find()
	assert_eq(_updater.state, AppUpdater.State.AVAILABLE)
	_updater.start()
	_play.update_progress.emit("downloading")
	assert_eq(_updater.state, AppUpdater.State.DOWNLOADING)
	_play.update_progress.emit("ready")
	assert_eq(_updater.state, AppUpdater.State.READY_TO_INSTALL)


func test_cancelled_or_failed_version_waits_for_the_next_launch() -> void:
	for end: String in ["cancelled", "failed"]:
		_updater = PlayUpdater.new(_play)
		_play.find()
		_play.update_progress.emit(end)
		assert_eq(_updater.state, AppUpdater.State.FAILED if end == "failed" else AppUpdater.State.NONE)
		_play.find()
		assert_eq(_updater.state, AppUpdater.State.NONE)
		_play.find(0, 11700)
		assert_eq(_updater.state, AppUpdater.State.AVAILABLE)


func test_running_download_resumes_only_if_immediate() -> void:
	_play.find(0, 11600, "downloading")
	assert_eq(_updater.state, AppUpdater.State.DOWNLOADING)
	_play.find(5, 11600, "downloading")
	assert_eq(_updater.state, AppUpdater.State.AVAILABLE)


func test_home_offers_the_update_and_later_puts_it_off() -> void:
	var main: Shell = _home()
	_play.find()
	assert_not_null(main._overlay)
	_press(main, Strings.LATER)
	assert_null(main._overlay)
	assert_eq(int(Save.data["update_later"]), 11600)
	main.show_title()
	assert_null(main._overlay)
	assert_eq(_play.calls, [])


func test_home_update_button_starts_the_download() -> void:
	var main: Shell = _home()
	_play.find()
	_press(main, Strings.UPDATE)
	assert_eq(_play.calls, ["flexible"])
	assert_null(main._overlay)


func test_prompts_wait_until_the_game_is_left() -> void:
	var main: Shell = _home()
	main.start_game(0)
	_play.find()
	assert_null(main._overlay)
	_play.update_progress.emit("ready")
	assert_null(main._overlay)
	main.show_levels()
	assert_null(main._overlay)
	main.show_title()
	assert_not_null(main._overlay)
	_press(main, Strings.RESTART)
	assert_eq(_play.calls, ["complete"])


func test_urgent_update_waits_for_home_too() -> void:
	var main: Shell = _home()
	main.start_game(0)
	_play.find(5)
	assert_eq(_play.calls, [])
	main.show_title()
	assert_eq(_play.calls, ["immediate"])


func test_open_sheet_is_not_replaced() -> void:
	var main: Shell = _home()
	main.show_help(-1)
	var help: Control = main._overlay
	_play.find()
	assert_eq(main._overlay, help)


func test_restart_is_offered_again_after_coming_back() -> void:
	var main: Shell = _home()
	_play.find(0, 11600, "ready")
	_press(main, Strings.LATER)
	main.show_title()
	assert_null(main._overlay)
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	assert_eq(_play.calls, ["check"])
	_play.find(0, 11600, "ready")
	assert_not_null(main._overlay)
