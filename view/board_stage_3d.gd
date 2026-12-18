class_name BoardStage3D
extends BoardStage
## The beach in 3D: sand blocks, rocks and a sea that rises and falls, seen through a
## fixed tilted camera. Units are simple tokens in the same shapes as the flat board.
##
## Built for the GL Compatibility renderer on phones: one light without shadows, blob
## shadows under units, tiles in multimeshes, and a water shader that reads tile heights
## from a small texture instead of the depth buffer.

const LEVEL_H: float = 0.22
const BASE_H: float = 0.12
## Rocks stand a little above the highest sand, low enough not to hide the tile behind.
const ROCK_LEVEL: float = 3.5
const PITCH: float = 50.0
const UNIT_H: float = 0.7
const CHAR_SCALE: float = 0.78
## Units lean back a little toward the camera, so their faces read from above.
const FACE_TILT: float = -0.3
const FLOAT_TIME: float = 1.6
const TUCK_HOLD: float = 0.35
## Seconds between idle fidgets: the otter preens, the turtle yawns, the sandpiper bobs.
const FIDGET_EVERY: Dictionary = {
	TideUnit.Kind.GRUNT: 5.0, TideUnit.Kind.RAM: 6.5, TideUnit.Kind.RUNNER: 2.2,
	TideUnit.Kind.CRAB: 3.0, TideUnit.Kind.PELICAN: 4.5, TideUnit.Kind.PUFFER: 5.5,
	TideUnit.Kind.MUDSKIPPER: 2.6, TideUnit.Kind.WALRUS: 7.0,
}
const FX_SLOTS: int = 96

const SAND_3D: Array[Color] = [Color("#c58745"), Color("#e2b064"), Color("#f5d896")]
const ROCK_3D: Color = Color("#5d6370")
const BOULDER: Color = Color("#727887")
const SEABED: Color = Color("#123c63")
const DEEP_3D: Color = Color("#0d4f86")
const SHALLOW_3D: Color = Color("#2f9fcf")
## The sea far from the beach, filling the screen to its edges.
const OPEN_SEA: Color = Color("#0a3a6b")
const SEA_PLANE: float = 300.0

const WATER_SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
uniform sampler2D hmap : filter_nearest, repeat_disable;
uniform vec2 board_size;
uniform float level;
uniform float clock;
uniform float wave;
uniform vec3 deep : source_color;
uniform vec3 shallow : source_color;
uniform vec3 open_sea : source_color;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (sin(wp.x * 1.7 + clock * 1.3) + sin(wp.z * 2.3 + clock)) * 0.012 * wave;
}

void fragment() {
	vec2 cells = board_size + 2.0;
	vec2 p = (wp.xz + board_size * 0.5 + 1.0);
	ivec2 cell = ivec2(floor(p));
	ivec2 top = ivec2(cells) - 1;
	float hgt = texelFetch(hmap, clamp(cell, ivec2(0), top), 0).r * 4.0;
	float under = level + 0.5 - hgt;
	float k = clamp((under - 0.3) / 0.7, 0.0, 1.0);
	float shore = 9.0;
	for (int dy = -1; dy <= 1; dy++) {
		for (int dx = -1; dx <= 1; dx++) {
			ivec2 id = clamp(cell + ivec2(dx, dy), ivec2(0), top);
			if (texelFetch(hmap, id, 0).r * 4.0 > level + 0.02) {
				vec2 lo = vec2(id);
				vec2 d = max(max(lo - p, p - lo - 1.0), 0.0);
				shore = min(shore, length(d));
			}
		}
	}
	float lap = 0.03 * sin(clock * 2.0 + (p.x + p.y) * 3.0) * wave;
	float foam = 1.0 - smoothstep(0.05 + lap, 0.13 + lap, shore);
	foam = max(foam, (1.0 - smoothstep(0.02, 0.05, abs(shore - 0.28 - lap * 2.0))) * 0.25);
	// Open sea goes deep a tile out from the sand; flooded sand stays shallow.
	float far = hgt < 0.5 ? smoothstep(0.3, 0.95, shore) : 0.0;
	if (hgt < 0.5) k = max(k, smoothstep(0.05, 0.6, shore));
	vec3 col = mix(mix(shallow, deep, k), open_sea, far);
	col = mix(col, vec3(1.0), foam * 0.85);
	ALBEDO = col;
	ALPHA = max(max(mix(0.6, 0.97, k), far), foam);
}
"""

const WARN_SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 tint : source_color;
uniform float drift;

void fragment() {
	vec2 p = UV;
	float border = step(0.42, max(abs(p.x - 0.5), abs(p.y - 0.5)));
	float waves = 0.0;
	for (int i = 0; i < 2; i++) {
		float y = 0.38 + float(i) * 0.3 + sin((p.x * 1.5) * 6.2831 + drift) * 0.05;
		waves = max(waves, (1.0 - smoothstep(0.015, 0.035, abs(p.y - y))) * step(0.15, p.x) * step(p.x, 0.85));
	}
	ALBEDO = tint.rgb;
	ALPHA = max(border, waves * 0.85) * tint.a;
}
"""

