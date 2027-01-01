extends RefCounted
## A combatant keeps immutable spawn/class data separate from rewindable state.

const Data := preload("res://scripts/core/battle_data.gd")
const UNEQUIP := -3 # Command only. -1 keeps the current weapon, -2 is reserved for accessories.
const SAVED: Array[String] = [
	"pos", "hp", "acted", "active", "broken", "shields", "stance", "debuffs",
	"timed", "statuses", "buffs", "skills", "inventory", "equipped", "accessory_id", "miracle_used", "art_uses",
	"proficiency", "repairs", "lost", "spawn_turn", "move_locked", "move_spent", "canto_left"
]

var data: Data
var id: String
var team: String
var title: String
var home: Vector2i
var spawn: Dictionary
var spec: Dictionary
var stats: Dictionary
var job: Dictionary
var skills: Array
var arts: Array
var ai: String
var squad: String
var max_shields: int
var ultimate: Dictionary

var pos: Vector2i
var hp: int
var acted: bool = false
var move_locked: bool = false
var move_spent: int = 0
var canto_left: int = 0
var active: bool = false
var broken: int = 0
var shields: int = 0
var stance: Dictionary = {}
var debuffs: Dictionary = {}
var timed: Dictionary = {}
var statuses: Dictionary = {}
var buffs: Dictionary = {}
var inventory: Array = []
var equipped: int = 0
var accessory_id: String
var miracle_used: bool = false
var art_uses: Dictionary
var proficiency: Dictionary = {}
var repairs: int
var lost: String = ""
var spawn_turn: int = 0


func _init(catalog: Data, placement: Dictionary, faction: String) -> void:
	data = catalog
	spawn = placement
	id = spawn.unit_id
	team = faction
	title = spawn.name
	home = Vector2i(int(spawn.x), int(spawn.y))
	pos = home
	spec = data.chapter.units[id]
	stats = spec.stats.duplicate()
	job = data.jobs[spawn.class_id]
	skills = Data.skill_slots(spawn, spec)
	arts = spec.get("arts", []).duplicate()
	ai = spawn.get("ai", "")
	squad = spawn.get("squad_id", "")
	hp = int(stats.hp)
	max_shields = int(spawn.get("shields", 0))
	shields = max_shields
	ultimate = spawn.get("telegraphed_ultimate_art", {})
	art_uses = spec.get("art_uses", {}).duplicate()
	accessory_id = spec.get("accessory", "")
	repairs = int(job.get("repairs", 0))
	active = not ai in ["squad_linked", "range_triggered"]
	for family: String in spec.get("ranks", {}):
		proficiency[family] = float(data.rules.rank_thresholds[spec.ranks[family]])
	if spawn.weapon_id == "":
		equipped = -1
		return
	for item_id: String in [spawn.weapon_id] + spec.get("extra_items", []):
		inventory.append(data.new_item(item_id))
		if data.items.has(item_id):
			continue
		var item: Dictionary = data.weapons[item_id]
		if not proficiency.has(item.family):
			proficiency[item.family] = float(data.rules.rank_thresholds[item.rank])


func snapshot() -> Dictionary:
	var result: Dictionary = {}
	for key: String in SAVED:
		result[key] = get(key)
	# Keep unlocked snapshots byte-compatible with existing paired campaign saves.
	if not move_locked:
		result.erase("move_locked")
		result.erase("move_spent")
		result.erase("canto_left")
	return result.duplicate(true)


func restore(saved: Dictionary) -> void:
	var copy: Dictionary = saved.duplicate(true)
	if not copy.has("move_locked"):
		copy.merge({"move_locked": false, "move_spent": 0, "canto_left": 0})
	for key: String in SAVED:
		set(key, copy[key])


func alive() -> bool:
	return hp > 0


func shield_broken() -> bool:
	return max_shields > 0 and shields == 0


func break_immune() -> bool:
	return max_shields == 0 and (job.get("break_immune", false) or spawn.get("break_immune", false))


func has_trait(trait_id: String) -> bool:
	return job.movement == trait_id or job.get(trait_id, false) or spawn.get(trait_id, false)


func accessory() -> Dictionary:
	return data.accessories.get(accessory_id, {})


