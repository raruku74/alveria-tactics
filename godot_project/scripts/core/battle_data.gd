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
	var victory: Dictionary = goals.get("victory", {})
	if victory.get("type") not in ["defeat_boss", "defend", "escort"] or \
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
	var bases: Dictionary = {}
	if victory.type == "defend":
		if not _positive_turn(victory.get("turns")) or not victory.get("points") is Array or victory.points.is_empty():
			return "Invalid defense duration or points"
		for point: Dictionary in victory.points:
			var pos := position_of(point)
			if not _valid_cell(point) or point.get("id", "") == "" or bases.has(point.id) or pos in bases.values() \
					or not map.tile_legend[rows[pos.y][pos.x]].passable.infantry:
				return "Invalid defense point"
			bases[point.id] = pos
	var reserved := bases.values()
	var flow_error := _validate_water(reserved)
	if flow_error != "":
		return flow_error
	var bridge_error := _validate_bridges(reserved)
	if bridge_error != "":
		return bridge_error
	var taken: Dictionary = {}
	var arrivals: Dictionary = {}
	var ids: Dictionary = {}
	var rosters := {"player_spawns": map.player_spawns, "enemies": map.enemies}
	if victory.type == "escort":
		if not _positive_turn(victory.get("turns")) or not victory.get("goals") is Array \
				or victory.goals.is_empty() or not map.get("escorts") is Array or map.escorts.is_empty():
			return "Missing escort duration, destination or units"
		for point: Variant in victory.goals:
			if not point is Dictionary or not _valid_cell(point) or position_of(point) in reserved:
				return "Invalid escort goal"
			reserved.append(position_of(point))
		rosters.escorts = map.escorts
	elif map.has("escorts"):
		return "Missing escort objective"
	if not map.get("reinforcements", {}) is Dictionary:
		return "Invalid reinforcement configuration"
	var waves: Dictionary = map.get("reinforcements", {})
	if waves.get("enabled", false):
		if waves.get("same_turn_action", false) != false or not waves.get("entries") is Array:
			return "Invalid reinforcement schedule"
		rosters.reinforcements = waves.entries
	for side: String in rosters:
		for spawn: Dictionary in rosters[side]:
			if not spawn.has_all(["unit_id", "name", "x", "y", "class_id", "weapon_id"]):
				return "Incomplete spawn: " + side
			if not spawn.get("saboteur", false) is bool:
				return "Invalid saboteur flag"
			var id: String = spawn.unit_id
			var pos: Vector2i = Vector2i(int(spawn.x), int(spawn.y))
			if side == "reinforcements":
				if not _positive_turn(spawn.get("turn")) or not _positive_turn(spawn.get("notice")) \
						or spawn.turn <= spawn.notice or spawn.get("same_turn_action", false) != false:
					return "Unsafe reinforcement: " + id
				var entry := Vector3i(pos.x, pos.y, int(spawn.turn))
				if arrivals.has(entry):
					return "Duplicate reinforcement entry: " + id
				arrivals[entry] = true
			elif taken.has(pos):
				return "Duplicate or invalid spawn: " + id
			if side != "player_spawns" and (pos in bases.values() or (spawn.has("capture_id") and not bases.has(spawn.capture_id))):
				return "Invalid capture order: " + id
			if id == "" or ids.has(id) or not _inside(pos) or pos.x != spawn.x or pos.y != spawn.y:
				return "Duplicate or invalid spawn: " + id
			if not chapter.get("units", {}).has(id) or not jobs.has(spawn.class_id):
				return "Missing unit or class: " + id
			if side != "reinforcements":
				taken[pos] = id
			ids[id] = side
			var job: Dictionary = jobs[spawn.class_id]
			if not map.tile_legend[rows[pos.y][pos.x]].passable.get(job.movement, false):
				return "Impassable spawn: " + id
			if side == "escorts":
				var spec: Dictionary = chapter.units[id]
				if spawn.weapon_id != "" or not _positive_turn(spec.get("stats", {}).get("mov")) \
						or not spec.get("extra_items", []).is_empty():
					return "Invalid unarmed escort: " + id
				for point: Dictionary in victory.goals:
					var goal := position_of(point)
					if pos == goal or not map.tile_legend[rows[goal.y][goal.x]].passable.get(job.movement, false):
						return "Invalid destination for escort: " + id
			var reason: String = _validate_unit(spawn, chapter.units[id], job,
					side in ["enemies", "reinforcements"], side == "escorts")
			if not reason.is_empty():
				return id + " / " + reason
	for chest: Dictionary in map.chests:
		var pos: Vector2i = Vector2i(int(chest.x), int(chest.y))
		if not _inside(pos) or map.tile_legend[rows[pos.y][pos.x]].get("chest_id") != chest.chest_id:
			return "Chest position mismatch"
		if not weapons.has(reward_id(chest)) and not items.has(reward_id(chest)):
			return "Unknown reward: " + chest.reward_item_id
	if (victory.type == "defeat_boss" and ids.get(victory.get("target_unit_id", "")) != "enemies") or \
			ids.get(goals.defeat.get("target_unit_id", "")) != "player_spawns":
		return "Invalid objective target"
	return ""


