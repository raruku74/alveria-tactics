extends RefCounted
## A combatant keeps immutable spawn/class data separate from rewindable state.

const Data := preload("res://scripts/core/battle_data.gd")
const SAVED: Array[String] = [
	"pos", "hp", "acted", "active", "broken", "shields", "stance", "debuffs",
	"timed", "inventory", "equipped", "accessory_id", "miracle_used", "art_uses",
	"proficiency", "repairs", "lost", "spawn_turn"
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
var active: bool = false
var broken: int = 0
var shields: int = 0
var stance: Dictionary = {}
var debuffs: Dictionary = {}
var timed: Dictionary = {}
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
	skills = spawn.get("skills", []) + spec.get("skills", [])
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
	for item_id: String in [spawn.weapon_id] + spec.get("extra_items", []):
		inventory.append(data.new_item(item_id))
		var item: Dictionary = data.weapons[item_id]
		if not proficiency.has(item.family):
			proficiency[item.family] = float(data.rules.rank_thresholds[item.rank])


func snapshot() -> Dictionary:
	var result: Dictionary = {}
	for key: String in SAVED:
		result[key] = get(key)
	return result.duplicate(true)


func restore(saved: Dictionary) -> void:
	var copy: Dictionary = saved.duplicate(true)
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
	if not definition.family in job.families:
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
	var definition: Dictionary = data.weapons[item.id]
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


static func repairable(definition: Dictionary) -> bool:
	return definition.get("personal", false) or definition.rank == "S"


func can_use_art(art_id: String, slot: int = -1) -> bool:
	var item: Dictionary = weapon(slot)
	var art: Dictionary = data.arts.get(art_id, {})
	if item.is_empty() or art.is_empty() or item.family != art.family:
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
	if equipped < 0 or inventory.is_empty() or durability() > 0:
		return
	if not repairable(data.weapons[inventory[equipped].id]):
		inventory.remove_at(equipped)
		select_available()


func select_available() -> void:
	equipped = -1
	for slot: int in inventory.size():
		if not weapon(slot).is_empty():
			equipped = slot
			break


func stat(key: String, item: Dictionary, adjacent: bool = false) -> int:
	var value: int = int(stats.get(key, 0)) - int(debuffs.get(key, 0))
	if timed.has(key):
		value -= int(timed[key].amount)
	value += int(item.get("bonus", {}).get(key, 0))
	value += int(accessory().get("bonus", {}).get(key, 0))
	for skill_id: String in skills:
		var skill: Dictionary = data.skills[skill_id]
		if skill.condition == "adjacent_ally" and adjacent:
			value += int(skill.bonus.get(key, 0))
	return value


func movement_points() -> int:
	return maxi(0, stat("mov", weapon()))


func apply_debuff(item: Dictionary) -> void:
	for key: String in item.get("debuff", {}):
		var amount: int = int(item.debuff[key])
		if item.has("status_turns"):
			var previous: Dictionary = timed.get(key, {})
			timed[key] = {"amount": maxi(amount, int(previous.get("amount", 0))),
					"turns": maxi(int(item.status_turns), int(previous.get("turns", 0)))}
		else:
			debuffs[key] = maxi(int(debuffs.get(key, 0)), amount)


func decay() -> void:
	for key: String in debuffs.keys():
		debuffs[key] -= 1
		if debuffs[key] <= 0:
			debuffs.erase(key)
	for key: String in timed.keys():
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
