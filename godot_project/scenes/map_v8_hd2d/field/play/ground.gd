extends RefCounted
## The board as geometry: places to stand, walking lines and exact tile picking by ray. The town is level; canal and sea lie lower.
## Reads the same map JSON as the rules engine. rows = how the tiles are now, with the bridge up or down (span).

const NONE: Vector2i = Vector2i(-1, -1)
const WATER: float = -0.80            ## the water itself
const PLANKS: float = 0.05            ## the bridge when it lies
const PIER: float = 0.02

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


## The four tiles of the bridge as they are now. True when something is different.
func span(cells: Array, deck: String, down: bool) -> bool:
	var now: PackedStringArray = first.duplicate()
	if down:
		for t: Vector2i in cells:
			now[t.y][t.x] = deck
	var other: bool = now != rows
	rows = now
	return other


func has(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < size.x and t.y < size.y


func symbol(t: Vector2i) -> String:
	return rows[t.y][t.x] if has(t) else " "


## A house: nobody on foot stands there.
func solid(t: Vector2i) -> bool:
	return symbol(t) in "WH"


## Water nobody can walk through.
func deep(t: Vector2i) -> bool:
	return symbol(t) == "~"


## Nobody wades here: the water is deep everywhere.
func wet(_t: Vector2i) -> bool:
	return false


## Wood under the feet: it sounds hollow.
func wood(t: Vector2i) -> bool:
	return symbol(t) in "DPG"


func height(t: Vector2i) -> float:
	match symbol(t):
		"~":
			return WATER
		"D":
			return PLANKS
		"P", "G":
			return PIER
	return 0.0


## Where marks on a tile are drawn.
func pane(t: Vector2i) -> float:
	return height(t) + (0.03 if deep(t) else 0.0)


func stand(t: Vector2i) -> Vector3:
	return Vector3(float(t.x) + 0.5, height(t), float(t.y) + 0.5)


func center(t: Vector2i) -> Vector3:
	return Vector3(float(t.x) + 0.5, pane(t), float(t.y) + 0.5)


func sink(_t: Vector2i) -> float:
	return 0.0


## Corner points between two neighbouring standing places.
func line(tiles: Array[Vector2i]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(tiles.size()):
		var t: Vector2i = tiles[i]
		if i > 0:
			var a: Vector3 = stand(tiles[i - 1])
			var b: Vector3 = stand(t)
			var m: Vector3 = (a + b) * 0.5
			m.y = maxf(a.y, b.y)
			out.append({"at": m, "sink": 0.0, "climb": false})
		out.append({"at": stand(t), "sink": sink(t), "climb": false})
	return out


## What is seen of a tile. Sea and canal go on beyond the rim of the board, and so does the land.
func surface(t: Vector2i) -> float:
	return WATER if deep(t.clamp(Vector2i.ZERO, size - Vector2i.ONE)) else 0.0


## The tile a ray meets. It enters at the level of the ground; over water it goes on down to the surface, from tile to tile, until it meets
## it or a quay. A look at the quay wall on the far side means the water in front of it. Houses do not catch it: whoever points at a wall
## means the tile that lies behind it.
func pick(o: Vector3, d: Vector3) -> Vector2i:
	if d.y > -1e-5:
		return NONE
	var p: Vector3 = o - d * (o.y / d.y)
	var t: Vector2i = Vector2i(floori(p.x), floori(p.z))
	for i: int in range(64):
		if surface(t) >= 0.0:
			break
		var way: float = (surface(t) - p.y) / d.y                    # as far as the surface of this tile
		var out_x: float = (float(t.x + int(d.x > 0.0)) - p.x) / d.x if absf(d.x) > 1e-6 else INF
		var out_z: float = (float(t.y + int(d.z > 0.0)) - p.z) / d.z if absf(d.z) > 1e-6 else INF
		var edge: float = maxf(minf(out_x, out_z), 0.0)               # as far as its border
		if way <= edge:
			break
		var next: Vector2i = t + (Vector2i(1 if d.x > 0.0 else -1, 0) if out_x < out_z else Vector2i(0, 1 if d.z > 0.0 else -1))
		p += d * edge
		if surface(next) >= p.y - 1e-6:
			break
		t = next
	return t if has(t) else NONE
