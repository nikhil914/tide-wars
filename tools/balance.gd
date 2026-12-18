extends SceneTree
## Plays every level with the computer on both sides and prints how it went.
##   godot --headless --path . -s tools/balance.gd
##   godot --headless --path . -s tools/balance.gd -- --level 3 --show
## The player side always uses skill 1. Seeded runs shuffle which player unit acts first,
## so a win that only happens in one exact order shows up here. A level counts as a problem
## when the bot loses it, when fewer than half the shuffled runs win, or when doing
## nothing at all wins. The early beaches sit well above that; the late ones are meant to bite.

const SEEDS: int = 12


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var only: int = -1
	var show: bool = args.has("--show")
	var at: int = args.find("--level")
	if at >= 0 and at + 1 < args.size():
		only = int(args[at + 1]) - 1
	var failures: int = 0
	print("%-3s %-22s %-6s %-7s %-6s %-16s %s" % ["#", "level", "bot", "rounds", "left", "shuffled (lost)", "pass every turn"])
	for i: int in TideCampaign.count():
		if only >= 0 and i != only:
			continue
		var bot: Dictionary = play(i, "bot", 0, show)
		var wins: int = 0
		var lost_units: int = 0
		for s: int in range(1, SEEDS + 1):
			var r: Dictionary = play(i, "bot", s)
			if r["won"]:
				wins += 1
				lost_units += int(r["lost"])
		var idle: Dictionary = play(i, "pass", 0)
		print("%-3d %-22s %-6s %-7d %-6s %-16s %s" % [
			i + 1, TideCampaign.level_name(i), "WON" if bot["won"] else "LOST", bot["rounds"],
			"%d/%d" % [bot["left"], bot["start"]], "%d/%d (-%d)" % [wins, SEEDS, lost_units],
			"%s r%d %d/%d" % ["won" if idle["won"] else "lost", idle["rounds"], idle["left"], idle["start"]]])
		if not bot["won"] or idle["won"] or wins * 2 < SEEDS:
			failures += 1
	print("problems: %d" % failures)
	quit(1 if failures > 0 else 0)


## mode "bot" plays the player side with the rival's logic, "pass" ends every player turn at once.
static func play(level: int, mode: String, run_seed: int, show: bool = false) -> Dictionary:
	var b: TideBoard = TideCampaign.build(level)
	var start: int = b.alive_count(TideUnit.PLAYER)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = run_seed
	var rival: int = TideCampaign.skill(level)
	while b.state == TideBoard.State.PLAYING:
		if mode == "bot":
			if show:
				_traced_turn(b, TideUnit.PLAYER, 1)
			elif run_seed == 0:
				TideAi.play_turn(b, TideUnit.PLAYER, 1)
			else:
				_shuffled_turn(b, rng)
		if show:
			print(dump(b))
		b.end_turn()
		if b.state != TideBoard.State.PLAYING:
			break
		if show:
			_traced_turn(b, TideUnit.ENEMY, rival)
		else:
			TideAi.play_turn(b, TideUnit.ENEMY, rival)
		if show:
			print(dump(b))
		b.end_turn()
	if show:
		print(dump(b))
	return {
		"won": b.state == TideBoard.State.WON,
		"rounds": mini(b.round_no, b.max_rounds),
		"left": b.alive_count(TideUnit.PLAYER),
		"start": start,
		"lost": b.lost_count(TideUnit.PLAYER),
	}


static func _traced_turn(b: TideBoard, side: int, skill: int) -> void:
	while b.state == TideBoard.State.PLAYING:
		var step: Dictionary = TideAi.next_step(b, side, skill)
		if step.is_empty():
			return
		var u: TideUnit = step["unit"]
		var t: TideUnit = step["target"]
		var verb: String = str(step.get("power", "")) if str(step.get("power", "")) != "" else "shove"
		var at: String = str(step["tile"]) if step.has("tile") else ("-" if t == null else str(t.cell))
		print("  %s %s -> %s %s %s score %.0f" % [TideUnit.NAMES[u.kind], u.cell, step["move"], verb, at, step["score"]])
		TideAi.apply(b, step)


static func _shuffled_turn(b: TideBoard, rng: RandomNumberGenerator) -> void:
	var order: Array[TideUnit] = b.side_units(TideUnit.PLAYER)
	for i: int in range(order.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: TideUnit = order[i]
		order[i] = order[j]
		order[j] = tmp
	for u: TideUnit in order:
		if b.state != TideBoard.State.PLAYING:
			return
		if u.done():
			continue
		TideAi.apply(b, TideAi.best_for(b, u, 1))


static func dump(b: TideBoard) -> String:
	var who: String = "player" if b.turn == TideUnit.PLAYER else "enemy"
	var lines: PackedStringArray = ["round %d tide %d after %s" % [b.round_no, b.tide(), who]]
	var marks: Dictionary = {
		TideUnit.Kind.GRUNT: "g", TideUnit.Kind.RAM: "r", TideUnit.Kind.RUNNER: "n",
		TideUnit.Kind.CRAB: "c", TideUnit.Kind.PELICAN: "p", TideUnit.Kind.PUFFER: "f",
		TideUnit.Kind.MUDSKIPPER: "m", TideUnit.Kind.WALRUS: "w",
	}
	for y: int in b.h:
		var row: String = ""
		for x: int in b.w:
			var c: Vector2i = Vector2i(x, y)
			var u: TideUnit = b.unit_at(c)
			if u != null:
				var m: String = marks[u.kind]
				row += m if u.side == TideUnit.PLAYER else m.to_upper()
			elif b.is_rock(c):
				row += "#"
			elif b.is_flooded(c):
				row += "~"
			else:
				row += str(b.height_at(c))
		lines.append(row)
	return "\n".join(lines)
