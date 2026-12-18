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


func _unit(b: TideBoard, kind: TideUnit.Kind, side: int, x: int, y: int) -> TideUnit:
	return b.add(TideUnit.new(kind, side, Vector2i(x, y)))


func _grunt(b: TideBoard, side: int, x: int, y: int) -> TideUnit:
	return _unit(b, TideUnit.Kind.GRUNT, side, x, y)


# --- flooding ---

func test_height_zero_is_always_sea() -> void:
	var b: TideBoard = _board(["0123"])
	assert_true(b.is_flooded(Vector2i(0, 0)))
	assert_false(b.is_flooded(Vector2i(1, 0)))


func test_tide_floods_tiles_at_or_below_its_level() -> void:
	var b: TideBoard = _board(["0123"], [2])
	assert_true(b.is_flooded(Vector2i(1, 0)))
	assert_true(b.is_flooded(Vector2i(2, 0)))
	assert_false(b.is_flooded(Vector2i(3, 0)))


func test_explicit_level_overrides_current_tide() -> void:
	var b: TideBoard = _board(["0123"], [0])
	assert_true(b.is_flooded(Vector2i(2, 0), 2))
	assert_false(b.is_flooded(Vector2i(2, 0)))


func test_rock_never_floods() -> void:
	var b: TideBoard = _board(["#1"], [3])
	assert_false(b.is_flooded(Vector2i(0, 0)))
	assert_true(b.is_rock(Vector2i(0, 0)))


func test_off_board_counts_as_water() -> void:
	var b: TideBoard = _board(["22"])
	assert_true(b.is_flooded(Vector2i(-1, 0)))
	assert_true(b.is_flooded(Vector2i(2, 0)))
	assert_true(b.is_flooded(Vector2i(0, 1)))
	assert_eq(b.height_at(Vector2i(5, 5)), -1)


# --- walking ---

func test_reachable_respects_move_range() -> void:
	var b: TideBoard = _board(["111111"])
	var g: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	var n: TideUnit = _unit(b, TideUnit.Kind.RUNNER, TideUnit.PLAYER, 5, 0)
	var r: TideUnit = _unit(b, TideUnit.Kind.RAM, TideUnit.PLAYER, 3, 0)
	assert_eq(b.reachable(g), [Vector2i(1, 0), Vector2i(2, 0)] as Array[Vector2i])
	assert_eq(b.reachable(r).size(), 2)
	assert_true(b.reachable(n).has(Vector2i(4, 0)))
	assert_false(b.reachable(n).has(Vector2i(3, 0)), "runner cannot pass the ram")


func test_runner_reaches_three_tiles() -> void:
	var b: TideBoard = _board(["11111"])
	var n: TideUnit = _unit(b, TideUnit.Kind.RUNNER, TideUnit.PLAYER, 0, 0)
	assert_true(b.reachable(n).has(Vector2i(3, 0)))
	assert_false(b.reachable(n).has(Vector2i(4, 0)))


func test_reachable_climbs_one_at_a_time() -> void:
	var b: TideBoard = _board(["123"])
	var g: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	assert_eq(b.reachable(g), [Vector2i(1, 0), Vector2i(2, 0)] as Array[Vector2i])


func test_reachable_cannot_climb_two() -> void:
	var b: TideBoard = _board(["13"])
	var g: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	assert_eq(b.reachable(g).size(), 0)


func test_reachable_may_drop_any_height() -> void:
	var b: TideBoard = _board(["31"])
	var g: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	assert_eq(b.reachable(g), [Vector2i(1, 0)] as Array[Vector2i])


func test_reachable_blocked_by_rock_units_and_water() -> void:
	var b: TideBoard = _board(["1#1", "111", "101"])
	var g: TideUnit = _grunt(b, TideUnit.PLAYER, 1, 1)
	_grunt(b, TideUnit.ENEMY, 2, 1)
	var tiles: Array[Vector2i] = b.reachable(g)
	assert_false(tiles.has(Vector2i(1, 0)), "rock")
	assert_false(tiles.has(Vector2i(2, 1)), "unit")
	assert_false(tiles.has(Vector2i(1, 2)), "water")
	assert_true(tiles.has(Vector2i(0, 0)))
	assert_true(tiles.has(Vector2i(0, 2)))


