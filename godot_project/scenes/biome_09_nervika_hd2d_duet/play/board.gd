extends RefCounted
## The rules side of the stage: reads the map JSON and answers what the board says. Swap data/map_nervika_winter_store.json for another map and
## this file needs no change.

const NONE: Vector2i = Vector2i(-1, -1)
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var size: Vector2i
var step: float
var title: String
var _rows: PackedStringArray = PackedStringArray()
var _legend: Dictionary
var _slide: Dictionary               ## 雪滑り坂 (proposal): down_cost, up_cost, direction, see the map JSON


func _init(map: Dictionary) -> void:
	size = Vector2i(int(map["dimensions"]["width"]), int(map["dimensions"]["height"]))
	step = float(map["elevation_step_m"])
	title = str(map["display_name"])
	_legend = map["tile_legend"]
	_slide = map.get("slide_rule", {})
	for r: Variant in map["grid_rows"]:
		_rows.append(str(r))


func has(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < size.x and t.y < size.y


func symbol(t: Vector2i) -> String:
	return _rows[t.y][t.x] if has(t) else " "


func passable(t: Vector2i, kind: String = "infantry") -> bool:
	return has(t) and bool(_legend[symbol(t)]["passable"][kind])


func cost(t: Vector2i, kind: String = "infantry") -> int:
	var l: Dictionary = _legend[symbol(t)]
	return int(l.get("cavalry_move_cost", l["move_cost"]) if kind == "cavalry" else l["move_cost"])


func terrain(t: Vector2i) -> String:
	return str(_legend[symbol(t)]["terrain"])


func _levels(t: Vector2i) -> Array:
	var l: Dictionary = _legend[symbol(t)]
	return l["connects_elevations"] if l.has("connects_elevations") else [l["elevation"]]


## Two neighbours are joined when they share a level; stairs and ramps own two.
func joined(a: Vector2i, b: Vector2i) -> bool:
	for v: Variant in _levels(a):
		for w: Variant in _levels(b):
			if is_equal_approx(float(v), float(w)):
				return true
	return false


func height(t: Vector2i) -> float:
	return float(_legend[symbol(t)]["elevation"]) * step


func is_slide(t: Vector2i) -> bool:
	return has(t) and bool(_legend[symbol(t)].get("slide", false))


## 雪滑り坂: whoever steps on the slope from above glides down the same column to its foot. Returns that tile, or NONE when a step from
## a to b is no slide or somebody stands in the way.
func slide_end(a: Vector2i, b: Vector2i, taken: Dictionary = {}) -> Vector2i:
	if _slide.is_empty() or not is_slide(b):
		return NONE
	var down: Vector2i = Vector2i(int(_slide["direction"][0]), int(_slide["direction"][1]))
	if b - a != down:
		return NONE
	var t: Vector2i = b
	while is_slide(t):
		if taken.has(t):
			return NONE
		t += down
	return t if passable(t) and not taken.has(t) else NONE


## Points it takes to go from a to its neighbour b.
func step_cost(a: Vector2i, b: Vector2i, kind: String = "infantry") -> int:
	if is_slide(b) and not _slide.is_empty() and height(b) > height(a):
		return int(_slide["up_cost"])
	return cost(b, kind)


## Everything a walker reaches with so many points: tile -> points spent.
func reach(from: Vector2i, points: int, taken: Dictionary = {}, kind: String = "infantry") -> Dictionary:
	var out: Dictionary = {from: 0}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var best: int = 0
		for i: int in range(open.size()):
			if out[open[i]] < out[open[best]]:
				best = i
		var t: Vector2i = open.pop_at(best)
		for d: Vector2i in SIDES:
			var n: Vector2i = t + d
			if not passable(n, kind) or not joined(t, n) or taken.has(n):
				continue
			var c: int = int(out[t]) + step_cost(t, n, kind)
			if is_slide(n) and height(n) < height(t):
				n = slide_end(t, n, taken)
				c = int(out[t]) + int(_slide.get("down_cost", 1))
				if n == NONE:
					continue
			if c <= points and (not out.has(n) or c < int(out[n])):
				out[n] = c
				if not open.has(n):
					open.append(n)
	return out


## Tiles that can be struck from any reached tile, without the reached ones.
func strike(moves: Dictionary, reach_tiles: int) -> Dictionary:
	var out: Dictionary = {}
	for t: Vector2i in moves:
		for dx: int in range(-reach_tiles, reach_tiles + 1):
			for dy: int in range(-reach_tiles, reach_tiles + 1):
				var n: Vector2i = t + Vector2i(dx, dy)
				var far: int = absi(dx) + absi(dy)
				if far == 0 or far > reach_tiles or moves.has(n) or not passable(n):
					continue
				if absf(height(n) - height(t)) <= step * 1.01:
					out[n] = true
	return out