func can_equip(definition: Dictionary) -> bool:
	if not definition.get("family", "") in job.families:
		return false
	if (definition.family == "dark" and proficiency.has("light")) or \
			(definition.family == "light" and proficiency.has("dark")):
		return false
	return float(proficiency.get(definition.family, -1)) >= float(data.rules.rank_thresholds[definition.rank])


func weapon(slot: int = -1) -> Dictionary:
	if slot == -1:
		slot = equipped
	if slot < 0 or slot >= inventory.size():
		return {}
	var item: Dictionary = inventory[slot]
	var definition: Dictionary = data.weapons.get(item.id, {})
	if not can_equip(definition):
		return {}
	if item.uses > 0:
		return definition
	if not repairable(definition):
		return {}
	var damaged: Dictionary = definition.duplicate()
	damaged.might = int(definition.get("broken_might", 1))
	damaged.broken = true
	return damaged


func can_use(item: Dictionary) -> bool:
	if item.is_empty() or statuses.has("sleep"):
		return false
	return not statuses.has("silence") or (item.kind != "magic" and item.family != "staff")


static func repairable(definition: Dictionary) -> bool:
	return definition.get("personal", false) or definition.get("rank") == "S"


func can_use_art(art_id: String, slot: int = -1) -> bool:
	var item: Dictionary = weapon(slot)
	var art: Dictionary = data.arts.get(art_id, {})
	if not can_use(item) or art.is_empty() or item.family != art.family:
		return false
	if not (art_id in arts or art_id == ultimate.get("art_id", "")):
		return false
	if art.get("ultimate", false) and art_id != ultimate.get("art_id", ""):
		return false
	if int(art_uses.get(art_id, 1)) <= 0 or durability(slot) < int(art.cost):
		return false
	return proficiency[item.family] >= data.rules.rank_thresholds[art.get("rank", "E")]


func durability(slot: int = -1) -> int:
	if slot == -1:
		slot = equipped
	return int(inventory[slot].uses) if slot >= 0 and slot < inventory.size() else 0


func spend(art: Dictionary = {}) -> void:
	var cost: int = int(art.get("cost", 1))
	inventory[equipped].uses = maxi(0, durability() - cost)
	if art_uses.has(art.get("id", "")):
		art_uses[art.id] -= 1


## Defer item removal until the last strike so a broken weapon cannot silently
## swap to a different one mid-combat.
func clear_spent() -> void:
	if equipped < 0 or equipped >= inventory.size() or durability() > 0:
		return
	if data.weapons.has(inventory[equipped].id) and not repairable(data.weapons[inventory[equipped].id]):
		inventory.remove_at(equipped)
		select_available()


## Called after validating the original slot. Unequipping keeps the bag in order.
func equip_front(slot: int) -> void:
	if slot == UNEQUIP:
		equipped = -1
	elif slot >= 0:
		if slot > 0:
			inventory.push_front(inventory.pop_at(slot))
		equipped = 0


func _first_weapon() -> int:
	for slot: int in inventory.size():
		if not weapon(slot).is_empty():
			return slot
	return -1


func select_available() -> void:
	equipped = _first_weapon()


## Receiving a first usable weapon still auto-equips it. A unit already
## carrying one with an empty equipment slot chose to stay unarmed.
func unarmed_by_choice() -> bool:
	return equipped < 0 and _first_weapon() >= 0


## The controller has already checked both ends. Preserve the equipped instance
## even if an earlier slot disappears or several weapons share the same ID.
func exchange_slot(slot: int, incoming: Dictionary) -> void:
	var stay_unarmed := unarmed_by_choice()
	if slot == -1:
		inventory.append(incoming)
	elif incoming.is_empty():
		inventory.remove_at(slot)
		if equipped > slot:
			equipped -= 1
		elif equipped == slot:
			equipped = -1
	else:
		inventory[slot] = incoming
		if equipped == slot:
			equipped = -1
	if not stay_unarmed and weapon().is_empty():
		select_available()


func consume(slot: int) -> void:
	inventory[slot].uses -= 1
	if inventory[slot].uses == 0:
		inventory.remove_at(slot)
		if equipped == slot:
			select_available()
		elif equipped > slot:
			equipped -= 1


## Accept the five campaign slots, including unfilled free slots.
func set_skills(slots: Array) -> bool:
	if slots.size() > 5:
		return false
	var selected: Array = []
	for skill_id: String in slots:
		if skill_id == "":
			continue
		if not data.skills.has(skill_id) or skill_id in selected:
			return false
		selected.append(skill_id)
	skills = selected
	return true


