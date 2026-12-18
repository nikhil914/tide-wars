extends GutTest

const TEST_PATH: String = "user://test_view_save.json"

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


func _view(level: int) -> TideView:
	var v: TideView = TideView.new()
	v.setup(level)
	v.size = Vector2(1080, 1500)
	add_child_autofree(v)
	return v


func _settle(v: TideView) -> void:
	for i: int in 120:
		if not v._animating():
			return
		await wait_physics_frames(1)


func test_walk_then_undo_restores_the_board() -> void:
	var v: TideView = _view(0)
	await _settle(v)
	var u: TideUnit = v.board.side_units(TideUnit.PLAYER)[0]
	var start: Vector2i = u.cell
	v._tap_cell(start)
	assert_eq(v._sel, u, "tap selects the unit")
	assert_false(v._reach.is_empty(), "the unit can walk")
	var to: Vector2i = v._reach[0]
	v._tap_cell(to)
	assert_eq(v.board.unit_at(to), u, "unit walked")
	await _settle(v)
	v._on_undo()
	var back: TideUnit = v.board.unit_at(start)
	assert_not_null(back, "unit is back where it started")
	assert_eq(back.side, TideUnit.PLAYER)
	assert_false(back.moved, "the walk is taken back")
	assert_true(v._undo.is_empty())


func test_undo_with_nothing_to_take_back_does_nothing() -> void:
	var v: TideView = _view(0)
	await _settle(v)
	var before: TideBoard = v.board
	v._on_undo()
	assert_eq(v.board, before)


func test_tapping_a_finished_unit_does_not_select_it() -> void:
	var v: TideView = _view(0)
	await _settle(v)
	var u: TideUnit = v.board.side_units(TideUnit.PLAYER)[0]
	u.moved = true
	u.acted = true
	v._tap_cell(u.cell)
	assert_null(v._sel)


func test_every_tile_has_a_spoken_name() -> void:
	var v: TideView = _view(1)
	await _settle(v)
	assert_eq(v._cells.size(), v.board.w * v.board.h)
	for b: Button in v._cells:
		assert_ne(b.accessibility_name, "")


func test_the_flat_stage_maps_taps_back_to_the_same_tile() -> void:
	Save.data["simple_board"] = true
	var v: TideView = _view(4)
	await _settle(v)
	assert_true(v._stage is BoardStage2D)
	for y: int in v.board.h:
		for x: int in v.board.w:
			var c: Vector2i = Vector2i(x, y)
			assert_eq(v._stage.cell_at(v._stage.cell_rect(c).get_center()), c)


func test_the_3d_stage_maps_taps_on_open_tiles_back_to_the_tile() -> void:
	var v: TideView = _view(4)
	await _settle(v)
	assert_true(v._stage is BoardStage3D)
	var checked: int = 0
	for y: int in v.board.h:
		for x: int in v.board.w:
			var c: Vector2i = Vector2i(x, y)
			var front: Vector2i = c + Vector2i(0, 1)
			# A taller tile or a unit just in front hides part of this one.
			if v.board.unit_at(front) != null or v.board.height_at(front) > v.board.height_at(c):
				continue
			var r: Rect2 = v._stage.cell_rect(c)
			assert_eq(v._stage.cell_at(r.position + r.size * Vector2(0.5, 0.75)), c)
			checked += 1
	assert_gt(checked, 30)


func test_a_tap_on_a_unit_in_3d_picks_that_unit() -> void:
	var v: TideView = _view(4)
	await _settle(v)
	var stage: BoardStage3D = v._stage
	for u: TideUnit in v.board.units:
		var p: Vector3 = stage._world_pos(Vector2(u.cell))
		p.y = stage._top(stage._level(u.cell)) + BoardStage3D.UNIT_H * 0.8
		assert_eq(stage.cell_at(stage._cam.unproject_position(p)), u.cell)


func test_a_walk_animates_then_settles() -> void:
	var v: TideView = _view(0)
	await _settle(v)
	var u: TideUnit = v.board.side_units(TideUnit.PLAYER)[0]
	v._tap_cell(u.cell)
	v._tap_cell(v._reach[0])
	assert_true(v._animating(), "the walk is shown")
	assert_false(v.is_idle(), "no taps while it plays")
	await _settle(v)
	assert_false(v._animating())
	assert_true(v.is_idle())


