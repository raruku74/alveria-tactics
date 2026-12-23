class_name DioramaTerrainBuilder
extends RefCounted

## Turns a DioramaMapData grid into one terrain mesh: tier tops, walls, stepped stairs, bridge deck,
## battlements, plus the wild rock around the playable area. All heights come from the map JSON.
## The result is cut into chunks: gl_compatibility lights an object with 8 omni lights at most, so one
## big mesh would silently drop torches as soon as the map has more than eight.

const SHADER: Shader = preload("res://shaders/hd2d_diorama_terrain.gdshader")
const COBBLE_TEX: Texture2D = preload("res://assets/terrain/terrain_cobble_64ppm.png")
const ASHLAR_TEX: Texture2D = preload("res://assets/terrain/terrain_ashlar_64ppm.png")
const NOISE_TEX: Texture2D = preload("res://assets/terrain/noise_fbm_256.png")
const ROCK_TEX: Texture2D = preload("res://scenes/ch01_diorama/textures/ch01_rock_64ppm.png")
const GRASS_TEX: Texture2D = preload("res://scenes/ch01_diorama/textures/ch01_grass_64ppm.png")
const DIRT_TEX: Texture2D = preload("res://scenes/ch01_diorama/textures/ch01_dirt_64ppm.png")

const STAIR_STEPS: int = 5
const RIVER_BED: float = -1.7
const DECK_THICKNESS: float = 0.30
const DECK_OVERHANG: float = 0.40   ## Carries the parapets, so the three bridge tiles stay fully walkable.
const LADDER_RECESS: float = 0.66   ## Depth of the wall that stays standing behind the ladder.
const GATE_RECESS: float = 0.55     ## Same for the wall tiles the gate towers are built into.
const WILD_X: Vector2 = Vector2(-16.0, 31.0)
const WILD_Z: Vector2 = Vector2(-9.0, 21.0)
const WILD_CELL: float = 0.5
const CHUNK: float = 4.0

## x = grass, y = dirt amount painted on each tile symbol.
const GROUND_PAINT: Dictionary = {
	"0": Vector2(0.36, 0.42), "m": Vector2(0.92, 0.30), "M": Vector2(0.86, 0.25), "1": Vector2(0.16, 0.10),
	"P": Vector2(0.42, 0.15), "R": Vector2(0.24, 0.30), "B": Vector2(0.20, 0.24), "C": Vector2(0.80, 0.30),
	"b": Vector2(0.06, 0.06), "s": Vector2(0.10, 0.04), "2": Vector2(0.08, 0.05),
}

var _map: DioramaMapData
var _chunks: Dictionary[Vector2i, SurfaceTool] = {}
var _noise: FastNoiseLite = FastNoiseLite.new()


func build(map: DioramaMapData) -> Node3D:
	_map = map
	_noise.seed = 11
	_noise.frequency = 0.23
	_noise.fractal_octaves = 3
	for y: int in range(map.height):
		for x: int in range(map.width):
			_add_tile(Vector2i(x, y))
	_add_masonry_details()
	_add_wilds()

	var root: Node3D = Node3D.new()
	root.name = "Terrain"
	var mat: ShaderMaterial = _make_material()
	for key: Vector2i in _chunks:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = _chunks[key].commit()
		mi.material_override = mat
		root.add_child(mi)
	return root


## Playable ground uses 4 m chunks; the unlit wilds stay in a few large ones to save draw calls.
func _chunk_at(p: Vector3) -> SurfaceTool:
	var key: Vector2i = Vector2i(floori((p.x - 1.5) / CHUNK), floori(p.z / CHUNK))
	if p.x < 1.5 or p.x > 13.5 or p.z < -0.4 or p.z > 12.0:
		key = Vector2i(100 + int(p.x > 7.5), int(p.z > 7.0))
	if not _chunks.has(key):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_chunks[key] = st
	return _chunks[key]


