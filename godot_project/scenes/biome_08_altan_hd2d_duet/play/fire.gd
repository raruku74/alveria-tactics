extends RefCounted
## 野火の決まり（提案・未承認）: how fire runs through tall grass, turn by turn. Only rules, no pictures: the numbers stand in the map JSON ("fire_rule"), the grass in its
## legend ("fuel", "burns"). A turn: whatever burns now burns out, and what lies downwind of it catches fire.
##
##   fire.light(tiles)            sets tiles alight; gives those that really caught
##   fire.next(wind)              what will catch fire in the coming turn: ask it first, so that people can step aside
##   fire.turn(wind)              goes on by one turn
##   Grass that the flames would close in on all sides catches fire at the same moment, so nobody is ever shut in by them.

const Board := preload("res://scenes/biome_08_altan_hd2d_duet/play/board.gd")

var board: Board
var burning: Array[Vector2i] = []
var down: int = 2
var side: int = 1
var up: int = 0
var smoke: int = 3
signal changed(t: Vector2i, now: String)          ## "burning", "burnt", "flat" or ""


func _init(b: Board, map: Dictionary) -> void:
	board = b
	var r: Dictionary = map.get("fire_rule", {})
	down = int(r.get("spreads", {}).get("downwind", 2))
	side = int(r.get("spreads", {}).get("sideways", 1))
	up = int(r.get("spreads", {}).get("upwind", 0))
	smoke = int(r.get("smoke", {}).get("tiles_downwind", 3))


func burns() -> bool:
	return not burning.is_empty()


func _put(t: Vector2i, now: String) -> void:
	if now == "":
		board.over.erase(t)
	else:
		board.over[t] = now
	changed.emit(t, now)


func light(tiles: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for t: Vector2i in tiles:
		if board.fuel(t):
			out.append(t)
	for t: Vector2i in closed(out):
		out.append(t)
	for t: Vector2i in out:
		_put(t, "burning")
		burning.append(t)
	return out


func next(wind: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for from: Vector2i in burning:
		for d: Vector2i in Board.SIDES:
			var along: int = d.x * wind.x + d.y * wind.y
			for k: int in range(1, (down if along > 0 else (side if along == 0 else up)) + 1):
				var t: Vector2i = from + d * k
				if not board.fuel(t):
					break
				if not out.has(t):
					out.append(t)
				if board.stops_fire(t):
					break
	out.append_array(closed(out))
	return out


## How many tiles would burn in the end if these were lit now and the wind stayed.
func promise(tiles: Array[Vector2i], wind: Vector2i) -> int:
	var seen: Dictionary = {}
	var list: Array[Vector2i] = tiles.duplicate()
	for t: Vector2i in list:
		seen[t] = true
	var i: int = 0
	while i < list.size():
		var from: Vector2i = list[i]
		i += 1
		for d: Vector2i in Board.SIDES:
			var along: int = d.x * wind.x + d.y * wind.y
			for k: int in range(1, (down if along > 0 else (side if along == 0 else up)) + 1):
				var t: Vector2i = from + d * k
				if not board.fuel(t):
					break
				if not seen.has(t):
					seen[t] = true
					list.append(t)
				if board.stops_fire(t):
					break
	return list.size()


## Grass that would lie in a ring of flames: it burns too.
func closed(new: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if new.is_empty():
		return out
	while true:
		var fire: Dictionary = {}
		for t: Vector2i in new + out:
			fire[t] = true
		var seen: Dictionary = {}
		var areas: Array = []
		for y: int in range(board.size.y):
			for x: int in range(board.size.x):
				var t: Vector2i = Vector2i(x, y)
				if not seen.has(t) and not fire.has(t) and (board.passable(t, "cavalry") or burning.has(t)):
					areas.append(_area(t, fire, seen))
		areas.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size())
		var more: Array[Vector2i] = []
		for a: Array in areas.slice(1):
			for t: Vector2i in a:
				if board.fuel(t):
					more.append(t)
		if more.is_empty():
			return out
		out.append_array(more)
	return out


func _area(from: Vector2i, fire: Dictionary, seen: Dictionary) -> Array:
	var list: Array = [from]
	seen[from] = true
	var i: int = 0
	while i < list.size():
		var t: Vector2i = list[i]
		i += 1
		for d: Vector2i in Board.SIDES:
			var n: Vector2i = t + d
			if board.has(n) and not seen.has(n) and not fire.has(n) and (board.passable(n, "cavalry") or burning.has(n)) and board.joined(t, n):
				seen[n] = true
				list.append(n)
	return list


func turn(wind: Vector2i) -> Array[Vector2i]:
	var new: Array[Vector2i] = next(wind)
	for t: Vector2i in burning:
		_put(t, "burnt")
	burning = new
	for t: Vector2i in new:
		_put(t, "burning")
	return new


## Hooves lay the grass down: it hides nobody and hands no fire on.
func tread(tiles: Array[Vector2i]) -> void:
	for t: Vector2i in tiles:
		if board.fuel(t) and not board.stops_fire(t):
			_put(t, "flat")


## Tiles in the smoke now: bows and magic aim badly there.
func smoky(wind: Vector2i) -> Dictionary:
	var out: Dictionary = {}
	for t: Vector2i in burning:
		for k: int in range(0, smoke + 1):
			if board.has(t + wind * k):
				out[t + wind * k] = true
	return out


func reset() -> void:
	burning.clear()
	for t: Vector2i in board.over.keys():
		_put(t, "")
