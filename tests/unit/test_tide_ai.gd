extends GutTest


func _board(rows: Array, tide: Array = [0]) -> TideBoard:
	var b: TideBoard = TideBoard.new(str(rows[0]).length(), rows.size())
	for y: int in b.h:
		var row: String = rows[y]
		for x: int in b.w:
			b.set_height(Vector2i(x, y), TideBoard.ROCK if row[x] == "#" else int(row[x]))
	var s: Array[int] = []
	for t: Variant in tide:
		s.append(int(t))
	b.schedule = s
	return b


func _grunt(b: TideBoard, side: int, x: int, y: int) -> TideUnit:
	return b.add(TideUnit.new(TideUnit.Kind.GRUNT, side, Vector2i(x, y)))


func test_rival_takes_free_drowning_shove() -> void:
	var b: TideBoard = _board([
		"00000",
		"01110",
		"01110",
		"01110",
		"00000",
	])
	var p: TideUnit = _grunt(b, TideUnit.PLAYER, 2, 1)
	_grunt(b, TideUnit.PLAYER, 1, 3)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 2, 2)
	b.end_turn()
	for skill: int in 2:
		var step: Dictionary = TideAi.next_step(b, TideUnit.ENEMY, skill)
		assert_eq(step["unit"], e)
		assert_eq(step["target"], p, "skill %d" % skill)
	TideAi.play_turn(b, TideUnit.ENEMY, 0)
	assert_false(p.alive)


func test_rival_walks_off_tile_about_to_flood() -> void:
	var b: TideBoard = _board([
		"0000000",
		"0111220",
		"0000220",
		"0000000",
	], [0, 1])
	_grunt(b, TideUnit.PLAYER, 5, 2)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 2, 1)
	b.end_turn()
	assert_true(b.floods_next(e.cell))
	TideAi.play_turn(b, TideUnit.ENEMY, 0)
	assert_eq(e.cell, Vector2i(4, 1))
	b.end_turn()
	assert_true(e.alive)


func test_play_turn_leaves_every_unit_done() -> void:
	var b: TideBoard = _board([
		"0000000",
		"0122210",
		"0111110",
		"0111110",
		"0122210",
		"0000000",
	], [0, 0, 1])
	_grunt(b, TideUnit.PLAYER, 2, 4)
	_grunt(b, TideUnit.PLAYER, 4, 4)
	b.add(TideUnit.new(TideUnit.Kind.RAM, TideUnit.ENEMY, Vector2i(3, 1)))
	b.add(TideUnit.new(TideUnit.Kind.RUNNER, TideUnit.ENEMY, Vector2i(1, 1)))
	_grunt(b, TideUnit.ENEMY, 5, 1)
	b.end_turn()
	TideAi.play_turn(b, TideUnit.ENEMY, 1)
	for u: TideUnit in b.side_units(TideUnit.ENEMY):
		assert_true(u.done(), "%s at %s" % [TideUnit.NAMES[u.kind], u.cell])
	assert_true(TideAi.next_step(b, TideUnit.ENEMY, 1).is_empty())


func test_skilled_rival_avoids_tile_where_it_can_be_shoved_in() -> void:
	# The dune at (3, 1) is the best spot for a careless rival, but the player can step
	# below it and shove it north into the sea. (2, 2) is just as close and safe.
	var rows: Array = [
		"000000",
		"011210",
		"011110",
		"000000",
	]
	var picks: Array[Vector2i] = []
	for skill: int in 2:
		var b: TideBoard = _board(rows)
		var p: TideUnit = _grunt(b, TideUnit.PLAYER, 4, 2)
		var e: TideUnit = _grunt(b, TideUnit.ENEMY, 1, 1)
		b.end_turn()
		var step: Dictionary = TideAi.next_step(b, TideUnit.ENEMY, skill)
		picks.append(step["move"])
		var after: TideBoard = b.copy()
		after.move(after.units[1], step["move"])
		assert_eq(TideAi._threatened(after, after.units[1]), skill == 0, "skill %d" % skill)
		assert_true(e.alive and p.alive)
	assert_eq(picks[0], Vector2i(3, 1))
	assert_ne(picks[1], Vector2i(3, 1))


