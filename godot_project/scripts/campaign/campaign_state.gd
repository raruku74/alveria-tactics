extends RefCounted
## 拠点時点の集約。復元は別インスタンスに検証してから全体を入れ替える。
const Catalog := preload("campaign_catalog.gd")
const Unit := preload("campaign_unit.gd")
const Growth := preload("campaign_growth.gd")
const Promotion := preload("campaign_promotion.gd")
const Inventory := preload("campaign_inventory.gd")
const Shop := preload("campaign_shop.gd")
const Support := preload("campaign_support.gd")
const V := preload("campaign_values.gd")
const VERSION := 1

var catalog: Catalog
var units: Dictionary[String, Unit] = {}
var growth: Growth
var inventory: Inventory
var shop: Shop
var support: Support
var cleared: Array = []
var game_over: bool = false


func _init(data: Catalog, mode: String = "random", initial_seed: int = 0, gold: int = 0) -> void:
	catalog = data
	growth = Growth.new(mode, initial_seed)
	inventory = Inventory.new(catalog)
	shop = Shop.new(inventory, gold)
	support = Support.new(catalog, units)


func enlist(id: String, class_id: String, personal_skill: String, spec: Dictionary = {}) -> Unit:
	if game_over or units.has(id):
		return null
	var unit := Unit.new(catalog)
	if not unit.setup(id, class_id, personal_skill, spec):
		return null
	units[id] = unit
	return unit


func use_booster(unit_id: String, source: String, index: int) -> bool:
	return not game_over and units.has(unit_id) and inventory.use_booster(units[unit_id], source, index)


func change_class(id: String, target: String) -> bool:
	return not game_over and units.has(id) and Promotion.change(units[id], target, inventory.convoy)


func fallen(id: String) -> bool:
	if game_over or not units.has(id):
		return false
	if units[id].role == "critical":
		game_over = true
		return true
	return inventory.fall(units[id])


func clear_chapter(chapter: String, reward: int = 0, bonus: int = 0) -> bool:
	if game_over or not V.identifier(chapter) or chapter in cleared or not V.number(reward) \
			or not V.number(bonus) or not shop.credit(reward + bonus):
		return false
	cleared.append(chapter)
	shop._restock(cleared.size())
	return true


func snapshot() -> Dictionary:
	var roster: Dictionary = {}
	for id: String in units:
		roster[id] = units[id].snapshot()
	return {
		"version": VERSION, "catalog": catalog.signature, "mode": growth.mode,
		"seed": str(growth.rng.seed), "rng": str(growth.rng.state), "units": roster,
		"convoy": inventory.convoy.duplicate(true), "gold": shop.gold, "stock": shop.stock.duplicate(),
		"support": support.links.duplicate(true), "cleared": cleared.duplicate(), "game_over": game_over
	}


func valid() -> bool:
	if catalog.signature.is_empty() or not growth.mode in Growth.MODES or not V.ids(cleared) \
			or not shop.valid(cleared.size()) or not support.valid():
		return false
	for item: Variant in inventory.convoy:
		if not inventory.valid_item(item):
			return false
	var critical: bool = false
	for id: String in units:
		var unit: Unit = units[id]
		if unit.id != id or not unit.valid() or not inventory.valid_loadout(unit):
			return false
		if unit.role == "critical":
			critical = true
	return not game_over or critical


func serialize() -> String:
	return JSON.stringify(snapshot(), "", true, true) if valid() else ""


func restore(text: String) -> bool:
	var record: Dictionary = V.parse_object(text)
	if record.size() != 12 or record.get("version") != VERSION or record.get("catalog") != catalog.signature \
			or not record.get("mode") in Growth.MODES or not record.get("units") is Dictionary \
			or not record.get("convoy") is Array or not V.number(record.get("gold")) \
			or not record.get("stock") is Dictionary or not record.get("support") is Dictionary \
			or not V.ids(record.get("cleared")) or not record.get("game_over") is bool:
		return false
	for key: String in ["seed", "rng"]:
		if not record.get(key) is String or not record[key].is_valid_int() or str(int(record[key])) != record[key]:
			return false
	var candidate := new(catalog, record.mode, int(record.seed), record.gold)
	candidate.growth.rng.state = int(record.rng)
	for id: String in record.units:
		var unit := Unit.new(catalog)
		if not record.units[id] is Dictionary or not unit.restore(record.units[id]):
			return false
		candidate.units[id] = unit
	candidate.inventory.convoy = record.convoy
	candidate.shop.stock = record.stock
	candidate.support.links = record.support
	candidate.cleared = record.cleared
	candidate.game_over = record.game_over
	if not candidate.valid():
		return false
	units = candidate.units
	growth = candidate.growth
	inventory = candidate.inventory
	shop = candidate.shop
	support = candidate.support
	cleared = candidate.cleared
	game_over = candidate.game_over
	return true
