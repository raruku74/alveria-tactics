extends RefCounted
## The rules side of the stage: reads the map JSON and answers what the board says, for fire, trodden grass
## and the herd as they stand now. Swap data/map_altan_white_horse_camp.json for another map and this file needs no change.

const NONE: Vector2i = Vector2i(-1, -1)
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var size: Vector2i
var step: float
var title: String
var moved: Dictionary = {}           ## states that hold now, by the names in the legend: "herd_east", "herd_west"
var over: Dictionary = {}            ## tile -> what has become of it, a name under "when" in the legend: "burning", "burnt", "flat"
var _shut: Dictionary = {}           ## borders between two tiles where a fence stands
var _rows: PackedStringArray = PackedStringArray()
var _legend: Dictionary


func _init(map: Dictionary) -> void:
	size = Vector2i(int(map["dimensions"]["width"]), int(map["dimensions"]["height"]))
	step = float(map["elevation_step_m"])
	title = str(map["display_name"])
	_legend = map["tile_legend"]
	for r: Variant in map["grid_rows"]:
		_rows.append(str(r))
	for f: Array in map.get("fences", {}).get("lines", []):
		var a: Vector2i = Vector2i(int(f[0]), int(f[1]))
		var b: Vector2i = Vector2i(int(f[2]), int(f[3]))
		for x: int in range(a.x, b.x):
			_bar(Vector2i(x, a.y - 1), Vector2i(x, a.y))
		for y: int in range(a.y, b.y):
			_bar(Vector2i(a.x - 1, y), Vector2i(a.x, y))


func _bar(a: Vector2i, b: Vector2i) -> void:
	_shut[[a, b]] = true
	_shut[[b, a]] = true


func has(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < size.x and t.y < size.y


func symbol(t: Vector2i) -> String:
	return _rows[t.y][t.x] if has(t) else " "


## What the map says about a tile right now: the plain entry, changed by whatever has been moved.
func rule(t: Vector2i) -> Dictionary:
	var l: Dictionary = _legend[symbol(t)]
	for id: String in l.get("states", {}):
		if moved.get(id, false):
			return l.merged(l["states"][id], true)
	if over.has(t):
		return l.merged(l.get("when", {}).get(over[t], {}), true)
	return l


## True for tiles that can change under one's feet.
func moves(t: Vector2i) -> bool:
	return _legend[symbol(t)].has("states") or _legend[symbol(t)].has("when")


## 燃えるもの: tall grass, or wood that the fire can reach.
func fuel(t: Vector2i) -> bool:
	return has(t) and not over.has(t) and (bool(_legend[symbol(t)].get("fuel", false)) or bool(_legend[symbol(t)].get("burns", false)))


## Fire stops at it: it burns, but hands nothing on beyond.
func stops_fire(t: Vector2i) -> bool:
	return bool(_legend[symbol(t)].get("burns", false))


func avoid(t: Vector2i) -> int:
	return int(rule(t).get("avoid", 0))


func passable(t: Vector2i, kind: String = "infantry") -> bool:
	return has(t) and bool(rule(t)["passable"][kind])


## True for tiles that can be walked on in one state or another.
func ever(t: Vector2i) -> bool:
	var l: Dictionary = _legend[symbol(t)]
	if bool(l["passable"]["infantry"]):
		return true
	for q: Dictionary in l.get("states", {}).values() + l.get("when", {}).values():
		if bool(q.get("passable", l["passable"])["infantry"]):
			return true
	return false


func cost(t: Vector2i, kind: String = "infantry") -> int:
	var l: Dictionary = rule(t)
	return int(l.get("cavalry_move_cost", l["move_cost"]) if kind == "cavalry" else l["move_cost"])


func terrain(t: Vector2i) -> String:
	return str(rule(t)["terrain"])


func _levels(t: Vector2i) -> Array:
	var l: Dictionary = rule(t)
	return l["connects_elevations"] if l.has("connects_elevations") else [l["elevation"]]


## Two neighbours are joined when they share a level and no fence stands between them; slopes own two levels, in steps of a half.
func joined(a: Vector2i, b: Vector2i) -> bool:
	if _shut.has([a, b]):
		return false
	for v: Variant in _levels(a):
		for w: Variant in _levels(b):
			if is_equal_approx(float(v), float(w)):
				return true
	return false


func height(t: Vector2i) -> float:
	return float(rule(t)["elevation"]) * step


## Everything a walker reaches with so many points: tile -> points spent.
func reach(from: Vector2i, points: int, taken: Dictionary = {}, kind: String = "infantry", came: Dictionary = {}) -> Dictionary:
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
			var c: int = int(out[t]) + cost(n, kind)
			if c <= points and (not out.has(n) or c < int(out[n])):
				out[n] = c
				came[n] = t
				if not open.has(n):
					open.append(n)
	return out


## The cheapest way from a tile to one of the goals, without the first tile. Empty when there is none or one already stands there.
func way(from: Vector2i, goals: Array[Vector2i], taken: Dictionary = {}) -> Array[Vector2i]:
	var came: Dictionary = {}
	var cost_to: Dictionary = reach(from, 999, taken, "infantry", came)
	var best: Vector2i = NONE
	for g: Vector2i in goals:
		if cost_to.has(g) and (best == NONE or int(cost_to[g]) < int(cost_to[best])):
			best = g
	var out: Array[Vector2i] = []
	if best == NONE:
		return out
	var t: Vector2i = best
	while t != from:
		out.push_front(t)
		t = came[t]
	return out


## True when one can get from a tile to one of the goals now.
func leads(from: Vector2i, goals: Array[Vector2i], taken: Dictionary = {}) -> bool:
	return goals.has(from) or not way(from, goals, taken).is_empty()


## Tiles that can be struck from any reached tile, without the reached ones.
func strike(from: Dictionary, reach_tiles: int) -> Dictionary:
	var out: Dictionary = {}
	for t: Vector2i in from:
		for dx: int in range(-reach_tiles, reach_tiles + 1):
			for dy: int in range(-reach_tiles, reach_tiles + 1):
				var n: Vector2i = t + Vector2i(dx, dy)
				var far: int = absi(dx) + absi(dy)
				if far == 0 or far > reach_tiles or from.has(n) or not passable(n):
					continue
				if absf(height(n) - height(t)) <= step * 1.01:
					out[n] = true
	return out


## The nearest firm tile out of those one can walk to (near = what reach() gave before anything moved), for people who stand where fire or horses come.
## clear = tiles that will not do either, for instance the way of the herd.
func refuge(from: Vector2i, taken: Dictionary, near: Dictionary, clear: Dictionary = {}) -> Vector2i:
	var best: Vector2i = NONE
	for t: Vector2i in near:
		if t != from and passable(t) and not taken.has(t) and not clear.has(t) and not _legend[symbol(t)].has("states"):
			if best == NONE or int(near[t]) < int(near[best]) or int(near[t]) == int(near[best]) and Vector2(t - from).length() < Vector2(best - from).length():
				best = t
	return best