func _make_material() -> ShaderMaterial:
	var img: Image = Image.create_empty(_map.width, _map.height, false, Image.FORMAT_RF)
	for y: int in range(_map.height):
		for x: int in range(_map.width):
			img.set_pixel(x, y, Color(_side_height(Vector2i(x, y)), 0.0, 0.0))
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("cobble_tex", COBBLE_TEX)
	mat.set_shader_parameter("ashlar_tex", ASHLAR_TEX)
	mat.set_shader_parameter("rock_tex", ROCK_TEX)
	mat.set_shader_parameter("grass_tex", GRASS_TEX)
	mat.set_shader_parameter("dirt_tex", DIRT_TEX)
	mat.set_shader_parameter("noise_tex", NOISE_TEX)
	mat.set_shader_parameter("height_map", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("map_size", Vector2(_map.width, _map.height))
	return mat


# --- Tiles --------------------------------------------------------------------------------------

## Height a neighbouring wall has to reach down to.
func _side_height(t: Vector2i) -> float:
	if not _map.in_bounds(t) or _map.terrain(t) == "cliff":
		return -0.4
	if _map.terrain(t) == "valley_river":
		return RIVER_BED
	if _map.is_ramp(t):
		return _map.ramp_range(t).x
	return _map.elevation(t)


func _is_bridge(t: Vector2i) -> bool:
	return _map.symbol(t) == "b" or _map.symbol(t) == "s"


func _add_tile(t: Vector2i) -> void:
	var kind: String = _map.terrain(t)
	if kind == "cliff" or kind == "valley_river":
		return  # the wild mesh and the water plane take over
	var x0: float = float(t.x)
	var z0: float = float(t.y)
	if kind == "stairs":
		_add_stairs(t)
		return
	if kind == "wooden_ladder":
		var r: Vector2 = _map.ramp_range(t)
		_top(x0, z0, x0 + 1.0, z0 + LADDER_RECESS, r.y, t)
		_top(x0, z0 + LADDER_RECESS, x0 + 1.0, z0 + 1.0, r.x, t)
		_wall_z(x0, x0 + 1.0, z0 + LADDER_RECESS, r.x, r.y, 1.0)
		return
	var h: float = _map.elevation(t)
	if kind == "fortress_wall" and (_map.terrain(t + Vector2i.LEFT) == "stairs" or _map.terrain(t + Vector2i.RIGHT) == "stairs"):
		var foot: float = _side_height(t + Vector2i.DOWN)
		_top(x0, z0, x0 + 1.0, z0 + GATE_RECESS, h, t)
		_top(x0, z0 + GATE_RECESS, x0 + 1.0, z0 + 1.0, foot, t)
		_wall_z(x0, x0 + 1.0, z0 + GATE_RECESS, foot, h, 0.8)
		var stair_side: float = 1.0 if _map.terrain(t + Vector2i.RIGHT) == "stairs" else -1.0
		_wall_x(x0 + (1.0 if stair_side > 0.0 else 0.0), z0, z0 + GATE_RECESS, foot, h, stair_side, 0.8)
		_wall_x(x0 + (0.0 if stair_side > 0.0 else 1.0), z0 + GATE_RECESS, z0 + 1.0, foot, h, stair_side, 1.0)
		return
	_top(x0, z0, x0 + 1.0, z0 + 1.0, h, t)
	for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n: Vector2i = t + dir
		if _map.is_ramp(n) and dir == Vector2i.DOWN:
			continue  # the ramp itself closes this edge
		var low: float = _side_height(n)
		if _is_bridge(t) and _map.terrain(n) == "valley_river":
			low = h - DECK_THICKNESS
		if low < h - 0.001:
			_side(t, dir, low, h)
	if _is_bridge(t):
		_quad(Vector3(x0, h - DECK_THICKNESS, z0), Vector3(x0 + 1.0, h - DECK_THICKNESS, z0), Vector3(x0 + 1.0, h - DECK_THICKNESS, z0 + 1.0), Vector3(x0, h - DECK_THICKNESS, z0 + 1.0), Vector3.DOWN, Color(0.0, 0.0, 0.6, 0.0))


## Five treads whose middle one sits exactly on the JSON elevation (x.5), where a unit stands.
func _add_stairs(t: Vector2i) -> void:
	var r: Vector2 = _map.ramp_range(t)
	var rise: float = (r.y - r.x) / float(STAIR_STEPS)
	var run: float = 1.0 / float(STAIR_STEPS)
	var x0: float = float(t.x)
	var over_water: bool = _is_bridge(t)
	var prev: float = r.x
	for i: int in range(STAIR_STEPS):
		var z1: float = float(t.y) + 1.0 - run * float(i)
		var h: float = r.x + rise * (float(i) + 0.5)
		_top(x0, z1 - run, x0 + 1.0, z1, h, t, 1.10)
		_wall_z(x0, x0 + 1.0, z1, prev, h, 0.82)
		for side: int in [-1, 1]:
			var low: float = _side_height(t + Vector2i(side, 0))
			if over_water and _map.terrain(t + Vector2i(side, 0)) == "valley_river":
				low = -DECK_THICKNESS
			if low < h - 0.001 and not _map.is_ramp(t + Vector2i(side, 0)):
				_wall_x(x0 + (1.0 if side > 0 else 0.0), z1 - run, z1, low, h, float(side), 1.0)
		prev = h
	_wall_z(x0, x0 + 1.0, float(t.y), prev, r.y, 0.82)


func _paint(corner: Vector2i, own: Vector2i) -> Vector2:
	# Average of the tiles around a grid corner that share this tile's tier: patches flow across tiles.
	var acc: Vector2 = Vector2.ZERO
	var n: float = 0.0
	for dy: int in [-1, 0]:
		for dx: int in [-1, 0]:
			var t: Vector2i = corner + Vector2i(dx, dy)
			if not _map.in_bounds(t) or absf(_side_height(t) - _side_height(own)) > 0.55:
				continue
			var p: Vector2 = GROUND_PAINT.get(_map.symbol(t), Vector2.ZERO)
			if _map.symbol(t) == "0":
				var road: float = 1.0 - smoothstep(1.1, 3.4, absf(float(corner.x) - 7.5))
				p = p.lerp(Vector2(0.07, 0.16), road)
			acc += p
			n += 1.0
	return acc / maxf(n, 1.0)


func _top(xa: float, za: float, xb: float, zb: float, h: float, t: Vector2i, light: float = 1.0) -> void:
	var c: Array[Vector2] = [_paint(t, t), _paint(t + Vector2i(1, 0), t), _paint(t + Vector2i(1, 1), t), _paint(t + Vector2i(0, 1), t)]
	var pts: Array[Vector3] = [Vector3(xa, h, za), Vector3(xb, h, za), Vector3(xb, h, zb), Vector3(xa, h, zb)]
	var cols: Array[Color] = []
	for p: Vector3 in pts:
		var fx: float = p.x - float(t.x)
		var fz: float = p.z - float(t.y)
		var v: Vector2 = c[0].lerp(c[1], fx).lerp(c[3].lerp(c[2], fx), fz)
		cols.append(Color(0.0, v.x, light / 1.10, v.y))
	_quad_colored(pts, Vector3.UP, cols)


func _side(t: Vector2i, dir: Vector2i, low: float, high: float) -> void:
	var x: float = float(t.x)
	var z: float = float(t.y)
	if dir.x != 0:
		_wall_x(x + (1.0 if dir.x > 0 else 0.0), z, z + 1.0, low, high, float(dir.x), 1.0)
	else:
		_wall_z(x, x + 1.0, z + (1.0 if dir.y > 0 else 0.0), low, high, 1.0, float(dir.y))


func _wall_x(x: float, z0: float, z1: float, low: float, high: float, facing: float, light: float) -> void:
	_quad(Vector3(x, low, z0), Vector3(x, high, z0), Vector3(x, high, z1), Vector3(x, low, z1), Vector3(facing, 0.0, 0.0), Color(0.0, 0.0, light, 0.0))


func _wall_z(x0: float, x1: float, z: float, low: float, high: float, light: float, facing: float = 1.0) -> void:
	_quad(Vector3(x0, low, z), Vector3(x0, high, z), Vector3(x1, high, z), Vector3(x1, low, z), Vector3(0.0, 0.0, facing), Color(0.0, 0.0, light, 0.0))


# --- Masonry that is not a tile -----------------------------------------------------------------

func _box(a: Vector3, b: Vector3, light: float = 1.0) -> void:
	var top: Color = Color(0.0, 0.0, light, 0.0)
	_quad(Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), Vector3.UP, top)
	_quad(Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z), Vector3.DOWN, Color(0.0, 0.0, light * 0.6, 0.0))
	_wall_x(a.x, a.z, b.z, a.y, b.y, -1.0, light)
	_wall_x(b.x, a.z, b.z, a.y, b.y, 1.0, light)
	_wall_z(a.x, b.x, a.z, a.y, b.y, light, -1.0)
	_wall_z(a.x, b.x, b.z, a.y, b.y, light, 1.0)


