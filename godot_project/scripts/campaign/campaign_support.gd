extends RefCounted
## 昇格は拠点会話ごとに1段階。組はID順に一度だけ記録し、Sの相手はそこから導く。
const Catalog := preload("campaign_catalog.gd")
const Unit := preload("campaign_unit.gd")
const V := preload("campaign_values.gd")

var catalog: Catalog
var roster: Dictionary[String, Unit]
var links: Dictionary = {}


func _init(data: Catalog, units: Dictionary[String, Unit]) -> void:
	catalog = data
	roster = units


func _active(a: String, b: String) -> bool:
	return a != b and roster.has(a) and roster.has(b) and roster[a].available() and roster[b].available()


func pair(a: String, b: String) -> Dictionary:
	if a > b:
		return pair(b, a)
	return links.get(a, {}).get(b, {})


func add(a: String, b: String, points: int) -> bool:
	if not _active(a, b) or points <= 0:
		return false
	if a > b:
		return add(b, a, points)
	if not links.has(a):
		links[a] = {}
	if not links[a].has(b):
		links[a][b] = {"points": 0, "rank": ""}
	var bond: Dictionary = links[a][b]
	var limit: int = catalog.rules.support[Catalog.BONDS.back()].points
	bond.points += mini(limit - bond.points, points)
	return true


func partner(id: String) -> String:
	for other: String in roster:
		if pair(id, other).get("rank") == Catalog.BONDS.back():
			return other
	return ""


func unlock(a: String, b: String) -> bool:
	var bond: Dictionary = pair(a, b)
	if not _active(a, b) or bond.is_empty():
		return false
	var next: int = Catalog.BONDS.find(bond.rank) + 1
	if next >= Catalog.BONDS.size():
		return false
	var rank: String = Catalog.BONDS[next]
	if bond.points < catalog.rules.support[rank].points:
		return false
	if rank == Catalog.BONDS.back() and (partner(a) != "" or partner(b) != ""):
		return false
	bond.rank = rank
	return true


func bonus(a: String, b: String, distance: int) -> Dictionary:
	if not _active(a, b) or distance < 1 or distance > catalog.rules.support_radius:
		return {}
	var rank: String = pair(a, b).get("rank", "")
	if rank.is_empty():
		return {}
	var row: Dictionary = catalog.rules.support[rank]
	return (row.adjacent if distance == 1 else row.range).duplicate()


func total(id: String, distances: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for other: String in distances:
		var values: Dictionary = bonus(id, other, distances[other])
		for stat: String in values:
			result[stat] = result.get(stat, 0) + values[stat]
	return result


func valid() -> bool:
	var locked: Dictionary = {}
	var table: Dictionary = catalog.rules.support
	for a: String in links:
		if not roster.has(a) or not links[a] is Dictionary or links[a].is_empty():
			return false
		for b: String in links[a]:
			var bond: Variant = links[a][b]
			if not roster.has(b) or a >= b or not bond is Dictionary or bond.size() != 2 \
					or not V.number(bond.get("points"), 1, table[Catalog.BONDS.back()].points):
				return false
			if bond.get("rank") == "":
				continue
			if not bond.get("rank") in Catalog.BONDS or bond.points < table[bond.rank].points:
				return false
			if bond.rank == Catalog.BONDS.back():
				if locked.has(a) or locked.has(b):
					return false
				locked[a] = true
				locked[b] = true
	return true
