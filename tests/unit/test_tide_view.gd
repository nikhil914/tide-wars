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