func test_each_3d_unit_is_an_animal_with_a_body_head_and_limbs() -> void:
	var v: TideView = _view(4)
	await _settle(v)
	var stage: BoardStage3D = v._stage
	assert_eq(stage._tokens.size(), v.board.units.size())
	for tok: Dictionary in stage._tokens:
		var model: Node3D = tok["model"]
		for part: String in ["Body", "Limbs", "Head"]:
			var mi: MeshInstance3D = model.get_node(part)
			assert_gt(mi.mesh.get_surface_count(), 0, "%s has a mesh" % part)


func test_the_two_crews_have_different_heads() -> void:
	var mine: Dictionary = Critters.meshes(TideUnit.Kind.GRUNT, TideUnit.PLAYER, false)
	var theirs: Dictionary = Critters.meshes(TideUnit.Kind.GRUNT, TideUnit.ENEMY, false)
	assert_ne(mine["head"], theirs["head"])
	assert_eq(Critters.meshes(TideUnit.Kind.GRUNT, TideUnit.PLAYER, false)["head"], mine["head"], "meshes are built once")


func test_a_shoved_turtle_pulls_into_its_shell() -> void:
	var v: TideView = _view(4)
	await _settle(v)
	var stage: BoardStage3D = v._stage
	var ram: TideUnit = null
	for u: TideUnit in v.board.units:
		if u.kind == TideUnit.Kind.RAM:
			ram = u
	assert_not_null(ram, "beach 5 has a turtle")
	var idx: int = v.board.units.find(ram)
	var other: TideUnit = v.board.side_units(TideUnit.PLAYER)[0]
	stage.shove(other, ram, ram.cell, {"path": [] as Array[Vector2i], "drowned": false}, 0.0)
	stage.advance(BoardStage.BUMP_TIME * 0.8)
	var limbs: Node3D = stage._tokens[idx]["limbs"]
	assert_lt(limbs.scale.x, 0.9, "legs pulled in")
	for i: int in 30:
		stage.advance(0.05)
	assert_almost_eq(limbs.scale.x, 1.0, 0.01, "and out again")


func test_portraits_are_made_once_per_animal() -> void:
	var a: Texture2D = Portraits.texture(TideUnit.Kind.RUNNER, TideUnit.PLAYER)
	assert_not_null(a)
	assert_eq(Portraits.texture(TideUnit.Kind.RUNNER, TideUnit.PLAYER), a)


func test_a_splash_throws_drops_that_fall_and_go() -> void:
	var fx: BeachFx = BeachFx.new()
	add_child_autofree(fx)
	fx.splash(Vector3.ZERO, false)
	assert_true(fx.busy())
	var many: int = fx._bits.size()
	for i: int in 60:
		fx.advance(0.05, false)
	assert_false(fx.busy(), "drops fade out")
	fx.splash(Vector3.ZERO, true)
	assert_lt(fx._bits.size(), many, "reduce motion throws fewer drops")


func test_shells_land_the_same_way_each_time() -> void:
	var v: TideView = _view(4)
	await _settle(v)
	var stage: BoardStage3D = v._stage
	var first: Transform3D = stage._beach._shells.multimesh.get_instance_transform(0)
	stage._beach.place_shells(v.board, stage._unit_spot, hash(v.board.heights))
	assert_eq(stage._beach._shells.multimesh.get_instance_transform(0), first)


func test_gulls_stay_away_with_reduce_motion() -> void:
	var v: TideView = _view(4)
	await _settle(v)
	var stage: BoardStage3D = v._stage
	stage._beach._gull_clock = 0.0
	stage._beach.advance(0.1, true)
	for g: Node3D in stage._beach._gulls:
		assert_false(g.visible)
	stage._beach.advance(0.1, false)
	assert_true(stage._beach._gulls[0].visible)


## A plain beach of high sand with one unit of each kind given, for testing powers.
func _power_view(units: Array) -> TideView:
	var v: TideView = TideView.new()
	v.setup(100)
	var b: TideBoard = TideBoard.new(7, 7)
	for y: int in 7:
		for x: int in 7:
			b.set_height(Vector2i(x, y), 0 if x == 0 or y == 0 or x == 6 or y == 6 else 2)
	b.schedule = [0] as Array[int]
	b.max_rounds = 10
	for e: Array in units:
		b.add(TideUnit.new(e[0], e[1], e[2]))
	v.board = b
	v.size = Vector2(1080, 1500)
	add_child_autofree(v)
	return v


