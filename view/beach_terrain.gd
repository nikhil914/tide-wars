class_name BeachTerrain
extends Node3D
## The sculpted beach: one heightfield mesh with rounded terrace edges, a sea floor that
## falls away from the sand, and boulders on rock tiles. The sea is drawn by the terrain
## shader itself: anything below the water line takes the colour of the water above it,
## so the shoreline and its foam follow the real shape of the sand.

## How far the sand sits in from each tile edge before it rounds over.
const INSET: float = 0.05
const BEVEL: float = 0.11
## Fall per tile of a sand edge: steep between terraces, gentle down into the sea.
const CLIFF: float = 4.5
const SHORE: float = 1.5
const FLOOR_DROP: float = 0.3
const FLOOR_SLOPE: float = 0.5
const FLOOR_MIN: float = -1.6
## Open sea drawn round the board, in tiles.
const BORDER: int = 4
## Sample spots across one tile: close together near the edges, where the bevels are.
const TILE_STEPS: Array[float] = [0.0, 0.02, 0.04, 0.06, 0.09, 0.14, 0.3, 0.5, 0.7, 0.86, 0.91, 0.94, 0.96, 0.98]
const SEA_STEPS: Array[float] = [0.0, 0.25, 0.5, 0.75]
## Distance to the sand is worked out on a coarse grid of this many points per tile.
const DIST_RES: int = 4

const SAND: Array[Color] = [Color("#d39a58"), Color("#dfb06b"), Color("#ebc787"), Color("#f6dea6")]
const SAND_SIDE: Color = Color("#c08048")
const STONE_A: Color = Color("#7d8492")
const STONE_B: Color = Color("#5c6371")

const SHADER: String = """
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
uniform float level;
uniform float clock;
uniform float wave;
uniform vec2 board_size;
uniform vec3 shallow : source_color;
uniform vec3 mid : source_color;
uniform vec3 deep : source_color;
uniform vec3 abyss : source_color;
varying vec3 wp;
varying vec3 wn;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float noise(vec2 p) {
	p = mod(p, 256.0);
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float grain = hash(floor(wp.xz * 55.0)) * 0.06 + noise(wp.xz * 6.0) * 0.05;
	vec3 sand = COLOR.rgb * (1.0 - grain);
	// Faint seams between tiles on flat sand, so squares can still be counted.
	vec2 f = fract(wp.xz + board_size * 0.5);
	float e = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	vec2 inside = step(vec2(0.0), wp.xz + board_size * 0.5) * step(wp.xz + board_size * 0.5, board_size);
	float seam = (1.0 - smoothstep(0.012, 0.03, e)) * smoothstep(0.96, 0.995, wn.y) * inside.x * inside.y;
	sand *= 1.0 - seam * 0.09;
	float n = noise(wp.xz * 2.5 + vec2(clock * 0.3, clock * 0.2));
	float depth = level - wp.y;
	float swell = noise(wp.xz * 1.3 + vec2(clock * 0.15, -clock * 0.1)) - 0.5;
	vec3 water = mix(shallow, mid, smoothstep(0.0, 0.3, depth));
	water = mix(water, deep, smoothstep(0.3, 0.8, depth));
	water = mix(water, abyss, smoothstep(0.9, 1.5, depth));
	water += vec3(0.03, 0.05, 0.06) * swell * smoothstep(0.2, 0.6, depth);
	float clear = 1.0 - smoothstep(0.0, 0.35, depth);
	bool under = depth > 0.0;
	vec3 col = under ? mix(water, sand * vec3(0.62, 0.95, 0.92), clear * 0.45) : sand;
	float lap = 0.012 * sin(clock * 1.5 + n * 6.0) * wave;
	float foam = 1.0 - smoothstep(0.0, 0.022, abs(depth - lap));
	// A second line of foam just off the shore, at a depth no flooded tile top sits at.
	float ring = (1.0 - smoothstep(0.0, 0.01, abs(depth - 0.16 - lap * 2.0))) * 0.5;
	float wet = smoothstep(-0.08, -0.005, depth) * step(depth, 0.0);
	col = mix(col, col * 0.8, wet);
	col = mix(col, vec3(1.0), clamp(foam + ring * step(0.0, depth), 0.0, 1.0) * (0.75 + 0.25 * n));
	ALBEDO = under ? vec3(0.0) : col;
	EMISSION = under ? col : vec3(0.0);
	ROUGHNESS = 0.95;
}
"""

static var _stones: Array[Mesh] = []

