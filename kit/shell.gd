class_name Shell
extends Control
## Base main scene: title, level grid, settings, game host, results and back handling.
## Each app extends this and overrides the hooks in the first block.

const TOP_SAFE: int = 90
const LEVEL_COLUMNS: int = 4
const LEVEL_TILE: int = 210

var _root: MarginContainer
var _overlay: Control
var _screen: String = ""
var _level: int = 0
var _game: Control


func app_title() -> String:
	return ""


func tagline() -> String:
	return ""


func accent() -> Color:
	return Ui.GOOD


func level_count() -> int:
	return 0


func level_name(level: int) -> String:
	return "Level %d" % (level + 1)


## Returns a Control with signal finished(won: bool, stars: int, text: String).
func make_game(_level_index: int) -> Control:
	return Control.new()


## Adds lines under the title, for example a best score.
func title_extras(_box: VBoxContainer) -> void:
	pass


func play_label() -> String:
	return "Play"


func _ready() -> void:
	theme = Ui.theme(accent())
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg: ColorRect = ColorRect.new()
	bg.color = Ui.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_root = MarginContainer.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "bottom"]:
		_root.add_theme_constant_override("margin_" + side, Ui.PAD)
	_root.add_theme_constant_override("margin_top", TOP_SAFE)
	add_child(_root)
	show_title()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		go_back()
		get_viewport().set_input_as_handled()


func go_back() -> void:
	if _overlay != null:
		var was_results: bool = _overlay.has_meta("results")
		_close_overlay()
		if was_results:
			_leave_game()
		return
	match _screen:
		"game":
			_leave_game()
		"levels", "settings":
			show_title()
		_:
			_ask_quit()


func show_title() -> void:
	_set_screen("title")
	var box: VBoxContainer = Ui.vbox(Ui.GAP * 2)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(Ui.spacer())
	box.add_child(Ui.label(app_title(), Ui.FONT_HUGE, accent()))
	box.add_child(Ui.label(tagline(), Ui.FONT, Ui.MUTED))
	title_extras(box)
	box.add_child(Ui.spacer())
	var play: Button = Ui.button(play_label(), func() -> void:
		if level_count() > 0:
			show_levels()
		else:
			start_game(0))
	box.add_child(play)
	box.add_child(Ui.button("Settings", show_settings))
	box.add_child(Ui.spacer())
	_root.add_child(box)
	play.grab_focus.call_deferred()


func show_levels() -> void:
	_set_screen("levels")
	var box: VBoxContainer = Ui.vbox()
	box.add_child(_top_bar("Levels", show_title))
	box.add_child(Ui.label("%d stars" % Save.total_stars(), Ui.FONT, Ui.GOLD))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid: GridContainer = GridContainer.new()
	grid.columns = LEVEL_COLUMNS
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", Ui.GAP)
	grid.add_theme_constant_override("v_separation", Ui.GAP)
	var first_open: Button = null
	for i: int in level_count():
		var tile: Button = Button.new()
		tile.custom_minimum_size = Vector2(LEVEL_TILE, LEVEL_TILE)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var open: bool = Save.is_unlocked(i)
		tile.disabled = not open
		var inner: VBoxContainer = Ui.vbox(4)
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(Ui.label(str(i + 1) if open else "-", Ui.FONT_BIG, Ui.BG if open else Ui.MUTED))
		var stars: StarRow = Ui.stars(Save.stars(i), 40.0)
		stars.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		inner.add_child(stars)
		for c: Node in inner.get_children():
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(inner)
		var idx: int = i
		tile.pressed.connect(func() -> void:
			Sfx.play("tap")
			start_game(idx))
		grid.add_child(tile)
		if open:
			first_open = tile
	scroll.add_child(grid)
	box.add_child(scroll)
	_root.add_child(box)
	if first_open != null:
		first_open.grab_focus.call_deferred()


func show_settings() -> void:
	_set_screen("settings")
	var box: VBoxContainer = Ui.vbox(Ui.GAP * 2)
	box.add_child(_top_bar("Settings", show_title))
	box.add_child(_toggle("Sound", "sound"))
	box.add_child(_toggle("Vibration", "haptics"))
	box.add_child(Ui.spacer())
	var version: String = str(ProjectSettings.get_setting("application/config/version", ""))
	box.add_child(Ui.label("%s %s" % [app_title(), version], Ui.FONT_SMALL, Ui.MUTED))
	_root.add_child(box)