func test_reachable_avoids_tiles_under_the_tide() -> void:
	var b: TideBoard = _board(["212"], [1])
	var g: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	assert_eq(b.reachable(g).size(), 0)


func test_move_walks_and_marks_moved() -> void:
	var b: TideBoard = _board(["111"])
	var g: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	assert_true(b.move(g, Vector2i(2, 0)))
	assert_eq(g.cell, Vector2i(2, 0))
	assert_true(g.moved)
	assert_false(b.move(g, Vector2i(1, 0)), "only one walk per turn")


func test_move_rejects_out_of_range() -> void:
	var b: TideBoard = _board(["1111"])
	var g: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	assert_false(b.move(g, Vector2i(3, 0)))
	assert_eq(g.cell, Vector2i(0, 0))


func test_move_rejects_wrong_turn() -> void:
	var b: TideBoard = _board(["111"])
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 0, 0)
	assert_false(b.move(e, Vector2i(1, 0)))
	assert_eq(e.cell, Vector2i(0, 0))


# --- shoving ---

func test_shove_into_flooded_tile_drowns() -> void:
	var b: TideBoard = _board(["1110"])
	var p: TideUnit = _grunt(b, TideUnit.PLAYER, 1, 0)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 2, 0)
	var preview: Dictionary = b.preview_push(p, e)
	assert_true(preview["drowned"])
	assert_eq(preview["path"], [Vector2i(3, 0)] as Array[Vector2i])
	assert_eq(e.cell, Vector2i(2, 0), "preview changes nothing")
	var result: Dictionary = b.push(p, e)
	assert_true(result["drowned"])
	assert_false(e.alive)
	assert_true(p.acted)


func test_shove_off_the_edge_drowns() -> void:
	var b: TideBoard = _board(["22"])
	var p: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 1, 0)
	var result: Dictionary = b.push(p, e)
	assert_true(result["drowned"])
	assert_eq(result["path"], [Vector2i(2, 0)] as Array[Vector2i])
	assert_false(e.alive)


func test_shove_onto_dry_sand_just_moves() -> void:
	var b: TideBoard = _board(["1121"])
	var p: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 1, 0)
	var result: Dictionary = b.push(p, e)
	assert_false(result["drowned"])
	assert_eq(e.cell, Vector2i(2, 0), "a shove may push up one height")
	assert_true(e.alive)


func test_shove_blocked_by_rock() -> void:
	var b: TideBoard = _board(["11#0"])
	var p: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 1, 0)
	var result: Dictionary = b.push(p, e)
	assert_false(result["drowned"])
	assert_eq((result["path"] as Array).size(), 0)
	assert_eq(e.cell, Vector2i(1, 0))
	assert_true(p.acted, "a blocked shove still uses the action")


func test_shove_blocked_by_unit() -> void:
	var b: TideBoard = _board(["1110"])
	var p: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 1, 0)
	_grunt(b, TideUnit.ENEMY, 2, 0)
	assert_false(b.preview_push(p, e)["drowned"])
	b.push(p, e)
	assert_eq(e.cell, Vector2i(1, 0))


func test_shove_blocked_by_cliff() -> void:
	var b: TideBoard = _board(["113"])
	var p: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 1, 0)
	b.push(p, e)
	assert_eq(e.cell, Vector2i(1, 0))


func test_ram_shoves_two_tiles() -> void:
	var b: TideBoard = _board(["11110"])
	var r: TideUnit = _unit(b, TideUnit.Kind.RAM, TideUnit.PLAYER, 0, 0)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 1, 0)
	var preview: Dictionary = b.preview_push(r, e)
	assert_eq(preview["path"], [Vector2i(2, 0), Vector2i(3, 0)] as Array[Vector2i])
	assert_false(preview["drowned"])
	var b2: TideBoard = _board(["1110"])
	var r2: TideUnit = _unit(b2, TideUnit.Kind.RAM, TideUnit.PLAYER, 0, 0)
	var e2: TideUnit = _grunt(b2, TideUnit.ENEMY, 1, 0)
	assert_true(b2.push(r2, e2)["drowned"], "second tile is the sea")


