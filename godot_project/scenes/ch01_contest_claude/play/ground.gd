extends RefCounted
## The board as geometry: heights, places to stand, walking lines and exact tile picking by ray.
## Reads the same map JSON as the rules engine. One tile = 1 m, climbing always leads north (towards lower y).

const NONE: Vector2i = Vector2i(-1, -1)
const WADE: float = 9.0            ## sprite pixels under water in the shallows

var size: Vector2i
var step: float
var rows: PackedStringArray = PackedStringArray()
var legend: Dictionary
var title: String


static func open(path: String) -> RefCounted:
	var g: RefCounted = new()
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var dim: Dictionary = raw["dimensions"]
	g.size = Vector2i(int(dim["width"]), int(dim["height"]))
	g.step = float(dim["elevation_step_m"])
	g.legend = raw["tile_legend"]
	g.title = str(raw["display_name"])
	for r: Variant in raw["grid_rows"]:
		g.rows.append(str(r))
	return g


func has(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < size.x and t.y < size.y


func symbol(t: Vector2i) -> String:
	return rows[t.y][t.x] if has(t) else "~"


func ladder(t: Vector2i) -> bool:
	return symbol(t) == "L"


func ramp(t: Vector2i) -> bool:
	return symbol(t) in "srSjk"


func wet(t: Vector2i) -> bool:
	return symbol(t) in "wo~"


## Surface at the north (x) and south (y) edge of a tile. The double stair of the gallery is one slope over two tiles.
func edges(t: Vector2i) -> Vector2:
	var s: String = symbol(t)
	var e: float = float((legend[s] as Dictionary)["elevation"]) * step
	if ramp(t):
		return Vector2(e + step * 0.5, e - step * 0.5)
	match s:
		"c":
			return Vector2.ZERO                  # a slender pillar: the floor seen beside it belongs to the tiles behind
		"i":
			return Vector2(0.075, 0.075)
		"d":
			return Vector2(0.135, 0.135)
		"L":
			return Vector2(step * 2.0, step * 2.0)
	return Vector2(e, e)


func height(t: Vector2i) -> float:
	var e: Vector2 = edges(t)
	return (e.x + e.y) * 0.5


## Where a unit's feet go. Beside a pillar or a tomb it keeps to the free half of the tile.
func stand(t: Vector2i) -> Vector3:
	var s: String = symbol(t)
	if s == "L":
		return Vector3(float(t.x) + 0.5, step * 0.95, float(t.y) + 0.42)
	var z: float = 0.5
	if s in "Qp":
		z = 0.70
	elif s == "o":
		z = 0.74
	elif s == "F":
		z = 0.62
	elif s == "K":
		z = 0.80
	var e: Vector2 = edges(t)
	return Vector3(float(t.x) + 0.5, lerpf(e.x, e.y, z if ramp(t) else 0.5) + (0.17 if s == "r" else 0.0), float(t.y) + z)   # on top of the tumbled slabs


func center(t: Vector2i) -> Vector3:
	return Vector3(float(t.x) + 0.5, height(t), float(t.y) + 0.5)


## Pixels of the sprite that disappear under the waterline while standing on this tile.
func sink(t: Vector2i) -> float:
	return WADE if wet(t) else 0.0


## Corner points between two neighbouring standing places.
func line(tiles: Array[Vector2i]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(tiles.size()):
		var t: Vector2i = tiles[i]
		if i > 0:
			var f: Vector2i = tiles[i - 1]
			var a: Vector3 = stand(f)
			var b: Vector3 = stand(t)
			if ladder(t) or ladder(f):
				var rung: Vector2i = t if ladder(t) else f
				var foot: Vector3 = Vector3(float(rung.x) + 0.5, 0.0, float(rung.y) + 0.72)
				var top: Vector3 = Vector3(float(rung.x) + 0.5, step * 2.0, float(rung.y) + 0.10)
				var other: Vector2i = f if rung == t else t
				out.append({"at": foot if other.y > rung.y else top, "sink": WADE * 0.5 if other.y > rung.y else 0.0, "climb": true})
			else:
				var m: Vector3 = (a + b) * 0.5
				if t.y != f.y:
					m.y = edges(f).x if t.y < f.y else edges(f).y
					m.z = float(maxi(t.y, f.y))
				elif wet(f) != wet(t):
					m.y = maxf(a.y, b.y)
				out.append({"at": m, "sink": (sink(f) + sink(t)) * 0.5, "climb": false})
		out.append({"at": stand(t), "sink": sink(t), "climb": ladder(t)})
	return out


## Nearest tile column a ray meets: its top, or the side of a raised tile.
func pick(o: Vector3, d: Vector3) -> Vector2i:
	var best: Vector2i = NONE
	var near: float = INF
	for y: int in range(size.y):
		for x: int in range(size.x):
			var k: float = _column(Vector2i(x, y), o, d)
			if k < near:
				near = k
				best = Vector2i(x, y)
	return best


func _column(t: Vector2i, o: Vector3, d: Vector3) -> float:
	var a: float = 0.0
	var b: float = INF
	for axis: int in [0, 2]:
		var lo: float = float(t.x if axis == 0 else t.y)
		if absf(d[axis]) < 1e-7:
			if o[axis] < lo or o[axis] > lo + 1.0:
				return INF
			continue
		var p: float = (lo - o[axis]) / d[axis]
		var q: float = (lo + 1.0 - o[axis]) / d[axis]
		a = maxf(a, minf(p, q))
		b = minf(b, maxf(p, q))
	if a >= b:
		return INF
	var e: Vector2 = edges(t)
	var slope: float = e.x - e.y            # y + slope * z = level
	var level: float = e.x + slope * float(t.y)
	var above: float = o.y + d.y * a + slope * (o.z + d.z * a) - level
	if above <= 0.0:
		return a
	var fall: float = d.y + slope * d.z
	if fall >= 0.0:
		return INF
	var hit: float = a - above / fall
	return hit if hit <= b else INF