var _container: SubViewportContainer
var _vp: SubViewport
var _world: Node3D
var _cam: Camera3D
var _overlay: Control
var _water: MeshInstance3D
var _water_mat: ShaderMaterial
var _warn_mat: ShaderMaterial
var _heights: PackedInt32Array
var _tokens: Array[Dictionary] = []
var _beach: BeachFx
## Ram units pulled into their shells, with how long they stay in.
var _tuck: Dictionary = {}
## Units swept away, bobbing off in a rubber ring: {"t", "pos", "dir"}.
var _floats: Dictionary = {}
var _fx: Array[MeshInstance3D] = []
var _fx_used: int = 0
var _ppu: float = 60.0
var _meshes: Dictionary = {}


func _ready() -> void:
	_container = SubViewportContainer.new()
	_container.stretch = false
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_container)
	_vp = SubViewport.new()
	_vp.transparent_bg = false
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.own_world_3d = true
	_container.add_child(_vp)
	_world = Node3D.new()
	_vp.add_child(_world)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_make_meshes()
	_build_lights()
	_beach = BeachFx.new()
	_world.add_child(_beach)
	piled.connect(_on_piled)
	_build_board()
	_build_tokens()
	var b: TideBoard = view.board
	_beach.set_gull_path(Vector3(-b.w * 0.5 - 3.0, 2.4, b.h * 0.15), Vector3(b.w * 0.5 + 3.0, 2.4, -b.h * 0.35))
	for i: int in FX_SLOTS:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = _mark_mat(Color.WHITE)
		mi.visible = false
		_world.add_child(mi)
		_fx.append(mi)


# Placing the board on screen

func layout(area: Rect2) -> void:
	if area.size.x <= 1.0 or area.size.y <= 1.0:
		return
	var land: Rect2 = _land_rect()
	var pitch: float = deg_to_rad(PITCH)
	var wide: float = land.size.x + 0.5
	var tall: float = (land.size.y + 0.6) * sin(pitch) + (_top(ROCK_LEVEL) + UNIT_H + 0.4) * cos(pitch)
	_ppu = maxf(8.0, minf(area.size.x / wide, area.size.y / tall))
	var full: Vector2 = size if size.y > 1.0 else area.end
	if full.y <= 1.0:
		return
	_vp.size = Vector2i(maxi(1, int(full.x)), maxi(1, int(full.y)))
	_cam.size = full.y / _ppu
	# The camera looks at the middle of the sand; slide it so that point lands in the
	# middle of the area rather than the middle of the screen.
	var aim: Vector3 = _world_pos(land.get_center() - Vector2(0.5, 0.5)) + Vector3(0.0, _top(1.5), 0.0)
	_cam.position = aim + _cam.basis.z * 30.0
	var shift: Vector2 = (area.get_center() - _cam.unproject_position(aim)) / _ppu
	_cam.position += _cam.basis.y * shift.y - _cam.basis.x * shift.x
	_overlay.queue_redraw()


## The tiles that start above the sea, in tile units. Generated beaches have a ring of sea
## round the sand, and the open sea already fills the screen, so the camera frames the sand.
func _land_rect() -> Rect2:
	var b: TideBoard = view.board
	var r: Rect2 = Rect2()
	var first: bool = true
	for y: int in b.h:
		for x: int in b.w:
			var c: Vector2i = Vector2i(x, y)
			if b.height_at(c) <= 0 and b.unit_at(c) == null:
				continue
			var t: Rect2 = Rect2(Vector2(c), Vector2.ONE)
			r = t if first else r.merge(t)
			first = false
	return r if not first else Rect2(Vector2.ZERO, Vector2(b.w, b.h))


func cell_rect(c: Vector2i) -> Rect2:
	var y: float = _top(_level(c))
	var p: Vector3 = _world_pos(Vector2(c))
	var r: Rect2 = Rect2(_cam.unproject_position(p + Vector3(-0.5, y, -0.5)), Vector2.ZERO)
	for corner: Vector3 in [Vector3(0.5, y, -0.5), Vector3(-0.5, y, 0.5), Vector3(0.5, y, 0.5)]:
		r = r.expand(_cam.unproject_position(p + corner))
	return r


func cell_at(pos: Vector2) -> Vector2i:
	var from: Vector3 = _cam.project_ray_origin(pos)
	var dir: Vector3 = _cam.project_ray_normal(pos)
	if absf(dir.y) < 0.001:
		return Vector2i(-1, -1)
	# Units stand up off their tiles, so a tap on a unit's body picks that unit first.
	var best: float = INF
	var hit: Vector2i = Vector2i(-1, -1)
	for u: TideUnit in view.board.units:
		if not u.alive:
			continue
		var mid: float = _top(_level(u.cell)) + UNIT_H * 0.5
		var t: float = (mid - from.y) / dir.y
		var q: Vector3 = from + dir * t
		var c: Vector3 = _world_pos(Vector2(u.cell))
		if Vector2(q.x - c.x, q.z - c.z).length() < 0.42 and t < best:
			best = t
			hit = u.cell
	if hit.x >= 0:
		return hit
	for lvl: float in [ROCK_LEVEL, 3.0, 2.0, 1.0, 0.0]:
		var t: float = (_top(lvl) - from.y) / dir.y
		var q: Vector3 = from + dir * t
		var c: Vector2i = _cell_of(q)
		if lvl == 0.0 or (view.board.in_bounds(c) and _level(c) == lvl):
			return c
	return Vector2i(-1, -1)