func test_ram_force_stops_early_at_obstacle() -> void:
	var b: TideBoard = _board(["111#"])
	var r: TideUnit = _unit(b, TideUnit.Kind.RAM, TideUnit.PLAYER, 0, 0)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 1, 0)
	b.push(r, e)
	assert_eq(e.cell, Vector2i(2, 0))


func test_ram_only_ever_slides_one() -> void:
	var b: TideBoard = _board(["11110"])
	var p: TideUnit = _unit(b, TideUnit.Kind.RAM, TideUnit.PLAYER, 0, 0)
	var e: TideUnit = _unit(b, TideUnit.Kind.RAM, TideUnit.ENEMY, 1, 0)
	b.push(p, e)
	assert_eq(e.cell, Vector2i(2, 0))
	assert_true(e.alive)


func test_push_rejects_wrong_turn_and_non_neighbours() -> void:
	var b: TideBoard = _board(["11110"])
	var p: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 1, 0)
	var far: TideUnit = _grunt(b, TideUnit.ENEMY, 3, 0)
	assert_true(b.push(e, p).is_empty(), "enemy cannot shove on the player's turn")
	assert_true(b.push(p, far).is_empty(), "too far away")
	assert_true(far.alive)
	assert_false(p.acted)


func test_push_targets_lists_neighbours_of_both_sides() -> void:
	var b: TideBoard = _board(["111", "111"])
	var p: TideUnit = _grunt(b, TideUnit.PLAYER, 1, 0)
	_grunt(b, TideUnit.PLAYER, 0, 0)
	_grunt(b, TideUnit.ENEMY, 1, 1)
	_grunt(b, TideUnit.ENEMY, 2, 1)
	assert_eq(b.push_targets(p).size(), 2)
	p.acted = true
	assert_eq(b.push_targets(p).size(), 0)


func test_drowning_last_enemy_wins() -> void:
	var b: TideBoard = _board(["110"])
	var p: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 1, 0)
	b.push(p, e)
	assert_eq(b.state, TideBoard.State.WON)
	assert_false(b.move(p, Vector2i(1, 0)), "nothing moves once the game is over")


# --- turns and tide ---

func test_end_turn_order_and_tide_change() -> void:
	var b: TideBoard = _board(["222", "222"], [0, 1])
	var p: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 2, 1)
	b.move(p, Vector2i(1, 0))
	assert_eq(b.turn, TideUnit.PLAYER)
	b.end_turn()
	assert_eq(b.turn, TideUnit.ENEMY)
	assert_eq(b.round_no, 1)
	assert_eq(b.tide(), 0)
	b.move(e, Vector2i(2, 0))
	assert_true(e.moved)
	b.end_turn()
	assert_eq(b.turn, TideUnit.PLAYER)
	assert_eq(b.round_no, 2)
	assert_eq(b.tide(), 1)
	assert_false(p.moved, "player units are ready again")
	b.end_turn()
	assert_false(e.moved, "enemy units are ready again")


func test_schedule_repeats() -> void:
	var b: TideBoard = _board(["2"], [0, 1, 2])
	assert_eq(b.tide_on(1), 0)
	assert_eq(b.tide_on(3), 2)
	assert_eq(b.tide_on(4), 0)
	assert_eq(b.tide_on(6), 2)


func test_rising_tide_drowns_units_at_round_end() -> void:
	var b: TideBoard = _board(["12", "12"], [0, 1])
	var low: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	var high: TideUnit = _grunt(b, TideUnit.PLAYER, 1, 0)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 1, 1)
	assert_eq(b.end_turn().size(), 0, "nothing drowns when the player passes")
	var drowned: Array[TideUnit] = b.end_turn()
	assert_eq(drowned, [low] as Array[TideUnit])
	assert_false(low.alive)
	assert_true(high.alive)
	assert_true(e.alive)
	assert_eq(b.state, TideBoard.State.PLAYING)


