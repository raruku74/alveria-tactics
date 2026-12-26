extends RefCounted
const Inventory := preload("campaign_inventory.gd")
const Catalog := preload("campaign_catalog.gd")
const V := preload("campaign_values.gd")

var catalog: Catalog
var inventory: Inventory
var gold: int
var stock: Dictionary = {}


func _init(store: Inventory, starting_gold: int = 0) -> void:
	catalog = store.catalog
	inventory = store
	gold = starting_gold
	_restock(0)


func _restock(cleared: int) -> void:
	for id: String in catalog.gear:
		var row: Dictionary = catalog.gear[id]
		var elapsed: int = cleared - row.get("opens_after", 0)
		if elapsed < 0 or elapsed % row.get("restock_every", 1) != 0:
			continue
		match catalog.shop_mode(id):
			"limited":
				stock[id] = row.get("stock", catalog.rules.limited_stock)
			"unlimited":
				stock[id] = -1


func valid(cleared: int) -> bool:
	if not V.number(gold):
		return false
	var count: int = 0
	for id: String in catalog.gear:
		var row: Dictionary = catalog.gear[id]
		var mode: String = catalog.shop_mode(id)
		if mode == "none" or row.get("opens_after", 0) > cleared:
			continue
		count += 1
		if mode == "limited":
			if not V.number(stock.get(id), 0, row.get("stock", catalog.rules.limited_stock)):
				return false
		elif stock.get(id) != -1:
			return false
	return count == stock.size()


func buy(id: String) -> bool:
	if stock.get(id, 0) == 0:
		return false
	var price: int = catalog.gear[id].price
	if gold < price or not inventory.grant(id):
		return false
	gold -= price
	if stock[id] > 0:
		stock[id] -= 1
	return true


func sell_price(item: Dictionary) -> int:
	if not inventory.valid_item(item):
		return 0
	var row: Dictionary = catalog.gear[item.id]
	if not row.get("sellable", true):
		return 0
	var total: int = row.get("uses", 0)
	var price: int = row.price
	@warning_ignore("integer_division")
	return (price * item.uses) / (2 * total) if total > 0 else price / 2


func sell(index: int) -> bool:
	if index < 0 or index >= inventory.convoy.size():
		return false
	var proceeds := sell_price(inventory.convoy[index])
	if proceeds == 0 or not credit(proceeds):
		return false
	inventory.convoy.remove_at(index)
	return true


func credit(amount: int) -> bool:
	if not V.number(amount, 0, V.LIMIT - gold):
		return false
	gold += amount
	return true


func repair(index: int) -> bool:
	if index < 0 or index >= inventory.convoy.size():
		return false
	var item: Dictionary = inventory.convoy[index]
	if not inventory.broken(item):
		return false
	var row: Dictionary = catalog.weapons[item.id]
	var cost: int = row.get("repair_cost", catalog.rules.repair_cost)
	if gold < cost:
		return false
	gold -= cost
	item.uses = row.uses
	return true