func _merlons_x(x0: float, x1: float, z0: float, z1: float, h: float) -> void:
	_box(Vector3(x0, h - 0.4, z0), Vector3(x1, h + 0.16, z1))
	var n: int = maxi(1, roundi((x1 - x0) / 0.52))
	var pitch: float = (x1 - x0) / float(n)
	for i: int in range(n):
		var c: float = x0 + pitch * (float(i) + 0.5)
		_box(Vector3(c - 0.15, h + 0.16, z0 - 0.01), Vector3(c + 0.15, h + 0.44, z1 + 0.01), 1.05)


func _merlons_z(z0: float, z1: float, x0: float, x1: float, h: float, foot: float) -> void:
	_box(Vector3(x0, foot, z0), Vector3(x1, h + 0.16, z1))
	var n: int = maxi(1, roundi((z1 - z0) / 0.52))
	var pitch: float = (z1 - z0) / float(n)
	for i: int in range(n):
		var c: float = z0 + pitch * (float(i) + 0.5)
		_box(Vector3(x0 - 0.01, h + 0.16, c - 0.15), Vector3(x1 + 0.01, h + 0.44, c + 0.15), 1.05)


func _add_masonry_details() -> void:
	# Battlements stand on the (impassable) wall row or outside the walkable rampart, never on it.
	_merlons_x(3.05, 5.98, 3.72, 4.02, 2.0)
	_merlons_x(9.02, 10.98, 3.72, 4.02, 2.0)
	_merlons_x(3.0, 12.0, -0.30, 0.0, 2.0)
	_box(Vector3(2.0, -3.0, -0.28), Vector3(13.0, 1.8, 0.0))
	_merlons_z(0.9, 2.0, 1.72, 2.0, 2.0, -0.4)
	_merlons_z(0.9, 2.0, 13.0, 13.28, 2.0, -0.4)
	# String course and terrace lip: a thin lit edge that separates the tiers at a glance.
	for seg: Vector2 in [Vector2(2.0, 6.0), Vector2(9.0, 11.0), Vector2(12.0, 13.0)]:
		_box(Vector3(seg.x, 1.72, 3.98), Vector3(seg.y, 1.92, 4.06), 1.10)
	for seg: Vector2 in [Vector2(2.0, 5.60), Vector2(9.40, 13.0)]:
		_box(Vector3(seg.x, 0.86, 6.98), Vector3(seg.y, 1.0, 7.09), 1.10)
	# Bridge: overhanging kerbs under the parapets, stepped cheeks beside the stairs, lamp-post footings.
	for side: float in [-1.0, 1.0]:
		var inner: float = 7.5 + side * 1.5
		var outer: float = inner + side * DECK_OVERHANG
		var xa: float = minf(inner, outer)
		var xb: float = maxf(inner, outer)
		_box(Vector3(xa, -DECK_THICKNESS, 7.0), Vector3(xb, 0.0, 10.0))
		_box(Vector3(xa, 0.0, 7.62), Vector3(xb, 0.52, 8.02), 1.05)
		_box(Vector3(xa, 0.0, 7.26), Vector3(xb, 0.86, 7.62), 1.05)
		_box(Vector3(xa, 0.0, 6.90), Vector3(xb, 1.24, 7.26), 1.05)


