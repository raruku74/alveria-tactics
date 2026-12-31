extends RefCounted
## State owned by a single battle. No references to views, timers or global RNG.

const Data := preload("res://scripts/core/battle_data.gd")
const Grid := preload("res://scripts/core/battle_grid.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const ESCORT_STEPS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN]

var data: Data
var grid: Grid
var units: Dictionary[String, Unit] = {}
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var turn: int = 1
var phase: String = "player"
var result: String = ""
var convoy: Array = []
var hero_id: String
var boss_id: String
var events: Array = []
var bases: Dictionary = {}
var captured: String = ""
var hold_turns: int = 0
var diverted: bool = false
var warnings: Array = []
var reserves: Dictionary = {}
var bridges: Dictionary = {}
var escorts: Dictionary = {}
var escort_goals: Array[Vector2i] = []
var turn_limit: int = 0


func _init(catalog: Data) -> void:
	data = catalog
	grid = Grid.new(data.map)
	rng.seed = int(data.chapter.seed)
	hero_id = data.map.objectives.defeat.target_unit_id
	var victory: Dictionary = data.map.objectives.victory
	boss_id = victory.target_unit_id if victory.type == "defeat_boss" else ""
	if victory.type == "defend":
		hold_turns = int(victory.turns)
		for point: Dictionary in victory.points:
			bases[point.id] = Data.position_of(point)
	for spawn: Dictionary in data.map.player_spawns:
		units[spawn.unit_id] = Unit.new(data, spawn, "player")
	for spawn: Dictionary in data.map.enemies:
		units[spawn.unit_id] = Unit.new(data, spawn, "enemy")
	for bridge: Dictionary in data.map.get("bridges", []):
		var cells: Array[Vector2i] = []
		for cell: Dictionary in bridge.cells:
			cells.append(Data.position_of(cell))
		bridges[bridge.id] = {"lever": Data.position_of(bridge.lever), "cells": cells,
				"deck": bridge.deck, "down": false, "enemy_operable": bridge.get("enemy_operable",
						data.map.get("bridge_rules", {}).get(bridge.id, {}).get("enemy_operable", false))}
	if victory.type == "escort":
		turn_limit = int(victory.turns)
		for goal: Dictionary in victory.goals:
			escort_goals.append(Data.position_of(goal))
		for spawn: Dictionary in data.map.escorts:
			units[spawn.unit_id] = Unit.new(data, spawn, "player")
			escorts[spawn.unit_id] = {"paused": false, "arrived": false}
	var waves: Dictionary = data.map.get("reinforcements", {})
	if waves.get("enabled", false):
		for spawn: Dictionary in waves.entries:
			reserves[spawn.unit_id] = spawn
	_update_field()


func snapshot() -> Dictionary:
	var actors: Dictionary = {}
	for unit: Unit in units.values():
		actors[unit.id] = unit.snapshot()
	var saved := {
		"turn": turn, "phase": phase, "result": result, "rng": rng.state, "units": actors,
		"convoy": convoy.duplicate(true), "chests": grid.chests.duplicate(true),
		"obstacles": grid.obstacles.duplicate(), "events": events.duplicate(true)
	}
	if hold_turns > 0 or not reserves.is_empty() or data.map.has("diversion"):
		saved.field = {"captured": captured, "diverted": diverted, "warnings": warnings.duplicate(true),
				"water": grid.water_tiles.duplicate()}
	if not escorts.is_empty():
		saved.escorts = escorts.duplicate(true)
	if not bridges.is_empty():
		saved.bridges = {}
		for id: String in bridges:
			saved.bridges[id] = bridges[id].down
	return saved


func restore(saved: Dictionary) -> void:
	turn = saved.turn
	phase = saved.phase
	result = saved.result
	rng.state = saved.rng
	if saved.has("escorts"):
		escorts = saved.escorts.duplicate(true)
	for id: String in bridges:
		_apply_bridge(id, saved.bridges[id])
	if saved.has("field"):
		captured = saved.field.captured
		diverted = saved.field.diverted
		warnings = saved.field.warnings.duplicate(true)
		grid.water_tiles = saved.field.water.duplicate()
		for id: String in reserves:
			units.erase(id)
		# Rebuild in actual arrival order, including delayed entries, for AI ties.
		for id: String in saved.units:
			if reserves.has(id):
				units[id] = Unit.new(data, reserves[id], "enemy")
	for id: String in units:
		units[id].restore(saved.units[id])
	convoy = saved.convoy.duplicate(true)
	grid.chests = saved.chests.duplicate(true)
	grid.obstacles = saved.obstacles.duplicate()
	events = saved.events.duplicate(true)


## Delivered actors keep their final position and HP for the result and replay,
## but vacate the board immediately, even for a single shared destination.
func deployed(unit: Unit) -> bool:
	return unit.alive() and (not escorts.has(unit.id) or not escorts[unit.id].arrived)


func unit_at(pos: Vector2i) -> Unit:
	for unit: Unit in units.values():
		if unit.pos == pos and deployed(unit):
			return unit
	return null


func living(team: String) -> Array[Unit]:
	var result_units: Array[Unit] = []
	for unit: Unit in units.values():
		if unit.team == team and deployed(unit):
			result_units.append(unit)
	return result_units


func ready(unit: Unit) -> bool:
	return result == "" and unit != null and unit.team == phase and unit.alive() and not escorts.has(unit.id) \
			and not unit.acted and not unit.statuses.has("sleep") and turn > unit.spawn_turn


func remaining() -> int:
	var count: int = 0
	for unit: Unit in units.values():
		if ready(unit):
			count += 1
	return count


func adjacent_ally(unit: Unit, pos: Vector2i) -> bool:
	for ally: Unit in units.values():
		if ally != unit and ally.team == unit.team and deployed(ally) and Grid.distance(pos, ally.pos) == 1:
			return true
	return false


func occupancy(mover: Unit) -> Dictionary:
	var occupied: Dictionary = {}
	for other: Unit in units.values():
		if other != mover and deployed(other):
			occupied[other.pos] = other.team != mover.team
	return occupied


func movement_budget(unit: Unit) -> int:
	var near: bool = not unit.skills.is_empty() and adjacent_ally(unit, unit.pos)
	return unit.movement_points(phase, near)


func destinations(unit: Unit) -> Dictionary:
	if not unit.alive() or unit.statuses.has("sleep") or escorts.has(unit.id):
		return {}
	var leash: int = int(unit.spec.get("leash", 0 if unit.ai == "guard" else -1))
	if unit.move_locked or leash == 0:
		return {unit.pos: 0}
	var area: Dictionary = grid.reachable(unit.pos, unit.job.movement, movement_budget(unit), occupancy(unit))
	if leash > 0:
		for dest: Vector2i in area.keys():
			if Grid.distance(dest, unit.home) > leash:
				area.erase(dest)
	return area


func canto_budget(unit: Unit, spent: int) -> int:
	# Equipping a movement bonus mid-turn cannot refund the approach.
	var limit: int = unit.canto_left if unit.move_locked else int(unit.job.get("canto", 0))
	if limit <= 0:
		return 0
	var cost: int = unit.move_spent if unit.move_locked else spent
	return clampi(movement_budget(unit) - cost, 0, limit)


func canto(unit: Unit, from: Vector2i, spent: int) -> Dictionary:
	var budget: int = canto_budget(unit, spent)
	if budget <= 0:
		return {}
	return grid.reachable(from, unit.job.movement, budget, occupancy(unit))


func convoy_access(unit: Unit, to: Vector2i = Grid.NONE) -> bool:
	var hero: Unit = units[hero_id]
	return unit.team == "player" and unit.alive() and not escorts.has(unit.id) and hero.alive() and \
			(unit == hero or Grid.distance(unit.pos if to == Grid.NONE else to, hero.pos) <= 1)


func collect(unit: Unit) -> void:
	var chest: Dictionary = grid.chests.get(unit.pos, {})
	if unit.team != "player" or chest.is_empty() or chest.locked:
		return
	grid.chests.erase(unit.pos)
	var item: Dictionary = data.new_item(data.reward_id(chest))
	var send: bool = unit.inventory.size() >= data.rules.max_items \
			or (data.weapons.has(item.id) and not unit.can_equip(data.weapons[item.id]))
	if send:
		convoy.append(item)
	else:
		unit.inventory.append(item)
		if unit.equipped < 0 or unit.inventory.size() == 1:
			unit.select_available()
	events.append({"kind": "chest", "unit": unit.id, "item": item.id, "convoy": send})


func fallen(unit: Unit) -> void:
	if unit.alive() or unit.lost != "":
		return
	unit.lost = "retreat" if unit.spec.get("story_essential", false) else "lost"
	unit.stance = {}
	if unit.team == "player":
		convoy.append_array(unit.inventory)
		unit.inventory = []
		unit.equipped = -1
		if unit.accessory_id != "":
			convoy.append({"id": unit.accessory_id, "accessory": true})
			unit.accessory_id = ""
	if unit.id == hero_id or escorts.has(unit.id) or unit.spec.get("vip", false):
		result = "defeat"
	elif unit.id == boss_id:
		result = "victory"
	events.append({"kind": unit.lost, "unit": unit.id})


func bridge_clear(id: String) -> bool:
	if not bridges.has(id):
		return false
	for pos: Vector2i in bridges[id].cells:
		if unit_at(pos) != null:
			return false
	return true


func toggle_bridge(id: String, operator_id: String) -> void:
	if bridge_clear(id):
		_apply_bridge(id, not bridges[id].down)
		events.append({"kind": "bridge", "unit": operator_id, "bridge": id, "down": bridges[id].down})


func _apply_bridge(id: String, down: bool) -> void:
	var bridge: Dictionary = bridges[id]
	bridge.down = down
	for pos: Vector2i in bridge.cells:
		var symbol: String = bridge.deck if down else data.map.grid_rows[pos.y][pos.x]
		grid.cells[pos] = grid.legend[symbol]


## A strict cost descent prevents cycles. Prefer free equal-cost steps, but
## never divert onto a longer route because a temporary blocker is present.
func _escort_route(unit: Unit, costs: Dictionary, occupied: Dictionary) -> Array[Vector2i]:
	var pos := unit.pos
	var route: Array[Vector2i] = [pos]
	while costs.get(pos, 0) > 0:
		var next := Grid.NONE
		for delta: Vector2i in ESCORT_STEPS:
			var dest := pos + delta
			if not costs.has(dest):
				continue
			var step := grid.step_cost(pos, dest, unit.job.movement)
			if step <= 0 or costs[dest] + step != costs[pos]:
				continue
			next = dest
			if not occupied.has(dest):
				break
		if next == Grid.NONE:
			break
		pos = next
		route.append(pos)
	return route


func escort_preview() -> Dictionary:
	var plans: Dictionary = {}
	if escorts.is_empty():
		return plans
	var occupied: Dictionary = {}
	for actor: Unit in units.values():
		if deployed(actor):
			occupied[actor.pos] = actor.id
	var fields: Dictionary = {}
	var order := escorts.keys()
	var distances: Dictionary = {}
	for id: String in order:
		var unit := units[id]
		var movement: String = unit.job.movement
		if not fields.has(movement):
			fields[movement] = grid.costs_to(escort_goals, movement)
		distances[id] = fields[movement].get(unit.pos, 2147483647)
	order.sort_custom(func(a: String, b: String) -> bool:
		return a < b if distances[a] == distances[b] else distances[a] < distances[b])
	for id: String in order:
		var unit := units[id]
		var status: Dictionary = escorts[id]
		var route := _escort_route(unit, fields[unit.job.movement], occupied)
		var path: Array[Vector2i] = [unit.pos]
		var plan := {"unit": id, "route": route, "path": path, "to": unit.pos,
				"paused": status.paused, "arrived": status.arrived, "blocked_by": ""}
		plans[id] = plan
		if not deployed(unit) or status.paused or phase != "player" or result != "":
			continue
		var budget := movement_budget(unit)
		occupied.erase(unit.pos)
		for i: int in range(1, route.size()):
			budget -= grid.step_cost(route[i - 1], route[i], unit.job.movement)
			if budget < 0:
				break
			if occupied.has(route[i]):
				plan.blocked_by = occupied[route[i]]
				break
			path.append(route[i])
			plan.to = route[i]
		if plan.to not in escort_goals:
			occupied[plan.to] = id
	return plans


func advance_escorts() -> void:
	if escorts.is_empty():
		return
	var complete := true
	for plan: Dictionary in escort_preview().values():
		if plan.arrived:
			continue
		var unit := units[plan.unit]
		unit.pos = plan.to
		escorts[unit.id].arrived = unit.pos in escort_goals
		complete = complete and escorts[unit.id].arrived
		events.append({"kind": "escort", "unit": unit.id, "path": plan.path, "to": unit.pos,
				"arrived": escorts[unit.id].arrived, "blocked_by": plan.blocked_by})
	if complete:
		result = "victory"


func check_capture() -> void:
	if result != "":
		return
	for id: String in bases:
		var occupant := unit_at(bases[id])
		if occupant != null and occupant.team == "enemy":
			captured = id
			result = "defeat"
			events.append({"kind": "capture", "point": id, "unit": occupant.id})
			return


func _warn(warning: Dictionary) -> void:
	warning["kind"] = "telegraph"
	warning["turn"] = turn
	warnings.append(warning)
	events.append(warning.duplicate(true))


func schedule_water() -> void:
	var flow: Dictionary = data.map.diversion
	diverted = true
	var area: Array = []
	for cell: Dictionary in flow.changes:
		area.append(Data.position_of(cell))
	_warn({"type": "water", "due": turn + int(flow.notice), "area": area,
			"changes": flow.changes.duplicate(true), "occupied_tile": flow.shallow})


func _apply_water() -> void:
	# Occupied flood cells remain fordable permanently. No damage or displacement.
	var flow: Dictionary = data.map.diversion
	for cell: Dictionary in flow.changes:
		var pos := Data.position_of(cell)
		var actor := unit_at(pos)
		var tile: Dictionary = grid.legend[cell.tile]
		var blocked: bool = actor != null and not tile.passable.get(actor.job.movement, false)
		grid.water_tiles[pos] = flow.shallow if blocked else cell.tile
	events.append({"kind": "water", "tiles": grid.water_tiles.duplicate()})


func _update_field() -> void:
	# Resolve water first so a wave never appears on newly impassable ground.
	for warning: Dictionary in warnings.duplicate():
		if warning.due == turn and warning.type == "water":
			warnings.erase(warning)
			_apply_water()
	for warning: Dictionary in warnings.duplicate():
		if warning.due != turn:
			continue
		warnings.erase(warning)
		var spawn: Dictionary = reserves[warning.unit]
		var pos := Data.position_of(spawn)
		var job: Dictionary = data.jobs[spawn.class_id]
		if unit_at(pos) != null or not grid.tile(pos).passable.get(job.movement, false):
			_warn({"type": "reinforcement", "unit": spawn.unit_id, "area": [pos], "due": turn + 1})
			continue
		var actor := Unit.new(data, spawn, "enemy")
		actor.spawn_turn = turn
		units[actor.id] = actor
		events.append({"kind": "reinforcement", "unit": actor.id, "to": pos})
	for spawn: Dictionary in reserves.values():
		if turn == int(spawn.turn - spawn.notice):
			_warn({"type": "reinforcement", "unit": spawn.unit_id, "area": [Data.position_of(spawn)],
					"due": int(spawn.turn)})


func change_phase() -> void:
	if result != "":
		return
	if phase == "enemy" and turn_limit > 0 and turn >= turn_limit:
		result = "defeat"
		events.append({"kind": "timeout", "turn": turn})
		return
	if phase == "enemy" and hold_turns == turn:
		result = "victory"
		events.append({"kind": "defended", "turn": turn})
		return
	for unit: Unit in living(phase):
		unit.move_locked = false
		unit.move_spent = 0
		unit.canto_left = 0
		unit.decay()
	phase = "enemy" if phase == "player" else "player"
	if phase == "player":
		turn += 1
		_update_field()
		for unit: Unit in units.values():
			if unit.shield_broken():
				unit.shields = unit.max_shields
	for unit: Unit in living(phase):
		unit.acted = false
		Unit.tick(unit.buffs)
		if unit.statuses.has("poison"):
			var damage: int = mini(unit.hp - 1, int(data.rules.poison_damage))
			unit.hp -= damage
			events.append({"kind": "poison", "unit": unit.id, "amount": damage, "hp": unit.hp})
		var pct: int = int(grid.tile(unit.pos).get("heal_pct_turn_start", 0))
		var heal: int = floori(unit.stats.hp * pct / 100.0) + int(unit.accessory().get("regen", 0))
		if heal > 0 and unit.hp < unit.stats.hp:
			var before: int = unit.hp
			unit.hp = mini(int(unit.stats.hp), before + heal)
			events.append({"kind": "regen", "unit": unit.id, "amount": unit.hp - before})