static func position_of(cell: Dictionary) -> Vector2i:
	return Vector2i(int(cell.get("x", -1)), int(cell.get("y", -1)))


static func _positive_turn(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= 1 and value == int(value)


func _valid_cell(cell: Dictionary) -> bool:
	var p := position_of(cell)
	return _inside(p) and p.x == cell.x and p.y == cell.y


func _validate_water(reserved: Array) -> String:
	if not map.has("diversion"):
		return ""
	var flow: Dictionary = map.diversion
	if not _valid_cell(flow) or not _positive_turn(flow.get("notice")) or not flow.get("changes") is Array \
			or flow.changes.is_empty() or not map.tile_legend.has(flow.get("shallow", "")):
		return "Invalid diversion"
	var lever := position_of(flow)
	if not map.tile_legend[map.grid_rows[lever.y][lever.x]].passable.infantry:
		return "Unreachable lever terrain"
	reserved.append(lever)
	for change: Dictionary in flow.changes:
		var pos := position_of(change)
		if not _valid_cell(change) or pos in reserved or not map.tile_legend.has(change.get("tile", "")):
			return "Invalid water cell"
		reserved.append(pos)
		var base: Dictionary = map.tile_legend[map.grid_rows[pos.y][pos.x]]
		var safe: Dictionary = map.tile_legend[flow.shallow]
		var target: Dictionary = map.tile_legend[change.tile]
		for tile: Dictionary in [base, safe, target]:
			if tile.has("destructible_hp") or tile.has("chest_id") or tile.elevation != base.elevation:
				return "Incompatible water terrain"
		if not safe.passable.get("infantry", false) or not safe.passable.get("cavalry", false):
			return "Unsafe water terrain"
	return ""


func _validate_bridges(reserved: Array) -> String:
	if not map.get("bridges", []) is Array or not map.get("bridge_rules", {}) is Dictionary:
		return "Invalid bridges"
	var ids: Array[String] = []
	for bridge: Variant in map.get("bridges", []):
		if not bridge is Dictionary or not bridge.get("id") is String or bridge.id == "" or bridge.id in ids \
				or not bridge.get("cells") is Array or bridge.cells.is_empty() \
				or not bridge.get("lever") is Dictionary or not _valid_cell(bridge.lever):
			return "Invalid bridge"
		ids.append(bridge.id)
		if not bridge.get("enemy_operable", false) is bool:
			return "Invalid bridge permission"
		var lever := position_of(bridge.lever)
		var deck: Dictionary = map.tile_legend.get(bridge.get("deck", ""), {})
		if lever in reserved or not map.tile_legend[map.grid_rows[lever.y][lever.x]].passable.get("infantry", false) \
				or not deck.has_all(["terrain", "elevation", "avoid_bonus", "def_bonus"]) \
				or not deck.get("passable", {}).get("infantry", false) or deck.get("move_cost", 0) < 1 \
				or deck.has("destructible_hp") or deck.has("chest_id"):
			return "Invalid lever or deck"
		reserved.append(lever)
		for cell: Variant in bridge.cells:
			if not cell is Dictionary or not _valid_cell(cell) or position_of(cell) in reserved:
				return "Invalid bridge cell"
			var pos := position_of(cell)
			var base: Dictionary = map.tile_legend[map.grid_rows[pos.y][pos.x]]
			if base.passable.get("infantry", false) or base.has("destructible_hp") or base.has("chest_id"):
				return "Invalid raised bridge terrain"
			reserved.append(pos)
	for id: String in map.get("bridge_rules", {}):
		if id not in ids or not map.bridge_rules[id] is Dictionary or not map.bridge_rules[id].get("enemy_operable") is bool:
			return "Invalid bridge rule"
	return ""


func _inside(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.y >= 0 and pos.x < map.dimensions.width and pos.y < map.dimensions.height


func _validate_unit(spawn: Dictionary, spec: Dictionary, job: Dictionary, enemy: bool, escort: bool = false) -> String:
	for stat: String in STATS:
		if spec.get("stats", {}).get(stat, -1) < 0 or (stat == "hp" and spec.stats.hp == 0):
			return "Invalid stat: " + stat
	if enemy and not rules.ai_titles.has(spawn.get("ai", "")):
		return "Unknown AI"
	if spawn.get("ai", "") == "squad_linked" and spawn.get("squad_id", "") == "":
		return "Missing squad link"
	if spawn.has("shields") and (spawn.shields < 3 or spawn.shields > 5 or spawn.get("shield_weaknesses", []).is_empty()):
		return "Invalid shield configuration"
	var loadout: Array = [] if escort else [spawn.weapon_id] + spec.get("extra_items", [])
	if loadout.size() > rules.max_items or spec.get("arts", []).size() > rules.max_arts:
		return "Slot limit exceeded"
	if spec.has("accessory") and not accessories.has(spec.accessory):
		return "Unknown accessory"
	var ranks: Dictionary = spec.get("ranks", {}).duplicate()
	for family: String in ranks:
		if not rules.rank_thresholds.has(ranks[family]):
			return "Invalid proficiency: " + family
	if not escort and not weapons.has(spawn.weapon_id):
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
