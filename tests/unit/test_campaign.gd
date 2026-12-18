extends GutTest

const TEST_PATH: String = "user://test_campaign_save.json"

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


func test_there_are_a_hundred_and_twenty_four_beaches() -> void:
	assert_eq(TideCampaign.count(), 124)


func test_first_eight_are_the_hand_made_beaches() -> void:
	for i: int in TideLevels.count():
		assert_true(TideCampaign.is_hand_made(i))
		assert_eq(TideCampaign.level_name(i), TideLevels.level_name(i))
		assert_eq(TideCampaign.hint(i), TideLevels.hint(i))
		assert_eq(TideCampaign.skill(i), TideLevels.skill(i))
		assert_eq(TideCampaign.def(i), TideLevels.LEVELS[i])
	assert_false(TideCampaign.is_hand_made(TideLevels.count()))


func test_chapters_cover_every_beach_in_order() -> void:
	var next: int = 0
	for ch: Array in TideCampaign.CHAPTERS:
		assert_ne(str(ch[0]).strip_edges(), "")
		assert_eq(int(ch[1]), next, "chapter %s starts where the last ended" % ch[0])
		assert_gt(int(ch[2]), 0)
		next += int(ch[2])
	assert_eq(next, TideCampaign.count())
	assert_eq(TideCampaign.chapter_of(0), 0)
	assert_eq(TideCampaign.chapter_of(8), 2)
	assert_eq(TideCampaign.chapter_of(99), TideCampaign.CHAPTERS.size() - 3)
	assert_eq(TideCampaign.chapter_of(111), TideCampaign.CHAPTERS.size() - 2)
	assert_eq(TideCampaign.chapter_of(123), TideCampaign.CHAPTERS.size() - 1)


func test_chapter_headers_stay_readable() -> void:
	for ch: Array in TideCampaign.CHAPTERS:
		var band: Color = Ui.BG.lerp(ch[3] as Color, 0.7)
		assert_gt(Ui.contrast(Ui.TEXT, band), 4.5, "title on %s" % ch[0])
		assert_gt(Ui.contrast(Ui.MUTED, band), 4.5, "progress on %s" % ch[0])


func test_names_are_unique_and_every_beach_has_a_tip() -> void:
	var seen: Dictionary = {}
	for i: int in TideCampaign.count():
		var n: String = TideCampaign.level_name(i)
		assert_ne(n.strip_edges(), "", "beach %d name" % (i + 1))
		assert_false(seen.has(n), "beach %d name %s is used twice" % [i + 1, n])
		seen[n] = true
		assert_ne(TideCampaign.hint(i).strip_edges(), "", "beach %d tip" % (i + 1))
		assert_has([0, 1], TideCampaign.skill(i), "beach %d skill" % (i + 1))


func test_every_layout_is_well_formed() -> void:
	for i: int in TideCampaign.count():
		var def: Dictionary = TideCampaign.def(i)
		var rows: Array = def["map"]
		var unit_rows: Array = def["units"]
		var w: int = str(rows[0]).length()
		assert_eq(unit_rows.size(), rows.size(), "beach %d rows" % (i + 1))
		assert_between(w, 6, 9, "beach %d width" % (i + 1))
		assert_between(rows.size(), 8, 11, "beach %d height" % (i + 1))
		for y: int in rows.size():
			assert_eq(str(rows[y]).length(), w, "beach %d map row %d" % [i + 1, y])
			assert_eq(str(unit_rows[y]).length(), w, "beach %d unit row %d" % [i + 1, y])
			for ch: String in str(rows[y]):
				assert_true(ch == "#" or (ch >= "0" and ch <= "3"), "beach %d map char %s" % [i + 1, ch])
			for ch: String in str(unit_rows[y]):
				assert_true(ch == "." or TideLevels.KINDS.has(ch.to_lower()), "beach %d unit char %s" % [i + 1, ch])


func test_generated_beaches_have_sea_all_round() -> void:
	for i: int in range(TideLevels.count(), TideCampaign.count()):
		var b: TideBoard = TideCampaign.build(i)
		for x: int in b.w:
			assert_eq(b.height_at(Vector2i(x, 0)), 0, "beach %d top" % (i + 1))
			assert_eq(b.height_at(Vector2i(x, b.h - 1)), 0, "beach %d bottom" % (i + 1))
		for y: int in b.h:
			assert_eq(b.height_at(Vector2i(0, y)), 0, "beach %d left" % (i + 1))
			assert_eq(b.height_at(Vector2i(b.w - 1, y)), 0, "beach %d right" % (i + 1))


func test_every_beach_starts_fair() -> void:
	for i: int in TideCampaign.count():
		var b: TideBoard = TideCampaign.build(i)
		assert_eq(b.state, TideBoard.State.PLAYING)
		assert_gt(b.max_rounds, 0, "beach %d rounds" % (i + 1))
		assert_gt(b.alive_count(TideUnit.PLAYER), 0, "beach %d player" % (i + 1))
		assert_gt(b.alive_count(TideUnit.ENEMY), 0, "beach %d enemy" % (i + 1))
		assert_gt(b.schedule.size(), 0, "beach %d tide" % (i + 1))
		for t: int in b.schedule:
			assert_between(t, 0, 2, "beach %d tide" % (i + 1))
		for u: TideUnit in b.units:
			assert_false(b.is_rock(u.cell), "beach %d unit at %s" % [i + 1, u.cell])
			assert_false(b.is_flooded(u.cell), "beach %d unit at %s" % [i + 1, u.cell])


