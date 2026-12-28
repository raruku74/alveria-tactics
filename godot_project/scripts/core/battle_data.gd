extends RefCounted
## Read-only definitions. The chapter supplement references the authoritative map.
## No scene imports or editor-generated class cache required.

const MASTER := "res://data/weapons_items_master_official.json"
const CHAPTER := "res://data/units_ch01.json"
const STATS: Array[String] = ["hp", "str", "mag", "skl", "spd", "lck", "def", "res", "mov"]

var chapter: Dictionary
var map: Dictionary
var rules: Dictionary
var jobs: Dictionary
var weapons: Dictionary
var items: Dictionary
var arts: Dictionary
var skills: Dictionary
var accessories: Dictionary
var error: String = ""


func _init(path: String = CHAPTER) -> void:
	chapter = _read(path)
	map = _read(chapter.get("map", ""))
	rules = _read("res://data/battle_rules.json")
	jobs = _read("res://data/classes.json")
	weapons = _read("res://data/weapons.json")
	arts = _read("res://data/combat_arts.json")
	skills = _read("res://data/skills.json")
	accessories = _read("res://data/accessories.json")
	var master: Dictionary = _read(MASTER)
	var consumables: Dictionary = _read("res://data/items.json")
	if not error.is_empty():
		return
	# Keep chapter-specific IDs, with official definitions winning on shared IDs.
	for table: String in ["weapons", "accessories", "combat_arts", "items"]:
		if not master.get(table) is Dictionary or master[table].is_empty():
			error = "Missing official definitions: " + table
			return
	items = master.items
	weapons.merge(master.weapons, true)
	accessories.merge(master.accessories, true)
	arts.merge(master.combat_arts, true)
	for id: String in consumables:
		var use: Variant = consumables[id]
		if not use is Dictionary or not items.get(id) is Dictionary or use.get("name") != items[id].get("name") \
				or use.get("uses") != items[id].get("uses") or not _valid_use(use):
			error = "Inconsistent battle item: " + id
			return
		items[id].battle = use
	for catalog: Dictionary in [jobs, weapons, arts, skills, accessories, items]:
		for id: String in catalog:
			if not catalog[id] is Dictionary:
				error = "Invalid definition: " + id
				return
			catalog[id].id = id
	error = validate()


static func _valid_use(use: Dictionary) -> bool:
	var effects: int = int(use.has("heal")) + int(use.has("buff")) + int(use.has("cure"))
	if use.get("uses", 0) <= 0 or effects != 1:
		return false
	if use.has("heal"):
		if use.heal is String:
			return use.heal == "full"
		return typeof(use.heal) in [TYPE_INT, TYPE_FLOAT] and use.heal > 0
	if use.has("cure"):
		return use.cure == "poison"
	return use.get("buff") is Dictionary and use.buff.get("res", 0) > 0


func _read(path: String) -> Dictionary:
	if not error.is_empty():
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		error = "Unable to open %s" % path
		return {}
	var parser: JSON = JSON.new()
	if parser.parse(file.get_as_text()) != OK or not parser.data is Dictionary:
		error = "Invalid JSON %s:%d %s" % [path, parser.get_error_line(), parser.get_error_message()]
		return {}
	return parser.data