var material: ShaderMaterial
var _w: int = 0
var _h: int = 0
## Height of each tile's flat top, or NAN for sea.
var _tops: PackedFloat32Array
var _rock: PackedByteArray
var _dist: PackedFloat32Array
var _dw: int = 0
var _dh: int = 0
## The beach grid: sample spots along each axis in tiles, and per point its height,
## position, normal and colour, kept so a pile of sand only reworks the tiles round it.
var _xs: PackedFloat32Array
var _zs: PackedFloat32Array
var _hs: PackedFloat32Array
var _verts: PackedVector3Array
var _norms: PackedVector3Array
var _cols: PackedColorArray
var _idx: PackedInt32Array
var _mesh: MeshInstance3D
var _floor: MeshInstance3D
var _boulders: Array[Node3D] = []


func _init() -> void:
	var sh: Shader = Shader.new()
	sh.code = SHADER
	material = ShaderMaterial.new()
	material.shader = sh
	material.set_shader_parameter("shallow", Color("#52c8d8"))
	material.set_shader_parameter("mid", Color("#22a3d3"))
	material.set_shader_parameter("deep", Color("#0b5799"))
	material.set_shader_parameter("abyss", Color("#08356b"))
	material.set_shader_parameter("wave", 1.0)
	_mesh = MeshInstance3D.new()
	_mesh.material_override = material
	add_child(_mesh)
	_floor = MeshInstance3D.new()
	var fp: PlaneMesh = PlaneMesh.new()
	fp.size = Vector2(300, 300)
	_floor.mesh = fp
	_floor.position.y = FLOOR_MIN - 0.02
	_floor.material_override = material
	_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_floor)


func set_water(y: float, clock: float, wave: float) -> void:
	material.set_shader_parameter("level", y)
	material.set_shader_parameter("clock", clock)
	material.set_shader_parameter("wave", wave)


## Rebuilds the beach. tops holds each tile's sand height (NAN for sea), row by row;
## rock marks the tiles with boulders on them. When only a few tiles changed since the
## last build, as after a pile of sand, only the mesh around them is worked out again.
func build(w: int, h: int, tops: PackedFloat32Array, rock: PackedByteArray, seed_value: int) -> void:
	var changed: Array[Vector2i] = []
	var shore_moved: bool = false
	var same: bool = w == _w and h == _h and tops.size() == _tops.size()
	if same:
		for i: int in tops.size():
			var a: float = tops[i]
			var b: float = _tops[i]
			if is_nan(a) != is_nan(b):
				shore_moved = true
			if is_nan(a) != is_nan(b) or (not is_nan(a) and a != b) or rock[i] != _rock[i]:
				changed.append(Vector2i(i % w, i / w))
	_w = w
	_h = h
	_tops = tops
	_rock = rock
	material.set_shader_parameter("board_size", Vector2(w, h))
	if not same or _xs.is_empty():
		_build_distance()
		_start_mesh()
		_fill(Rect2i(Vector2i(-BORDER, -BORDER), Vector2i(w, h) + Vector2i(BORDER, BORDER) * 2))
	elif not changed.is_empty():
		if shore_moved:
			_build_distance()
		var r: Rect2i = Rect2i(changed[0], Vector2i.ONE)
		for c: Vector2i in changed:
			r = r.expand(c).expand(c + Vector2i.ONE)
		# The sea floor round new sand reaches further than a sand edge does.
		r = r.grow(BORDER + 1 if shore_moved else 2)
		_fill(r)
	_mesh.mesh = _commit()
	_place_boulders(seed_value)


## Sand height under a point given in tiles from the board's top left corner.
func height(p: Vector2) -> float:
	var cc: Vector2i = Vector2i(floori(p.x), floori(p.y))
	var own: float = _top(cc)
	var f: Vector2 = p - Vector2(cc)
	if not is_nan(own) and f.x > 0.2 and f.x < 0.8 and f.y > 0.2 and f.y < 0.8:
		return own
	var best: float = _sea_floor(p)
	var steep: float = SHORE if is_nan(own) else CLIFF
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var n: Vector2i = cc + Vector2i(dx, dy)
			var top: float = _top(n)
			if is_nan(top) or top <= best:
				continue
			var lo: Vector2 = Vector2(n) + Vector2(INSET, INSET)
			var hi: Vector2 = Vector2(n) + Vector2(1.0 - INSET, 1.0 - INSET)
			var q: Vector2 = Vector2(maxf(maxf(lo.x - p.x, p.x - hi.x), 0.0), maxf(maxf(lo.y - p.y, p.y - hi.y), 0.0))
			var d: float = q.length()
			var drop: float = BEVEL - sqrt(maxf(BEVEL * BEVEL - d * d, 0.0)) if d < BEVEL else BEVEL + (d - BEVEL) * steep
			best = maxf(best, top - drop)
	return best


