extends RefCounted
## 出撃準備用。拠点では輸送隊を受け渡し先として使う。
const Catalog := preload("campaign_catalog.gd")
const Unit := preload("campaign_unit.gd")
const V := preload("campaign_values.gd")
const ACCESSORY := -1

var catalog: Catalog
var convoy: Array = []


func _init(data: Catalog) -> void:
	catalog = data


func valid_item(item: Variant) -> bool:
	if not item is Dictionary or item.size() != 2 or not catalog.gear.has(item.get("id")):
		return false
	var limit: int = catalog.gear[item.id].get("uses", 0)
	return V.number(item.get("uses"), 0 if limit == 0 or catalog.repairable(item.id) else 1, limit)


func valid_loadout(unit: Unit) -> bool:
	if unit.bag.size() > catalog.rules.max_items:
		return false
	for item: Variant in unit.bag:
		if not valid_item(item) or catalog.accessories.has(item.id):
			return false
	return unit.accessory.is_empty() or (valid_item(unit.accessory) and catalog.accessories.has(unit.accessory.id))


func grant(id: String) -> bool:
	if not catalog.gear.has(id):
		return false
	convoy.append({"id": id, "uses": catalog.gear[id].get("uses", 0)})
	return true


func withdraw(unit: Unit, index: int) -> bool:
	if unit.catalog != catalog or not unit.available() or index < 0 or index >= convoy.size():
		return false
	var item: Dictionary = convoy[index]
	if catalog.accessories.has(item.id):
		if not unit.accessory.is_empty():
			return false
		unit.accessory = item
	else:
		if unit.bag.size() >= catalog.rules.max_items:
			return false
		unit.bag.append(item)
	convoy.remove_at(index)
	return true


func deposit(unit: Unit, slot: int) -> bool:
	if unit.catalog != catalog or not unit.available():
		return false
	if slot == ACCESSORY and not unit.accessory.is_empty():
		convoy.append(unit.accessory)
		unit.accessory = {}
	elif slot >= 0 and slot < unit.bag.size():
		convoy.append(unit.bag.pop_at(slot))
	else:
		return false
	return true


func fall(unit: Unit) -> bool:
	if unit.catalog != catalog or not unit.available() or unit.role == "critical":
		return false
	convoy.append_array(unit.bag)
	unit.bag.clear()
	if not unit.accessory.is_empty():
		convoy.append(unit.accessory)
		unit.accessory = {}
	unit.injured = unit.role == "retreat"
	unit.lost = not unit.injured
	return true


func spend(unit: Unit, slot: int, cost: int = 1) -> bool:
	if unit.catalog != catalog or not unit.available() or slot < 0 or slot >= unit.bag.size() or cost < 1:
		return false
	var item: Dictionary = unit.bag[slot]
	if item.uses < cost:
		return false
	item.uses -= cost
	if item.uses == 0 and not catalog.repairable(item.id):
		unit.bag.remove_at(slot)
	return true


func use_booster(unit: Unit, source: String, index: int) -> bool:
	if unit == null or unit.catalog != catalog or not unit.available() or source not in ["convoy", "bag"]:
		return false
	var stack: Array = convoy if source == "convoy" else unit.bag
	if index < 0 or index >= stack.size() or not valid_item(stack[index]):
		return false
	var item: Dictionary = stack[index]
	var effect: Dictionary = catalog.rules.get("boosters", {}).get(item.id, {})
	if effect.is_empty() or item.uses <= 0:
		return false
	var stat: String = effect.stat
	var room: int = unit.cap(stat) - unit.value(stat)
	if room <= 0:
		return false
	# Preserve only the effective increase through promotion and reclassing.
	unit.gains[stat] = int(unit.gains.get(stat, 0)) + mini(room, effect.amount)
	item.uses -= 1
	if item.uses == 0:
		stack.remove_at(index)
	return true


func broken(item: Dictionary) -> bool:
	return item.uses == 0 and catalog.repairable(item.id)


func might(item: Dictionary) -> int:
	var weapon: Dictionary = catalog.weapons[item.id]
	return weapon.broken_might if broken(item) else weapon.might