## UI callers can display passive conditions and post-combat rules without
## modifying the shared catalog or keeping their own skill table.
func skill_details() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for skill_id: String in skills:
		entries.append(data.skills[skill_id].duplicate(true))
	return entries


func _active(skill: Dictionary, item: Dictionary, adjacent: bool, phase: String,
		role: String, stationary: bool) -> bool:
	match skill.condition:
		"always": return true
		"adjacent_ally": return adjacent
		"no_adjacent_ally": return not adjacent
		"initiate", "defend": return role == skill.condition
		"player_phase": return phase == "player"
		"enemy_phase": return phase == "enemy"
		"hp_below_50": return 2 * hp < stats.hp
		"hp_above_50": return 2 * hp > stats.hp
		"full_hp": return hp == stats.hp
		"weapon_family": return item.has("family") and item.family == skill.get("family", skill.get("weapon_family"))
		"stationary": return stationary
	return false


## Evaluate at combat start, including the defender even if unable to reply.
func effects(item: Dictionary, adjacent: bool, phase: String, role: String = "",
		stationary: bool = false) -> Dictionary:
	var total: Dictionary = item.get("bonus", {}).duplicate()
	var sources: Array = [accessory().get("bonus", {})]
	for i: int in mini(5, skills.size()):
		var skill: Dictionary = data.skills[skills[i]]
		if _active(skill, item, adjacent, phase, role, stationary):
			sources.append(skill.bonus)
	for bonus: Dictionary in sources:
		for key: String in bonus:
			total[key] = int(total.get(key, 0)) + int(bonus[key])
	if total.has("avoid"):
		total.avoid = mini(int(data.rules.avoid_cap), int(total.avoid))
	return total


func value(key: String, bonuses: Dictionary) -> int:
	var penalty: int = int(debuffs.get(key, 0)) + int(timed.get(key, {}).get("amount", 0))
	if key == "def" and timed.has("seal_def"):
		penalty = maxi(penalty, timed.seal_def.amount)
	return int(stats.get(key, 0)) + int(bonuses.get(key, 0)) + int(buffs.get(key, 0)) \
			- penalty


func stat(key: String, item: Dictionary, adjacent: bool = false) -> int:
	return value(key, effects(item, adjacent, ""))


func movement_points(phase: String = "", adjacent: bool = false) -> int:
	if statuses.has("sleep"):
		return 0
	return maxi(0, value("mov", effects(weapon(), adjacent, phase)))


func apply_debuff(item: Dictionary) -> void:
	var status: String = item.get("inflicts", "")
	if data.rules.status_turns.has(status):
		var turns: int = int(item.get("status_turns", data.rules.status_turns[status]))
		statuses[status] = maxi(turns, int(statuses.get(status, 0)))
	for key: String in item.get("debuff", {}):
		var amount: int = int(item.debuff[key])
		if item.has("status_turns"):
			var previous: Dictionary = timed.get(key, {})
			timed[key] = {"amount": maxi(amount, int(previous.get("amount", 0))),
					"turns": maxi(int(item.status_turns), int(previous.get("turns", 0)))}
		else:
			debuffs[key] = maxi(int(debuffs.get(key, 0)), amount)


static func tick(values: Dictionary) -> void:
	for key: String in values.keys():
		values[key] -= 1
		if values[key] <= 0:
			values.erase(key)


func decay() -> void:
	tick(statuses)
	tick(debuffs)
	for key: String in timed.keys():
		if timed[key].get("skip_decay", false):
			timed[key].erase("skip_decay")
			continue
		timed[key].turns -= 1
		if timed[key].turns <= 0:
			timed.erase(key)


func gain(family: String, points: int) -> void:
	var multiplier: float = 1.15 if family in spec.get("aptitudes", []) else 1.0
	proficiency[family] = float(proficiency.get(family, 0)) + points * multiplier


func take_damage(amount: int) -> int:
	var before: int = hp
	hp = maxi(0, hp - amount)
	if hp == 0 and not miracle_used and accessory().get("miracle", false) and before * 2 >= stats.hp:
		hp = 1
		miracle_used = true
	return before - hp
