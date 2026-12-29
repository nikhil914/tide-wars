extends GutTest
## The rival's plan has to match the turn the rival then plays, on every beach.

const TEST_PATH: String = "user://test_forecast_save.json"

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


## Checks one forecast against the rival's real turn, played on b.
func _check_turn(b: TideBoard, skill: int, what: String) -> void:
	var plan: Dictionary = TideForecast.make(b, skill)
	var ends: Dictionary = {}
	var alive: Array[bool] = []
	for i: int in b.units.size():
		alive.append(b.units[i].alive)
		ends[i] = b.units[i].cell
	for s: Dictionary in plan["steps"]:
		var route: Array[Vector2i] = s["route"]
		assert_eq(route[0], ends[s["unit"]], "%s: route starts at the unit" % what)
		ends[s["unit"]] = route.back()
		for h: Dictionary in s["hits"]:
			assert_eq(h["from"], ends[h["unit"]], "%s: hit starts at the unit" % what)
			ends[h["unit"]] = h["to"]
		if s["power"] == "pull":
			ends[s["unit"]] = route.back() * 2 - (s["hits"][0]["from"] as Vector2i)
	b.end_turn()
	TideAi.play_turn(b, TideUnit.ENEMY, skill)
	var swept: Array[TideUnit] = b.end_turn()
	var lost: Array[int] = []
	for i: int in b.units.size():
		if alive[i] and not b.units[i].alive:
			lost.append(i)
		if b.units[i].alive:
			assert_eq(b.units[i].cell, ends[i], "%s: unit %d ends where planned" % [what, i])
	assert_eq(plan["lost"], lost, "%s: losses" % what)
	assert_eq((plan["swept"] as Array).size(), swept.size(), "%s: swept" % what)


func test_the_plan_is_the_turn_the_rival_plays() -> void:
	for i: int in range(1, TideCampaign.count(), 3):
		var b: TideBoard = TideCampaign.build(i)
		for r: int in 3:
			if b.state != TideBoard.State.PLAYING:
				break
			TideAi.play_turn(b, TideUnit.PLAYER, 1)
			if b.state == TideBoard.State.PLAYING:
				_check_turn(b, TideCampaign.skill(i), "beach %d round %d" % [i + 1, r + 1])


func test_making_a_plan_leaves_the_board_alone() -> void:
	var b: TideBoard = TideCampaign.build(110)
	var before: Dictionary = b.to_dict()
	TideForecast.make(b, 1)
	assert_eq(b.to_dict(), before)
	assert_eq(b.turn, TideUnit.PLAYER)


func test_no_plan_on_the_rivals_turn() -> void:
	var b: TideBoard = TideCampaign.build(3)
	b.end_turn()
	assert_eq(TideForecast.make(b, 1), {})


func _view(level: int) -> TideView:
	var v: TideView = TideView.new()
	v.setup(level)
	v.size = Vector2(1000, 1500)
	add_child_autofree(v)
	return v


func _wait_plan(v: TideView) -> void:
	for i: int in 300:
		if not v.plan().is_empty():
			return
		await wait_physics_frames(1)


func test_the_view_shows_a_plan_and_makes_a_new_one_after_a_move() -> void:
	var v: TideView = _view(4)
	await _wait_plan(v)
	assert_eq(v.plan(), TideForecast.make(v.board, v._skill))
	v._tap_cell(v.board.side_units(TideUnit.PLAYER)[0].cell)
	v._tap_cell(v._reach[0])
	assert_eq(v.plan(), {}, "an old plan is never shown for a new board")
	await _wait_plan(v)
	assert_eq(v.plan(), TideForecast.make(v.board, v._skill))


func test_the_plan_can_be_hidden_and_stays_hidden() -> void:
	var v: TideView = _view(4)
	await _wait_plan(v)
	v._toggle_plan()
	await wait_physics_frames(20)
	assert_eq(v.plan(), {})
	assert_false(Save.show_plan())
	v._toggle_plan()
	await _wait_plan(v)
	assert_false(v.plan().is_empty())


func test_beach_one_has_no_plan() -> void:
	var v: TideView = _view(0)
	await wait_physics_frames(20)
	assert_null(v._plan_btn)
	assert_eq(v.plan(), {})


func test_units_in_the_plan_say_so_to_a_screen_reader() -> void:
	var v: TideView = _view(4)
	await _wait_plan(v)
	var said: bool = false
	for b: Button in v._cells:
		said = said or b.accessibility_name.contains("plans to go to")
	assert_true(said)


func test_the_button_bar_fits_the_screen_on_every_beach() -> void:
	for i: int in [1, 8, 106, 110, 118]:
		var v: TideView = _view(i)
		await wait_physics_frames(2)
		for u: TideUnit in v.board.side_units(TideUnit.PLAYER):
			v._tap_cell(u.cell)
			await wait_physics_frames(1)
			var bar: Control = v._end_btn.get_parent_control()
			assert_lte(bar.size.x, v.size.x + 0.5, "beach %d, %s" % [i + 1, TideUnit.NAMES[u.kind]])
			assert_lte(v._end_btn.position.x + v._end_btn.size.x, v.size.x + 0.5)
			v._select(null)