func board_center() -> Vector2:
	return _cam.unproject_position(Vector3(0.0, _top(1.0), 0.0))


# Each frame

func advance(delta: float) -> void:
	super(delta)
	if _shown_heights() != _heights:
		_build_tiles()
	var lvl: float = lerpf(float(_tide_from), float(view.board.tide()), _tide_k())
	_water.position.y = _top(lvl) + 0.06
	_water_mat.set_shader_parameter("level", lvl)
	var still: bool = Save.reduce_motion()
	_water_mat.set_shader_parameter("wave", 0.0 if still else 1.0)
	_water_mat.set_shader_parameter("clock", 0.0 if still else _clock)
	_warn_mat.set_shader_parameter("drift", 0.0 if still else _clock * 2.0)
	_sync_tokens(delta)
	for p: Dictionary in _splashes:
		if float(p["t"]) >= 0.0 and not p.has("thrown"):
			p["thrown"] = true
			var at: Vector3 = _world_pos(p["pos"])
			at.y = _water.position.y
			_beach.splash(at, still)
	_beach.advance(delta, still)
	_fx_used = 0
	_draw_marks()
	for i: int in range(_fx_used, FX_SLOTS):
		_fx[i].visible = false
	_overlay.queue_redraw()


func _sync_tokens(delta: float) -> void:
	var units: Array[TideUnit] = view.board.units
	var still: bool = Save.reduce_motion()
	var over: bool = view.phase() == TideView.Phase.OVER
	var winner: int = -1
	if view.board.state == TideBoard.State.WON:
		winner = TideUnit.PLAYER
	elif view.board.state == TideBoard.State.LOST:
		winner = TideUnit.ENEMY
	for i: int in mini(units.size(), _tokens.size()):
		var u: TideUnit = units[i]
		var tok: Dictionary = _tokens[i]
		var root: Node3D = tok["root"]
		var model: Node3D = tok["model"]
		var head: Node3D = tok["head"]
		var limbs: Node3D = tok["limbs"]
		var ring: Node3D = tok["ring"]
		var shadow: Node3D = tok["shadow"]
		var pose: Dictionary = unit_pose(u, i + 1)
		var s: Dictionary = _slide_of(u)
		var fade: Dictionary = _fade_of(u)
		var act: String = str(s.get("act", "")) if not s.is_empty() and float(s["t"]) >= 0.0 else ""
		var float_t: float = -1.0
		if not fade.is_empty() and not _floats.has(u):
			var out: Vector2 = Vector2(fade["pos"]) - Vector2(view.board.w - 1, view.board.h - 1) * 0.5
			_floats[u] = {"t": 0.0, "pos": fade["pos"], "dir": out.normalized() if out.length() > 0.01 else Vector2.DOWN}
		if _floats.has(u):
			var fl: Dictionary = _floats[u]
			fl["t"] = float(fl["t"]) + delta
			if fade.is_empty() and not u.alive and not still:
				float_t = float(fl["t"]) - FADE_TIME
				if float_t > FLOAT_TIME:
					float_t = -1.0
		var shown: bool = bool(pose["show"]) or float_t >= 0.0
		root.visible = shown
		if not shown:
			continue
		var p: Vector2 = pose["pos"]
		var at: Vector3 = _world_pos(p)
		at.x += float(pose["shake"])
		at.y = _top(_level(Vector2i(p.round()))) + float(pose["lift"])
		var alpha: float = float(pose["alpha"])
		var sq: Vector2 = pose["squash"]
		var yaw: float = 0.0
		var lean: float = 0.0
		var head_x: float = 0.0
		var head_y: float = 0.0
		var head_z: float = 0.0
		var head_off: Vector3 = Vector3.ZERO
		var tuck: float = 0.0
		# A Puffer swells as it bursts and stays a little flat while it rests.
		var puff: float = 0.82 if view.board.resting(u) else 1.0
		ring.visible = false
		shadow.visible = true
		if not fade.is_empty():
			# Going under: sink into the water instead of shrinking.
			var fk: float = clampf(float(fade["t"]) / FADE_TIME, 0.0, 1.0)
			at.y -= fk * 0.45
			alpha = 1.0 - fk * fk
			shadow.visible = false
		elif float_t >= 0.0:
			# Bobs back up in a rubber ring and drifts off the beach.
			var fl2: Dictionary = _floats[u]
			var drift: Vector2 = Vector2(fl2["pos"]) + Vector2(fl2["dir"]) * float_t * 0.7
			at = _world_pos(drift)
			at.y = _water.position.y - 0.12 + sin(float_t * 6.0) * 0.03
			alpha = clampf(float_t / 0.2, 0.0, 1.0) * clampf((FLOAT_TIME - float_t) / 0.5, 0.0, 1.0)
			ring.visible = true
			shadow.visible = false
			if not fl2.has("popped"):
				fl2["popped"] = true
				Sfx.play("pop")
			fl2["wake"] = float(fl2.get("wake", 0.0)) + delta
			if float(fl2["wake"]) > 0.12:
				fl2["wake"] = 0.0
				_beach.foam(Vector3(at.x, _water.position.y + 0.01, at.z))
			head_x = -0.25
			head_z = sin(float_t * 4.0) * 0.2
			tuck = 0.6
		if not s.is_empty():
			var pts: PackedVector2Array = s["pts"]
			var k: float = clampf(float(s["t"]) / float(s["dur"]), 0.0, 1.0)
			var seg: int = mini(int(k * (pts.size() - 1)), pts.size() - 2)
			var d: Vector2 = pts[seg + 1] - pts[seg]
			if (s["hop"] or act == "shoved") and not still and float(s["t"]) >= 0.0:
				var landed: int = int(k * (pts.size() - 1))
				if landed > int(s.get("landed", 0)):
					s["landed"] = landed
					var heading: Vector3 = Vector3(d.x, 0.0, d.y).normalized()
					_beach.dust(_unit_spot(pts[landed]), heading, 3 if s["hop"] else 5)
					Sfx.play("scuff", randf_range(0.9, 1.2))
			if act == "shove" or act == "slam":
				d = pts[1] - pts[0]
				# A Walrus throws its whole weight into it, belly first.
				lean = sin(k * PI) * (0.9 if act == "slam" else 0.45)
				yaw = atan2(d.x, d.y)
			elif act == "leap":
				# A Mudskipper shows off with a forward flip at the top of its leap.
				var ld: Vector2 = s["dir"]
				yaw = atan2(ld.x, ld.y)
				if not still:
					var fk: float = clampf((k - 0.15) / 0.7, 0.0, 1.0)
					lean = TAU * fk * fk * (3.0 - 2.0 * fk)
					at.y += (1.0 - cos(lean)) * 0.12
			elif act == "shoved":
				var dir: Vector2 = s["dir"]
				yaw = atan2(-dir.x, -dir.y)
				lean = -0.25 * sin(k * PI)
				if u.kind == TideUnit.Kind.RAM:
					_tuck[u] = TUCK_HOLD
			elif act == "pull":
				# The Crab faces its catch and scuttles backward.
				var pd: Vector2 = s["dir"]
				yaw = atan2(pd.x, pd.y)
				lean = -0.2 * sin(k * PI)
			elif act == "pulled":
				var gd: Vector2 = s["dir"]
				yaw = atan2(-gd.x, -gd.y)
				lean = 0.25 * sin(k * PI)
			elif act == "pile":
				var sd: Vector2 = s["dir"]
				yaw = atan2(sd.x, sd.y)
				lean = sin(k * PI) * 0.6
			elif act == "burst":
				puff = 1.0 + 0.6 * sin(k * PI)
			elif s["hop"] and d.length() > 0.01:
				yaw = atan2(d.x, d.y)
				# The turtle plods low; the sandpiper skitters with quick, small hops.
				if u.kind == TideUnit.Kind.RAM:
					at.y -= float(pose["lift"]) * 0.6
				elif u.kind == TideUnit.Kind.RUNNER:
					at.y -= float(pose["lift"]) * 0.4
		if _tuck.has(u):
			var left: float = float(_tuck[u])
			tuck = clampf(left / 0.12, 0.0, 1.0)
			if act != "shoved":
				left -= delta
				if left <= 0.0:
					_tuck.erase(u)
				else:
					_tuck[u] = left
		var idle: bool = s.is_empty() and fade.is_empty() and u.alive and not over
		if idle and not still:
			var cyc: float = fmod(_clock + i * 1.37, FIDGET_EVERY[u.kind])
			var fk2: float = clampf(cyc / 0.9, 0.0, 1.0)
			var bump: float = sin(fk2 * PI) if cyc < 0.9 else 0.0
			match u.kind:
				TideUnit.Kind.GRUNT:
					head_z = sin(fk2 * TAU) * 0.3 * (1.0 if cyc < 0.9 else 0.0)
				TideUnit.Kind.RAM:
					head_off = Vector3(0, 0.04, 0.06) * bump
					head_x = -0.35 * bump
				_:
					head_x = 0.5 * sin(clampf(cyc / 0.3, 0.0, 1.0) * PI) if cyc < 0.3 else 0.0
		if u == view.selected() and view.is_idle():
			head_x = -0.35
		if over and u.alive:
			if u.side == winner:
				head_x = -0.4
				if not still:
					at.y += absf(sin(_clock * 7.0 + i)) * 0.12
			else:
				head_x = 0.5
				lean = 0.18
				sq = Vector2(1.04, 0.92)
		head_y = float(pose["shake"]) * 8.0
		if not still:
			tok["yaw"] = lerp_angle(float(tok["yaw"]), yaw, clampf(delta * 14.0, 0.0, 1.0))
		else:
			tok["yaw"] = yaw
		root.position = at
		model.scale = Vector3(sq.x, sq.y, sq.x) * CHAR_SCALE
		model.rotation = Vector3(lean, float(tok["yaw"]), 0.0)
		var head_at: Vector3 = Critters.HEAD_AT[u.kind]
		if u.kind == TideUnit.Kind.RAM:
			head_off += Vector3(0, -0.08, -0.26) * tuck
			limbs.scale = Vector3.ONE * lerpf(1.0, 0.35, tuck)
			limbs.position = Vector3(0, 0.22, 0) * tuck
			head.scale = Vector3.ONE * lerpf(1.0, 0.6, tuck)
		if u.kind == TideUnit.Kind.PUFFER:
			head.scale = Vector3.ONE * puff
		head.position = head_at + head_off
		head.rotation = Vector3(head_x, head_y, head_z)
		Critters.tint(tok["mat"], alpha, 0.7 if pose["dim"] else 1.0)


