extends GutTest

const TEST_PATH: String = "user://test_powers_save.json"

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


## A 7x5 beach: sea round the edge, low sand (1) next to it, high sand (2) inside.
func _beach() -> TideBoard:
	var b: TideBoard = TideBoard.new(7, 5)
	for y: int in 5:
		for x: int in 7:
			var edge: bool = x == 0 or y == 0 or x == 6 or y == 4
			var inner: bool = x >= 2 and x <= 4 and y == 2
			b.set_height(Vector2i(x, y), 0 if edge else (2 if inner else 1))
	b.schedule = [0]
	b.max_rounds = 10
	for p: String in TidePowers.ALL:
		b.charges[p] = 1
	return b


func _first_of_chapter(ch: int) -> int:
	return int(TideCampaign.CHAPTERS[ch][1])


func test_powers_open_by_chapter_from_beach_nine() -> void:
	assert_eq(TidePowers.opened(TideLevels.count() - 1), [])
	assert_eq(TidePowers.opened(TideLevels.count()), [TidePowers.SURGE])
	assert_eq(TidePowers.opened(_first_of_chapter(4)), [TidePowers.SURGE, TidePowers.EBB, TidePowers.SANDBAG])
	assert_eq(TidePowers.opened(_first_of_chapter(8)).size(), TidePowers.ALL.size())


func test_loadout_keeps_the_pick_and_fills_with_the_newest() -> void:
	var lvl: int = _first_of_chapter(8)
	assert_eq(TidePowers.loadout(lvl, []), [TidePowers.SHIELD, TidePowers.RIPTIDE])
	assert_eq(TidePowers.loadout(lvl, ["ebb"]), [TidePowers.EBB, TidePowers.SHIELD])
	assert_eq(TidePowers.loadout(lvl, ["ebb", "surge", "sandbag"]), [TidePowers.EBB, TidePowers.SURGE])
	assert_eq(TidePowers.loadout(TideLevels.count(), ["shield"]), [TidePowers.SURGE])


func test_beaches_pay_shells() -> void:
	assert_eq(TidePowers.pay(true, true, 3), 70)
	assert_eq(TidePowers.pay(true, false, 3), 10)
	assert_eq(TidePowers.pay(false, true, 0), 5)


func test_surge_raises_the_next_tide_and_drowns_low_units() -> void:
	var b: TideBoard = _beach()
	var low: TideUnit = b.add(TideUnit.new(TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(1, 1)))
	b.add(TideUnit.new(TideUnit.Kind.GRUNT, TideUnit.PLAYER, Vector2i(3, 2)))
	b.add(TideUnit.new(TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(2, 2)))
	assert_false(b.floods_next(Vector2i(1, 1)))
	assert_false(TidePowers.use(b, TidePowers.SURGE).is_empty())
	assert_true(b.floods_next(Vector2i(1, 1)))
	assert_eq(b.charges[TidePowers.SURGE], 0)
	assert_true(TidePowers.use(b, TidePowers.SURGE).is_empty(), "no charges left")
	b.end_turn()
	b.end_turn()
	assert_false(low.alive)
	assert_eq(b.tide_on(b.round_no + 1), 0, "only one round is raised")


func test_ebb_lowers_the_next_tide_but_not_below_zero() -> void:
	var b: TideBoard = _beach()
	b.schedule = [0, 1]
	assert_eq(b.tide_on(2), 1)
	TidePowers.use(b, TidePowers.EBB)
	assert_eq(b.tide_on(2), 0)
	var c: TideBoard = _beach()
	TidePowers.use(c, TidePowers.EBB)
	assert_eq(c.tide_on(2), 0)


func test_sandbag_raises_a_tile_but_not_rock_or_top_sand() -> void:
	var b: TideBoard = _beach()
	b.set_height(Vector2i(5, 3), TideBoard.ROCK)
	b.set_height(Vector2i(5, 1), 3)
	var cells: Array[Vector2i] = TidePowers.targets(b, TidePowers.SANDBAG)
	assert_false(cells.has(Vector2i(5, 3)))
	assert_false(cells.has(Vector2i(5, 1)))
	assert_true(TidePowers.use(b, TidePowers.SANDBAG, Vector2i(5, 3)).is_empty())
	assert_false(TidePowers.use(b, TidePowers.SANDBAG, Vector2i(1, 1)).is_empty())
	assert_eq(b.height_at(Vector2i(1, 1)), 2)


