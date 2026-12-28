extends RefCounted
## 基礎値は現在兵種から毎回取得する。個人値・獲得分は横転職で書き換えない。
const Catalog := preload("campaign_catalog.gd")
const V := preload("campaign_values.gd")
const SAVED := [
	"id", "job_id", "personal_skill", "gender", "branches", "unlocks", "talents", "role",
	"level", "exp", "personal_base", "growth", "cap_mod", "gains", "expected", "carry",
	"highest_tier", "proficiency", "mastery", "free_skills", "bag", "accessory", "lost", "injured"
]

var catalog: Catalog
var id: String
var job_id: String
var personal_skill: String
var gender: String
var branches: Array = []
var unlocks: Array = []
var talents: Array = []
var role: String = "regular"
var level: int = 1
var exp: int = 0
var personal_base: Dictionary = {}
var growth: Dictionary = {}
var cap_mod: Dictionary = {}
var gains: Dictionary = {}
var expected: Dictionary = {} # 入隊以来の期待上昇量 ×100
var carry: Dictionary = {}
var highest_tier: int = 0
var proficiency: Dictionary = {} # 武器経験値 ×100
var mastery: Dictionary = {}
var free_skills: Array = []
var bag: Array = []
var accessory: Dictionary = {}
var lost: bool = false
var injured: bool = false


func _init(data: Catalog) -> void:
	catalog = data


func setup(unit_id: String, class_id: String, personal: String, spec: Dictionary = {}) -> bool:
	if not catalog.classes.has(class_id):
		return false
	id = unit_id
	job_id = class_id
	personal_skill = personal
	highest_tier = job().tier
	var profile := spec.duplicate(true)
	for field: String in profile:
		if not field in ["personal_base", "growth", "cap_mod", "level", "gender", "branches",
				"unlocks", "talents", "role", "gains", "proficiency", "expected"] \
				or typeof(get(field)) != typeof(spec[field]):
			return false
		set(field, profile[field])
	if not _valid_profile():
		return false
	for stat: String in catalog.stats:
		if not expected.has(stat):
			expected[stat] = mini((level - 1) * rate(stat), expectation_limit(stat))
	for family: String in job().families:
		if not proficiency.has(family):
			proficiency[family] = 0
	return valid()


func job() -> Dictionary:
	return catalog.classes[job_id]


func available() -> bool:
	return not lost and not injured


func rate(stat: String) -> int:
	return maxi(0, growth.get(stat, 0) + job().growth_bonus[stat])


func cap(stat: String) -> int:
	var limit: int
	if stat == "mov" and not job().stat_caps.has(stat):
		limit = job().base_stats.mov + catalog.rules.get("movement_cap_bonus", 0)
	else:
		limit = job().stat_caps[stat]
	return maxi(1 if stat == "hp" else 0, limit + cap_mod.get(stat, 0))


func base(stat: String) -> int:
	return job().base_stats[stat] + personal_base.get(stat, 0)


func expectation_limit(stat: String) -> int:
	return maxi(0, cap(stat) - base(stat)) * 100


func value(stat: String) -> int:
	return clampi(base(stat) + gains.get(stat, 0), 1 if stat == "hp" else 0, cap(stat))


func stats() -> Dictionary:
	var result: Dictionary = job().base_stats.duplicate()
	if result.has("mov") and catalog.rules.has("boosters"):
		result.mov = value("mov")
	for stat: String in catalog.stats:
		result[stat] = value(stat)
	return result


func slots() -> Array:
	var result: Array = [personal_skill, job().class_skill] + free_skills
	while result.size() < 2 + catalog.rules.free_slots:
		result.append("")
	return result


func learned(skill_id: String) -> bool:
	var skill: Dictionary = catalog.skills.get(skill_id, {})
	if skill.get("kind") != "mastery" or not skill.get("equippable", false):
		return false
	for class_id: String in mastery:
		if catalog.classes[class_id].mastery_skill == skill_id and mastery[class_id] >= skill.mastery_count:
			return true
	return false


func snapshot() -> Dictionary:
	var result: Dictionary = {}
	for key: String in SAVED:
		result[key] = get(key)
	return result.duplicate(true)


func restore(record: Dictionary) -> bool:
	if record.size() != SAVED.size():
		return false
	for key: String in SAVED:
		if typeof(get(key)) != typeof(record.get(key)):
			return false
		set(key, record[key])
	return valid()


func _valid_profile() -> bool:
	if not V.identifier(id) or not catalog.classes.has(job_id) or not V.identifier(personal_skill) \
			or catalog.skills.get(personal_skill, {}).get("kind") in ["class", "mastery"] \
			or not role in ["regular", "retreat", "critical"] or not V.number(level, 1, catalog.rules.level_cap) \
			or not V.ids(branches, catalog.classes) or not V.ids(unlocks) or not V.ids(talents, catalog.families):
		return false
	if level < job().level_requirement or job().get("gender", gender) != gender:
		return false
	var permanent: Array = catalog.stats + ["mov"] if catalog.rules.has("boosters") else catalog.stats
	for field: String in ["personal_base", "growth", "cap_mod", "gains", "expected", "carry"]:
		var values: Dictionary = get(field)
		var allowed: Array = permanent if field in ["personal_base", "cap_mod", "gains"] else catalog.stats
		if not V.integers(values, -100000000, 100000000) or not V.ids(values.keys(), allowed):
			return false
	return V.integers(gains) and V.integers(expected) and V.integers(carry, 0, 99) \
			and V.integers(cap_mod, catalog.rules.cap_modifier_min, catalog.rules.cap_modifier_max)


func valid() -> bool:
	if not _valid_profile() or highest_tier != job().tier or not V.number(exp, 0, catalog.rules.exp_per_level - 1) \
			or (level == catalog.rules.level_cap and exp != 0) or expected.size() != catalog.stats.size() \
			or (lost and role != "regular") or (injured and role != "retreat") \
			or (not available() and (not bag.is_empty() or not accessory.is_empty())):
		return false
	var maximum: int = catalog.rules.rank_thresholds[Catalog.RANKS.back()] * 100
	if not V.integers(proficiency, 0, maximum) or not V.ids(proficiency.keys(), catalog.families) \
			or not catalog.compatible(proficiency.keys() + talents) or not proficiency.has_all(job().families):
		return false
	if not V.integers(mastery) or not V.ids(mastery.keys(), catalog.classes):
		return false
	for class_id: String in mastery:
		var skill: Dictionary = catalog.skills[catalog.classes[class_id].mastery_skill]
		if mastery[class_id] > skill.mastery_count:
			return false
	if not V.ids(free_skills, catalog.skills) or free_skills.size() > catalog.rules.free_slots:
		return false
	for skill: String in free_skills:
		if not learned(skill):
			return false
	return true
