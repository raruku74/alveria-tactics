extends RefCounted
## Shared attack, staff and interaction rules for the controller, AI and views.
## forecast_from assumes a legal origin. The public command entry point in
## battle.gd revalidates movement, equipment and target on every commit.

const State := preload("res://scripts/core/battle_state.gd")
const Grid := preload("res://scripts/core/battle_grid.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Combat := preload("res://scripts/core/combat.gd")
const Math := preload("res://scripts/core/combat_math.gd")


static func options(unit: Unit) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for slot: int in unit.inventory.size():
		if unit.weapon(slot).is_empty():
			continue
		result.append({"slot": slot, "art": ""})
		for id: String in unit.arts:
			if unit.can_use_art(id, slot):
				result.append({"slot": slot, "art": id})
	return result


static func range_from(s: State, unit: Unit, origins: Dictionary, slot: int,
		art_id: String = "") -> Dictionary:
	var result: Dictionary = {}
	var item: Dictionary = unit.weapon(slot)
	if item.is_empty() or (art_id != "" and (not art_id in unit.arts or not unit.can_use_art(art_id, slot))):
		return result
	var art: Dictionary = s.data.arts.get(art_id, {})
	for cell: Vector2i in origins:
		for pos: Vector2i in s.grid.targets(cell, item, art):
			var terrain: Dictionary = s.grid.tile(pos)
			if true in terrain.passable.values() or s.grid.obstacles.has(pos):
				result[pos] = true
	return result


static func threat(s: State, unit: Unit) -> Dictionary:
	var result: Dictionary = {}
	if not unit.alive() or unit.spawn_turn >= s.turn:
		return result
	if not unit.stance.is_empty():
		for pos: Vector2i in unit.stance.area:
			result[pos] = true
		return result
	var origins: Dictionary = s.destinations(unit)
	for choice: Dictionary in options(unit):
		var item: Dictionary = unit.weapon(choice.slot)
		if item.kind == "heal":
			continue
		if choice.art != "" and not s.data.arts[choice.art].has("extra_range"):
			continue
		result.merge(range_from(s, unit, origins, choice.slot, choice.art))
	return result


## Each value lists the threatening IDs, also useful for a per-enemy overlay.
static func danger(s: State) -> Dictionary:
	var result: Dictionary = {}
	for enemy: Unit in s.living("enemy"):
		for pos: Vector2i in threat(s, enemy):
			if not result.has(pos):
				result[pos] = []
			result[pos].append(enemy.id)
	return result


static func forecast_from(s: State, unit: Unit, origin: Vector2i, target: Vector2i,
		slot: int, art_id: String = "") -> Dictionary:
	if slot < -1 or slot >= unit.inventory.size():
		return {}
	if slot == -1:
		slot = unit.equipped
	var item: Dictionary = unit.weapon(slot)
	if item.is_empty() and slot != -1:
		return {}
	var plan: Dictionary = {"unit": unit.id, "to": origin, "target": target, "slot": slot, "art": art_id}
	if target == Grid.NONE:
		if art_id != "":
			return {}
		plan.kind = "wait"
		return plan
	if target == origin or (art_id != "" and (not art_id in unit.arts or not unit.can_use_art(art_id, slot))):
		return {}
	var art: Dictionary = s.data.arts.get(art_id, {})
	if not s.grid.in_range(origin, target, item, art):
		return {}
	var other: Unit = s.unit_at(target)
	if other == null:
		if not s.grid.obstacles.has(target) or not Math.offensive(item):
			return {}
		plan.kind = "barricade"
		plan.amount = Math.structure_damage(unit, item, art, s.grid.obstacles[target])
		plan.target_hp = s.grid.obstacles[target] - plan.amount
		return plan
	if unit == other:
		return {}
	plan.other = other.id
	if other.team == unit.team:
		if item.kind != "heal" or other.hp >= other.stats.hp:
			return {}
		plan.kind = "heal"
		plan.amount = Math.healing(unit, other, item)
		plan.target_hp = other.hp + plan.amount
	elif item.kind == "status":
		var applicable: bool = false
		for stat: String in item.get("debuff", {}):
			if item.debuff[stat] > other.timed.get(stat, {}).get("amount", 0):
				applicable = true
		if not applicable:
			return {}
		plan.kind = "status"
		plan.hit = clampi(int(item.hit) + unit.stat("skl", item) * 2 - other.stat("res", other.weapon()) * 2, 0, 100)
	elif Math.offensive(item):
		plan.kind = "attack"
		plan.merge(Combat.exchange(s, unit, other, origin, slot, art))
	else:
		return {}
	return plan


static func resolve(s: State, plan: Dictionary) -> void:
	var unit: Unit = s.units[plan.unit]
	var other: Unit = s.units.get(plan.get("other", ""))
	unit.pos = plan.to
	unit.equipped = plan.slot
	var item: Dictionary = unit.weapon()
	var art: Dictionary = s.data.arts.get(plan.art, {})
	s.events.append({"kind": "move", "unit": unit.id, "to": unit.pos})
	s.collect(unit)
	match plan.kind:
		"attack":
			Combat.exchange(s, unit, other, unit.pos, unit.equipped, art, true)
		"heal":
			other.hp += plan.amount
			unit.spend()
			unit.gain(item.family, 3)
			s.events.append({"kind": "heal", "unit": unit.id, "target": other.id, "amount": plan.amount})
		"status":
			var roll: Dictionary = Math.roll(s.rng, plan.hit, 0)
			if roll.hit:
				other.apply_debuff(item)
			unit.spend()
			unit.gain(item.family, 3)
			s.events.append({"kind": "status", "unit": unit.id, "target": other.id, "hit": roll.hit, "rn": roll.rn})
		"barricade":
			if plan.target_hp == 0:
				s.grid.obstacles.erase(plan.target)
			else:
				s.grid.obstacles[plan.target] = plan.target_hp
			unit.spend(art)
			s.events.append({"kind": "barricade", "unit": unit.id, "to": plan.target,
					"amount": plan.amount, "hp": plan.target_hp})
		"telegraph":
			Combat.telegraph(s, unit)
		"ultimate":
			Combat.release(s, unit)
		"cancel":
			unit.stance = {}
			s.events.append({"kind": "cancel", "unit": unit.id})
	unit.clear_spent()
	unit.acted = true
	if unit.alive() and plan.has("canto") and s.result == "":
		unit.pos = plan.canto
		s.events.append({"kind": "canto", "unit": unit.id, "to": unit.pos})
		s.collect(unit)