func test_riptide_drags_an_enemy_into_the_sea() -> void:
	var b: TideBoard = _beach()
	b.add(TideUnit.new(TideUnit.Kind.GRUNT, TideUnit.PLAYER, Vector2i(3, 2)))
	var foe: TideUnit = b.add(TideUnit.new(TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(1, 1)))
	b.add(TideUnit.new(TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(4, 2)))
	assert_true(TidePowers.targets(b, TidePowers.RIPTIDE).has(Vector2i(1, 1)))
	var res: Dictionary = TidePowers.use(b, TidePowers.RIPTIDE, Vector2i(1, 1))
	assert_true(res["drowned"])
	assert_false(foe.alive)
	assert_eq(b.credit, {}, "the sea took it, not a unit")


func test_riptide_skips_an_enemy_with_no_lower_ground() -> void:
	var b: TideBoard = TideBoard.new(3, 3)
	for y: int in 3:
		for x: int in 3:
			b.set_height(Vector2i(x, y), 1)
	b.charges[TidePowers.RIPTIDE] = 1
	b.set_height(Vector2i(1, 0), TideBoard.ROCK)
	b.set_height(Vector2i(0, 1), TideBoard.ROCK)
	b.set_height(Vector2i(2, 1), TideBoard.ROCK)
	b.set_height(Vector2i(1, 2), 2)
	b.add(TideUnit.new(TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(1, 1)))
	assert_eq(TidePowers.targets(b, TidePowers.RIPTIDE), [])


func test_a_shield_holds_against_shoves_for_the_round() -> void:
	var b: TideBoard = _beach()
	var mine: TideUnit = b.add(TideUnit.new(TideUnit.Kind.GRUNT, TideUnit.PLAYER, Vector2i(2, 1)))
	var walrus: TideUnit = b.add(TideUnit.new(TideUnit.Kind.WALRUS, TideUnit.ENEMY, Vector2i(3, 1)))
	var ram: TideUnit = b.add(TideUnit.new(TideUnit.Kind.RAM, TideUnit.ENEMY, Vector2i(3, 3)))
	assert_false(TidePowers.use(b, TidePowers.SHIELD, mine.cell).is_empty())
	assert_true(b.shielded(mine))
	b.end_turn()
	var res: Dictionary = b.push(walrus, mine)
	assert_false(res["drowned"])
	assert_eq(mine.cell, Vector2i(2, 1))
	b.end_turn()
	assert_false(b.shielded(mine), "it lasts one round")
	assert_true(ram.alive)


func test_powers_only_work_on_the_players_turn_and_copy_with_the_board() -> void:
	var b: TideBoard = _beach()
	b.add(TideUnit.new(TideUnit.Kind.GRUNT, TideUnit.PLAYER, Vector2i(3, 2)))
	b.add(TideUnit.new(TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(2, 2)))
	TidePowers.use(b, TidePowers.SURGE)
	var c: TideBoard = b.copy()
	assert_eq(c.charges, b.charges)
	assert_eq(c.tide_mods, b.tide_mods)
	b.end_turn()
	assert_true(TidePowers.use(b, TidePowers.EBB).is_empty())


func test_shells_buy_power_levels() -> void:
	assert_eq(Save.power_level("surge"), 1)
	assert_false(Save.upgrade_power("surge"))
	Save.add_shells(400)
	assert_true(Save.upgrade_power("surge"))
	assert_eq(Save.power_level("surge"), 2)
	assert_eq(Save.shells(), 300)
	assert_true(Save.upgrade_power("surge"))
	assert_eq(Save.shells(), 50)
	assert_false(Save.upgrade_power("surge"), "top level")
	Save.load_data()
	assert_eq(Save.power_level("surge"), 3)


func test_version_four_save_gets_no_shells_yet() -> void:
	var out: Dictionary = Save.migrate({"version": 4, "xp": {"0": 7}, "shells": "lots"})
	assert_eq(out["shells"], 0)
	assert_eq(out["power_levels"], {})
	assert_eq(out["power_pick"], [])
	assert_eq(out["xp"], {"0": 7})


func test_the_view_brings_powers_and_undo_gives_a_charge_back() -> void:
	var lvl: int = TideLevels.count()
	var v: TideView = TideView.new()
	v.setup(lvl)
	v.size = Vector2(1080, 1500)
	add_child_autofree(v)
	await wait_physics_frames(2)
	assert_eq(v.board.charges, {TidePowers.SURGE: 1})
	assert_not_null(v._tide_btn)
	v._toggle_tide()
	assert_true(v._tide_row.visible)
	v._pick_power(TidePowers.SURGE)
	assert_eq(v.board.charges[TidePowers.SURGE], 0)
	assert_eq(v.board.tide_mods.get(v.board.round_no + 1, 0), 1)
	v._on_undo()
	assert_eq(v.board.charges[TidePowers.SURGE], 1)


func test_teaching_beaches_have_no_tide_button() -> void:
	var v: TideView = TideView.new()
	v.setup(0)
	v.size = Vector2(1080, 1500)
	add_child_autofree(v)
	await wait_physics_frames(1)
	assert_null(v._tide_btn)