func _on_piled(c: Vector2i) -> void:
	if Save.reduce_motion():
		return
	var at: Vector3 = _unit_spot(Vector2(c))
	for dir: Vector2i in TideBoard.DIRS:
		_beach.dust(at, Vector3(dir.x, 0, dir.y), 2)


func reset_poses() -> void:
	super()
	_tuck.clear()
	_floats.clear()
	_beach.clear()


## Highlights, arrows and splashes, rebuilt every frame from a pool of meshes.
func _draw_marks() -> void:
	var b: TideBoard = view.board
	if b.state == TideBoard.State.PLAYING:
		for y: int in b.h:
			for x: int in b.w:
				var c: Vector2i = Vector2i(x, y)
				if b.floods_next(c):
					_mark_tile(c, 0.92, Color.WHITE, _warn_mat)
	var idle: bool = view.is_idle()
	var ins: TideUnit = view.inspected()
	if idle and ins != null and ins.alive:
		for c: Vector2i in view.inspect_reach():
			_mark_tile(c, 0.76, Color(TideView.ENEMY_MARK, 0.3))
		_ring(_unit_spot(Vector2(ins.cell)), 0.47, 0.05, TideView.ENEMY_MARK)
	var sel: TideUnit = view.selected()
	if idle and sel != null:
		for c: Vector2i in view.reach():
			_mark_tile(c, 0.88, Color(1, 1, 1, 0.22 + 0.12 * _pulse(2.4)))
			if view.leaps().has(c):
				_ring(_unit_spot(Vector2(c)) + Vector3(0, 0.02, 0), 0.16, 0.04, Color(1, 1, 1, 0.9))
			else:
				_put(_meshes["dot"], _unit_spot(Vector2(c)) + Vector3(0, 0.02, 0), Vector3.ONE, Color(1, 1, 1, 0.85))
		_ring(_unit_spot(Vector2(sel.cell)), 0.47, 0.06, Color.WHITE)
		for t: Dictionary in view.targets():
			_mark_target(t, sel)
			for m: Dictionary in t["line"]:
				_mark_target(m, sel)
		for t: TideUnit in view.pulls():
			_mark_pull(t, sel)
		for c: Vector2i in view.piles():
			_mark_tile(c, 0.86, Color(TideView.PILE_COL, 0.3 + 0.12 * _pulse(2.4)))
			var up: Vector3 = _unit_spot(Vector2(c)) + Vector3(0, 0.2 + 0.05 * _pulse(4.0), 0)
			_put(_meshes["cone"], up, Vector3(0.26, 0.22, 0.26), TideView.PILE_COL)
	for u: TideUnit in b.units:
		if u.alive and u.kind == TideUnit.Kind.PELICAN:
			var base: Vector3 = _unit_spot(Vector2(u.cell)) + Vector3(0, 0.04, 0.38)
			for i: int in u.piles:
				_put(_meshes["ball"], base + Vector3((i - 1) * 0.13, 0, 0), Vector3.ONE * 0.045, TideView.SAND[2])
	if view.pointer_on():
		_mark_pointer()
	for p: Dictionary in _splashes:
		_mark_splash(p)
	if view.phase() == TideView.Phase.OVER and b.state == TideBoard.State.LOST:
		var a: float = 0.5 + 0.5 * _pulse(3.0)
		if b.alive_count(TideUnit.PLAYER) == 0:
			if view.last_loss().has("pos"):
				_ring(_unit_spot(Vector2(view.last_loss()["pos"])), 0.5, 0.07, Color(Ui.BAD, a))
		else:
			for u: TideUnit in b.side_units(TideUnit.ENEMY):
				_ring(_unit_spot(Vector2(u.cell)), 0.5, 0.06, Color(Ui.GOLD, a))