# --- Wild rock around the map -------------------------------------------------------------------

func _in_river(z: float) -> bool:
	return z > 7.0 and z < 10.0


func wild_height(x: float, z: float) -> float:
	var n: float = _noise.get_noise_2d(x, z)
	var d: float = maxf(2.0 - x, x - 13.0)
	var h: float = 0.02 + maxf(0.0, n * 0.55 + 0.12) * smoothstep(0.0, 1.2, maxf(d, z - 12.0))
	if z <= 7.0:
		if x > 13.0:  # sun-facing crag that closes the picture on the right
			var ridge: float = smoothstep(0.3, 2.6, d) * (1.0 - smoothstep(6.0, 12.0, d))
			h += ridge * (1.1 + n * 0.8) * smoothstep(7.4, 5.2, z) * smoothstep(-5.0, 0.5, z)
		else:  # the west side falls away and lets the evening sun in
			h -= smoothstep(2.6, 8.0, d) * 2.6
		h -= smoothstep(0.0, -7.0, z) * 7.0
		h = lerpf(h, 0.0, smoothstep(6.3, 7.0, z) * 0.85)
	else:
		h += smoothstep(2.0, 6.0, d) * (0.8 + n) * (1.0 if x > 13.0 else 0.35)
		h = lerpf(h, 0.0, smoothstep(10.7, 10.0, z) * 0.85)
		h -= smoothstep(13.0, 20.0, z) * 0.8
	return h


