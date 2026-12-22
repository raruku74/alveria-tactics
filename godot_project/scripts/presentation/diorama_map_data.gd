class_name DioramaMapData
extends RefCounted

## Read-only view of a battle-map JSON for the presentation layer.
## Coordinate contract: tile (x, y) centre = Vector3(x + 0.5, elevation, y + 0.5), 1 tile = 1 step = 1 m.
## `props` use tile coordinates as well: an integer x / y is the centre of that tile.

const NO_TILE: Vector2i = Vector2i(-1, -1)
const TERRAIN_NAMES: Dictionary = {
	"cliff": "崖", "valley_river": "谷川", "road": "街道", "forest": "茂み", "stone_bridge": "石橋",
	"stairs": "石段", "courtyard": "中庭", "pillar": "崩れた石柱", "supply_cart_obstacle": "補給荷車",
	"destructible_barricade": "バリケード", "fortress_wall": "城壁", "wooden_ladder": "木のハシゴ",
	"rampart": "城壁上", "corner_turret": "隅塔", "fortress_gate": "砦門", "fort_throne": "砦の玉座",
	"treasure_chest": "宝箱",
}

var map_id: String = ""
var display_name: String = ""
var width: int = 0
var height: int = 0
var tile_size: float = 1.0
var step_height: float = 1.0
var props: Array[Dictionary] = []
var player_spawns: Array[Dictionary] = []

var _rows: PackedStringArray = PackedStringArray()
var _legend: Dictionary = {}


static func load_json(path: String) -> DioramaMapData:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_error("Map JSON could not be read: %s" % path)
		return null
	var raw: Dictionary = parsed
	var m: DioramaMapData = DioramaMapData.new()
	var dim: Dictionary = raw["dimensions"]
	m.map_id = str(raw.get("map_id", ""))
	m.display_name = str(raw.get("display_name", ""))
	m.width = int(dim["width"])
	m.height = int(dim["height"])
	m.tile_size = float(dim["tile_size_m"])
	m.step_height = float(dim["elevation_step_m"])
	m._legend = raw["tile_legend"]
	for row: Variant in raw["grid_rows"]:
		m._rows.append(str(row))
	for p: Variant in raw.get("props", []):
		m.props.append(p as Dictionary)
	for u: Variant in raw.get("player_spawns", []):
		m.player_spawns.append(u as Dictionary)
	if m._rows.size() != m.height or m._rows[0].length() != m.width:
		push_error("Map JSON grid_rows do not match dimensions: %s" % path)
		return null
	return m


func in_bounds(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < width and t.y < height


func symbol(t: Vector2i) -> String:
	return _rows[t.y][t.x] if in_bounds(t) else ""


func tile(t: Vector2i) -> Dictionary:
	return _legend.get(symbol(t), {})


func terrain(t: Vector2i) -> String:
	return str(tile(t).get("terrain", ""))


func terrain_label(t: Vector2i) -> String:
	var id: String = terrain(t)
	return str(TERRAIN_NAMES.get(id, id))


func elevation(t: Vector2i) -> float:
	return float(tile(t).get("elevation", 0.0)) * step_height


## Stairs and ladders: a slope between two tiers. Every ramp climbs towards the lower y (north).
func is_ramp(t: Vector2i) -> bool:
	return tile(t).has("connects_elevations")


func ramp_range(t: Vector2i) -> Vector2:
	var c: Array = tile(t).get("connects_elevations", [elevation(t), elevation(t)])
	return Vector2(float(c[0]), float(c[1])) * step_height


func tile_center(t: Vector2i) -> Vector3:
	return Vector3((float(t.x) + 0.5) * tile_size, elevation(t), (float(t.y) + 0.5) * tile_size)


## Height of the walkable surface at a world position (follows stairs and ladders).
func surface_height(world_x: float, world_z: float) -> float:
	var t: Vector2i = Vector2i(floori(world_x / tile_size), floori(world_z / tile_size))
	if not in_bounds(t):
		return 0.0
	if is_ramp(t):
		var r: Vector2 = ramp_range(t)
		return lerpf(r.y, r.x, world_z / tile_size - float(t.y))
	return elevation(t)


func can_pass(t: Vector2i, unit_kind: String) -> bool:
	var p: Dictionary = tile(t).get("passable", {})
	return bool(p.get(unit_kind, false))


## Nearest tile column hit by a world-space ray, or NO_TILE. Pure maths: no physics bodies needed.
## Hitting the side of a raised tile selects that tile, as a player would expect.
func pick(origin: Vector3, dir: Vector3) -> Vector2i:
	var best: Vector2i = NO_TILE
	var best_t: float = INF
	for y: int in range(height):
		for x: int in range(width):
			var t: float = _ray_column(Vector2i(x, y), origin, dir)
			if t < best_t:
				best_t = t
				best = Vector2i(x, y)
	return best


func _ray_column(t: Vector2i, o: Vector3, d: Vector3) -> float:
	var t0: float = 0.0
	var t1: float = INF
	var lo: Vector2 = Vector2(t) * tile_size
	var hi: Vector2 = lo + Vector2.ONE * tile_size
	for axis: int in [0, 2]:
		var a: float = lo.x if axis == 0 else lo.y
		var b: float = hi.x if axis == 0 else hi.y
		if absf(d[axis]) < 1e-6:
			if o[axis] < a or o[axis] > b:
				return INF
			continue
		var ta: float = (a - o[axis]) / d[axis]
		var tb: float = (b - o[axis]) / d[axis]
		t0 = maxf(t0, minf(ta, tb))
		t1 = minf(t1, maxf(ta, tb))
	if t0 >= t1:
		return INF
	# Top surface as the plane y + k * z = c (k > 0 on ramps)
	var k: float = 0.0
	var c: float = elevation(t)
	if is_ramp(t):
		var r: Vector2 = ramp_range(t)
		k = (r.y - r.x) / tile_size
		c = r.y + k * lo.y
	var f0: float = (o.y + d.y * t0) + k * (o.z + d.z * t0) - c
	if f0 <= 0.0:
		return t0
	var slope: float = d.y + k * d.z
	if slope >= 0.0:
		return INF
	var hit: float = t0 - f0 / slope
	return hit if hit <= t1 else INF
