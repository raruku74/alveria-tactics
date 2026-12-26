extends RefCounted
const Unit := preload("campaign_unit.gd")
const Catalog := preload("campaign_catalog.gd")
const V := preload("campaign_values.gd")


static func points(unit: Unit, family: String) -> float:
	return unit.proficiency.get(family, 0) / 100.0


## 実際に使えるランク。横転職前の累積値は失わない。
static func rank(unit: Unit, family: String) -> String:
	var limit: String = unit.job().rank_caps.get(family, "")
	if limit.is_empty():
		return ""
	var result: String = ""
	for grade: String in Catalog.RANKS:
		if unit.proficiency[family] < unit.catalog.rules.rank_thresholds[grade] * 100:
			break
		result = grade
		if grade == limit:
			break
	return result


## 所持・運搬と装備可否を分離。光闇は過去の習得系統と才能も対象。
static func can_equip(unit: Unit, weapon_id: String) -> bool:
	var row: Dictionary = unit.catalog.weapons.get(weapon_id, {})
	if not unit.available() or row.is_empty() or row.get("owner_id", unit.id) != unit.id \
			or (row.has("class_only") and not unit.job_id in row.class_only):
		return false
	return unit.catalog.compatible(unit.proficiency.keys() + unit.talents + [row.family]) \
			and Catalog.RANKS.find(rank(unit, row.family)) >= Catalog.RANKS.find(row.rank)


static func train(unit: Unit, family: String, action: String) -> bool:
	var rules: Dictionary = unit.catalog.rules
	if not unit.available() or not rules.action_points.has(action) or not family in unit.job().families:
		return false
	var multiplier: int = rules.aptitude_percent if family in unit.talents else 100
	var limit: int = rules.rank_thresholds[unit.job().rank_caps[family]] * 100
	if unit.proficiency[family] >= limit:
		return false
	unit.proficiency[family] = mini(limit, unit.proficiency[family] + rules.action_points[action] * multiplier)
	return true


static func _meets(unit: Unit, conditions: Dictionary) -> bool:
	for required: String in conditions:
		var needed: int = unit.catalog.rules.rank_thresholds[conditions[required]] * 100
		var met: bool = false
		for family: String in unit.proficiency:
			if (family == required or unit.catalog.groups.get(family) == required) \
					and unit.proficiency[family] >= needed:
				met = true
				break
		if not met:
			return false
	return true


static func eligible(unit: Unit, target: String) -> bool:
	var data: Catalog = unit.catalog
	var src: Dictionary = unit.job()
	var dst: Dictionary = data.classes.get(target, {})
	if not unit.available() or dst.is_empty() or target == unit.job_id or src.tier == 0 \
			or dst.get("gender", unit.gender) != unit.gender or (dst.has("unlock") and not dst.unlock in unit.unlocks) \
			or not data.compatible(unit.proficiency.keys() + unit.talents + dst.families):
		return false
	var lateral: bool = src.tier == dst.tier
	if lateral:
		# 同段階の明示経路、同じ分岐元、または個人ごとの適性先。
		var allowed: bool = target in unit.branches or target in src.promotes_to
		for parent: String in src.promotes_from:
			if parent in dst.promotes_from:
				allowed = true
		if not allowed:
			return false
	elif not target in src.promotes_to or dst.tier != src.tier + 1 \
			or unit.level > data.rules.last_promotion_level.get(str(dst.tier), data.rules.level_cap):
		return false
	if unit.level < dst.level_requirement:
		return false
	for alternative: Dictionary in data.requirements.get(target, [{}]):
		if _meets(unit, alternative):
			return true
	return false


## すべての条件と現物を先に確認する。横転職ではプルフも最低保証も発生しない。
static func change(unit: Unit, target: String, convoy: Array) -> bool:
	if not eligible(unit, target):
		return false
	var dst: Dictionary = unit.catalog.classes[target]
	var first: bool = dst.tier > unit.highest_tier
	if first and not _consume_seal(unit.bag, dst.promotion_item) and not _consume_seal(convoy, dst.promotion_item):
		return false
	unit.job_id = target
	for family: String in dst.families:
		if not unit.proficiency.has(family):
			unit.proficiency[family] = 0
	if first:
		unit.highest_tier = dst.tier
		_apply_floor(unit)
	return true


static func _consume_seal(items: Array, seal: String) -> bool:
	for i: int in items.size():
		if items[i].id == seal and items[i].uses > 0:
			items[i].uses -= 1
			if items[i].uses == 0:
				items.remove_at(i)
			return true
	return false


static func _apply_floor(unit: Unit) -> void:
	var job: Dictionary = unit.job()
	for stat: String in unit.catalog.stats:
		if stat != "hp" and not stat in job.key_stats:
			continue
		var expected := roundi(unit.expected[stat] / 100.0) - int(unit.catalog.rules.floor_margin)
		var floor_value: int = job.get("promotion_floor", {}).get(stat, unit.base(stat) + expected)
		var deficit := mini(unit.cap(stat), floor_value) - unit.value(stat)
		if deficit > 0:
			unit.gains[stat] = unit.gains.get(stat, 0) + deficit


## 有効な行動と判定済みのときだけ1回。戦闘側が空振りの回復等を除外する。
static func practice(unit: Unit, valid_action: bool) -> bool:
	if not valid_action or not unit.available():
		return false
	var skill: Dictionary = unit.catalog.skills[unit.job().mastery_skill]
	var count: int = unit.mastery.get(unit.job_id, 0)
	if count >= skill.mastery_count:
		return false
	unit.mastery[unit.job_id] = count + 1
	return true


static func equip(unit: Unit, selection: Array) -> bool:
	if not unit.available() or not V.ids(selection) or selection.size() > unit.catalog.rules.free_slots:
		return false
	for skill_id: String in selection:
		if not unit.learned(skill_id):
			return false
	unit.free_skills = selection.duplicate()
	return true
