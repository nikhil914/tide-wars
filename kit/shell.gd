class_name Shell
extends Control
## Base main scene: title, level map, settings, help, credits, game host, result sheets
## and back handling. Each app extends this and overrides the hooks in the first block.

const TOP_SAFE: int = 90

var _bg: Backdrop
var _root: MarginContainer
var _overlay: Control
var _confetti: Confetti
var _screen: String = ""
var _level: int = 0
var _game: Control
var _updates: AppUpdater
## The update state already asked about since the game last came to the front.
var _asked: AppUpdater.State = AppUpdater.State.NONE


func app_title() -> String:
	return ""


func tagline() -> String:
	return ""


func accent() -> Color:
	return Ui.PRIMARY


func level_count() -> int:
	return 0


func level_name(level: int) -> String:
	return "Level %d" % (level + 1)


## Returns a Control with signal finished(won: bool, stars: int, text: String).
func make_game(_level_index: int) -> Control:
	return Control.new()


## Chapters for the level map: [{"name", "first", "count", "tint"}].
func chapters() -> Array[Dictionary]:
	return [{"name": Strings.LEVELS, "first": 0, "count": level_count(), "tint": Ui.SURFACE_HI}]


## Rules for the help sheet: [{"title": String, "text": String}], plus optional "pics":
## Array[Texture2D] shown in a row under the text, and "art": one large picture by name.
func help_cards() -> Array[Dictionary]:
	return []


## The short lesson for one level, shown in the help sheet during that level.
func level_tip(_level_index: int) -> String:
	return ""


## Rows for the credits screen: [[what, source, licence]].
func credits() -> Array:
	return []


## True if the match screen draws edge to edge, under the top bar, instead of on the backdrop.
func game_fills_screen() -> bool:
	return false


## Adds lines under the title, for example a best score.
func title_extras(_box: VBoxContainer) -> void:
	pass


## Picture behind the title screen, or null for the plain backdrop.
func title_picture() -> Texture2D:
	return null


## Name of the picture on top of a result sheet, or "" for none.
func result_picture(_won: bool) -> String:
	return ""


func _ready() -> void:
	theme = Ui.theme(accent())
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg = Backdrop.new()
	add_child(_bg)
	_root = MarginContainer.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "bottom"]:
		_root.add_theme_constant_override("margin_" + side, Ui.PAD)
	_root.add_theme_constant_override("margin_top", TOP_SAFE)
	add_child(_root)
	_confetti = Confetti.new()
	add_child(_confetti)
	show_title()
	_updates = AppUpdater.create()
	_updates.changed.connect(_offer_update)
	_updates.check()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()
	elif what == NOTIFICATION_APPLICATION_RESUMED and _updates != null:
		_asked = AppUpdater.State.NONE
		_updates.check()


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
		"credits":
			show_settings()
		"levels", "settings":
			show_title()
		_:
			_ask_quit()


# Screens

func show_title() -> void:
	_set_screen("title")
	_bg.tint = Ui.BG_TOP
	_bg.waves = true
	var box: VBoxContainer = Ui.vbox(Ui.S3)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_bg.picture = title_picture()
	if _bg.picture == null:
		box.add_child(Ui.spacer())
		var mark: Glyph = Glyph.new()
		mark.icon = "wave"
		mark.color = Ui.WARN
		mark.fill = 0.5
		mark.custom_minimum_size = Vector2(0, 200)
		box.add_child(mark)
	box.add_child(Ui.title(app_title(), Ui.FONT_HUGE, Ui.TEXT))
	box.add_child(Ui.label(tagline(), Ui.FONT, Ui.MUTED if _bg.picture == null else Ui.TEXT))
	if _bg.picture == null:
		title_extras(box)
		box.add_child(Ui.spacer())
	else:
		box.add_child(Ui.spacer())
		title_extras(box)
	var count: int = level_count()
	var fresh: bool = count > 0 and Save.total_stars() == 0 and int(Save.get_value("last_level", 0)) == 0
	var primary: Button
	if count == 0 or fresh:
		primary = Ui.wide_icon_button("play", Strings.PLAY, func() -> void: open_level(0))
	else:
		var next: int = Save.continue_level(count)
		primary = Ui.wide_icon_button("play", "%s  %d" % [Strings.CONTINUE, next + 1], func() -> void: open_level(next))
		primary.accessibility_name = "%s, %s" % [Strings.CONTINUE, level_name(next)]
	box.add_child(primary)
	if count > 0:
		var stars_text: String = Strings.STARS_TOTAL % [Save.total_stars(), count * 3]
		box.add_child(Ui.wide_icon_button("map", Strings.LEVELS, show_levels, "SecondaryButton"))
		box.add_child(Ui.label(stars_text, Ui.FONT_SMALL, Ui.GOLD))
	var row: HBoxContainer = Ui.hbox(Ui.S3)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(Ui.icon_button("help", Strings.HELP, func() -> void: show_help(-1), "GhostButton"))
	row.add_child(Ui.icon_button("gear", Strings.SETTINGS, show_settings, "GhostButton"))
	box.add_child(row)
	box.add_child(Ui.gap(Ui.S4))
	_root.add_child(box)
	primary.grab_focus.call_deferred()
	_offer_update()


