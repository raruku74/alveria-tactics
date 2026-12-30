extends RefCounted
## The board as geometry: places to stand, walking lines and exact tile picking by ray. The village is level; only the channels lie lower.
## Reads the same map JSON as the rules engine. rows = how the tiles are now, with the water the battle has let in or out (flow).

const NONE: Vector2i = Vector2i(-1, -1)
const FORD: float = -0.135           ## where feet stand in a ford, on the bed of a dry channel, on planks
const BED: float = -0.17
const WATER: float = -0.10            ## the water itself
const PLANKS: float = 0.045
const PANE_LOW: float = -0.055       ## marks over a channel float just above the water, wet or dry

var size: Vector2i
var step: float
var rows: PackedStringArray = PackedStringArray()
var first: PackedStringArray = PackedStringArray()       ## as the map is written
var legend: Dictionary
var title: String


static func open(path: String) -> RefCounted:
	var g: RefCounted = new()
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var dim: Dictionary = raw["dimensions"]
	g.size = Vector2i(int(dim["width"]), int(dim["height"]))
	g.step = float(dim.get("elevation_step_m", 1.0))
	g.legend = raw["tile_legend"]
	g.title = str(raw.get("display_name", raw.get("title", "")))
	for r: Variant in raw["grid_rows"]:
		g.first.append(str(r))
	g.rows = g.first.duplicate()
	return g


## The tiles after the water changes of a snapshot. True when something is different now.
func flow(water: Dictionary) -> bool:
	var now: PackedStringArray = first.duplicate()
	for t: Vector2i in water:
		now[t.y][t.x] = str(water[t])
	var other: bool = now != rows
	rows = now
	return other


func has(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < size.x and t.y < size.y


func symbol(t: Vector2i) -> String:
	return rows[t.y][t.x] if has(t) else " "


## A house: nobody on foot stands there.
func solid(t: Vector2i) -> bool:
	return symbol(t) == "H"


## Water nobody can walk through.
func deep(t: Vector2i) -> bool:
	return symbol(t) in "~+"


func channel(t: Vector2i) -> bool:
	return symbol(t) in "~+sd"


## Feet are in the water of a ford.
func wet(t: Vector2i) -> bool:
	return symbol(t) == "s"


func height(t: Vector2i) -> float:
	match symbol(t):
		"s":
			return FORD
		"d":
			return BED
		"~", "+":
			return PANE_LOW
		"b":
			return PLANKS
		"A", "D":
			return 0.02
	return 0.0


## Where marks on a tile are drawn.
func pane(t: Vector2i) -> float:
	return PANE_LOW if channel(t) else height(t)


func stand(t: Vector2i) -> Vector3:
	return Vector3(float(t.x) + 0.5, height(t), float(t.y) + 0.5)


func center(t: Vector2i) -> Vector3:
	return Vector3(float(t.x) + 0.5, pane(t), float(t.y) + 0.5)


## The water in front of the shins is real water here, so no pixel of the sprite is cut away.
func sink(_t: Vector2i) -> float:
	return 0.0


## Corner points between two neighbouring standing places.
func line(tiles: Array[Vector2i]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(tiles.size()):
		var t: Vector2i = tiles[i]
		if i > 0:
			var f: Vector2i = tiles[i - 1]
			var a: Vector3 = stand(f)
			var b: Vector3 = stand(t)
			var m: Vector3 = (a + b) * 0.5          # the edge between two tiles; banks and planks are met at their own height
			m.y = maxf(a.y, b.y) if a.y != b.y else a.y
			out.append({"at": m, "sink": 0.0, "climb": false})
		out.append({"at": stand(t), "sink": sink(t), "climb": false})
	return out


## What is seen of a tile: the paving, the water, or the bed of a dry channel.
func surface(t: Vector2i) -> float:
	return (BED if symbol(t) == "d" else WATER) if channel(t) else 0.0


## The tile a ray meets. It enters at the level of the ground; over a channel it goes on down to the water or the bed, from channel to
## channel, until it meets one of them or a bank. A look at the bank on the far side means the channel in front of it. Houses do not catch
## it: whoever points at a wall means the tile that lies behind it.
func pick(o: Vector3, d: Vector3) -> Vector2i:
	if d.y > -1e-5:
		return NONE
	var p: Vector3 = o - d * (o.y / d.y)
	var t: Vector2i = Vector2i(floori(p.x), floori(p.z))
	while has(t) and channel(t):
		var way: float = (surface(t) - p.y) / d.y                    # as far as the surface of this tile
		var out_x: float = (float(t.x + int(d.x > 0.0)) - p.x) / d.x if absf(d.x) > 1e-6 else INF
		var out_z: float = (float(t.y + int(d.z > 0.0)) - p.z) / d.z if absf(d.z) > 1e-6 else INF
		var edge: float = maxf(minf(out_x, out_z), 0.0)               # as far as its border
		if way <= edge:
			break
		var next: Vector2i = t + (Vector2i(1 if d.x > 0.0 else -1, 0) if out_x < out_z else Vector2i(0, 1 if d.z > 0.0 else -1))
		p += d * edge
		if not has(next) or surface(next) >= p.y:
			break
		t = next
	return t if has(t) else NONE
