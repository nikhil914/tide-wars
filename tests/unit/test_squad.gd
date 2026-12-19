extends GutTest

const TEST_PATH: String = "user://test_squad_save.json"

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


func _all(_i: int) -> bool:
	return true


func _player_kinds(board: TideBoard) -> Array[int]:
	var out: Array[int] = []
	for u: TideUnit in board.side_units(TideUnit.PLAYER):
		out.append(int(u.kind))
	return out


func test_only_beaches_after_the_teaching_ones_take_a_crew() -> void:
	for i: int in TideLevels.count():
		assert_false(TideSquad.can_pick(i), "beach %d" % i)
	assert_true(TideSquad.can_pick(TideLevels.count()))
	assert_true(TideSquad.can_pick(TideCampaign.count() - 1))
	assert_false(TideSquad.can_pick(TideCampaign.count()))


func test_default_crew_matches_the_board_and_fits_the_budget() -> void:
	for i: int in range(TideLevels.count(), TideCampaign.count()):
		var crew: Array[int] = TideSquad.default_crew(i)
		assert_eq(crew, _player_kinds(TideCampaign.build(i)), "beach %d" % i)
		assert_eq(TideSquad.budget(i), TideSquad.cost(crew) + TideSquad.SPARE)
		assert_true(TideSquad.is_valid(i, crew, TideSquad.unlocked(i, _none)), "beach %d" % i)


func test_unlocked_kinds_grow_with_beaches_won() -> void:
	var lvl: int = TideLevels.count()
	var start: Array[int] = TideSquad.unlocked(lvl, _none)
	for k: int in TideSquad.default_crew(lvl):
		assert_has(start, k)
	var every: Array[int] = TideSquad.unlocked(lvl, _all)
	assert_eq(every.size(), TideSquad.ORDER.size())
	assert_gt(every.size(), start.size())


func test_a_crew_over_budget_or_the_wrong_size_or_locked_is_refused() -> void:
	var lvl: int = TideLevels.count()
	var allowed: Array[int] = TideSquad.unlocked(lvl, _all)
	var crew: Array = TideSquad.default_crew(lvl)
	var walruses: Array = []
	for k: Variant in crew:
		walruses.append(int(TideUnit.Kind.WALRUS))
	assert_false(TideSquad.is_valid(lvl, walruses, allowed))
	assert_false(TideSquad.is_valid(lvl, crew.slice(1), allowed))
	var only_grunts: Array[int] = [int(TideUnit.Kind.GRUNT)]
	var swapped: Array = crew.duplicate()
	swapped[0] = int(TideUnit.Kind.RUNNER)
	assert_false(TideSquad.is_valid(lvl, swapped, only_grunts))


func test_the_spare_point_buys_one_trade_up() -> void:
	var lvl: int = TideLevels.count()
	var crew: Array = TideSquad.default_crew(lvl)
	var allowed: Array[int] = TideSquad.unlocked(lvl, _all)
	var i: int = crew.find(int(TideUnit.Kind.GRUNT))
	if i < 0:
		i = crew.find(int(TideUnit.Kind.RUNNER))
	assert_true(i >= 0, "beach 9 has a 1-point unit")
	crew[i] = int(TideUnit.Kind.RAM)
	assert_true(TideSquad.is_valid(lvl, crew, allowed))


func test_a_picked_crew_stands_on_the_beach_tiles() -> void:
	var lvl: int = TideLevels.count()
	var plain: TideBoard = TideCampaign.build(lvl)
	var crew: Array = []
	for k: Variant in TideSquad.default_crew(lvl):
		crew.append(int(TideUnit.Kind.RUNNER))
	var board: TideBoard = TideCampaign.build(lvl, crew)
	var a: Array[TideUnit] = plain.side_units(TideUnit.PLAYER)
	var b: Array[TideUnit] = board.side_units(TideUnit.PLAYER)
	assert_eq(a.size(), b.size())
	for j: int in b.size():
		assert_eq(b[j].cell, a[j].cell)
		assert_eq(b[j].kind, TideUnit.Kind.RUNNER)
	var ea: Array[TideUnit] = plain.side_units(TideUnit.ENEMY)
	var eb: Array[TideUnit] = board.side_units(TideUnit.ENEMY)
	assert_eq(ea.size(), eb.size())
	for j: int in eb.size():
		assert_eq(eb[j].kind, ea[j].kind)
		assert_eq(eb[j].cell, ea[j].cell)