func show_levels() -> void:
	_set_screen("levels")
	_bg.waves = false
	var box: VBoxContainer = Ui.vbox(Ui.S3)
	var bar: HBoxContainer = _top_bar(Strings.LEVELS, show_title, Strings.STARS_SHORT % [Save.total_stars(), level_count() * 3])
	var star: StarRow = Ui.stars(1, 44.0, 1)
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(star)
	bar.get_child(1).accessibility_name = Strings.STARS_TOTAL % [Save.total_stars(), level_count() * 3]
	box.add_child(bar)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var map: LevelMap = LevelMap.new()
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map.count = level_count()
	map.chapters = chapters()
	map.current = Save.continue_level(level_count())
	for i: int in level_count():
		map.level_names.append(level_name(i))
	map.picked.connect(open_level)
	scroll.add_child(map)
	box.add_child(scroll)
	_root.add_child(box)
	map.build()
	_bg.tint = _chapter_tint(map.current)
	var focus_and_scroll: Callable = func() -> void:
		map.focus_current()
		scroll.scroll_vertical = int(maxf(0.0, map.centre_of(map.current).y - scroll.size.y * 0.5))
	focus_and_scroll.call_deferred()


func show_settings() -> void:
	_set_screen("settings")
	_bg.waves = false
	_bg.tint = Ui.BG_TOP
	var box: VBoxContainer = Ui.vbox(Ui.S3)
	box.add_child(_top_bar(Strings.SETTINGS, show_title))
	var first: ToggleRow = ToggleRow.new().setup(Strings.SOUND, "sound")
	box.add_child(first)
	box.add_child(ToggleRow.new().setup(Strings.VIBRATION, "haptics"))
	box.add_child(ToggleRow.new().setup(Strings.REDUCE_MOTION, "reduce_motion"))
	box.add_child(ToggleRow.new().setup(Strings.PATTERNS, "patterns"))
	box.add_child(Ui.label(Strings.PATTERNS_NOTE, Ui.FONT_SMALL, Ui.MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	box.add_child(ToggleRow.new().setup(Strings.SIMPLE_BOARD, "simple_board"))
	box.add_child(Ui.label(Strings.SIMPLE_BOARD_NOTE, Ui.FONT_SMALL, Ui.MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	box.add_child(Ui.gap(Ui.S2))
	var tips: Button = Ui.button(Strings.RESTART_TIPS, func() -> void: pass, 0.0, "SecondaryButton")
	tips.pressed.connect(func() -> void:
		Save.reset_tips()
		tips.text = Strings.TIPS_RESET
		tips.disabled = true)
	box.add_child(tips)
	box.add_child(Ui.button(Strings.CREDITS, show_credits, 0.0, "SecondaryButton"))
	box.add_child(Ui.spacer())
	var version: String = str(ProjectSettings.get_setting("application/config/version", ""))
	box.add_child(Ui.label(Strings.VERSION % [app_title(), version], Ui.FONT_SMALL, Ui.MUTED))
	_root.add_child(box)
	first.grab_focus.call_deferred()


func show_credits() -> void:
	_set_screen("credits")
	var box: VBoxContainer = Ui.vbox(Ui.S3)
	box.add_child(_top_bar(Strings.CREDITS_TITLE, show_settings))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list: VBoxContainer = Ui.vbox(Ui.S3)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for row: Array in credits():
		var card: PanelContainer = Ui.panel()
		var inner: VBoxContainer = Ui.vbox(Ui.S1)
		inner.add_child(Ui.title(str(row[0]), Ui.FONT, Ui.TEXT, HORIZONTAL_ALIGNMENT_LEFT))
		inner.add_child(Ui.label(str(row[1]), Ui.FONT_SMALL, Ui.MUTED, HORIZONTAL_ALIGNMENT_LEFT))
		inner.add_child(Ui.label(str(row[2]), Ui.FONT_SMALL, Ui.WARN, HORIZONTAL_ALIGNMENT_LEFT))
		card.add_child(inner)
		list.add_child(card)
	list.add_child(Ui.gap(Ui.S2))
	list.add_child(Ui.title(Strings.PRIVACY_TITLE, Ui.FONT_TITLE, Ui.TEXT, HORIZONTAL_ALIGNMENT_LEFT))
	list.add_child(Ui.label(Strings.PRIVACY_TEXT, Ui.FONT_SMALL, Ui.MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	list.add_child(Ui.button(Strings.PRIVACY_LINK, func() -> void: OS.shell_open(Strings.PRIVACY_URL), 0.0, "SecondaryButton"))
	scroll.add_child(list)
	box.add_child(scroll)
	_root.add_child(box)


## Opens the rules sheet. With a level index, that level's tip comes first.
func show_help(level: int) -> void:
	var box: VBoxContainer = Ui.vbox(Ui.S3)
	box.add_child(Ui.title(Strings.HELP, Ui.FONT_TITLE))
	var tip: String = level_tip(level) if level >= 0 else ""
	if tip != "":
		var card: PanelContainer = Ui.panel(Color(Ui.PRIMARY, 0.18))
		var inner: VBoxContainer = Ui.vbox(Ui.S1)
		inner.add_child(Ui.title("%s: %s" % [Strings.TIP, level_name(level)], Ui.FONT, Ui.PRIMARY, HORIZONTAL_ALIGNMENT_LEFT))
		inner.add_child(Ui.label(tip, Ui.FONT_SMALL, Ui.TEXT, HORIZONTAL_ALIGNMENT_LEFT))
		card.add_child(inner)
		box.add_child(card)
	for c: Dictionary in help_cards():
		var inner2: VBoxContainer = Ui.vbox(Ui.S1)
		inner2.add_child(Ui.title(str(c["title"]), Ui.FONT, Ui.TEXT, HORIZONTAL_ALIGNMENT_LEFT))
		inner2.add_child(Ui.label(str(c["text"]), Ui.FONT_SMALL, Ui.MUTED, HORIZONTAL_ALIGNMENT_LEFT))
		if c.has("art"):
			inner2.add_child(Art.pic(str(c["art"]), 320.0))
		if c.has("pics"):
			var row: HFlowContainer = HFlowContainer.new()
			for tex: Texture2D in c["pics"]:
				var pic: TextureRect = TextureRect.new()
				pic.texture = tex
				pic.custom_minimum_size = Vector2(96, 96)
				pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				row.add_child(pic)
			inner2.add_child(row)
		box.add_child(inner2)
	var ok: Button = Ui.button(Strings.HINT_DISMISS, _close_overlay)
	box.add_child(ok)
	_show_sheet(box)
	ok.grab_focus.call_deferred()


## A level picked from the map, Continue or Next. Games can show a sheet first; it must
## end in start_game. Try again goes straight to start_game.
func open_level(level: int) -> void:
	start_game(level)


func start_game(level: int) -> void:
	_set_screen("game")
	_level = level
	_bg.waves = false
	_bg.tint = _chapter_tint(level)
	if level_count() > 0:
		Save.set_last_level(level)
	var box: VBoxContainer = Ui.vbox(Ui.S2)
	var title: String = ("%d  %s" % [level + 1, level_name(level)]) if level_count() > 0 else app_title()
	var bar: HBoxContainer = _top_bar(title, _leave_game)
	var help: Button = Ui.icon_button("help", Strings.HELP, func() -> void: show_help(_level), "GhostButton")
	var pad: Node = bar.get_child(bar.get_child_count() - 1)
	bar.remove_child(pad)
	pad.queue_free()
	bar.add_child(help)
	if game_fills_screen():
		_bg.visible = false
		var glass: PanelContainer = Ui.panel(Color(Ui.SURFACE, 0.62), Ui.RADIUS * 2)
		glass.add_child(bar)
		box.add_child(glass)
	else:
		box.add_child(bar)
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


func _chapter_tint(level: int) -> Color:
	for ch: Dictionary in chapters():
		var first: int = ch["first"]
		if level >= first and level < first + int(ch["count"]):
			return ch["tint"]
	return Ui.BG_TOP


# Result sheets

func _on_finished(won: bool, stars: int, text: String) -> void:
	if won and level_count() > 0:
		Save.set_stars(_level, stars)
	Sfx.play("win" if won else "lose")
	if won:
		Sfx.success()
	else:
		Sfx.buzz(60)
	var box: VBoxContainer = Ui.vbox(Ui.S3)
	add_result_picture(box, won)
	box.add_child(Ui.title(Strings.WIN_HEAD if won else Strings.LOSE_HEAD, Ui.FONT_BIG, Ui.GOLD if won else Ui.TEXT))
	if won and stars > 0:
		var row: StarRow = Ui.stars(0, 120.0)
		row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row.accessibility_name = "%d of 3 stars" % stars
		box.add_child(row)
		_fill_stars(row, stars)
	if text != "":
		box.add_child(Ui.label(text, Ui.FONT, Ui.TEXT))
	if won and stars < 3:
		box.add_child(Ui.label(Strings.STAR_RULE, Ui.FONT_SMALL, Ui.MUTED))
	var has_next: bool = won and level_count() > 0 and _level + 1 < level_count()
	if won and level_count() > 0 and _level + 1 >= level_count():
		box.add_child(Ui.label(Strings.ALL_CLEAR, Ui.FONT_SMALL, Ui.MUTED))
	var focus: Button
	var again: Button = Ui.wide_icon_button("retry", Strings.RETRY, func() -> void:
		_close_overlay()
		start_game(_level), "SecondaryButton" if has_next else "")
	if has_next:
		focus = Ui.wide_icon_button("next", Strings.NEXT, func() -> void:
			_close_overlay()
			open_level(_level + 1))
		box.add_child(focus)
	else:
		focus = again
	var row2: HBoxContainer = Ui.hbox(Ui.S3)
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(again)
	if level_count() > 0:
		var map: Button = Ui.wide_icon_button("map", Strings.MAP, func() -> void:
			_close_overlay()
			_leave_game(), "SecondaryButton")
		map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(map)
	box.add_child(row2)
	var sheet: Control = _show_sheet(box, 0.35)
	sheet.set_meta("results", true)
	if won:
		_confetti.burst(Vector2(size.x * 0.5, size.y * 0.55))
	focus.grab_focus.call_deferred()


func add_result_picture(box: VBoxContainer, won: bool) -> void:
	var art: String = result_picture(won)
	if art != "":
		box.add_child(Art.pic(art, 300.0))


func _fill_stars(row: StarRow, stars: int) -> void:
	var delay: float = Ui.motion(Ui.SLOW)
	for k: int in stars:
		get_tree().create_timer(delay + k * Ui.motion(0.28)).timeout.connect(func() -> void:
			if is_instance_valid(row):
				row.filled = k + 1
				row.pop(k)
				Sfx.play("star%d" % (k + 1))
				Sfx.tick())


## Offers an app update or its restart, only on the bare title screen.
func _offer_update() -> void:
	if _updates == null or _screen != "title" or _overlay != null or _updates.state == _asked:
		return
	match _updates.state:
		AppUpdater.State.AVAILABLE:
			var version: int = _updates.version
			if _updates.immediate:
				_updates.start()
			elif Save.update_due(version, int(Time.get_unix_time_from_system())):
				_ask_update(Strings.UPDATE_TITLE, Strings.UPDATE_TEXT, Strings.UPDATE, _updates.start, func() -> void:
					Save.put_off_update(version, int(Time.get_unix_time_from_system())))
		AppUpdater.State.READY_TO_INSTALL:
			_ask_update(Strings.RESTART_TITLE, Strings.RESTART_TEXT % app_title(), Strings.RESTART, _updates.restart, func() -> void: pass)


func _ask_update(title: String, text: String, yes: String, on_yes: Callable, on_later: Callable) -> void:
	_asked = _updates.state
	var box: VBoxContainer = Ui.vbox(Ui.S3)
	box.add_child(Ui.title(title, Ui.FONT_TITLE))
	box.add_child(Ui.label(text, Ui.FONT, Ui.MUTED))
	var go: Button = Ui.button(yes, func() -> void:
		_close_overlay()
		on_yes.call())
	box.add_child(go)
	box.add_child(Ui.button(Strings.LATER, func() -> void:
		_close_overlay()
		on_later.call(), 0.0, "SecondaryButton"))
	_show_sheet(box)
	go.grab_focus.call_deferred()


func _ask_quit() -> void:
	var box: VBoxContainer = Ui.vbox(Ui.S3)
	box.add_child(Ui.title(Strings.QUIT_TITLE % app_title(), Ui.FONT_TITLE))
	var stay: Button = Ui.button(Strings.KEEP_PLAYING, _close_overlay)
	box.add_child(stay)
	box.add_child(Ui.button(Strings.QUIT, func() -> void: get_tree().quit(), 0.0, "SecondaryButton"))
	_show_sheet(box)
	stay.grab_focus.call_deferred()


## Bottom sheet over a shade. Tapping the shade closes non-result sheets.
func _show_sheet(content: Control, shade_alpha: float = 0.6) -> Control:
	_close_overlay()
	Sfx.play("sheet")
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(Ui.SHADE, shade_alpha)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(func(e: InputEvent) -> void:
		var mb: InputEventMouseButton = e as InputEventMouseButton
		if mb != null and mb.pressed and not shade.has_meta("results"):
			_close_overlay())
	var panel: PanelContainer = Ui.panel(Ui.SURFACE, Ui.R_SHEET)
	var sb: StyleBoxFlat = Ui.box(Ui.SURFACE, Ui.R_SHEET)
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 30
	panel.add_theme_stylebox_override("panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var inner: VBoxContainer = Ui.vbox(Ui.S3)
	var handle: ColorRect = ColorRect.new()
	handle.color = Color(Ui.MUTED, 0.5)
	handle.custom_minimum_size = Vector2(120, 10)
	handle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	inner.add_child(handle)
	# Long sheets such as help scroll inside a capped height.
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	inner.add_child(scroll)
	var fit: Callable = func() -> void:
		if is_instance_valid(scroll):
			scroll.custom_minimum_size.y = minf(content.get_combined_minimum_size().y, size.y * 0.72)
	content.minimum_size_changed.connect(fit, CONNECT_DEFERRED)
	fit.call()
	var m: MarginContainer = Ui.margin(inner, Ui.S4)
	m.add_theme_constant_override("margin_bottom", Ui.S5)
	panel.add_child(m)
	# A column keeps the sheet at its content height as wrapped text settles.
	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	var above: Control = Control.new()
	above.size_flags_vertical = Control.SIZE_EXPAND_FILL
	above.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(above)
	column.add_child(panel)
	shade.add_child(column)
	# Controls only grow on their own; pull the column back once text has wrapped.
	column.minimum_size_changed.connect(func() -> void:
		if is_instance_valid(column):
			column.size = shade.size, CONNECT_DEFERRED)
	add_child(shade)
	move_child(_confetti, get_child_count() - 1)
	_overlay = shade
	# Bound to the panel, so the slide stops if the sheet closes before it ends.
	var tw: Tween = panel.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(panel):
			column.position.y = panel.size.y * (1.0 - k), 0.0, 1.0, Ui.motion(0.28))
	return shade


func _close_overlay() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null


func _set_screen(name: String) -> void:
	_close_overlay()
	_screen = name
	_game = null
	_bg.visible = true
	_bg.picture = null
	Ui.clear(_root)


func _top_bar(title: String, on_back: Callable, right_text: String = "") -> HBoxContainer:
	var bar: HBoxContainer = Ui.hbox(Ui.S2)
	bar.add_child(Ui.icon_button("back", Strings.BACK, on_back, "GhostButton"))
	var l: Label = Ui.title(title, Ui.FONT_TITLE, Ui.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bar.add_child(l)
	if right_text != "":
		var r: Label = Ui.label(right_text, Ui.FONT_SMALL, Ui.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		r.autowrap_mode = TextServer.AUTOWRAP_OFF
		r.custom_minimum_size = Vector2(Ui.ICON_BUTTON, 0)
		bar.add_child(r)
	else:
		var pad: Control = Control.new()
		pad.custom_minimum_size = Vector2(Ui.ICON_BUTTON, 0)
		bar.add_child(pad)
	return bar