func validate() -> String:
	if not chapter.has_all(["units", "seed", "rewards", "squads"]):
		return "Incomplete chapter supplement"
	for field: String in ["dimensions", "grid_rows", "tile_legend", "chests",
			"player_spawns", "enemies", "objectives"]:
		if not map.has(field):
			return "Missing map field: " + field
	var goals: Dictionary = map.objectives
	if goals.get("victory", {}).get("type") != "defeat_boss" or \
			goals.get("defeat", {}).get("type") != "protagonist_fallen" or goals.get("rewind_uses", -1) != 3:
		return "Unsupported objectives or invalid rewind budget"
	var rows: Array = map.grid_rows
	if rows.size() != map.dimensions.get("height", -1) or rows.is_empty():
		return "Map height mismatch"
	for row: String in rows:
		if row.length() != map.dimensions.get("width", -1) or row.is_empty():
			return "Map width mismatch"
		for symbol: String in row:
			if not map.tile_legend.has(symbol):
				return "Unknown terrain: " + symbol
			var cell: Dictionary = map.tile_legend[symbol]
			if not cell.has_all(["terrain", "elevation", "passable", "avoid_bonus", "def_bonus"]) or \
					cell.get("move_cost", 0) < 1 or (cell.has("destructible_hp") and
					(cell.destructible_hp < 1 or not map.tile_legend.has(cell.get("becomes_tile_on_destroy", "")))):
				return "Invalid terrain: " + symbol
	for skill: Dictionary in skills.values():
		if not skill.get("bonus") is Dictionary or skill.get("condition") not in [
				"always", "adjacent_ally", "no_adjacent_ally", "initiate", "defend", "stationary",
				"player_phase", "enemy_phase", "hp_below_50", "hp_above_50", "full_hp", "weapon_family"]:
			return "Invalid skill: " + skill.id
		if skill.condition == "weapon_family" and not rules.family_titles.has(skill.get("family", skill.get("weapon_family"))):
			return "Invalid skill family: " + skill.id
	for item: Dictionary in weapons.values():
		if not item.has_all(["name", "family", "kind", "rank", "might", "hit", "crit", "weight", "min", "max", "uses"]) \
				or item.kind not in ["physical", "magic", "heal", "status", "utility", "tactical"] or item.min < 1 \
				or item.max < item.min or item.uses <= 0 or not rules.rank_thresholds.has(item.rank) \
				or items.has(item.id) or (item.has("inflicts") and not rules.status_turns.has(item.inflicts)):
			return "Invalid item: " + item.id
	for technique: Dictionary in arts.values():
		if not technique.has_all(["name", "family", "cost", "might", "hit", "crit"]) or technique.cost < 1 \
				or not rules.rank_thresholds.has(technique.get("rank", "E")):
			return "Invalid combat art: " + technique.id
	var taken: Dictionary = {}
	var ids: Dictionary = {}
	for side: String in ["player_spawns", "enemies"]:
		for spawn: Dictionary in map[side]:
			if not spawn.has_all(["unit_id", "name", "x", "y", "class_id", "weapon_id"]):
				return "Incomplete spawn: " + side
			var id: String = spawn.unit_id
			var pos: Vector2i = Vector2i(int(spawn.x), int(spawn.y))
			if taken.has(pos) or ids.has(id) or not _inside(pos) or pos.x != spawn.x or pos.y != spawn.y:
				return "Duplicate or invalid spawn: " + id
			if not chapter.get("units", {}).has(id) or not jobs.has(spawn.class_id):
				return "Missing unit or class: " + id
			taken[pos] = id
			ids[id] = side
			var job: Dictionary = jobs[spawn.class_id]
			if not map.tile_legend[rows[pos.y][pos.x]].passable.get(job.movement, false):
				return "Impassable spawn: " + id
			var reason: String = _validate_unit(spawn, chapter.units[id], job, side == "enemies")
			if not reason.is_empty():
				return id + " / " + reason
	for chest: Dictionary in map.chests:
		var pos: Vector2i = Vector2i(int(chest.x), int(chest.y))
		if not _inside(pos) or map.tile_legend[rows[pos.y][pos.x]].get("chest_id") != chest.chest_id:
			return "Chest position mismatch"
		if not weapons.has(reward_id(chest)) and not items.has(reward_id(chest)):
			return "Unknown reward: " + chest.reward_item_id
	if ids.get(goals.victory.get("target_unit_id", "")) != "enemies" or \
			ids.get(goals.defeat.get("target_unit_id", "")) != "player_spawns":
		return "Invalid objective target"
	return ""


