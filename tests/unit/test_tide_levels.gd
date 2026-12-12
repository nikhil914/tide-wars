extends GutTest


func test_there_are_levels() -> void:
	assert_gt(TideLevels.count(), 0)


func test_every_level_builds() -> void:
	for i: int in TideLevels.count():
		var b: TideBoard = TideLevels.build(i)
		assert_not_null(b, "level %d" % (i + 1))
		assert_eq(b.state, TideBoard.State.PLAYING)
		assert_eq(b.round_no, 1)
		assert_gt(b.max_rounds, 0, "level %d" % (i + 1))


func test_names_hints_and_skill() -> void:
	for i: int in TideLevels.count():
		assert_ne(TideLevels.level_name(i).strip_edges(), "", "level %d name" % (i + 1))
		assert_ne(TideLevels.hint(i).strip_edges(), "", "level %d hint" % (i + 1))
		assert_has([0, 1], TideLevels.skill(i), "level %d skill" % (i + 1))


func test_maps_are_rectangular_and_match_unit_rows() -> void:
	for i: int in TideLevels.count():
		var def: Dictionary = TideLevels.LEVELS[i]
		var rows: Array = def["map"]
		var unit_rows: Array = def["units"]
		var w: int = str(rows[0]).length()
		assert_eq(unit_rows.size(), rows.size(), "level %d rows" % (i + 1))
		for y: int in rows.size():
			assert_eq(str(rows[y]).length(), w, "level %d map row %d" % [i + 1, y])
			assert_eq(str(unit_rows[y]).length(), w, "level %d unit row %d" % [i + 1, y])
			for ch: String in str(rows[y]):
				assert_true(ch == "#" or (ch >= "0" and ch <= "3"), "level %d map char %s" % [i + 1, ch])
			for ch: String in str(unit_rows[y]):
				assert_true(ch == "." or TideLevels.KINDS.has(ch.to_lower()), "level %d unit char %s" % [i + 1, ch])
		assert_between(w, 6, 8, "level %d width" % (i + 1))
		assert_between(rows.size(), 8, 10, "level %d height" % (i + 1))


func test_both_sides_have_units() -> void:
	for i: int in TideLevels.count():
		var b: TideBoard = TideLevels.build(i)
		assert_gt(b.alive_count(TideUnit.PLAYER), 0, "level %d player" % (i + 1))
		assert_gt(b.alive_count(TideUnit.ENEMY), 0, "level %d enemy" % (i + 1))


func test_units_start_on_dry_sand() -> void:
	for i: int in TideLevels.count():
		var b: TideBoard = TideLevels.build(i)
		for u: TideUnit in b.units:
			assert_false(b.is_rock(u.cell), "level %d unit at %s" % [i + 1, u.cell])
			assert_false(b.is_flooded(u.cell), "level %d unit at %s" % [i + 1, u.cell])


func test_schedule_is_valid() -> void:
	for i: int in TideLevels.count():
		var b: TideBoard = TideLevels.build(i)
		assert_gt(b.schedule.size(), 0, "level %d" % (i + 1))
		for t: int in b.schedule:
			assert_between(t, 0, 2, "level %d tide" % (i + 1))


func test_player_side_bot_wins_every_level() -> void:
	for i: int in TideLevels.count():
		var b: TideBoard = TideLevels.build(i)
		while b.state == TideBoard.State.PLAYING:
			TideAi.play_turn(b, TideUnit.PLAYER, 1)
			b.end_turn()
			if b.state != TideBoard.State.PLAYING:
				break
			TideAi.play_turn(b, TideUnit.ENEMY, TideLevels.skill(i))
			b.end_turn()
		assert_eq(b.state, TideBoard.State.WON, "level %d %s" % [i + 1, TideLevels.level_name(i)])
		assert_gt(b.stars(), 0)


func test_passing_every_turn_loses_every_level() -> void:
	for i: int in TideLevels.count():
		var b: TideBoard = TideLevels.build(i)
		while b.state == TideBoard.State.PLAYING:
			b.end_turn()
			if b.state != TideBoard.State.PLAYING:
				break
			TideAi.play_turn(b, TideUnit.ENEMY, TideLevels.skill(i))
			b.end_turn()
		assert_eq(b.state, TideBoard.State.LOST, "level %d %s" % [i + 1, TideLevels.level_name(i)])
