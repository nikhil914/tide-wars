extends Shell

## Help cards with a picture, by title.
const HELP_ART: Dictionary = {"Move and shove": "help-shove", "The tide": "help-tide"}

var _crew_box: VBoxContainer
## "rising" during a Rising Tide run, else "".
var _run: String = ""
var _wave: int = 0
var _run_seed: int = 0
## The saved board make_game picks up next, or null for a fresh beach.
var _resume: TideBoard


func app_title() -> String:
	return "Tide Wars"


func tagline() -> String:
	return Strings.TAGLINE


func accent() -> Color:
	return Ui.PRIMARY


func level_count() -> int:
	return TideCampaign.count()


func level_name(level: int) -> String:
	return TideCampaign.level_name(level)


func level_tip(level: int) -> String:
	return TideCampaign.hint(level) if level >= 0 and level < level_count() else ""


## Stretches of coast, each bringing one new kind of beach or tide.
func chapters() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ch: Array in TideCampaign.CHAPTERS:
		out.append({"name": ch[0], "first": ch[1], "count": ch[2], "tint": ch[3]})
	return out


func title_picture() -> Texture2D:
	return Art.texture("title-scene")


func result_picture(won: bool) -> String:
	return "result-win" if won else "result-lose"


func help_cards() -> Array[Dictionary]:
	if Save.simple_board():
		return Strings.HELP_CARDS
	var out: Array[Dictionary] = []
	for card: Dictionary in Strings.HELP_CARDS:
		if card["title"] == Strings.POWERS_TITLE or card["title"] == Strings.MUDFLAT_TITLE:
			var kinds: Array[TideUnit.Kind] = [TideUnit.Kind.CRAB, TideUnit.Kind.PELICAN, TideUnit.Kind.PUFFER]
			if card["title"] == Strings.MUDFLAT_TITLE:
				kinds = [TideUnit.Kind.MUDSKIPPER, TideUnit.Kind.WALRUS]
			var extra: Array[Texture2D] = []
			for kind: TideUnit.Kind in kinds:
				extra.append(Portraits.texture(kind, TideUnit.PLAYER))
			out.append({"title": card["title"], "text": card["text"], "pics": extra})
			continue
		if HELP_ART.has(card["title"]):
			out.append({"title": card["title"], "text": card["text"], "art": HELP_ART[card["title"]]})
			continue
		if card["title"] != "Units":
			out.append(card)
			continue
		var pics: Array[Texture2D] = []
		for side: int in [TideUnit.PLAYER, TideUnit.ENEMY]:
			for kind: TideUnit.Kind in [TideUnit.Kind.GRUNT, TideUnit.Kind.RAM, TideUnit.Kind.RUNNER]:
				pics.append(Portraits.texture(kind, side))
		out.append({"title": card["title"], "text": Strings.UNITS_3D, "pics": pics})
	return out


func credits() -> Array:
	return [
		["Game, art and sound", "Made for Tide Wars. Every sound is generated when the game starts.", "Same licence as the game"],
		["Fredoka typeface", "The Fredoka Project Authors", "SIL Open Font License 1.1"],
		["Godot Engine", "Juan Linietsky, Ariel Manzur and contributors", "MIT licence"],
	]


func game_fills_screen() -> bool:
	return true


## Beaches past the teaching ones open on a crew sheet, unless only one kind is open yet.
func open_level(level: int) -> void:
	if not TideSquad.can_pick(level) or (TideSquad.unlocked(level, Save.cleared).size() < 2 and TidePowers.opened(level).is_empty()):
		start_game(level)
		return
	var crew: Array = TideView.picked_crew(level)
	if crew.is_empty():
		crew = TideSquad.default_crew(level)
	show_crew(level, crew)


func show_crew(level: int, crew: Array) -> void:
	_crew_box = Ui.vbox(Ui.S2)
	_fill_crew(level, crew, -1, 0)
	_show_sheet(_crew_box)


