extends RefCounted
## The rules side of the stage: reads the map JSON (as packed by tools/pack.gd) and answers what the board says right now.
## Two switches change it, exactly as "state_changes" in the JSON describes them: D -> ~ (bridge up) and m -> * (pour).

const NONE: Vector2i = Vector2i(-1, -1)
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const UP_STATE: String = "跳ね橋・上"
const POUR_STATE: String = "鋳込み中"
const BROKEN_STATE: String = "城門を破った後"

var size: Vector2i
var step: float
var title: String
var bridge_up: bool = false
var pouring: bool = false
var gate_broken: bool = false        ## not used by the stage, kept for the reach check
var _rows: PackedStringArray = PackedStringArray()
var _legend: Dictionary
var _changes: Dictionary
var spawns: Array = []


func _init(map: Dictionary) -> void:
	size = Vector2i(int(map["dimensions"]["width"]), int(map["dimensions"]["height"]))
	step = float(map["elevation_step_m"])
	title = str(map["display_name"])
	_legend = map["tile_legend"]
	_changes = map["state_changes"]
	spawns = map["player_spawns"]
	for r: Variant in map["grid_rows"]:
		_rows.append(str(r))


func has(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < size.x and t.y < size.y


## The symbol printed on the map.
func plain(t: Vector2i) -> String:
	return _rows[t.y][t.x] if has(t) else " "


## The symbol that counts now.
func symbol(t: Vector2i) -> String:
	var s: String = plain(t)
	if bridge_up:
		s = (_changes[UP_STATE] as Dictionary).get(s, s)
	if pouring:
		s = (_changes[POUR_STATE] as Dictionary).get(s, s)
	if gate_broken:
		s = (_changes[BROKEN_STATE] as Dictionary).get(s, s)
	return s


func passable(t: Vector2i, kind: String = "infantry") -> bool:
	return has(t) and bool(_legend[symbol(t)]["passable"][kind])


func cost(t: Vector2i) -> int:
	return int(_legend[symbol(t)]["move_cost"])


func terrain(t: Vector2i) -> String:
	return str(_legend[symbol(t)]["terrain"])


func _levels(t: Vector2i) -> Array:
	var l: Dictionary = _legend[symbol(t)]
	return l["connects_elevations"] if l.has("connects_elevations") else [l["elevation"]]


## Two neighbours are joined when they share a level; stairs, ramps and ladders own two.
func joined(a: Vector2i, b: Vector2i) -> bool:
	for v: Variant in _levels(a):
		for w: Variant in _levels(b):
			if is_equal_approx(float(v), float(w)):
				return true
	return false


## Heights in metres at the north and the south edge of a tile.
func edges(t: Vector2i) -> Vector2:
	var l: Dictionary = _legend[plain(t)]
	if l.has("connects_elevations"):
		return Vector2(float(l["connects_elevations"][1]), float(l["connects_elevations"][0])) * step
	return Vector2.ONE * float(l["elevation"]) * step


func height(t: Vector2i) -> float:
	var e: Vector2 = edges(t)
	return (e.x + e.y) * 0.5


func center(t: Vector2i) -> Vector3:
	return Vector3(float(t.x) + 0.5, height(t), float(t.y) + 0.5)


## Where the feet go: beside the crate, the winch or the wheel that shares the tile.
func stand(t: Vector2i) -> Vector3:
	var z: float = 0.5
	match plain(t):
		"O", "o", "P", "k", "c", "w", "n":
			z = 0.78
		"a":
			z = 0.80
		"Q":
			z = 0.70
	var e: Vector2 = edges(t)
	var rough: float = 0.035 if plain(t) in ".of" else 0.0
	return Vector3(float(t.x) + 0.5, lerpf(e.x, e.y, z) + rough + (0.06 if plain(t) == "F" else 0.0), float(t.y) + z)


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
			var c: int = int(out[t]) + cost(n)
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
				if far == 0 or far > reach_tiles or moves.has(n) or not passable(n, "flier") or symbol(n) in "~*":
					continue
				if absf(height(n) - height(t)) <= step * 1.01:
					out[n] = true
	return out


## Nearest free tile on solid ground; prefer() may rank candidates (smaller is better).
func refuge(from: Vector2i, taken: Dictionary, prefer: Callable = Callable()) -> Vector2i:
	var best: Vector2i = NONE
	var least: float = INF
	for y: int in range(size.y):
		for x: int in range(size.x):
			var t: Vector2i = Vector2i(x, y)
			if not passable(t) or taken.has(t) or plain(t) in "Dm":
				continue
			var d: float = Vector2(t - from).length() + absf(height(t) - height(from)) * 4.0
			if prefer.is_valid():
				d += float(prefer.call(t))
			if d < least:
				least = d
				best = t
	return best