func test_floods_next_and_rounds_to_change() -> void:
	var b: TideBoard = _board(["123"], [0, 0, 1, 2])
	assert_eq(b.rounds_to_change(), 2)
	assert_false(b.floods_next(Vector2i(0, 0)))
	b.round_no = 2
	assert_eq(b.rounds_to_change(), 1)
	assert_true(b.floods_next(Vector2i(0, 0)))
	assert_false(b.floods_next(Vector2i(1, 0)))
	b.round_no = 3
	assert_true(b.floods_next(Vector2i(1, 0)))
	assert_false(b.floods_next(Vector2i(0, 0)), "already under water")
	b.round_no = 4
	assert_eq(b.rounds_to_change(), 1, "drops back to the start of the schedule")


func test_flat_tide_never_changes() -> void:
	var b: TideBoard = _board(["1"], [1, 1])
	assert_eq(b.rounds_to_change(), 0)


func test_loss_when_tide_takes_every_player_unit() -> void:
	var b: TideBoard = _board(["12"], [0, 1])
	_grunt(b, TideUnit.PLAYER, 0, 0)
	_grunt(b, TideUnit.ENEMY, 1, 0)
	b.end_turn()
	b.end_turn()
	assert_eq(b.state, TideBoard.State.LOST)


func test_win_when_tide_takes_every_enemy() -> void:
	var b: TideBoard = _board(["12"], [0, 1])
	_grunt(b, TideUnit.ENEMY, 0, 0)
	_grunt(b, TideUnit.PLAYER, 1, 0)
	b.end_turn()
	b.end_turn()
	assert_eq(b.state, TideBoard.State.WON)


func test_both_armies_drowning_together_is_a_loss() -> void:
	var b: TideBoard = _board(["11"], [0, 1])
	_grunt(b, TideUnit.ENEMY, 0, 0)
	_grunt(b, TideUnit.PLAYER, 1, 0)
	b.end_turn()
	b.end_turn()
	assert_eq(b.state, TideBoard.State.LOST)


func test_round_limit_loses() -> void:
	var b: TideBoard = _board(["22"])
	b.max_rounds = 2
	_grunt(b, TideUnit.PLAYER, 0, 0)
	_grunt(b, TideUnit.ENEMY, 1, 0)
	assert_eq(b.rounds_left(), 2)
	b.end_turn()
	b.end_turn()
	assert_eq(b.state, TideBoard.State.PLAYING)
	assert_eq(b.rounds_left(), 1)
	b.end_turn()
	b.end_turn()
	assert_eq(b.state, TideBoard.State.LOST)


func test_stars_count_player_losses() -> void:
	for lost: int in 4:
		var b: TideBoard = _board(["1111110"])
		var units: Array[TideUnit] = []
		for x: int in 4:
			units.append(_grunt(b, TideUnit.PLAYER, x, 0))
		for i: int in lost:
			units[i].alive = false
		var p: TideUnit = _grunt(b, TideUnit.PLAYER, 4, 0)
		var e: TideUnit = _grunt(b, TideUnit.ENEMY, 5, 0)
		assert_eq(b.stars(), 0, "no stars before winning")
		b.push(p, e)
		assert_eq(b.lost_count(TideUnit.PLAYER), lost)
		assert_eq(b.stars(), [3, 2, 1, 1][lost], "lost %d" % lost)


func test_copy_is_independent() -> void:
	var b: TideBoard = _board(["111", "111"], [0, 1])
	var p: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	_grunt(b, TideUnit.ENEMY, 2, 1)
	var c: TideBoard = b.copy()
	var cp: TideUnit = c.units[0]
	c.move(cp, Vector2i(1, 0))
	c.set_height(Vector2i(2, 0), 3)
	c.schedule[1] = 2
	c.end_turn()
	assert_eq(p.cell, Vector2i(0, 0))
	assert_false(p.moved)
	assert_eq(b.height_at(Vector2i(2, 0)), 1)
	assert_eq(b.schedule[1], 1)
	assert_eq(b.turn, TideUnit.PLAYER)
	assert_eq(c.units.size(), b.units.size())
	assert_ne(c.units[0], b.units[0])


# --- crab, pelican, puffer ---

