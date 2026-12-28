extends RefCounted
## State owned by a single battle. No references to views, timers or global RNG.

const Data := preload("res://scripts/core/battle_data.gd")
const Grid := preload("res://scripts/core/battle_grid.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")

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


func _init(catalog: Data) -> void:
	data = catalog
	grid = Grid.new(data.map)
	rng.seed = int(data.chapter.seed)
	hero_id = data.map.objectives.defeat.target_unit_id
	boss_id = data.map.objectives.victory.target_unit_id
	for spawn: Dictionary in data.map.player_spawns:
		units[spawn.unit_id] = Unit.new(data, spawn, "player")
	for spawn: Dictionary in data.map.enemies:
		units[spawn.unit_id] = Unit.new(data, spawn, "enemy")


func snapshot() -> Dictionary:
	var actors: Dictionary = {}
	for unit: Unit in units.values():
		actors[unit.id] = unit.snapshot()
	return {
		"turn": turn, "phase": phase, "result": result, "rng": rng.state, "units": actors,
		"convoy": convoy.duplicate(true), "chests": grid.chests.duplicate(true),
		"obstacles": grid.obstacles.duplicate(), "events": events.duplicate(true)
	}


func restore(saved: Dictionary) -> void:
	turn = saved.turn
	phase = saved.phase
	result = saved.result
	rng.state = saved.rng
	for id: String in units:
		units[id].restore(saved.units[id])
	convoy = saved.convoy.duplicate(true)
	grid.chests = saved.chests.duplicate(true)
	grid.obstacles = saved.obstacles.duplicate()
	events = saved.events.duplicate(true)


func unit_at(pos: Vector2i) -> Unit:
	for unit: Unit in units.values():
		if unit.alive() and unit.pos == pos:
			return unit
	return null


func living(team: String) -> Array[Unit]:
	var result_units: Array[Unit] = []
	for unit: Unit in units.values():
		if unit.team == team and unit.alive():
			result_units.append(unit)
	return result_units


func ready(unit: Unit) -> bool:
	return result == "" and unit != null and unit.team == phase and unit.alive() \
			and not unit.acted and not unit.statuses.has("sleep") and turn > unit.spawn_turn


func remaining() -> int:
	var count: int = 0
	for unit: Unit in units.values():
		if ready(unit):
			count += 1
	return count


func adjacent_ally(unit: Unit, pos: Vector2i) -> bool:
	for ally: Unit in units.values():
		if ally != unit and ally.team == unit.team and ally.alive() and Grid.distance(pos, ally.pos) == 1:
			return true
	return false


func occupancy(mover: Unit) -> Dictionary:
	var occupied: Dictionary = {}
	for other: Unit in units.values():
		if other != mover and other.alive():
			occupied[other.pos] = other.team != mover.team
	return occupied


func movement_budget(unit: Unit) -> int:
	var near: bool = not unit.skills.is_empty() and adjacent_ally(unit, unit.pos)
	return unit.movement_points(phase, near)


func destinations(unit: Unit) -> Dictionary:
	if not unit.alive() or unit.statuses.has("sleep"):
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
	return unit.team == "player" and unit.alive() and hero.alive() and \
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
	if unit.id == hero_id or unit.spec.get("vip", false):
		result = "defeat"
	elif unit.id == boss_id:
		result = "victory"
	events.append({"kind": unit.lost, "unit": unit.id})


func change_phase() -> void:
	for unit: Unit in living(phase):
		unit.move_locked = false
		unit.move_spent = 0
		unit.canto_left = 0
		unit.decay()
	phase = "enemy" if phase == "player" else "player"
	if phase == "player":
		turn += 1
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