func _mark_target(t: Dictionary, sel: TideUnit) -> void:
	var target: TideUnit = t["unit"]
	var path: Array[Vector2i] = t["path"]
	var col: Color = Ui.BAD if t["drowned"] else Ui.GOLD
	_ring(_unit_spot(Vector2(target.cell)), 0.46 + 0.03 * _pulse(4.0), 0.06, col)
	if path.is_empty():
		return
	var dir: Vector2 = Vector2(target.cell - sel.cell).normalized()
	var last: Vector2i = path[path.size() - 1]
	var land: Vector2 = Vector2(last)
	if not view.board.in_bounds(last):
		land -= dir * 0.45
	var y: float = maxf(_top(_level(target.cell)), _top(_level(last))) + 0.08
	var a: Vector3 = _world_pos(Vector2(target.cell) + dir * 0.48)
	var e: Vector3 = _world_pos(land - dir * 0.2)
	a.y = y
	e.y = y
	var mid: Vector3 = (a + e) * 0.5
	var length: float = maxf(0.05, a.distance_to(e))
	var yaw: float = atan2(dir.x, dir.y)
	_put(_meshes["bar"], mid, Vector3(0.1, 0.04, length), col, Vector3(0, yaw, 0))
	_put(_meshes["head"], _world_pos(land) + Vector3(0, y, 0) - Vector3(dir.x, 0, dir.y) * 0.12, Vector3(0.24, 0.04, 0.24), col, Vector3(0, yaw, 0))
	if t["drowned"]:
		_ring(_world_pos(land) + Vector3(0, y, 0), 0.2, 0.035, col)