func test_crab_and_pelican_cannot_shove() -> void:
	var b: TideBoard = _board(["1111"])
	var c: TideUnit = _unit(b, TideUnit.Kind.CRAB, TideUnit.PLAYER, 1, 0)
	var p: TideUnit = _unit(b, TideUnit.Kind.PELICAN, TideUnit.PLAYER, 3, 0)
	_grunt(b, TideUnit.ENEMY, 2, 0)
	assert_true(b.push_targets(c).is_empty())
	assert_true(b.push_targets(p).is_empty())


func test_crab_steps_back_and_drags_a_unit_into_its_tile() -> void:
	var b: TideBoard = _board(["1111"])
	var c: TideUnit = _unit(b, TideUnit.Kind.CRAB, TideUnit.PLAYER, 1, 0)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 2, 0)
	assert_eq(b.pull_targets(c), [e] as Array[TideUnit])
	var res: Dictionary = b.pull(c, e)
	assert_eq(c.cell, Vector2i(0, 0))
	assert_eq(e.cell, Vector2i(1, 0))
	assert_eq(res["from"], Vector2i(2, 0))
	assert_true(c.acted)


func test_crab_pulls_friends_too() -> void:
	var b: TideBoard = _board(["111"])
	var c: TideUnit = _unit(b, TideUnit.Kind.CRAB, TideUnit.PLAYER, 1, 0)
	var g: TideUnit = _grunt(b, TideUnit.PLAYER, 2, 0)
	assert_eq(b.pull_targets(c), [g] as Array[TideUnit])


func test_crab_cannot_pull_with_water_rock_or_a_unit_behind_it() -> void:
	for row: String in ["011", "#11"]:
		var b: TideBoard = _board([row])
		var c: TideUnit = _unit(b, TideUnit.Kind.CRAB, TideUnit.PLAYER, 1, 0)
		_grunt(b, TideUnit.ENEMY, 2, 0)
		assert_true(b.pull_targets(c).is_empty(), row)
	var b2: TideBoard = _board(["111"])
	var c2: TideUnit = _unit(b2, TideUnit.Kind.CRAB, TideUnit.PLAYER, 1, 0)
	_grunt(b2, TideUnit.PLAYER, 0, 0)
	_grunt(b2, TideUnit.ENEMY, 2, 0)
	assert_true(b2.pull_targets(c2).is_empty())


func test_crab_cannot_drag_a_unit_up_a_cliff() -> void:
	var b: TideBoard = _board(["331"])
	var c: TideUnit = _unit(b, TideUnit.Kind.CRAB, TideUnit.PLAYER, 1, 0)
	_grunt(b, TideUnit.ENEMY, 2, 0)
	assert_true(b.pull_targets(c).is_empty())


func test_pelican_piles_sand_three_times() -> void:
	var b: TideBoard = _board(["0111", "1111"])
	var p: TideUnit = _unit(b, TideUnit.Kind.PELICAN, TideUnit.PLAYER, 1, 0)
	_grunt(b, TideUnit.ENEMY, 3, 1)
	assert_eq(b.pile_tiles(p), [Vector2i(2, 0), Vector2i(1, 1), Vector2i(0, 0)] as Array[Vector2i])
	assert_true(b.pile(p, Vector2i(0, 0)))
	assert_eq(b.height_at(Vector2i(0, 0)), 1, "sea becomes sand")
	assert_eq(p.piles, 2)
	for i: int in 2:
		p.acted = false
		assert_true(b.pile(p, Vector2i(2, 0)))
	p.acted = false
	assert_eq(b.height_at(Vector2i(2, 0)), 3)
	assert_true(b.pile_tiles(p).is_empty(), "no piles left")


func test_pelican_cannot_pile_rock_or_above_the_top() -> void:
	var b: TideBoard = _board(["#13"])
	var p: TideUnit = _unit(b, TideUnit.Kind.PELICAN, TideUnit.PLAYER, 1, 0)
	assert_true(b.pile_tiles(p).is_empty())


func test_pile_lifts_a_unit_out_of_the_tide() -> void:
	var b: TideBoard = _board(["111"], [0, 1])
	var p: TideUnit = _unit(b, TideUnit.Kind.PELICAN, TideUnit.PLAYER, 1, 0)
	var g: TideUnit = _grunt(b, TideUnit.PLAYER, 2, 0)
	assert_true(b.floods_next(g.cell))
	b.pile(p, g.cell)
	assert_false(b.floods_next(g.cell))