func test_tapping_a_foe_next_to_a_crab_pulls_it() -> void:
	var v: TideView = _power_view([
		[TideUnit.Kind.CRAB, TideUnit.PLAYER, Vector2i(3, 4)],
		[TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(3, 3)],
		[TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(1, 1)],
	])
	await _settle(v)
	var crab: TideUnit = v.board.units[0]
	var foe: TideUnit = v.board.units[1]
	v._tap_cell(crab.cell)
	assert_true(v._power_btn.visible, "Pull shows for a Crab")
	assert_eq(v.pulls(), [foe] as Array[TideUnit])
	v._tap_cell(foe.cell)
	assert_eq(crab.cell, Vector2i(3, 5))
	assert_eq(foe.cell, Vector2i(3, 4))
	await _settle(v)
	v._on_undo()
	assert_eq(v.board.units[1].cell, Vector2i(3, 3), "undo puts it back")


func test_pile_mode_hides_walking_and_piles_the_tapped_tile() -> void:
	var v: TideView = _power_view([
		[TideUnit.Kind.PELICAN, TideUnit.PLAYER, Vector2i(3, 4)],
		[TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(1, 1)],
	])
	await _settle(v)
	var pel: TideUnit = v.board.units[0]
	v._tap_cell(pel.cell)
	assert_false(v.reach().is_empty())
	v._on_power()
	assert_true(v.reach().is_empty(), "walking is hidden while piling")
	assert_eq(v.piles().size(), 4)
	v._tap_cell(Vector2i(3, 3))
	assert_eq(v.board.height_at(Vector2i(3, 3)), 3)
	assert_eq(pel.piles, 2)
	assert_eq(v._stage.shown_height(Vector2i(3, 3)), 2, "the tile rises when the sand lands")
	await _settle(v)
	assert_eq(v._stage.shown_height(Vector2i(3, 3)), 3)


func test_tapping_away_leaves_pile_mode() -> void:
	var v: TideView = _power_view([
		[TideUnit.Kind.PELICAN, TideUnit.PLAYER, Vector2i(3, 4)],
		[TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(1, 1)],
	])
	await _settle(v)
	v._tap_cell(Vector2i(3, 4))
	v._on_power()
	v._tap_cell(Vector2i(5, 1))
	assert_eq(v._mode, "")
	assert_eq(v.board.height_at(Vector2i(5, 1)), 2)


func test_the_burst_button_shoves_every_neighbour() -> void:
	var v: TideView = _power_view([
		[TideUnit.Kind.PUFFER, TideUnit.PLAYER, Vector2i(3, 3)],
		[TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(3, 2)],
		[TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(4, 3)],
		[TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(1, 5)],
	])
	await _settle(v)
	v._tap_cell(Vector2i(3, 3))
	assert_true(v._power_btn.visible)
	v._on_power()
	assert_eq(v.board.units[1].cell, Vector2i(3, 1))
	assert_eq(v.board.units[2].cell, Vector2i(5, 3))
	await _settle(v)
	assert_false(v._power_btn.visible)


func test_new_units_are_animals_in_3d() -> void:
	var v: TideView = _power_view([
		[TideUnit.Kind.CRAB, TideUnit.PLAYER, Vector2i(2, 4)],
		[TideUnit.Kind.PELICAN, TideUnit.PLAYER, Vector2i(3, 4)],
		[TideUnit.Kind.PUFFER, TideUnit.ENEMY, Vector2i(3, 2)],
	])
	await _settle(v)
	var stage: BoardStage3D = v._stage
	for tok: Dictionary in stage._tokens:
		for part: String in ["Body", "Limbs", "Head"]:
			var mi: MeshInstance3D = (tok["model"] as Node3D).get_node(part)
			assert_gt(mi.mesh.get_surface_count(), 0)


func test_the_rival_uses_powers_with_animation() -> void:
	var v: TideView = _power_view([
		[TideUnit.Kind.GRUNT, TideUnit.PLAYER, Vector2i(2, 3)],
		[TideUnit.Kind.GRUNT, TideUnit.PLAYER, Vector2i(4, 3)],
		[TideUnit.Kind.PUFFER, TideUnit.ENEMY, Vector2i(3, 1)],
	])
	await _settle(v)
	v.board.units[0].cell = Vector2i(2, 1)
	v.board.units[1].cell = Vector2i(4, 1)
	v.board.set_height(Vector2i(1, 1), 0)
	v.board.set_height(Vector2i(5, 1), 0)
	v._end_player_turn()
	for i: int in 200:
		if v.phase() == TideView.Phase.OVER or (v.phase() == TideView.Phase.PLAYER and v.is_idle()):
			break
		await wait_physics_frames(1)
	assert_eq(v.board.alive_count(TideUnit.PLAYER), 0, "one burst sweeps both into the pools")


