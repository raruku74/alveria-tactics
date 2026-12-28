extends RefCounted
## R03 形式の二つのマスターと差し替え可能なキャンペーン規則。ID・表示名は不透明。
const V := preload("campaign_values.gd")
const OFFICIAL := "res://data/weapons_items_master_official.json"
const DEFAULT_RULES := "res://scripts/campaign/campaign_rules.json"
const RANKS := ["E", "D", "C", "B", "A", "S"]
const BONDS := ["C", "B", "A", "S"]

var classes: Dictionary
var skills: Dictionary
var weapons: Dictionary
var accessories: Dictionary
var items: Dictionary
var arts: Dictionary
var gear: Dictionary = {}
var families: Dictionary = {}
var groups: Dictionary
var rules: Dictionary
var stats: Array = []
var requirements: Dictionary = {}
var signature: String = ""
var error: String = "Not loaded"


func load_files(class_path: String, gear_path: String = OFFICIAL, rules_path: String = DEFAULT_RULES) -> bool:
	return configure(V.read_object(class_path), V.read_object(gear_path), V.read_object(rules_path))


func configure(jobs: Dictionary, equipment: Dictionary, settings: Dictionary) -> bool:
	if not signature.is_empty():
		return false # 運用中の参照は差し替えない
	gear.clear()
	families.clear()
	requirements.clear()
	error = _build(jobs.duplicate(true), equipment.duplicate(true), settings.duplicate(true))
	if not error.is_empty():
		return false
	signature = JSON.stringify([classes, skills, weapons, accessories, items, arts, groups, rules],
			"", true, true).sha256_text()
	return true


func _build(jobs: Dictionary, equipment: Dictionary, settings: Dictionary) -> String:
	for key: String in ["classes", "skills", "weapons", "items", "accessories", "combat_arts"]:
		var source: Dictionary = jobs if key in ["classes", "skills"] else equipment
		if not source.get(key) is Dictionary:
			return "Missing table: " + key
		for id: Variant in source[key]:
			var row: Variant = source[key][id]
			if not V.identifier(id) or not row is Dictionary or not V.identifier(row.get("name")):
				return "Invalid definition in %s: %s (%s)" % [key, str(id), type_string(typeof(id))]
	classes = jobs.classes
	skills = jobs.skills
	weapons = equipment.weapons
	accessories = equipment.accessories
	items = equipment.items
	arts = equipment.combat_arts
	rules = settings
	if classes.is_empty() or not equipment.get("_meta", {}) is Dictionary:
		return "Invalid classes or metadata"
	var battle: Variant = equipment.get("_meta", {}).get("battle_rules", {})
	if not battle is Dictionary or not battle.get("groups", {}) is Dictionary:
		return "Invalid battle_rules"
	groups = battle.get("groups", {})
	for key: String in ["rank_thresholds", "max_items"]:
		if battle.has(key):
			rules[key] = battle[key]
	if not _valid_rules():
		return "Invalid campaign rules"
	var first: Dictionary = classes.values()[0]
	if not first.get("growth_bonus") is Dictionary or not first.growth_bonus.has("hp"):
		return "Missing growth stats"
	stats = first.growth_bonus.keys()
	# Keep the R03 save signature unchanged when the catalog has no boosters.
	if not rules.get("boosters", {}) is Dictionary:
		return "Invalid booster table"
	var boosts: Dictionary = rules.get("boosters", {})
	for id: String in boosts.keys():
		if not items.has(id):
			boosts.erase(id)
			continue
		var effect: Variant = boosts[id]
		if not effect is Dictionary or not effect.get("stat") in stats + ["mov"] \
				or not V.number(effect.get("amount"), 1) or not V.number(items[id].get("uses"), 1):
			return "Invalid booster: " + id
	if boosts.is_empty():
		rules.erase("boosters")
		rules.erase("movement_cap_bonus")
	elif not V.number(rules.get("movement_cap_bonus")):
		return "Invalid movement cap"
	stats.sort() # JSON のキー順で乱数消費先を変えない
	for id: String in classes:
		var job: Dictionary = classes[id]
		if not V.ids(job.get("families")) or job.families.is_empty() or not compatible(job.families):
			return "Invalid class families: " + id
		for family: String in job.families:
			families[family] = true
	for family: String in groups:
		if not V.identifier(groups[family]):
			return "Invalid family group"
	for id: String in skills:
		var skill: Dictionary = skills[id]
		if not skill.get("bonus", {}) is Dictionary or not V.identifier(skill.get("condition")):
			return "Invalid skill: " + id
		if skill.has("source_class"):
			var source: Dictionary = classes.get(skill.source_class, {})
			var kind: Variant = skill.get("kind")
			if not kind in ["class", "mastery"] or source.get(kind + "_skill") != id:
				return "Invalid skill source: " + id
	for id: String in classes:
		if not _valid_class(id, classes[id]):
			return "Invalid class: " + id
	for table: Dictionary in [weapons, accessories, items]:
		for id: String in table:
			if gear.has(id) or not _valid_gear(id, table[id]):
				return "Invalid or ambiguous gear: " + id
			gear[id] = table[id]
	for id: String in arts:
		var art: Dictionary = arts[id]
		if not families.has(art.get("family")) or not V.number(art.get("cost"), 1) \
				or not art.get("ultimate", false) is bool \
				or (not art.has("rank") and not art.get("ultimate", false)) \
				or (art.has("rank") and not art.rank in RANKS):
			return "Invalid combat art: " + id
	return ""


