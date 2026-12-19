extends GutTest

const TEST_PATH: String = "user://test_ranks_save.json"

var _old_path: String
var _old_data: Dictionary


func before_each() -> void:
	_old_path = Save.path
	_old_data = Save.data.duplicate(true)
	Save.path = TEST_PATH
	Save.data = Save.defaults()


func after_each() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	Save.path = _old_path
	Save.data = _old_data


func _flat(w: int, hgt: int) -> TideBoard:
	var b: TideBoard = TideBoard.new(w, hgt)
	for y: int in hgt:
		for x: int in w:
			b.set_height(Vector2i(x, y), 0 if x == 0 or y == 0 or x == w - 1 or y == hgt - 1 else 1)
	b.schedule = [0]
	b.max_rounds = 10
	return b


func test_ranks_follow_xp() -> void:
	assert_eq(TideRanks.rank_for(0), 1)
	assert_eq(TideRanks.rank_for(5), 1)
	assert_eq(TideRanks.rank_for(6), 2)
	assert_eq(TideRanks.rank_for(18), 3)
	assert_eq(TideRanks.rank_for(40), 4)
	assert_eq(TideRanks.rank_for(999), 4)
	assert_eq(TideRanks.xp_to_next(4), 2)
	assert_eq(TideRanks.xp_to_next(40), 0)


func test_every_kind_has_a_perk_per_rank_with_text() -> void:
	for k: int in TideRanks.PERKS:
		for r: int in range(2, TideRanks.MAX_RANK + 1):
			var p: String = TideRanks.perk_at(k, r)
			assert_ne(p, "", "kind %d rank %d" % [k, r])
			assert_true(Strings.PERK_TEXT.has(p), p)
		assert_eq(TideRanks.perk_at(k, 1), "")


func test_perks_change_the_unit() -> void:
	var g: TideUnit = TideUnit.new(TideUnit.Kind.GRUNT, TideUnit.PLAYER, Vector2i.ZERO)
	assert_eq(g.move_range(), 2)
	g.set_rank(2)
	assert_eq(g.move_range(), 3)
	assert_eq(g.force(), 1)
	g.set_rank(3)
	assert_eq(g.force(), 2)
	assert_eq(g.max_slide(), 99)
	g.set_rank(4)
	assert_eq(g.max_slide(), 1)
	var ram: TideUnit = TideUnit.new(TideUnit.Kind.RAM, TideUnit.PLAYER, Vector2i.ZERO)
	ram.set_rank(4)
	assert_eq(ram.max_slide(), 0)
	var crab: TideUnit = TideUnit.new(TideUnit.Kind.CRAB, TideUnit.PLAYER, Vector2i.ZERO)
	crab.set_rank(4)
	assert_eq(crab.force(), 0, "a crab still never shoves")
	var pel: TideUnit = TideUnit.new(TideUnit.Kind.PELICAN, TideUnit.PLAYER, Vector2i.ZERO)
	pel.set_rank(4)
	assert_eq(pel.piles, TideUnit.PILES + 2)
	assert_eq(pel.copy().rank, 4)


func test_an_anchored_ram_is_not_moved_by_a_shove() -> void:
	var b: TideBoard = _flat(6, 5)
	var ram: TideUnit = b.add(TideUnit.new(TideUnit.Kind.RAM, TideUnit.PLAYER, Vector2i(2, 2)))
	ram.set_rank(4)
	var foe: TideUnit = b.add(TideUnit.new(TideUnit.Kind.RAM, TideUnit.ENEMY, Vector2i(1, 2)))
	b.turn = TideUnit.ENEMY
	var res: Dictionary = b.push(foe, ram)
	assert_eq(ram.cell, Vector2i(2, 2))
	assert_false(res["drowned"])


