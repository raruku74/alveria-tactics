extends RefCounted
## The rules side of the stage: reads the map JSON (as packed by tools/pack.gd) and answers what the board says right now.
## One switch changes it, exactly as "state_changes" in the JSON describes it: the tide (干潮, 中潮, 満潮).
## Heights here are the heights of the rules. How deep a sandbar or a mudflat lies in the picture is up to stage/stage.gd.

const NONE: Vector2i = Vector2i(-1, -1)
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const TIDES: Array[String] = ["干潮", "中潮", "満潮"]
const NEVER: int = 9

var size: Vector2i
var step: float
var title: String
var tide: int = 0                    ## index into TIDES
var spawns: Array = []
var boss: Vector2i
var _rows: PackedStringArray = PackedStringArray()
var _legend: Dictionary
var _changes: Dictionary


func _init(map: Dictionary) -> void:
	size = Vector2i(int(map["dimensions"]["width"]), int(map["dimensions"]["height"]))
	step = float(map["elevation_step_m"])
	title = str(map["display_name"])
	_legend = map["tile_legend"]
	_changes = map["state_changes"]
	spawns = map["player_spawns"]
	boss = Vector2i(int(map["boss_position_draft"][0]), int(map["boss_position_draft"][1]))
	for r: Variant in map["grid_rows"]:
		_rows.append(str(r))


func has(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < size.x and t.y < size.y


## The symbol printed on the map.
func plain(t: Vector2i) -> String:
	return _rows[t.y][t.x] if has(t) else " "


## The symbol that counts at a tide (now, if none is given).
func symbol(t: Vector2i, at: int = -1) -> String:
	var s: String = plain(t)
	return (_changes[TIDES[tide if at < 0 else at]] as Dictionary).get(s, s)


func passable(t: Vector2i, kind: String = "infantry", at: int = -1) -> bool:
	return has(t) and bool(_legend[symbol(t, at)]["passable"][kind])


func cost(t: Vector2i, kind: String = "infantry") -> int:
	var l: Dictionary = _legend[symbol(t)]
	return int(l.get("cavalry_move_cost", l["move_cost"]) if kind == "cavalry" else l["move_cost"])


func terrain(t: Vector2i) -> String:
	return str(_legend[symbol(t)]["terrain"])


## The first tide that takes this tile away from walkers: 1 for the mudflat, 2 for the sandbar, NEVER for shore, rock and sea.
func sinks_at(t: Vector2i) -> int:
	if passable(t, "infantry", 0):
		for i: int in range(1, TIDES.size()):
			if not passable(t, "infantry", i):
				return i
	return NEVER


func _levels(t: Vector2i) -> Array:
	var l: Dictionary = _legend[symbol(t)]
	return l["connects_elevations"] if l.has("connects_elevations") else [l["elevation"]]


## Two neighbours are joined when they share a level; stairs and bridge feet own two.
func joined(a: Vector2i, b: Vector2i) -> bool:
	for v: Variant in _levels(a):
		for w: Variant in _levels(b):
			if is_equal_approx(float(v), float(w)):
				return true
	return false


func height(t: Vector2i) -> float:
	return float(_legend[plain(t)]["elevation"]) * step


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
			var c: int = int(out[t]) + cost(n, kind)
			if c <= points and (not out.has(n) or c < int(out[n])):
				out[n] = c
				if not open.has(n):
					open.append(n)
	return out


## Tiles that can be struck from any reached tile, without the reached ones. Nobody stands on water, so it is left out.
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


## Where the sea may put somebody down at this tide: shore, rock or a sandbar that is still dry. Never a bridge (it is above
## the water), never a boat, never a terrace that cannot be entered from sea level.
func haven(t: Vector2i) -> bool:
	if not passable(t) or plain(t) in "jd":
		return false
	for v: Variant in _levels(t):
		if absf(float(v)) < 0.01:
			return true
	return false


## The rule of the tide (settled by ラルク on 2026-12-25): whoever stands on a tile when it sinks drifts to the nearest safe shore, rock
## or dry sandbar. Proposal for several at once: the shortest way of all is settled first, then the next; on equal ways the one
## named first in the list goes first and takes the tile that lies more to the north, then to the west. from -> to.
func havens(swept: Array[Vector2i], taken: Dictionary) -> Dictionary:
	var pairs: Array = []
	for i: int in range(swept.size()):
		for y: int in range(size.y):
			for x: int in range(size.x):
				var t: Vector2i = Vector2i(x, y)
				if haven(t) and not taken.has(t):
					pairs.append([(t - swept[i]).length_squared(), i, y * size.x + x])
	pairs.sort()
	var out: Dictionary = {}
	var used: Dictionary = {}
	for p: Array in pairs:
		var from: Vector2i = swept[int(p[1])]
		var to: Vector2i = Vector2i(int(p[2]) % size.x, int(p[2]) / size.x)
		if not out.has(from) and not used.has(to):
			out[from] = to
			used[to] = true
	return out