func _valid_rules() -> bool:
	for field: String in ["level_cap", "exp_per_level", "max_items", "free_slots",
			"aptitude_percent", "limited_stock", "repair_cost", "support_radius"]:
		if not V.number(rules.get(field), 1):
			return false
	if not V.number(rules.get("cap_modifier_min"), -V.LIMIT, 0) or not V.number(rules.get("cap_modifier_max")):
		return false
	if not V.number(rules.get("floor_margin")) or not V.integers(rules.get("action_points"), 1) \
			or not V.integers(rules.get("last_promotion_level"), 1, rules.level_cap) \
			or not rules.get("tier_rank_caps") is Dictionary or not rules.get("support") is Dictionary \
			or not rules.get("exclusive_families") is Array or not V.integers(rules.get("rank_thresholds")):
		return false
	for pair: Variant in rules.exclusive_families:
		if not V.ids(pair) or pair.size() != 2:
			return false
	var last: int = -1
	for rank: String in RANKS:
		var threshold: int = rules.rank_thresholds.get(rank, -1)
		if threshold <= last or (rank == RANKS.front() and threshold != 0):
			return false
		last = threshold
	last = 0
	for rank: String in BONDS:
		var entry: Variant = rules.support.get(rank)
		if not entry is Dictionary or not V.number(entry.get("points"), last + 1) \
				or not V.integers(entry.get("adjacent"), -V.LIMIT) or not V.integers(entry.get("range"), -V.LIMIT):
			return false
		last = entry.points
	return true


func compatible(list: Array) -> bool:
	for pair: Array in rules.exclusive_families:
		if pair[0] in list and pair[1] in list:
			return false
	return true


func _valid_class(id: String, job: Dictionary) -> bool:
	if not V.number(job.get("tier"), 0, 3) or not V.number(job.get("level_requirement"), 1, rules.level_cap) \
			or not V.ids(job.get("promotes_from"), classes) or not V.ids(job.get("promotes_to"), classes) \
			or not V.ids(job.get("key_stats"), stats) or not job.get("rank_caps") is Dictionary \
			or not V.integers(job.get("base_stats"), -V.LIMIT) or not V.integers(job.get("growth_bonus"), -V.LIMIT) \
			or not V.integers(job.get("stat_caps")) or not V.integers(job.get("promotion_floor", {})):
		return false
	var extra_mov: bool = job.stat_caps.has("mov") and not "mov" in stats
	if (extra_mov or rules.has("boosters")) and not V.number(job.base_stats.get("mov")):
		return false
	if job.stat_caps.size() != stats.size() + int(extra_mov) or job.growth_bonus.size() != stats.size() \
			or job.rank_caps.size() != job.families.size() or job.stat_caps.get("hp", 0) < 1:
		return false
	for stat: String in stats:
		if not job.growth_bonus.has(stat) or not job.stat_caps.has(stat) or not job.base_stats.has(stat):
			return false
	for stat: String in job.get("promotion_floor", {}):
		if stat != "hp" and not stat in job.key_stats:
			return false
	var cap: Variant = rules.tier_rank_caps.get(str(job.tier))
	for family: String in job.families:
		if not cap in RANKS or not job.rank_caps.get(family) in RANKS \
				or RANKS.find(job.rank_caps[family]) > RANKS.find(cap):
			return false
	for field: String in ["gender", "unlock"]:
		if job.has(field) and not V.identifier(job[field]):
			return false
	if job.has("shares_frame_with") and not classes.has(job.shares_frame_with):
		return false
	var passive: Dictionary = skills.get(job.get("class_skill"), {})
	var mastery: Dictionary = skills.get(job.get("mastery_skill"), {})
	if passive.get("kind") != "class" or passive.get("equippable") != false \
			or mastery.get("kind") != "mastery" or mastery.get("equippable") != true \
			or not V.number(mastery.get("mastery_count"), 1):
		return false
	for target: String in job.promotes_to:
		var dst: Dictionary = classes[target]
		if not dst.get("promotes_from") is Array or not id in dst.promotes_from \
				or not V.number(dst.get("tier"), job.tier, job.tier + 1) or id == target or job.tier == 0:
			return false
	for parent: String in job.promotes_from:
		if not classes[parent].get("promotes_to") is Array or not id in classes[parent].promotes_to:
			return false
	if job.get("promotion_item") != null and not items.has(job.promotion_item):
		return false
	if not job.promotes_from.is_empty():
		if not items.has(job.get("promotion_item")) or not V.number(items[job.promotion_item].get("uses"), 1) \
				or not job.get("rank_requirement") is Dictionary:
			return false
		requirements[id] = _alternatives(job.rank_requirement)
		if requirements[id].is_empty():
			return false
	return true