func _top(c: Vector2i) -> float:
	if c.x < 0 or c.y < 0 or c.x >= _w or c.y >= _h:
		return NAN
	return _tops[c.y * _w + c.x]


## The sea floor: just under the lowest sand at the shore, sloping away into deep water.
func _sea_floor(p: Vector2) -> float:
	var g: Vector2 = (p + Vector2(BORDER, BORDER)) * DIST_RES
	var i: int = clampi(floori(g.x), 0, _dw - 2)
	var j: int = clampi(floori(g.y), 0, _dh - 2)
	var f: Vector2 = Vector2(clampf(g.x - i, 0.0, 1.0), clampf(g.y - j, 0.0, 1.0))
	var a: float = lerpf(_dist[j * _dw + i], _dist[j * _dw + i + 1], f.x)
	var b: float = lerpf(_dist[(j + 1) * _dw + i], _dist[(j + 1) * _dw + i + 1], f.x)
	var dl: float = lerpf(a, b, f.y)
	var wob: float = sin(p.x * 1.3 + p.y * 0.7) * 0.05 + sin(p.y * 1.9 - p.x * 0.8) * 0.04
	return maxf(FLOOR_MIN, BoardStage3D.BASE_H + BoardStage3D.LEVEL_H - FLOOR_DROP - FLOOR_SLOPE * dl + wob)


## Distance from each coarse grid point to the nearest sand, by a two-pass chamfer sweep.
func _build_distance() -> void:
	_dw = (_w + BORDER * 2) * DIST_RES + 1
	_dh = (_h + BORDER * 2) * DIST_RES + 1
	_dist = PackedFloat32Array()
	_dist.resize(_dw * _dh)
	var step: float = 1.0 / DIST_RES
	var diag: float = step * sqrt(2.0)
	for j: int in _dh:
		for i: int in _dw:
			var p: Vector2 = Vector2(i, j) * step - Vector2(BORDER, BORDER)
			var c: Vector2i = Vector2i(floori(p.x - 0.001), floori(p.y - 0.001))
			var on: bool = not is_nan(_top(c)) or not is_nan(_top(Vector2i(floori(p.x + 0.001), floori(p.y + 0.001))))
			_dist[j * _dw + i] = 0.0 if on else 99.0
	for j: int in _dh:
		for i: int in _dw:
			var k: int = j * _dw + i
			var v: float = _dist[k]
			if i > 0:
				v = minf(v, _dist[k - 1] + step)
			if j > 0:
				v = minf(v, _dist[k - _dw] + step)
				if i > 0:
					v = minf(v, _dist[k - _dw - 1] + diag)
				if i < _dw - 1:
					v = minf(v, _dist[k - _dw + 1] + diag)
			_dist[k] = v
	for j: int in range(_dh - 1, -1, -1):
		for i: int in range(_dw - 1, -1, -1):
			var k: int = j * _dw + i
			var v: float = _dist[k]
			if i < _dw - 1:
				v = minf(v, _dist[k + 1] + step)
			if j < _dh - 1:
				v = minf(v, _dist[k + _dw] + step)
				if i < _dw - 1:
					v = minf(v, _dist[k + _dw + 1] + diag)
				if i > 0:
					v = minf(v, _dist[k + _dw - 1] + diag)
			_dist[k] = v