func test_mudskipper_leap_tiles_are_marked_and_the_leap_animates() -> void:
	var v: TideView = _power_view([
		[TideUnit.Kind.MUDSKIPPER, TideUnit.PLAYER, Vector2i(3, 4)],
		[TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(3, 3)],
		[TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(1, 1)],
	])
	await _settle(v)
	var m: TideUnit = v.board.units[0]
	v._tap_cell(m.cell)
	assert_eq(v.leaps(), [Vector2i(3, 2)] as Array[Vector2i], "over the foe")
	assert_string_contains(v._describe(Vector2i(3, 2)), Strings.CAN_LEAP)
	v._tap_cell(Vector2i(3, 2))
	assert_eq(m.cell, Vector2i(3, 2))
	var s: Dictionary = v._stage._slide_of(m)
	assert_eq(s["act"], "leap")
	await _settle(v)


func test_walrus_target_shows_the_whole_line() -> void:
	var v: TideView = _power_view([
		[TideUnit.Kind.WALRUS, TideUnit.PLAYER, Vector2i(3, 3)],
		[TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(4, 3)],
		[TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(5, 3)],
		[TideUnit.Kind.GRUNT, TideUnit.ENEMY, Vector2i(1, 1)],
	])
	await _settle(v)
	var w: TideUnit = v.board.units[0]
	v._tap_cell(w.cell)
	var t: Dictionary = v.targets()[0]
	var line: Array = t["line"]
	assert_eq(line.size(), 1)
	assert_true(line[0]["drowned"])
	assert_string_contains(v._describe(Vector2i(4, 3)), Strings.SHOVES_LINE % 2)
	v._tap_cell(Vector2i(4, 3))
	await _settle(v)
	assert_eq(v.board.alive_count(TideUnit.ENEMY), 2)
	assert_eq(v.board.units[1].cell, Vector2i(5, 3))


func test_the_sea_fills_the_whole_screen() -> void:
	var v: TideView = _view(20)
	v.position = Vector2(40, 160)
	await wait_physics_frames(2)
	var stage: Control = v._stage
	assert_eq(stage.get_global_rect(), v.get_viewport_rect())
	for b: Button in v._cells:
		assert_true(v.get_global_rect().grow(1.0).encloses(b.get_global_rect()), "tiles stay inside the match screen")


func _sand_tops(b: TideBoard) -> PackedFloat32Array:
	var tops: PackedFloat32Array = PackedFloat32Array()
	for y: int in b.h:
		for x: int in b.w:
			var h: int = b.height_at(Vector2i(x, y))
			tops.append(BoardStage3D.BASE_H + mini(h, 3) * BoardStage3D.LEVEL_H if h > 0 else NAN)
	return tops


func test_units_stand_on_the_sculpted_sand() -> void:
	var b: TideBoard = TideCampaign.build(59)
	var tops: PackedFloat32Array = _sand_tops(b)
	var rock: PackedByteArray = PackedByteArray()
	rock.resize(b.w * b.h)
	var t: BeachTerrain = BeachTerrain.new()
	add_child_autofree(t)
	t.build(b.w, b.h, tops, rock, 1)
	for y: int in b.h:
		for x: int in b.w:
			var top: float = tops[y * b.w + x]
			var mid: float = t.height(Vector2(x + 0.5, y + 0.5))
			if is_nan(top):
				assert_lt(mid, BoardStage3D.BASE_H, "sea tiles sit under the water at low tide")
			else:
				assert_almost_eq(mid, top, 0.001, "a tile's middle is as high as its sand")


func test_a_pile_of_sand_reshapes_only_the_beach_round_it() -> void:
	var b: TideBoard = TideCampaign.build(59)
	var rock: PackedByteArray = PackedByteArray()
	rock.resize(b.w * b.h)
	var t: BeachTerrain = BeachTerrain.new()
	add_child_autofree(t)
	t.build(b.w, b.h, _sand_tops(b), rock, 1)
	var sea: Vector2i = Vector2i(-1, -1)
	for i: int in b.w * b.h:
		if b.heights[i] == 0:
			sea = Vector2i(i % b.w, i / b.w)
	assert_true(sea.x >= 0, "the beach has a sea tile to pile sand on")
	b.set_height(sea, 1)
	t.build(b.w, b.h, _sand_tops(b), rock, 1)
	var patched: PackedVector3Array = t._verts.duplicate()
	var fresh: BeachTerrain = BeachTerrain.new()
	add_child_autofree(fresh)
	fresh.build(b.w, b.h, _sand_tops(b), rock, 1)
	var worst: float = 0.0
	for i: int in patched.size():
		worst = maxf(worst, absf(patched[i].y - fresh._verts[i].y))
	assert_lt(worst, 0.001, "patching the mesh gives the same beach as building it again")