func start_game(level: int) -> void:
	_set_screen("game")
	_level = level
	var box: VBoxContainer = Ui.vbox()
	var title: String = level_name(level) if level_count() > 0 else app_title()
	box.add_child(_top_bar(title, _leave_game))
	_game = make_game(level)
	_game.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_game.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_game.connect("finished", _on_finished)
	box.add_child(_game)
	_root.add_child(box)


func _leave_game() -> void:
	if level_count() > 0:
		show_levels()
	else:
		show_title()


func _on_finished(won: bool, stars: int, text: String) -> void:
	if won and level_count() > 0:
		Save.set_stars(_level, stars)
	Sfx.play("win" if won else "lose")
	Sfx.buzz(60)
	var box: VBoxContainer = Ui.vbox(Ui.GAP * 2)
	var head: String = "Well played!" if won else "Out of luck"
	box.add_child(Ui.label(head, Ui.FONT_BIG, Ui.GOOD if won else Ui.BAD))
	if won and stars > 0:
		var row: StarRow = Ui.stars(stars, 110.0)
		row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(row)
	if text != "":
		box.add_child(Ui.label(text, Ui.FONT, Ui.TEXT))
	var has_next: bool = won and level_count() > 0 and _level + 1 < level_count()
	var focus: Button = null
	if has_next:
		focus = Ui.button("Next", func() -> void:
			_close_overlay()
			start_game(_level + 1))
		box.add_child(focus)
	var again: Button = Ui.button("Play again" if level_count() == 0 else "Retry", func() -> void:
		_close_overlay()
		start_game(_level))
	box.add_child(again)
	box.add_child(Ui.button("Menu", func() -> void:
		_close_overlay()
		_leave_game()))
	_show_overlay(box).set_meta("results", true)
	(focus if focus != null else again).grab_focus.call_deferred()


func _ask_quit() -> void:
	var box: VBoxContainer = Ui.vbox(Ui.GAP * 2)
	box.add_child(Ui.label("Quit %s?" % app_title(), Ui.FONT_BIG))
	var stay: Button = Ui.button("Keep playing", _close_overlay)
	box.add_child(stay)
	box.add_child(Ui.button("Quit", func() -> void: get_tree().quit()))
	_show_overlay(box)
	stay.grab_focus.call_deferred()


func _show_overlay(content: Control) -> Control:
	_close_overlay()
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	var panel: PanelContainer = Ui.panel()
	panel.custom_minimum_size = Vector2(820, 0)
	panel.add_child(Ui.margin(content))
	center.add_child(panel)
	shade.add_child(center)
	add_child(shade)
	_overlay = shade
	panel.scale = Vector2(0.9, 0.9)
	panel.pivot_offset = Vector2(410, 300)
	create_tween().tween_property(panel, "scale", Vector2.ONE, 0.15)
	return shade


func _close_overlay() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null


func _set_screen(name: String) -> void:
	_close_overlay()
	_screen = name
	_game = null
	Ui.clear(_root)


func _top_bar(title: String, on_back: Callable) -> HBoxContainer:
	var bar: HBoxContainer = Ui.hbox()
	var back: Button = Ui.button("Back", on_back, 220)
	bar.add_child(back)
	var l: Label = Ui.label(title, Ui.FONT_BIG, Ui.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(l)
	var pad: Control = Control.new()
	pad.custom_minimum_size = Vector2(220, 0)
	bar.add_child(pad)
	return bar


func _toggle(text: String, key: String) -> Button:
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(0, Ui.BUTTON_H)
	var refresh: Callable = func() -> void:
		b.text = "%s: %s" % [text, "On" if bool(Save.get_value(key, true)) else "Off"]
	refresh.call()
	b.pressed.connect(func() -> void:
		Save.set_value(key, not bool(Save.get_value(key, true)))
		refresh.call()
		Sfx.play("tap"))
	return b