## A unit the selected Crab can pull: a ring, and an arrow back toward the Crab.
func _mark_pull(t: TideUnit, sel: TideUnit) -> void:
	var col: Color = TideView.PULL_COL
	_ring(_unit_spot(Vector2(t.cell)), 0.46 + 0.03 * _pulse(4.0), 0.06, col)
	var dir: Vector2 = Vector2(sel.cell - t.cell)
	var y: float = maxf(_top(_level(t.cell)), _top(_level(sel.cell))) + 0.08
	var a: Vector3 = _world_pos(Vector2(t.cell) + dir * 0.25)
	var e: Vector3 = _world_pos(Vector2(t.cell) + dir * 0.6)
	a.y = y
	e.y = y
	var yaw: float = atan2(dir.x, dir.y)
	_put(_meshes["bar"], (a + e) * 0.5, Vector3(0.09, 0.04, a.distance_to(e)), col, Vector3(0, yaw, 0))
	_put(_meshes["head"], _world_pos(Vector2(t.cell) + dir * 0.72) + Vector3(0, y, 0), Vector3(0.22, 0.04, 0.22), col, Vector3(0, yaw, 0))


## Level 1 only: a bobbing marker on the next useful tap, until the first shove.
func _mark_pointer() -> void:
	if not view.is_idle():
		return
	var at: Vector2i = Vector2i(-1, -1)
	var sel: TideUnit = view.selected()
	if sel == null:
		for u: TideUnit in view.board.side_units(TideUnit.PLAYER):
			if not view.is_finished(u):
				at = u.cell
				break
	elif not view.targets().is_empty():
		at = (view.targets()[0]["unit"] as TideUnit).cell
	elif not view.reach().is_empty():
		var best: float = INF
		for c: Vector2i in view.reach():
			for e: TideUnit in view.board.side_units(TideUnit.ENEMY):
				var d: float = Vector2(c - e.cell).length()
				if d < best:
					best = d
					at = c
	if at.x < 0:
		return
	var p: Vector3 = _unit_spot(Vector2(at))
	_ring(p, 0.5 + 0.06 * _pulse(5.0), 0.05, Color(Ui.GOLD, 0.9))
	var bob: float = _pulse(5.0) * 0.12
	_put(_meshes["cone"], p + Vector3(0, UNIT_H + 0.45 + bob, 0), Vector3(0.36, 0.3, 0.36), Ui.GOLD, Vector3(180, 0, 0))


func _mark_splash(p: Dictionary) -> void:
	var t: float = float(p["t"])
	if t < 0.0:
		return
	var k: float = clampf(t / SPLASH_TIME, 0.0, 1.0)
	var c: Vector3 = _world_pos(p["pos"])
	c.y = _top(float(view.board.tide())) + 0.1
	_ring(c, 0.2 + 0.6 * k, 0.06 * (1.0 - k) + 0.01, Color(1, 1, 1, 1.0 - k))
	_ring(c, 0.1 + 0.35 * k, 0.04 * (1.0 - k) + 0.01, Color(TideView.WARN, 1.0 - k))


func _draw_overlay() -> void:
	if view.banner_time() >= TideView.BANNER_TIME:
		return
	var k: float = view.banner_time() / TideView.BANNER_TIME
	var a: float = clampf(minf(k * 6.0, (1.0 - k) * 4.0), 0.0, 1.0)
	var fd: Font = Ui.display_font()
	var w: float = fd.get_string_size(view.banner(), HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.FONT_TITLE).x + Ui.S4 * 2.0
	var c: Vector2 = board_center()
	var r: Rect2 = Rect2(c - Vector2(w * 0.5, 60), Vector2(w, 120))
	_overlay.draw_style_box(Ui.box(Color(TideView.SEA_DEEP, 0.9 * a), 60), r)
	_overlay.draw_string(fd, Vector2(r.position.x + Ui.S4, c.y + 20), view.banner(), HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.FONT_TITLE, Color(TideView.WARN, a))


# Pool helpers