func test_a_quick_puffer_can_burst_on_the_next_round() -> void:
	var b: TideBoard = _flat(7, 5)
	var puff: TideUnit = b.add(TideUnit.new(TideUnit.Kind.PUFFER, TideUnit.PLAYER, Vector2i(3, 2)))
	b.add(TideUnit.new(TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(5, 2)))
	b.add(TideUnit.new(TideUnit.Kind.GRUNT, TideUnit.PLAYER, Vector2i(4, 2)))
	assert_eq(b.burst(puff).size(), 1)
	b.end_turn()
	b.end_turn()
	assert_true(b.resting(puff), "a plain puffer rests")
	puff.set_rank(3)
	assert_false(b.resting(puff), "a quick puffer doesn't")


func test_drowning_an_enemy_credits_the_kind_that_did_it() -> void:
	var b: TideBoard = _flat(5, 5)
	var g: TideUnit = b.add(TideUnit.new(TideUnit.Kind.GRUNT, TideUnit.PLAYER, Vector2i(2, 2)))
	var foe: TideUnit = b.add(TideUnit.new(TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(3, 2)))
	b.add(TideUnit.new(TideUnit.Kind.RUNNER, TideUnit.ENEMY, Vector2i(2, 3)))
	var res: Dictionary = b.push(g, foe)
	assert_true(res["drowned"])
	assert_eq(b.credit, {int(TideUnit.Kind.GRUNT): 1})
	assert_eq(b.copy().credit, b.credit)


func test_a_won_beach_pays_xp_for_drownings_and_survivors() -> void:
	var b: TideBoard = _flat(5, 5)
	var g: TideUnit = b.add(TideUnit.new(TideUnit.Kind.GRUNT, TideUnit.PLAYER, Vector2i(2, 2)))
	b.add(TideUnit.new(TideUnit.Kind.RAM, TideUnit.PLAYER, Vector2i(1, 1)))
	var foe: TideUnit = b.add(TideUnit.new(TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(3, 2)))
	b.push(g, foe)
	assert_eq(b.state, TideBoard.State.WON)
	var xp: Dictionary = TideRanks.earned(b)
	assert_eq(xp[int(TideUnit.Kind.GRUNT)], 2)
	assert_eq(xp[int(TideUnit.Kind.RAM)], 1)


func test_xp_is_saved_and_reports_rank_ups() -> void:
	var g: int = int(TideUnit.Kind.GRUNT)
	assert_eq(Save.add_xp({g: 5}), [])
	assert_eq(Save.add_xp({g: 14}), [[g, 2], [g, 3]])
	Save.load_data()
	assert_eq(Save.xp(g), 19)
	assert_eq(Save.rank(g), 3)
	assert_eq(Save.ranks()[g], 3)


func test_ranks_apply_on_picked_beaches_only() -> void:
	var ranks: Dictionary = {}
	for k: int in TideRanks.PERKS:
		ranks[k] = 4
	for u: TideUnit in TideCampaign.build(0, [], ranks).side_units(TideUnit.PLAYER):
		assert_eq(u.rank, 1)
	for u: TideUnit in TideCampaign.build(TideLevels.count(), [], ranks).side_units(TideUnit.PLAYER):
		assert_eq(u.rank, 4)
	for u: TideUnit in TideCampaign.build(TideLevels.count(), [], ranks).side_units(TideUnit.ENEMY):
		assert_eq(u.rank, 1)


func test_version_three_save_gets_empty_xp() -> void:
	var out: Dictionary = Save.migrate({"version": 3, "stars": {"0": 2}, "crews": {"9": [0, 0]}})
	assert_eq(out["xp"], {})
	assert_eq(out["crews"], {"9": [0, 0]})


func test_the_crew_sheet_describes_a_kind_at_its_rank() -> void:
	var main_script: GDScript = load("res://main.gd")
	assert_eq(main_script._role(TideUnit.Kind.RUNNER, 1), "Walks 3, shoves 1")
	assert_eq(main_script._role(TideUnit.Kind.RUNNER, 3), "Walks 3, shoves 2")
	assert_eq(main_script._role(TideUnit.Kind.PELICAN, 4), "Walks 3, 5 piles of sand")
	assert_eq(main_script._role(TideUnit.Kind.CRAB, 2), "Walks 3, pulls a unit")