## Lays out the crew sheet in place, so swapping a unit doesn't slide the sheet in again.
## focus_slot and focus_step say which arrow to keep focus on after a swap.
func _fill_crew(level: int, crew: Array, focus_slot: int, focus_step: int) -> void:
	var box: VBoxContainer = _crew_box
	Ui.clear(box)
	var allowed: Array[int] = TideSquad.unlocked(level, Save.cleared)
	var budget: int = TideSquad.budget(level)
	var used: int = TideSquad.cost(crew)
	box.add_child(Ui.title("%d  %s" % [level + 1, level_name(level)], Ui.FONT_TITLE))
	box.add_child(Ui.label(Strings.CREW_TITLE, Ui.FONT, Ui.TEXT))
	var note: Label = Ui.label(Strings.CREW_NOTE, Ui.FONT_SMALL, Ui.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)
	box.add_child(Ui.label(Strings.CREW_POINTS % [used, budget], Ui.FONT, Ui.GOLD if used <= budget else Ui.BAD))
	var focus: Button
	for i: int in crew.size():
		var slot: int = i
		var kind: int = int(crew[i])
		var row: HBoxContainer = Ui.hbox(Ui.S2)
		var prev: Button = Ui.icon_button("back", Strings.CREW_PREV % (i + 1), func() -> void:
			_swap_crew(level, crew, slot, -1))
		row.add_child(prev)
		var pic: TextureRect = TextureRect.new()
		pic.texture = Portraits.texture(kind as TideUnit.Kind, TideUnit.PLAYER)
		pic.custom_minimum_size = Vector2(112, 112)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(pic)
		var words: VBoxContainer = Ui.vbox(0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_text: String = TideUnit.NAMES[kind]
		words.add_child(Ui.label(name_text, Ui.FONT, Ui.TEXT, HORIZONTAL_ALIGNMENT_LEFT))
		var r: int = Save.rank(kind)
		var role: String = _role(kind, r)
		words.add_child(Ui.label(role, Ui.FONT_SMALL, Ui.MUTED, HORIZONTAL_ALIGNMENT_LEFT))
		var to_go: int = TideRanks.xp_to_next(Save.xp(kind))
		var rank_text: String = Strings.CREW_RANK_TOP % r if to_go == 0 else Strings.CREW_RANK_NEXT % [r, to_go, r + 1]
		words.add_child(Ui.label(rank_text, Ui.FONT_SMALL, Ui.GOLD if r > 1 else Ui.MUTED, HORIZONTAL_ALIGNMENT_LEFT))
		row.add_child(words)
		var price: int = TideSquad.COST[kind]
		var tag: Label = Ui.label(Strings.CREW_COST % price, Ui.FONT_SMALL, Ui.GOLD)
		tag.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(tag)
		var nxt: Button = Ui.icon_button("next", Strings.CREW_NEXT % (i + 1), func() -> void:
			_swap_crew(level, crew, slot, 1))
		row.add_child(nxt)
		row.accessibility_name = "%s, %s" % [Strings.CREW_ROW_A11Y % [i + 1, name_text, role, price], rank_text]
		box.add_child(row)
		if i == focus_slot:
			focus = prev if focus_step < 0 else nxt
	if used > budget:
		var over: Label = Ui.label(Strings.CREW_OVER, Ui.FONT_SMALL, Ui.BAD)
		over.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(over)
	_fill_powers(box, level, crew)
	var start: Button = Ui.wide_icon_button("play", Strings.CREW_START, func() -> void:
		Save.set_crew(level, crew)
		_close_overlay()
		start_game(level))
	start.disabled = not TideSquad.is_valid(level, crew, allowed)
	box.add_child(start)
	box.add_child(Ui.wide_icon_button("retry", Strings.CREW_RESET, func() -> void:
		_fill_crew(level, TideSquad.default_crew(level), -1, 0), "SecondaryButton"))
	if focus == null:
		focus = start
	focus.grab_focus.call_deferred()


## Tide powers open on this beach: bring up to two, and raise their level with Shells.
func _fill_powers(box: VBoxContainer, level: int, crew: Array) -> void:
	var open: Array[String] = TidePowers.opened(level)
	if open.is_empty():
		return
	var bring: Array[String] = TidePowers.loadout(level, Save.power_pick())
	box.add_child(Ui.gap(Ui.S1))
	box.add_child(Ui.label(Strings.POWERS_HEAD, Ui.FONT, Ui.TEXT))
	var purse: HBoxContainer = Ui.hbox(Ui.S1)
	purse.alignment = BoxContainer.ALIGNMENT_CENTER
	purse.add_child(Art.pic("shell", 56.0))
	var shells: Label = Ui.label(Strings.SHELLS % Save.shells(), Ui.FONT_SMALL, Ui.GOLD)
	shells.autowrap_mode = TextServer.AUTOWRAP_OFF
	purse.add_child(shells)
	box.add_child(purse)
	var note: Label = Ui.label(Strings.POWERS_NOTE, Ui.FONT_SMALL, Ui.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)
	for p: String in open:
		var power: String = p
		var lvl: int = Save.power_level(p)
		var on: bool = bring.has(p)
		var row: HBoxContainer = Ui.hbox(Ui.S2)
		row.add_child(Art.pic(TidePowers.picture(p), 104.0))
		var pick: Button = Ui.button(Strings.POWER_ROW % [Strings.POWER_NAMES[p], lvl], func() -> void:
			_toggle_power(level, crew, power), 0.0, "" if on else "SecondaryButton")
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.toggle_mode = true
		pick.button_pressed = on
		pick.accessibility_name = "%s. %s" % [(Strings.POWER_BROUGHT if on else Strings.POWER_BRING) % Strings.POWER_NAMES[p], Strings.POWER_TEXT[p]]
		row.add_child(pick)
		var cost: int = TidePowers.upgrade_cost(lvl)
		var up: Button
		if lvl >= TidePowers.MAX_LEVEL:
			up = Ui.button(Strings.POWER_TOP, func() -> void: pass, 0.0, "GhostButton")
			up.disabled = true
		else:
			up = Ui.button(Strings.POWER_UPGRADE % [lvl + 1, cost], func() -> void:
				if Save.upgrade_power(power):
					Sfx.play("good")
				_fill_crew(level, crew, -1, 0), 0.0, "SecondaryButton")
			up.accessibility_name = Strings.POWER_UPGRADE_A11Y % [Strings.POWER_NAMES[p], lvl + 1, cost]
			up.disabled = Save.shells() < cost
		row.add_child(up)
		box.add_child(row)
		var what: Label = Ui.label(Strings.POWER_TEXT[p], Ui.FONT_SMALL, Ui.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
		what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(what)


## Brings p in place of the power picked longest ago. A power already brought stays.
func _toggle_power(level: int, crew: Array, p: String) -> void:
	var bring: Array[String] = TidePowers.loadout(level, Save.power_pick())
	if bring.has(p):
		_fill_crew(level, crew, -1, 0)
		return
	if bring.size() >= TidePowers.PICK:
		bring.remove_at(0)
	bring.append(p)
	Save.set_power_pick(bring)
	_fill_crew(level, crew, -1, 0)


## What a kind does at a rank, with its walk, shove and sand counts filled in.
static func _role(kind: int, rank: int) -> String:
	var u: TideUnit = TideUnit.new(kind as TideUnit.Kind, TideUnit.PLAYER, Vector2i.ZERO)
	u.set_rank(rank)
	var text: String = Strings.CREW_ROLES[kind]
	match text.count("%d"):
		1:
			return text % u.move_range()
		_:
			return text % [u.move_range(), u.piles if kind == TideUnit.Kind.PELICAN else u.force()]


func _swap_crew(level: int, crew: Array, slot: int, step: int) -> void:
	var next: Array = crew.duplicate()
	next[slot] = TideSquad.cycle(int(crew[slot]), TideSquad.unlocked(level, Save.cleared), step)
	_fill_crew(level, next, slot, step)


func make_game(level: int) -> Control:
	var view: TideView = TideView.new()
	view.setup(level, TideDaily.rising_offset(_wave) if _run == "rising" else 0)
	if _resume != null:
		view.resume(_resume)
		_resume = null
	view.progressed.connect(func(board: TideBoard) -> void: _save_match(level, board.to_dict()))
	return view


## Keeps the match so it can go on after the game is closed. An empty board means the
## beach hasn't been started yet, as between two Rising Tide waves.
func _save_match(level: int, board: Dictionary) -> void:
	Save.set_match({"level": level, "run": _run, "wave": _wave, "seed": _run_seed, "board": board})


func resume_label() -> String:
	var m: Dictionary = Save.saved_match()
	var level: int = int(m.get("level", -1))
	if level < 0 or level >= level_count():
		return ""
	return Strings.RISING if m.get("run", "") == "rising" else str(level + 1)


func resume_match() -> void:
	var m: Dictionary = Save.saved_match()
	_run = str(m.get("run", ""))
	_wave = int(m.get("wave", 0))
	_run_seed = int(m.get("seed", 0))
	var saved: Variant = m.get("board", {})
	_resume = TideBoard.from_dict(saved) if saved is Dictionary else null
	start_game(int(m["level"]))


func show_title() -> void:
	_run = ""
	super()


func show_levels() -> void:
	_run = ""
	super()


func title_extras(box: VBoxContainer) -> void:
	if not TideDaily.is_open(Save.cleared):
		return
	var row: HBoxContainer = Ui.hbox(Ui.S3)
	var day: int = TideDaily.today()
	var daily_note: String = Strings.DAILY_TODAY if Save.daily_done(day) else Strings.DAILY_STREAK % Save.daily_streak()
	var daily: Button = Ui.wide_picture_button("badge-daily", Strings.DAILY, start_daily, "SecondaryButton")
	daily.accessibility_name = Strings.DAILY_A11Y % daily_note
	daily.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(daily)
	var rising: Button = Ui.wide_picture_button("badge-rising", Strings.RISING, start_rising, "SecondaryButton")
	rising.accessibility_name = Strings.RISING_A11Y % Save.tide_best()
	rising.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(rising)
	box.add_child(Ui.gap(Ui.S2))
	box.add_child(row)
	var notes: HBoxContainer = Ui.hbox(Ui.S3)
	for t: String in [daily_note, Strings.RISING_BEST % Save.tide_best()]:
		var l: Label = Ui.label(t, Ui.FONT_SMALL, Ui.TEXT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		notes.add_child(l)
	box.add_child(notes)


## The newest beach the player can open.
func _newest_open() -> int:
	var top: int = 0
	for i: int in level_count():
		if Save.is_unlocked(i):
			top = i
	return top


## Today's beach, picked once a day from the beaches open then.
func daily_level() -> int:
	var day: int = TideDaily.today()
	return Save.daily_level(day, func() -> int: return TideDaily.daily_level(day, _newest_open()))


func start_daily() -> void:
	open_level(daily_level())


func start_rising() -> void:
	_run = "rising"
	_wave = 0
	_run_seed = int(Time.get_unix_time_from_system())
	start_game(TideDaily.rising_level(_run_seed, _wave, Save.cleared))


func _on_finished(won: bool, stars: int, text: String) -> void:
	Save.clear_match()
	if _run == "rising":
		_rising_result(won, text)
		return
	if won and TideDaily.is_open(Save.cleared) and _level == daily_level():
		var paid: int = Save.win_daily(TideDaily.today())
		if paid > 0:
			text += "\n" + Strings.DAILY_WON % [paid, Save.daily_streak()]
	super(won, stars, text)


func _rising_result(won: bool, text: String) -> void:
	if won:
		_wave += 1
		Save.note_tide_wave(_wave)
		_save_match(TideDaily.rising_level(_run_seed, _wave, Save.cleared), {})
		Sfx.play("win")
		Sfx.success()
	else:
		Save.note_tide_wave(_wave)
		Sfx.play("lose")
		Sfx.buzz(60)
	var box: VBoxContainer = Ui.vbox(Ui.S3)
	add_result_picture(box, won)
	box.add_child(Ui.title(Strings.WAVE_CLEARED % _wave if won else Strings.RISING_OVER, Ui.FONT_BIG, Ui.GOLD if won else Ui.TEXT))
	var body: Label = Ui.label(text, Ui.FONT, Ui.TEXT)
	box.add_child(body)
	if won:
		if TideDaily.rising_offset(_wave) > TideDaily.rising_offset(_wave - 1):
			box.add_child(Ui.label(Strings.RISING_TIDE_UP % TideDaily.rising_offset(_wave), Ui.FONT_SMALL, Ui.WARN))
	else:
		box.add_child(Ui.label(Strings.RISING_REACHED % [_wave, Save.tide_best()], Ui.FONT, Ui.GOLD))
	var go: Button
	if won:
		go = Ui.wide_icon_button("next", Strings.RISING_NEXT, func() -> void:
			_close_overlay()
			start_game(TideDaily.rising_level(_run_seed, _wave, Save.cleared))
			_run = "rising")
	else:
		go = Ui.wide_icon_button("retry", Strings.NEW_RUN, func() -> void:
			_close_overlay()
			start_rising())
	box.add_child(go)
	box.add_child(Ui.wide_icon_button("map", Strings.MAP, func() -> void:
		_close_overlay()
		show_levels(), "SecondaryButton"))
	var sheet: Control = _show_sheet(box, 0.35)
	sheet.set_meta("results", true)
	go.grab_focus.call_deferred()