func _put(mesh: Mesh, at: Vector3, scl: Vector3, col: Color, rot_deg: Vector3 = Vector3.ZERO, mat: Material = null) -> void:
	if _fx_used >= FX_SLOTS:
		return
	var mi: MeshInstance3D = _fx[_fx_used]
	_fx_used += 1
	mi.mesh = mesh
	mi.position = at
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	if mat != null:
		mi.material_override = mat
	else:
		if not (mi.material_override is StandardMaterial3D):
			mi.material_override = _mark_mat(col)
		(mi.material_override as StandardMaterial3D).albedo_color = col
	mi.visible = true


func _ring(at: Vector3, radius: float, width: float, col: Color) -> void:
	_put(_meshes["ring"], at + Vector3(0, 0.03, 0), Vector3(radius, width * 3.0, radius), col)


func _mark_tile(c: Vector2i, inset: float, col: Color, mat: Material = null) -> void:
	var p: Vector3 = _world_pos(Vector2(c))
	p.y = _top(_level(c)) + 0.012
	_put(_meshes["quad"], p, Vector3(inset, 1.0, inset), col, Vector3.ZERO, mat)


# Building the scene

func _make_meshes() -> void:
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2.ONE
	_meshes["quad"] = quad
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.95
	ring.outer_radius = 1.05
	ring.rings = 32
	ring.ring_segments = 6
	_meshes["ring"] = ring
	var dot: CylinderMesh = CylinderMesh.new()
	dot.top_radius = 0.08
	dot.bottom_radius = 0.08
	dot.height = 0.01
	dot.radial_segments = 16
	_meshes["dot"] = dot
	var bar: BoxMesh = BoxMesh.new()
	_meshes["bar"] = bar
	var head: CylinderMesh = CylinderMesh.new()
	head.top_radius = 0.0
	head.bottom_radius = 1.0
	head.height = 1.0
	head.radial_segments = 3
	_meshes["head"] = head
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 12
	_meshes["cone"] = cone
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 8
	ball.rings = 4
	_meshes["ball"] = ball


func _build_lights() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = OPEN_SEA
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b8d4ff")
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	_world.add_child(we)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -35, 0)
	sun.light_energy = 0.75
	sun.light_color = Color("#fff4e0")
	sun.shadow_enabled = false
	_world.add_child(sun)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.rotation_degrees = Vector3(-PITCH, 0, 0)
	_cam.position = Vector3(0, _top(1.5), 0) + _cam.basis.z * 30.0
	_cam.near = 0.5
	_cam.far = 400.0
	_world.add_child(_cam)


func _build_board() -> void:
	var b: TideBoard = view.board
	var size2: Vector2 = Vector2(b.w + 0.6, b.h + 0.6)
	var seabed: MeshInstance3D = MeshInstance3D.new()
	var bed: BoxMesh = BoxMesh.new()
	bed.size = Vector3(size2.x, 0.1, size2.y)
	seabed.mesh = bed
	seabed.material_override = _toon_mat(SEABED)
	seabed.position.y = BASE_H - 0.05
	_world.add_child(seabed)
	_build_tiles()
	var sh: Shader = Shader.new()
	sh.code = WATER_SHADER
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = sh
	_water_mat.set_shader_parameter("board_size", Vector2(b.w, b.h))
	_water_mat.set_shader_parameter("deep", DEEP_3D)
	_water_mat.set_shader_parameter("shallow", SHALLOW_3D)
	_water_mat.set_shader_parameter("open_sea", OPEN_SEA)
	_water_mat.set_shader_parameter("level", float(b.tide()))
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(SEA_PLANE, SEA_PLANE)
	plane.subdivide_width = 160
	plane.subdivide_depth = 160
	_water = MeshInstance3D.new()
	_water.mesh = plane
	_water.material_override = _water_mat
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.position.y = _top(float(b.tide())) + 0.06
	_world.add_child(_water)
	_set_hmap()
	var wsh: Shader = Shader.new()
	wsh.code = WARN_SHADER
	_warn_mat = ShaderMaterial.new()
	_warn_mat.shader = wsh
	_warn_mat.set_shader_parameter("tint", TideView.WARN)
	_warn_mat.render_priority = 2


## Sand and rock blocks: one multimesh for the blocks, one for their lighter tops, one for
## the boulders on rocks. Rebuilt only when heights change.
func _build_tiles() -> void:
	for n: Node in _world.get_children():
		if n.has_meta("tiles"):
			n.queue_free()
	var b: TideBoard = view.board
	_heights = _shown_heights()
	var blocks: Array[Transform3D] = []
	var block_cols: Array[Color] = []
	var tops: Array[Transform3D] = []
	var top_cols: Array[Color] = []
	var stones: Array[Transform3D] = []
	for y: int in b.h:
		for x: int in b.w:
			var c: Vector2i = Vector2i(x, y)
			var lvl: float = _level(c)
			if lvl <= 0.0:
				continue
			var t: float = _top(lvl)
			var p: Vector3 = _world_pos(Vector2(c))
			blocks.append(Transform3D(Basis.from_scale(Vector3(1.0, t, 1.0)), p + Vector3(0, t * 0.5, 0)))
			var rock: bool = lvl == ROCK_LEVEL
			var col: Color = ROCK_3D if rock else SAND_3D[clampi(int(lvl), 1, 3) - 1]
			block_cols.append(col.darkened(0.18))
			tops.append(Transform3D(Basis.from_scale(Vector3(0.9, 1.0, 0.9)), p + Vector3(0, t + 0.003, 0)))
			top_cols.append(col)
			if rock:
				stones.append(Transform3D(Basis.from_scale(Vector3(0.3, 0.2, 0.28)), p + Vector3(-0.12, t + 0.04, 0.05)))
				stones.append(Transform3D(Basis.from_scale(Vector3(0.2, 0.15, 0.2)), p + Vector3(0.18, t + 0.02, -0.12)))
	var cube: BoxMesh = BoxMesh.new()
	cube.size = Vector3.ONE
	_add_multimesh(cube, blocks, block_cols)
	_add_multimesh(_meshes["quad"], tops, top_cols)
	var stone_cols: Array[Color] = []
	stone_cols.resize(stones.size())
	stone_cols.fill(BOULDER)
	_add_multimesh(_meshes["ball"], stones, stone_cols)
	if _water_mat != null:
		_set_hmap()
	if _beach != null:
		_beach.place_shells(b, _unit_spot, view.level * 7919 + 1)