func test_a_picked_pelican_gets_its_sand() -> void:
	var lvl: int = TideLevels.count()
	var crew: Array = TideSquad.default_crew(lvl)
	crew[0] = int(TideUnit.Kind.PELICAN)
	var board: TideBoard = TideCampaign.build(lvl, crew)
	assert_eq(board.side_units(TideUnit.PLAYER)[0].piles, TideUnit.PILES)


func test_teaching_beaches_ignore_a_crew() -> void:
	var crew: Array = [int(TideUnit.Kind.WALRUS), int(TideUnit.Kind.WALRUS), int(TideUnit.Kind.WALRUS)]
	assert_eq(_player_kinds(TideCampaign.build(0, crew)), _player_kinds(TideCampaign.build(0)))


func test_cycle_wraps_both_ways() -> void:
	var allowed: Array[int] = [0, 2, 1]
	assert_eq(TideSquad.cycle(0, allowed, 1), 2)
	assert_eq(TideSquad.cycle(0, allowed, -1), 1)
	assert_eq(TideSquad.cycle(1, allowed, 1), 0)
	assert_eq(TideSquad.cycle(7, allowed, 1), 0)


func test_crew_is_saved_and_reloaded() -> void:
	var lvl: int = TideLevels.count()
	var crew: Array = TideSquad.default_crew(lvl)
	Save.set_crew(lvl, crew)
	Save.load_data()
	assert_eq(Save.crew(lvl), crew)
	assert_eq(Save.crew(lvl + 1), [])


func test_version_two_save_gets_an_empty_crew_list() -> void:
	var out: Dictionary = Save.migrate({"version": 2, "stars": {"0": 1}, "last_level": 1})
	assert_eq(out["version"], Save.VERSION)
	assert_eq(out["crews"], {})
	assert_eq(out["stars"], {"0": 1})


func test_the_view_uses_the_saved_crew_only_when_it_is_allowed() -> void:
	var lvl: int = TideLevels.count()
	var crew: Array = TideSquad.default_crew(lvl)
	var i: int = crew.find(int(TideUnit.Kind.GRUNT))
	crew[i] = int(TideUnit.Kind.RUNNER)
	Save.data["crews"] = {str(lvl): crew}
	assert_eq(TideView.picked_crew(lvl), crew)
	var bad: Array = crew.duplicate()
	bad[0] = int(TideUnit.Kind.WALRUS)
	Save.data["crews"] = {str(lvl): bad}
	assert_eq(TideView.picked_crew(lvl), [])


func test_the_crew_sheet_swaps_a_unit_and_starts_the_beach() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	add_child_autofree(main)
	await wait_physics_frames(2)
	var lvl: int = TideLevels.count()
	for i: int in lvl:
		Save.data["stars"][str(i)] = 1
	main.open_level(lvl)
	await wait_physics_frames(2)
	assert_not_null(main._crew_box)
	var crew: Array = TideSquad.default_crew(lvl)
	main._swap_crew(lvl, crew, 0, 1)
	await wait_physics_frames(2)
	var start: Button = null
	for c: Node in main._crew_box.get_children():
		if c is Button and (c as Button).text.strip_edges() == Strings.CREW_START:
			start = c
	assert_not_null(start)
	if start != null and not start.disabled:
		start.pressed.emit()
		await wait_physics_frames(2)
		assert_eq(Save.crew(lvl).size(), crew.size())
		assert_eq(main._screen, "game")