func test_layouts_are_not_repeated() -> void:
	var seen: Dictionary = {}
	for i: int in TideCampaign.count():
		var def: Dictionary = TideCampaign.def(i)
		var key: String = "|".join(PackedStringArray(def["map"])) + "/" + "|".join(PackedStringArray(def["units"]))
		assert_false(seen.has(key), "beach %d repeats beach %d" % [i + 1, int(seen.get(key, 0))])
		seen[key] = i + 1


func test_player_side_bot_wins_every_beach() -> void:
	for i: int in TideCampaign.count():
		var b: TideBoard = TideCampaign.build(i)
		while b.state == TideBoard.State.PLAYING:
			TideAi.play_turn(b, TideUnit.PLAYER, 1)
			b.end_turn()
			if b.state != TideBoard.State.PLAYING:
				break
			TideAi.play_turn(b, TideUnit.ENEMY, TideCampaign.skill(i))
			b.end_turn()
		assert_eq(b.state, TideBoard.State.WON, "beach %d %s" % [i + 1, TideCampaign.level_name(i)])


func test_doing_nothing_loses_every_beach() -> void:
	for i: int in TideCampaign.count():
		var b: TideBoard = TideCampaign.build(i)
		while b.state == TideBoard.State.PLAYING:
			b.end_turn()
			if b.state != TideBoard.State.PLAYING:
				break
			TideAi.play_turn(b, TideUnit.ENEMY, TideCampaign.skill(i))
			b.end_turn()
		assert_eq(b.state, TideBoard.State.LOST, "beach %d %s" % [i + 1, TideCampaign.level_name(i)])


## The beach that brings in each new unit goes easy while you learn it.
func test_the_rival_plays_its_best_after_the_first_chapters() -> void:
	var lessons: Array[int] = [100, 104, 108, 112, 116, 120]
	for i: int in range(40, TideCampaign.count()):
		assert_eq(TideCampaign.skill(i), 0 if lessons.has(i) else 1, "beach %d" % (i + 1))


func test_hand_made_beaches_keep_their_tip_keys() -> void:
	for i: int in TideLevels.count():
		assert_eq(TideCampaign.tip_id(i), "level_%d" % i)


func test_beaches_with_the_same_tip_share_a_tip_key() -> void:
	var by_tip: Dictionary = {}
	for i: int in range(TideLevels.count(), TideCampaign.count()):
		var id: String = TideCampaign.tip_id(i)
		var text: String = TideCampaign.hint(i)
		if by_tip.has(text):
			assert_eq(id, by_tip[text])
		by_tip[text] = id
	assert_lt(by_tip.size(), TideCampaign.count() - TideLevels.count(), "some tips repeat")


func test_save_from_eight_beaches_carries_on_to_beach_nine() -> void:
	var stars: Dictionary = {}
	for i: int in 8:
		stars[str(i)] = 3 if i % 2 == 0 else 2
	Save.data = Save.migrate({"version": 2, "stars": stars, "last_level": 7})
	assert_eq(Save.total_stars(), 20)
	assert_true(Save.is_unlocked(8))
	assert_false(Save.is_unlocked(9))
	assert_eq(Save.continue_level(TideCampaign.count()), 8)


func test_version_one_save_points_at_the_first_new_beach() -> void:
	var stars: Dictionary = {}
	for i: int in 8:
		stars[str(i)] = 1
	var out: Dictionary = Save.migrate({"stars": stars})
	assert_eq(out["last_level"], 8)
	Save.data = out
	assert_eq(Save.continue_level(TideCampaign.count()), 8)


func test_stars_on_the_last_beach_are_kept() -> void:
	Save.set_stars(99, 3)
	assert_eq(Save.stars(99), 3)
	assert_eq(Save.total_stars(), 3)


func test_beach_map_lays_out_every_beach() -> void:
	var map: LevelMap = LevelMap.new()
	map.size = Vector2(1080, 1600)
	map.count = TideCampaign.count()
	for ch: Array in TideCampaign.CHAPTERS:
		map.chapters.append({"name": ch[0], "first": ch[1], "count": ch[2], "tint": ch[3]})
	add_child_autofree(map)
	map.build()
	assert_eq(map.get_child_count(), TideCampaign.count())
	var last: Vector2 = map.centre_of(TideCampaign.count() - 1)
	assert_gt(last.y, map.centre_of(0).y)
	assert_lt(last.y, map.custom_minimum_size.y)


func test_largest_beach_fits_and_every_tile_has_a_spoken_name() -> void:
	Save.data["sound"] = false
	Save.data["haptics"] = false
	Save.data["reduce_motion"] = true
	var biggest: int = 0
	var cells: int = 0
	for i: int in TideCampaign.count():
		var b: TideBoard = TideCampaign.build(i)
		if b.w * b.h > cells:
			cells = b.w * b.h
			biggest = i
	var v: TideView = TideView.new()
	v.setup(biggest)
	v.size = Vector2(1080, 1500)
	add_child_autofree(v)
	await wait_physics_frames(2)
	assert_eq(v._cells.size(), cells)
	for b: Button in v._cells:
		assert_ne(b.accessibility_name, "")
		assert_true(Rect2(Vector2.ZERO, v.size).encloses(Rect2(b.position, b.size)), "tile on screen")


func test_each_new_unit_joins_your_side_on_its_first_beach() -> void:
	var firsts: Dictionary = {
		100: TideUnit.Kind.CRAB, 104: TideUnit.Kind.PELICAN, 108: TideUnit.Kind.PUFFER,
		112: TideUnit.Kind.MUDSKIPPER, 116: TideUnit.Kind.WALRUS,
	}
	for i: int in firsts:
		var b: TideBoard = TideCampaign.build(i)
		var found: bool = false
		for u: TideUnit in b.side_units(TideUnit.PLAYER):
			found = found or u.kind == firsts[i]
		assert_true(found, "beach %d" % (i + 1))