func test_puffer_bursts_every_neighbour_one_tile() -> void:
	var b: TideBoard = _board(["11111", "11111", "11111"])
	var f: TideUnit = _unit(b, TideUnit.Kind.PUFFER, TideUnit.PLAYER, 2, 1)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 3, 1)
	var g: TideUnit = _grunt(b, TideUnit.PLAYER, 2, 0)
	var hit: Array[Dictionary] = b.burst(f)
	assert_eq(hit.size(), 2)
	assert_eq(e.cell, Vector2i(4, 1))
	assert_false(g.alive, "friends get shoved too, here off the edge")
	assert_true(f.acted)


func test_puffer_rests_the_round_after_a_burst() -> void:
	var b: TideBoard = _board(["11111"])
	var f: TideUnit = _unit(b, TideUnit.Kind.PUFFER, TideUnit.PLAYER, 1, 0)
	_unit(b, TideUnit.Kind.RAM, TideUnit.ENEMY, 2, 0)
	b.burst(f)
	b.end_turn()
	b.end_turn()
	f.cell = Vector2i(2, 0)
	assert_true(b.resting(f))
	assert_false(b.can_burst(f))
	assert_false(b.push_targets(f).is_empty(), "it can still shove")
	b.end_turn()
	b.end_turn()
	assert_true(b.can_burst(f))


func test_copy_keeps_piles_and_rest() -> void:
	var b: TideBoard = _board(["111"])
	var p: TideUnit = _unit(b, TideUnit.Kind.PELICAN, TideUnit.PLAYER, 1, 0)
	b.pile(p, Vector2i(0, 0))
	var f: TideUnit = _unit(b, TideUnit.Kind.PUFFER, TideUnit.PLAYER, 2, 0)
	f.burst_round = 1
	var c: TideBoard = b.copy()
	assert_eq(c.units[0].piles, 2)
	assert_eq(c.units[1].burst_round, 1)
	assert_eq(c.height_at(Vector2i(0, 0)), 2)


# --- mudskipper, walrus ---

func test_mudskipper_leaps_two_tiles_over_water() -> void:
	var b: TideBoard = _board(["10111"])
	var m: TideUnit = _unit(b, TideUnit.Kind.MUDSKIPPER, TideUnit.PLAYER, 0, 0)
	_grunt(b, TideUnit.ENEMY, 4, 0)
	assert_eq(b.leap_tiles(m), [Vector2i(2, 0)] as Array[Vector2i])
	assert_true(b.reachable(m).has(Vector2i(2, 0)))
	assert_true(b.is_leap(m, Vector2i(2, 0)))
	assert_true(b.move(m, Vector2i(2, 0)))
	assert_eq(m.cell, Vector2i(2, 0))
	assert_true(b.reachable(m).is_empty(), "a leap is the move")


func test_mudskipper_leaps_over_units_and_rocks_onto_any_height() -> void:
	var b: TideBoard = _board(["1#3", "111", "111"])
	var m: TideUnit = _unit(b, TideUnit.Kind.MUDSKIPPER, TideUnit.PLAYER, 0, 0)
	_grunt(b, TideUnit.ENEMY, 0, 1)
	var leaps: Array[Vector2i] = b.leap_tiles(m)
	assert_true(leaps.has(Vector2i(2, 0)), "over a rock, up two steps")
	assert_true(leaps.has(Vector2i(0, 2)), "over a unit")


func test_mudskipper_cannot_land_on_water_rock_or_a_unit() -> void:
	var b: TideBoard = _board(["110", "11#", "111"])
	var m: TideUnit = _unit(b, TideUnit.Kind.MUDSKIPPER, TideUnit.PLAYER, 0, 0)
	_grunt(b, TideUnit.ENEMY, 0, 2)
	assert_true(b.leap_tiles(m).is_empty())


func test_walk_where_possible_and_only_mudskippers_leap() -> void:
	var b: TideBoard = _board(["10111"])
	var m: TideUnit = _unit(b, TideUnit.Kind.MUDSKIPPER, TideUnit.PLAYER, 2, 0)
	var g: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	_grunt(b, TideUnit.ENEMY, 4, 0)
	assert_false(b.is_leap(m, Vector2i(4, 0)), "can't land on a unit")
	assert_true(b.leap_tiles(g).is_empty())
	assert_false(b.reachable(g).has(Vector2i(2, 0)))
	assert_false(b.is_leap(m, Vector2i(3, 0)))


