extends RefCounted
## The rules side of the stage: reads the map JSON and answers what the board says, for the height of the river, the state of the wheat and
## the doors that are open now. Swap data/map_leordia_bell_bridge.json for another map and this file needs no change.

const NONE: Vector2i = Vector2i(-1, -1)
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const WALL: Dictionary = {"terrain": "石蔵の壁", "elevation": 1, "passable": {"infantry": false, "cavalry": false}, "move_cost": 99}

var size: Vector2i
var step: float
var title: String
var water: String = "normal"         ## which of the river_rule states holds
var wheat: Callable = Callable()     ## tile -> "standing", "burning", "burnt" or "" (stage/wheat.gd)
var blocked: Dictionary = {}         ## tiles that a chest stands on or a locked door closes
var shut: Dictionary = {}            ## tiles of rooms nobody has opened: they count as wall and are called so
var _rows: PackedStringArray = PackedStringArray()
var _legend: Dictionary
var _wheat: Dictionary


func _init(map: Dictionary) -> void:
	size = Vector2i(int(map["dimensions"]["width"]), int(map["dimensions"]["height"]))
	step = float(map["elevation_step_m"])
	title = str(map["display_name"])
	_legend = map["tile_legend"]
	_wheat = map.get("wheat_rule", {})
	for r: Variant in map["grid_rows"]:
		_rows.append(str(r))


func has(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < size.x and t.y < size.y


func symbol(t: Vector2i) -> String:
	return _rows[t.y][t.x] if has(t) else " "


## What the map says about a tile right now: the plain entry, changed by the river or the fire.
func rule(t: Vector2i) -> Dictionary:
	if shut.has(t):
		return WALL
	var l: Dictionary = _legend[symbol(t)]
	var over: Dictionary = (l.get("water_states", {}) as Dictionary).get(water, {})
	if bool(l.get("wheat", false)) and wheat.is_valid():
		var s: String = wheat.call(t)
		if s in ["burning", "burnt"]:
			over = _wheat.get(s, {})
	return l if over.is_empty() else l.merged(over, true)


func passable(t: Vector2i, kind: String = "infantry") -> bool:
	return has(t) and not blocked.has(t) and bool(rule(t)["passable"][kind])


func cost(t: Vector2i, kind: String = "infantry") -> int:
	var l: Dictionary = rule(t)
	return int(l.get("cavalry_move_cost", l["move_cost"]) if kind == "cavalry" else l["move_cost"])


## What a tile adds to the chance to dodge, in percent.
func avoid(t: Vector2i) -> int:
	return int(rule(t).get("avoid", 0))


func terrain(t: Vector2i) -> String:
	return str(rule(t)["terrain"])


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


## The nearest tile where one can stand, by steps in any direction; for people whom the river or the fire drives away.
func refuge(from: Vector2i, taken: Dictionary) -> Vector2i:
	var best: Vector2i = NONE
	var far: float = INF
	for y: int in range(size.y):
		for x: int in range(size.x):
			var t: Vector2i = Vector2i(x, y)
			var d: float = Vector2(t - from).length()
			if d < far and passable(t) and not taken.has(t) and not _legend[symbol(t)].has("water_states"):
				far = d
				best = t
	return best