func _add_multimesh(mesh: Mesh, xforms: Array[Transform3D], cols: Array[Color]) -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, cols[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m: StandardMaterial3D = _toon_mat(Color.WHITE)
	m.vertex_color_use_as_albedo = true
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.set_meta("tiles", true)
	_world.add_child(mmi)


## One pixel per tile, plus a ring of open sea, so the water knows how deep it is.
func _set_hmap() -> void:
	var b: TideBoard = view.board
	var img: Image = Image.create(b.w + 2, b.h + 2, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK)
	for y: int in b.h:
		for x: int in b.w:
			img.set_pixel(x + 1, y + 1, Color(_level(Vector2i(x, y)) / 4.0, 0, 0))
	_water_mat.set_shader_parameter("hmap", ImageTexture.create_from_image(img))


func _build_tokens() -> void:
	var striped: bool = Save.patterns()
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 0.3
	disc.bottom_radius = 0.3
	disc.height = 0.005
	disc.radial_segments = 20
	var shadow_mat: StandardMaterial3D = _flat_mat(Color(0, 0, 0, 0.22))
	var tube: TorusMesh = TorusMesh.new()
	tube.inner_radius = 0.24
	tube.outer_radius = 0.4
	tube.rings = 16
	tube.ring_segments = 8
	var ring_mat: StandardMaterial3D = _toon_mat(Color("#ff5d5d"))
	for u: TideUnit in view.board.units:
		var root: Node3D = Node3D.new()
		var shadow: MeshInstance3D = MeshInstance3D.new()
		shadow.mesh = disc
		shadow.material_override = shadow_mat
		shadow.position.y = 0.006
		shadow.rotation.x = -FACE_TILT
		root.add_child(shadow)
		root.rotation.x = FACE_TILT
		var mat: StandardMaterial3D = Critters.skin()
		var model: Node3D = Critters.build(u.kind, u.side, striped and u.side == TideUnit.ENEMY, mat)
		root.add_child(model)
		var ring: MeshInstance3D = MeshInstance3D.new()
		ring.mesh = tube
		ring.material_override = ring_mat
		ring.position.y = 0.2
		ring.visible = false
		root.add_child(ring)
		_world.add_child(root)
		_tokens.append({
			"root": root, "model": model, "head": model.get_node("Head"), "limbs": model.get_node("Limbs"),
			"ring": ring, "shadow": shadow, "mat": mat, "yaw": 0.0,
		})


func _toon_mat(col: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	return m


## Marks draw after the water, so the sea never tints an arrow or a ring.
func _mark_mat(col: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = _flat_mat(col)
	m.render_priority = 2
	return m


func _flat_mat(col: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# Board space

## Sand level of a tile as a number: 0 to 3, or ROCK_LEVEL. Off the board is open sea.
func _level(c: Vector2i) -> float:
	var h: int = shown_height(c)
	if h == TideBoard.ROCK:
		return ROCK_LEVEL
	return float(maxi(h, 0))


func _top(lvl: float) -> float:
	return BASE_H + lvl * LEVEL_H


func _world_pos(p: Vector2) -> Vector3:
	var b: TideBoard = view.board
	return Vector3(p.x - b.w * 0.5 + 0.5, 0.0, p.y - b.h * 0.5 + 0.5)


func _cell_of(q: Vector3) -> Vector2i:
	var b: TideBoard = view.board
	return Vector2i(floori(q.x + b.w * 0.5), floori(q.z + b.h * 0.5))


## Tile heights as drawn this frame, with any pile of sand still on its way left out.
func _shown_heights() -> PackedInt32Array:
	var out: PackedInt32Array = view.board.heights.duplicate()
	for p: Dictionary in _piling:
		if float(p["t"]) < 0.0:
			var c: Vector2i = p["cell"]
			out[c.y * view.board.w + c.x] -= 1
	return out


func _unit_spot(p: Vector2) -> Vector3:
	var at: Vector3 = _world_pos(p)
	at.y = _top(_level(Vector2i(p.round())))
	return at