func _axis(count: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for t: int in range(-BORDER, count + BORDER):
		var steps: Array[float] = TILE_STEPS if t >= -1 and t <= count else SEA_STEPS
		for s: float in steps:
			out.append(t + s)
	out.append(count + BORDER)
	return out


func _start_mesh() -> void:
	_xs = _axis(_w)
	_zs = _axis(_h)
	var n: int = _xs.size() * _zs.size()
	_hs.resize(n)
	_verts.resize(n)
	_norms.resize(n)
	_cols.resize(n)
	var nx: int = _xs.size()
	var nz: int = _zs.size()
	_idx.resize((nx - 1) * (nz - 1) * 6)
	var k: int = 0
	for j: int in nz - 1:
		for i: int in nx - 1:
			var a: int = j * nx + i
			_idx[k] = a
			_idx[k + 1] = a + 1
			_idx[k + 2] = a + nx
			_idx[k + 3] = a + 1
			_idx[k + 4] = a + nx + 1
			_idx[k + 5] = a + nx
			k += 6


## Works out heights, then normals and colours, for the grid points inside a block of
## tiles.
func _fill(tiles: Rect2i) -> void:
	var nx: int = _xs.size()
	var nz: int = _zs.size()
	var i0: int = _first_at_least(_xs, tiles.position.x)
	var i1: int = _first_at_least(_xs, tiles.end.x)
	var j0: int = _first_at_least(_zs, tiles.position.y)
	var j1: int = _first_at_least(_zs, tiles.end.y)
	for j: int in range(j0, j1 + 1):
		for i: int in range(i0, i1 + 1):
			_hs[j * nx + i] = height(Vector2(_xs[i], _zs[j]))
	var half: Vector2 = Vector2(_w, _h) * 0.5
	var lvl_h: float = BoardStage3D.LEVEL_H
	var base: float = BoardStage3D.BASE_H
	for j: int in range(maxi(j0 - 1, 0), mini(j1 + 2, nz)):
		var ja: int = maxi(j - 1, 0)
		var jb: int = mini(j + 1, nz - 1)
		for i: int in range(maxi(i0 - 1, 0), mini(i1 + 2, nx)):
			var ia: int = maxi(i - 1, 0)
			var ib: int = mini(i + 1, nx - 1)
			var k: int = j * nx + i
			var h: float = _hs[k]
			var sx: float = (_hs[j * nx + ib] - _hs[j * nx + ia]) / maxf(_xs[ib] - _xs[ia], 0.001)
			var sz: float = (_hs[jb * nx + i] - _hs[ja * nx + i]) / maxf(_zs[jb] - _zs[ja], 0.001)
			var nrm: Vector3 = Vector3(-sx, 1.0, -sz).normalized()
			var p: Vector2 = Vector2(_xs[i], _zs[j])
			var band: float = clampf((h - base) / lvl_h, 0.0, 3.0)
			var lo: int = mini(int(band), 2)
			var col: Color = SAND[lo].lerp(SAND[lo + 1], band - lo)
			col = col.lerp(SAND_SIDE, clampf((1.0 - nrm.y) * 1.8, 0.0, 1.0))
			col = col.darkened(fposmod(sin(p.x * 12.9898 + p.y * 78.233) * 43758.5453, 1.0) * 0.03)
			_verts[k] = Vector3(p.x - half.x, h, p.y - half.y)
			_norms[k] = nrm
			_cols[k] = col


static func _first_at_least(axis: PackedFloat32Array, v: float) -> int:
	var i: int = axis.bsearch(v - 0.0001)
	return clampi(i, 0, axis.size() - 1)


func _commit() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _norms
	arrays[Mesh.ARRAY_COLOR] = _cols
	arrays[Mesh.ARRAY_INDEX] = _idx
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Boulders

func _place_boulders(seed_value: int) -> void:
	for b: Node3D in _boulders:
		b.queue_free()
	_boulders.clear()
	if _stones.is_empty():
		for i: int in 4:
			_stones.append(_make_stones(i * 97 + 13))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.85
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var half: Vector2 = Vector2(_w, _h) * 0.5
	for y: int in _h:
		for x: int in _w:
			if _rock[y * _w + x] != 1:
				continue
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = _stones[rng.randi() % _stones.size()]
			mi.material_override = m
			mi.position = Vector3(x + 0.5 - half.x, _tops[y * _w + x], y + 0.5 - half.y)
			mi.rotation.y = rng.randf() * TAU
			add_child(mi)
			_boulders.append(mi)


## A cluster of smooth, lumpy stones filling most of a tile.
static func _make_stones(seed_value: int) -> ArrayMesh:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.6
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 20
	ball.rings = 12
	var src: Array = ball.get_mesh_arrays()
	var sv: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var si: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	var spots: Array[Vector4] = [
		Vector4(-0.08, 0.0, 0.04, 0.34), Vector4(0.2, 0.0, -0.14, 0.24),
		Vector4(0.12, 0.0, 0.24, 0.18), Vector4(-0.26, 0.0, -0.2, 0.15),
	]
	for s: int in spots.size():
		var sp: Vector4 = spots[s]
		var r: float = sp.w * rng.randf_range(0.9, 1.1)
		var squash: Vector3 = Vector3(r * rng.randf_range(0.95, 1.15), r * rng.randf_range(0.75, 0.95), r)
		var centre: Vector3 = Vector3(sp.x, squash.y * 0.55, sp.z)
		var col: Color = STONE_A.lerp(STONE_B, rng.randf())
		var off: Vector3 = Vector3(rng.randf() * 50.0, rng.randf() * 50.0, s * 31.0)
		for v: Vector3 in sv:
			var bump: float = 1.0 + noise.get_noise_3dv(v + off) * 0.22
			st.set_color(col.lightened(clampf(v.y, 0.0, 1.0) * 0.12))
			st.add_vertex(centre + v * squash * bump)
		var start: int = s * sv.size()
		for i: int in si.size():
			st.add_index(si[i] + start)
	st.generate_normals()
	return st.commit()