func test_no_leap_after_shoving() -> void:
	var b: TideBoard = _board(["11111"])
	var m: TideUnit = _unit(b, TideUnit.Kind.MUDSKIPPER, TideUnit.PLAYER, 2, 0)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 3, 0)
	_grunt(b, TideUnit.ENEMY, 0, 0)
	b.push(m, e)
	assert_true(b.leap_tiles(m).is_empty())


func test_walrus_shoves_the_whole_line() -> void:
	var b: TideBoard = _board(["111110"])
	var w: TideUnit = _unit(b, TideUnit.Kind.WALRUS, TideUnit.PLAYER, 0, 0)
	var a: TideUnit = _grunt(b, TideUnit.ENEMY, 1, 0)
	var c: TideUnit = _grunt(b, TideUnit.ENEMY, 2, 0)
	var d: TideUnit = _grunt(b, TideUnit.ENEMY, 3, 0)
	var e: TideUnit = _grunt(b, TideUnit.ENEMY, 4, 0)
	var res: Dictionary = b.push(w, a)
	assert_eq(a.cell, Vector2i(2, 0))
	assert_eq(c.cell, Vector2i(3, 0))
	assert_eq(d.cell, Vector2i(4, 0))
	assert_false(e.alive, "the front of the line goes into the sea")
	assert_true(c.alive and d.alive)
	var line: Array = res["line"]
	assert_eq(line.size(), 3)
	assert_true(line[2]["drowned"])


func test_walrus_line_carries_friends_too() -> void:
	var b: TideBoard = _board(["1111", "1111"])
	var w: TideUnit = _unit(b, TideUnit.Kind.WALRUS, TideUnit.PLAYER, 0, 0)
	var a: TideUnit = _grunt(b, TideUnit.ENEMY, 1, 0)
	var f: TideUnit = _grunt(b, TideUnit.PLAYER, 2, 0)
	_grunt(b, TideUnit.ENEMY, 0, 1)
	b.push(w, a)
	assert_eq(f.cell, Vector2i(3, 0))
	assert_eq(a.cell, Vector2i(2, 0))


func test_walrus_line_off_the_board_edge() -> void:
	var b: TideBoard = _board(["111"])
	var w: TideUnit = _unit(b, TideUnit.Kind.WALRUS, TideUnit.PLAYER, 0, 0)
	var a: TideUnit = _grunt(b, TideUnit.ENEMY, 1, 0)
	var c: TideUnit = _grunt(b, TideUnit.ENEMY, 2, 0)
	b.push(w, a)
	assert_false(c.alive)
	assert_eq(a.cell, Vector2i(2, 0))


func test_rock_or_steep_step_stops_the_whole_line() -> void:
	for row: String in ["111#1", "11131"]:
		var b: TideBoard = _board([row])
		var w: TideUnit = _unit(b, TideUnit.Kind.WALRUS, TideUnit.PLAYER, 0, 0)
		var a: TideUnit = _grunt(b, TideUnit.ENEMY, 1, 0)
		var c: TideUnit = _grunt(b, TideUnit.ENEMY, 2, 0)
		_grunt(b, TideUnit.ENEMY, 4, 0)
		var res: Dictionary = b.push(w, a)
		assert_eq(a.cell, Vector2i(1, 0), row)
		assert_eq(c.cell, Vector2i(2, 0), row)
		assert_true((res["path"] as Array).is_empty())
		assert_true(w.acted)


func test_other_units_are_still_blocked_by_a_unit_behind() -> void:
	var b: TideBoard = _board(["1111"])
	var g: TideUnit = _grunt(b, TideUnit.PLAYER, 0, 0)
	var a: TideUnit = _grunt(b, TideUnit.ENEMY, 1, 0)
	_grunt(b, TideUnit.ENEMY, 2, 0)
	b.push(g, a)
	assert_eq(a.cell, Vector2i(1, 0))