func test_player_side_shove_sets_up_a_finish() -> void:
	# One grunt shoves the foe to the shore, the other walks over and finishes it.
	var b: TideBoard = _board([
		"0000000",
		"0111110",
		"0111110",
		"0111110",
		"0000000",
	])
	_grunt(b, TideUnit.PLAYER, 2, 2)
	_grunt(b, TideUnit.PLAYER, 3, 3)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 3, 2)
	TideAi.play_turn(b, TideUnit.PLAYER, 1)
	assert_false(e.alive)
	assert_eq(b.state, TideBoard.State.WON)


func test_rival_crab_pulls_a_foe_onto_flooding_sand() -> void:
	var b: TideBoard = _board([
		"0000000",
		"0222220",
		"0211120",
		"0222220",
		"0000000",
	], [0, 0, 1])
	b.add(TideUnit.new(TideUnit.Kind.CRAB, TideUnit.ENEMY, Vector2i(3, 2)))
	var p: TideUnit = _grunt(b, TideUnit.PLAYER, 3, 1)
	b.round_no = 2
	b.end_turn()
	var step: Dictionary = TideAi.next_step(b, TideUnit.ENEMY, 1)
	assert_eq(step.get("power", ""), "pull")
	assert_eq(step["target"], p)
	TideAi.apply(b, step)
	assert_true(b.floods_next(p.cell))


func test_rival_pelican_lifts_a_friend_above_the_tide() -> void:
	var b: TideBoard = _board([
		"00000",
		"02220",
		"02120",
		"02220",
		"00000",
	], [0, 1])
	b.add(TideUnit.new(TideUnit.Kind.PELICAN, TideUnit.ENEMY, Vector2i(2, 1)))
	var g: TideUnit = _grunt(b, TideUnit.ENEMY, 2, 2)
	g.moved = true
	g.acted = true
	_grunt(b, TideUnit.PLAYER, 1, 3)
	b.end_turn()
	g.moved = true
	g.acted = true
	var step: Dictionary = TideAi.next_step(b, TideUnit.ENEMY, 1)
	assert_eq(step.get("power", ""), "pile")
	assert_eq(step["tile"], Vector2i(2, 2))


func test_rival_puffer_bursts_foes_into_the_sea() -> void:
	var b: TideBoard = _board([
		"00000",
		"01110",
		"01110",
		"01110",
		"00000",
	])
	var f: TideUnit = b.add(TideUnit.new(TideUnit.Kind.PUFFER, TideUnit.ENEMY, Vector2i(2, 2)))
	_grunt(b, TideUnit.PLAYER, 1, 2)
	_grunt(b, TideUnit.PLAYER, 3, 2)
	b.end_turn()
	var step: Dictionary = TideAi.next_step(b, TideUnit.ENEMY, 1)
	assert_eq(step["unit"], f)
	assert_eq(step.get("power", ""), "burst")
	TideAi.apply(b, step)
	assert_eq(b.state, TideBoard.State.LOST, "both swept off")


func test_rival_walrus_shoves_a_line_into_the_sea() -> void:
	var b: TideBoard = _board([
		"111110",
		"111110",
		"111110",
	])
	var w: TideUnit = b.add(TideUnit.new(TideUnit.Kind.WALRUS, TideUnit.ENEMY, Vector2i(2, 1)))
	_grunt(b, TideUnit.PLAYER, 3, 1)
	_grunt(b, TideUnit.PLAYER, 4, 1)
	b.end_turn()
	var step: Dictionary = TideAi.next_step(b, TideUnit.ENEMY, 1)
	assert_eq(step["unit"], w)
	TideAi.apply(b, step)
	assert_eq(b.alive_count(TideUnit.PLAYER), 1, "the far one went in")
	assert_not_null(b.unit_at(Vector2i(4, 1)), "the near one was carried along")


func test_rival_mudskipper_leaps_the_channel() -> void:
	var b: TideBoard = _board([
		"0000000",
		"0110110",
		"0110110",
		"0000000",
	])
	var m: TideUnit = b.add(TideUnit.new(TideUnit.Kind.MUDSKIPPER, TideUnit.ENEMY, Vector2i(2, 1)))
	_grunt(b, TideUnit.PLAYER, 5, 1)
	b.end_turn()
	var step: Dictionary = TideAi.next_step(b, TideUnit.ENEMY, 1)
	assert_eq(step["unit"], m)
	TideAi.apply(b, step)
	assert_eq(b.state, TideBoard.State.LOST, "leapt across and shoved it in")