## OR of ANDs. 例: [{family: rank, ...}, ...]。グループ名はマスターの groups で解決。
func _alternatives(req: Dictionary) -> Array:
	var choices: Array = []
	if req.has("any_of_families"):
		if req.size() != 2 or not V.ids(req.any_of_families):
			return []
		for family: String in req.any_of_families:
			choices.append({family: req.get("rank")})
	elif req.has("any_of"):
		if req.size() != 1 or not V.ids(req.any_of):
			return []
		for term: String in req.any_of:
			var pair := term.split(":")
			if pair.size() != 2:
				return []
			choices.append({pair[0]: pair[1]})
	elif not req.is_empty():
		choices.append(req)
	for choice: Dictionary in choices:
		for family: String in choice:
			if not choice[family] in RANKS or (not families.has(family) and not family in groups.values()):
				return []
	return choices


func _valid_gear(id: String, row: Dictionary) -> bool:
	if not V.number(row.get("price"), 0, 1000000000) or not row.get("shop", "none") in ["none", "unlimited", "limited"] \
			or not V.number(row.get("stock", rules.limited_stock), 1) or not V.number(row.get("opens_after", 0)) \
			or not V.number(row.get("restock_every", 1), 1):
		return false
	if not row.get("sellable", true) is bool:
		return false
	if accessories.has(id):
		return V.identifier(row.get("type")) and row.get("bonus", {}) is Dictionary and not row.has("uses")
	if not V.number(row.get("uses"), 0, 1000000):
		return false
	if items.has(id):
		return true
	if row.uses < 1 or not families.has(row.get("family")) or not row.get("rank") in RANKS \
			or not V.identifier(row.get("kind")) or not V.ids(row.get("class_only", []), classes) \
			or not row.get("personal", false) is bool or not row.get("regalia", false) is bool \
			or (row.has("owner_id") and not V.identifier(row.owner_id)) \
			or not V.number(row.get("repair_cost", rules.repair_cost), 1) \
			or not V.number(row.get("min")) or not V.number(row.get("max"), row.min):
		return false
	for field: String in ["might", "weight", "hit", "crit"]:
		if not V.number(row.get(field), -V.LIMIT):
			return false
	return not repairable(id) or V.number(row.get("broken_might"))


func repairable(id: String) -> bool:
	if not weapons.has(id):
		return false
	var row: Dictionary = weapons[id]
	# R03 では神器の杖も broken_might を持つが category は回復杖。
	return row.get("personal", false) or (row.rank == "S" and row.get("regalia",
			row.get("category") == "regalia" or row.has("broken_might")))


func shop_mode(id: String) -> String:
	var row: Dictionary = gear[id]
	if row.price == 0 or row.get("shop") == "none":
		return "none"
	if accessories.has(id):
		return "limited"
	if items.has(id):
		for job: Dictionary in classes.values():
			if job.get("promotion_item") == id:
				return "limited"
		return row.get("shop", "unlimited")
	return row.get("shop", "none")