func _add_wilds() -> void:
	var nx: int = roundi((WILD_X.y - WILD_X.x) / WILD_CELL)
	var nz: int = roundi((WILD_Z.y - WILD_Z.x) / WILD_CELL)
	for iz: int in range(nz):
		var z: float = WILD_Z.x + float(iz) * WILD_CELL
		if _in_river(z + WILD_CELL * 0.5):
			continue
		for ix: int in range(nx):
			var x: float = WILD_X.x + float(ix) * WILD_CELL
			var t: Vector2i = Vector2i(floori(x + 0.01), floori(z + 0.01))
			if _map.in_bounds(t) and _map.terrain(t) != "cliff":
				continue
			var a: Vector3 = _wild_point(x, z)
			var b: Vector3 = _wild_point(x + WILD_CELL, z)
			var c: Vector3 = _wild_point(x + WILD_CELL, z + WILD_CELL)
			var e: Vector3 = _wild_point(x, z + WILD_CELL)
			_wild_tri(a, b, c)
			_wild_tri(a, c, e)
			if is_equal_approx(z + WILD_CELL, 7.0):
				_quad(Vector3(e.x, RIVER_BED, 7.0), e, c, Vector3(c.x, RIVER_BED, 7.0), Vector3.BACK, Color(1.0, 0.0, 1.0, 0.0))


func _wild_point(x: float, z: float) -> Vector3:
	return Vector3(x, wild_height(x, z), z)


func _wild_tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	var n: Vector3 = (c - a).cross(b - a).normalized()
	if n.y < 0.0:
		n = -n
	var mid: Vector3 = (a + b + c) / 3.0
	var g: float = clampf(0.62 + _noise.get_noise_2d(mid.x * 0.7 + 40.0, mid.z * 0.7) * 1.1, 0.0, 0.95) * smoothstep(0.70, 0.88, n.y)
	var far: float = 1.0 - 0.45 * smoothstep(3.0, 11.0, maxf(-mid.x, mid.x - 15.0))
	var col: Color = Color(1.0, g, far, 0.30)
	_tri(a, b, c, n, [col, col, col])


# --- Mesh primitives ----------------------------------------------------------------------------

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	_quad_colored([a, b, c, d], n, [col, col, col, col])


func _quad_colored(p: Array[Vector3], n: Vector3, col: Array[Color]) -> void:
	_tri(p[0], p[1], p[2], n, [col[0], col[1], col[2]])
	_tri(p[0], p[2], p[3], n, [col[0], col[2], col[3]])


func _tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Array[Color]) -> void:
	# Godot front faces are clockwise: flip whenever the winding disagrees with the wanted normal.
	var order: PackedInt32Array = PackedInt32Array([0, 1, 2]) if (b - a).cross(c - a).dot(n) < 0.0 else PackedInt32Array([0, 2, 1])
	var pts: Array[Vector3] = [a, b, c]
	var st: SurfaceTool = _chunk_at((a + b + c) / 3.0)
	for i: int in order:
		st.set_color(col[i])
		st.set_normal(n)
		st.add_vertex(pts[i])
