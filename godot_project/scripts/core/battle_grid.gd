extends RefCounted
## Logical cells use the map's (x, y) contract. Only mutable terrain goes in snapshots.
## Occupancy values: true = blocks transit, false = ally (transit only).

const NONE := Vector2i(-1, -1)
const STEPS: Array[Vector2i] = [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]

var size: Vector2i
var legend: Dictionary
var cells: Dictionary[Vector2i, Dictionary] = {}
var obstacles: Dictionary = {}
var chests: Dictionary = {}
var water_tiles: Dictionary = {}


func _init(map: Dictionary) -> void:
	size = Vector2i(int(map.dimensions.width), int(map.dimensions.height))
	legend = map.tile_legend
	for y: int in size.y:
		for x: int in size.x:
			var pos: Vector2i = Vector2i(x, y)
			var tile: Dictionary = legend[map.grid_rows[y][x]]
			cells[pos] = tile
			if tile.has("destructible_hp"):
				obstacles[pos] = int(tile.destructible_hp)
	for chest: Dictionary in map.chests:
		chests[Vector2i(int(chest.x), int(chest.y))] = chest


func tile(pos: Vector2i) -> Dictionary:
	if water_tiles.has(pos):
		return legend[water_tiles[pos]]
	var base: Dictionary = cells.get(pos, {})
	if base.has("becomes_tile_on_destroy") and not obstacles.has(pos):
		return legend[base.becomes_tile_on_destroy]
	return base


func elevation(pos: Vector2i) -> float:
	return float(tile(pos).elevation)


static func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


func step_cost(origin: Vector2i, dest: Vector2i, movement: String) -> int:
	if distance(origin, dest) != 1 or not cells.has(origin) or not cells.has(dest):
		return -1
	var a: Dictionary = tile(origin)
	var b: Dictionary = tile(dest)
	if not a.passable.get(movement, false) or not b.passable.get(movement, false):
		return -1
	if movement == "flier":
		return 1
	if a.elevation != b.elevation:
		var up: Array = a.get("connects_elevations", [])
		var down: Array = b.get("connects_elevations", [])
		if not (b.elevation in up or a.elevation in down):
			return -1
	return int(b.get(movement + "_move_cost", b.move_cost))


func reachable(start: Vector2i, movement: String, budget: int, occupancy: Dictionary = {}) -> Dictionary:
	var costs: Dictionary = _search(start, movement, budget, occupancy, NONE).costs
	for other: Vector2i in occupancy:
		if other != start:
			costs.erase(other)
	return costs


func path(start: Vector2i, goal: Vector2i, movement: String, budget: int = 9999,
		occupancy: Dictionary = {}) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not cells.has(goal) or (goal != start and occupancy.has(goal)):
		return result
	var found: Dictionary = _search(start, movement, budget, occupancy, goal)
	if found.costs.has(goal):
		var pos: Vector2i = goal
		result.append(pos)
		while pos != start:
			pos = found.parents[pos]
			result.append(pos)
		result.reverse()
	return result


## Multi-source reverse Dijkstra. The cost of entering a tile belongs to the
## forward step, including on the final step into a goal.
func costs_to(goals: Array[Vector2i], movement: String) -> Dictionary:
	return _search(NONE, movement, 2147483647, {}, NONE, goals).costs


## A* for a single destination, Dijkstra (h = 0) for a full movement flood.
## The minimum step cost is one. Dictionary insertion order resolves equal-cost routes.
func _search(start: Vector2i, movement: String, budget: int, occupancy: Dictionary,
		goal: Vector2i, reverse_goals: Array[Vector2i] = []) -> Dictionary:
	var costs: Dictionary = {}
	var parents: Dictionary = {}
	var frontier: Dictionary = {}
	for end: Vector2i in reverse_goals:
		costs[end] = 0
		frontier[end] = 0
	if cells.has(start) and budget >= 0 and tile(start).passable.get(movement, false):
		costs[start] = 0
		frontier[start] = 0
	while not frontier.is_empty():
		var pos: Vector2i = NONE
		var best: int = 2147483647
		for cell: Vector2i in frontier:
			if frontier[cell] < best:
				best = frontier[cell]
				pos = cell
		if pos == goal:
			break
		frontier.erase(pos)
		for delta: Vector2i in STEPS:
			var dest: Vector2i = pos + delta
			if occupancy.get(dest, false):
				continue
			var step := step_cost(pos, dest, movement) if reverse_goals.is_empty() else step_cost(dest, pos, movement)
			var cost: int = costs[pos] + step
			if step < 0 or cost > budget or cost >= costs.get(dest, 2147483647):
				continue
			costs[dest] = cost
			parents[dest] = pos
			frontier[dest] = cost + (distance(dest, goal) if goal != NONE else 0)
	return {"costs": costs, "parents": parents}


func range_bonus(origin: Vector2i, target: Vector2i, weapon: Dictionary) -> int:
	return int(weapon.family == "bow" and elevation(origin) - elevation(target) >= 1.0)


func in_range(origin: Vector2i, target: Vector2i, weapon: Dictionary, art: Dictionary = {}) -> bool:
	if weapon.is_empty() or not cells.has(origin) or not cells.has(target):
		return false
	var dist: int = distance(origin, target)
	var limit: int = int(weapon.max) + int(art.get("extra_range", 0))
	limit += range_bonus(origin, target, weapon)
	return dist >= int(weapon.min) and dist <= limit


func targets(origin: Vector2i, weapon: Dictionary, art: Dictionary = {}) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if weapon.is_empty():
		return result
	var radius: int = int(weapon.max) + int(art.get("extra_range", 0))
	if weapon.family == "bow":
		radius += 1
	for y: int in range(maxi(0, origin.y - radius), mini(size.y, origin.y + radius + 1)):
		var width: int = radius - absi(origin.y - y)
		for x: int in range(maxi(0, origin.x - width), mini(size.x, origin.x + width + 1)):
			var pos: Vector2i = Vector2i(x, y)
			if in_range(origin, pos, weapon, art):
				result.append(pos)
	return result