func _inside(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.y >= 0 and pos.x < map.dimensions.width and pos.y < map.dimensions.height


func _validate_unit(spawn: Dictionary, spec: Dictionary, job: Dictionary, enemy: bool) -> String:
	for stat: String in STATS:
		if spec.get("stats", {}).get(stat, -1) < 0 or (stat == "hp" and spec.stats.hp == 0):
			return "Invalid stat: " + stat
	if enemy and not rules.ai_titles.has(spawn.get("ai", "")):
		return "Unknown AI"
	if spawn.get("ai", "") == "squad_linked" and spawn.get("squad_id", "") == "":
		return "Missing squad link"
	if spawn.has("shields") and (spawn.shields < 3 or spawn.shields > 5 or spawn.get("shield_weaknesses", []).is_empty()):
		return "Invalid shield configuration"
	var loadout: Array = [spawn.weapon_id] + spec.get("extra_items", [])
	if loadout.size() > rules.max_items or spec.get("arts", []).size() > rules.max_arts:
		return "Slot limit exceeded"
	if spec.has("accessory") and not accessories.has(spec.accessory):
		return "Unknown accessory"
	var ranks: Dictionary = spec.get("ranks", {}).duplicate()
	for family: String in ranks:
		if not rules.rank_thresholds.has(ranks[family]):
			return "Invalid proficiency: " + family
	if not weapons.has(spawn.weapon_id):
		return "Expected starting weapon"
	for id: String in loadout:
		if items.has(id):
			continue
		if not weapons.has(id) or not weapons[id].family in job.families:
			return "Illegal starting equipment: " + id
		var weapon: Dictionary = weapons[id]
		var rank: String = ranks.get(weapon.family, weapon.rank)
		if int(rules.rank_thresholds.get(rank, -1)) < int(rules.rank_thresholds[weapon.rank]):
			return "Insufficient rank: " + id
		ranks[weapon.family] = rank
	if ranks.has("light") and ranks.has("dark"):
		return "Light and dark are mutually exclusive"
	var learned: Array = skill_slots(spawn, spec)
	if learned.size() > 5 or spec.get("free_skills", []).size() > 3:
		return "Skill slot limit exceeded"
	for id: String in learned:
		if not skills.has(id) or learned.count(id) > 1:
			return "Unknown or duplicate skill: " + id
	for id: String in spec.get("arts", []):
		if not arts.has(id) or not ranks.has(arts[id].family) or arts[id].get("ultimate", false):
			return "Invalid combat art: " + id
		if rules.rank_thresholds[ranks[arts[id].family]] < rules.rank_thresholds[arts[id].get("rank", "E")]:
			return "Insufficient art rank: " + id
		if enemy and spec.get("art_uses", {}).get(id, 0) <= 0:
			return "Missing enemy art limit: " + id
	if spawn.has("telegraphed_ultimate_art"):
		var ult: Dictionary = spawn.telegraphed_ultimate_art
		var art: Dictionary = arts.get(ult.get("art_id", ""), {})
		if not art.get("ultimate", false) or art.family != weapons[spawn.weapon_id].family \
				or not art.get("patterns", {}).has(ult.get("target_pattern", "")) or ult.get("telegraph_turns", 0) < 1 \
				or spec.get("art_uses", {}).get(ult.art_id, 0) <= 0:
			return "Invalid telegraph or missing use limit"
	return ""


static func skill_slots(spawn: Dictionary, spec: Dictionary) -> Array:
	var result: Array = spawn.get("skills", []) + spec.get("skills", [])
	for key: String in ["personal_skill", "class_skill"]:
		if spec.get(key, "") != "":
			result.append(spec[key])
	return result + spec.get("free_skills", [])


func reward_id(chest: Dictionary) -> String:
	return chapter.rewards.get(chest.reward_item_id, chest.reward_item_id)


func new_item(id: String) -> Dictionary:
	var definition: Dictionary = weapons.get(id, items.get(id, {}))
	return {"id": id, "uses": int(definition.uses)}


func triangle(first: String, second: String) -> int:
	for cycle: Array in rules.triangles:
		var a: int = cycle.find(first)
		var b: int = cycle.find(second)
		if a < 0 or b < 0:
			a = cycle.find(rules.groups.get(first, first))
			b = cycle.find(rules.groups.get(second, second))
		if a >= 0 and b >= 0 and a != b:
			return 1 if (a + 1) % cycle.size() == b else -1
	return 0
