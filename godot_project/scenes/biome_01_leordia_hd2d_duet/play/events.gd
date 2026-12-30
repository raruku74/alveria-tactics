extends RefCounted
## 扉・宝箱・訪問: locked doors, chests and houses of a map, all of them data in the map JSON ("objects", "rooms", "items", "event_rule").
## This file knows only what is open, taken and carried. It moves nothing on the screen and touches neither save files nor battle code:
## a game asks look_at() and use() and copies the result into its own inventory. The rules are proposals.

const NONE: Vector2i = Vector2i(-1, -1)
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var objects: Array = []              ## as in the map
var rooms: Dictionary = {}           ## id -> {"name", "tiles", "door"}
var items: Dictionary = {}
var bag: Array[String] = []          ## ids of items the party carries
var done: Dictionary = {}            ## id of an object -> true once it has been opened or visited
var _start: Array[String] = []
var _by_id: Dictionary = {}
var _rule: Dictionary = {}


func _init(map: Dictionary) -> void:
	objects = map.get("objects", [])
	items = map.get("items", {})
	_rule = map.get("event_rule", {})
	for r: Dictionary in map.get("rooms", []):
		var tiles: Array[Vector2i] = []
		for t: Array in r["tiles"]:
			tiles.append(Vector2i(int(t[0]), int(t[1])))
		rooms[r["id"]] = {"name": r["name"], "tiles": tiles, "door": r["door"]}
	for o: Dictionary in objects:
		_by_id[o["id"]] = o
	for i: Variant in map.get("bag", []):
		_start.append(str(i))
	reset()


## Everything shut, untouched and in its place again.
func reset() -> void:
	done.clear()
	bag = _start.duplicate()


func of(id: String) -> Dictionary:
	return _by_id.get(id, {})


func tile(id: String) -> Vector2i:
	return Vector2i(int(_by_id[id]["tile"][0]), int(_by_id[id]["tile"][1]))


func is_open(room: String) -> bool:
	return not rooms.has(room) or done.has(rooms[room]["door"])


## Objects one may know of: nothing that stands in a room whose door is shut.
func known() -> Array[String]:
	var out: Array[String] = []
	for o: Dictionary in objects:
		if is_open(str(o.get("room", ""))):
			out.append(o["id"])
	return out


## The known object on a tile, or "".
func at(t: Vector2i) -> String:
	for id: String in known():
		if tile(id) == t:
			return id
	return ""


## Tiles nobody can enter: chests always, doors while they are shut.
func blocked() -> Dictionary:
	var out: Dictionary = {}
	for o: Dictionary in objects:
		if o["type"] == "chest" or o["type"] == "door" and not done.has(o["id"]):
			out[tile(o["id"])] = o["id"]
	return out


## Tiles of all rooms whose door is shut.
func shut() -> Dictionary:
	var out: Dictionary = {}
	for id: String in rooms:
		if not is_open(id):
			for t: Vector2i in rooms[id]["tiles"]:
				out[t] = id
	return out


## Where one has to stand to use an object: before a house on its tile, else on a tile beside it.
func from_where(id: String) -> Array[Vector2i]:
	var t: Vector2i = tile(id)
	var out: Array[Vector2i] = []
	if _by_id[id]["type"] == "house":
		out.append(t)
		return out
	for d: Vector2i in SIDES:
		out.append(t + d)
	return out


## What the button should say, whether the key for it is there, and what to tell when it is not.
func look_at(id: String) -> Dictionary:
	var o: Dictionary = _by_id[id]
	var verb: String = {"house": "訪問する", "door": "鍵で開ける", "chest": "開ける"}[o["type"]]
	if done.has(id):
		return {"verb": verb, "ready": false, "why": {"house": "訪問ずみ", "door": "開いている", "chest": "空になっている"}[o["type"]]}
	if o.has("needs"):
		if not bag.has(o["needs"]):
			return {"verb": "鍵で開ける", "ready": false, "why": "%sが必要" % item_name(o["needs"])}
		return {"verb": "鍵で開ける", "ready": true, "why": "%sを使う" % item_name(o["needs"])}
	return {"verb": verb, "ready": true, "why": ""}


func item_name(id: String) -> String:
	return str(items.get(id, {}).get("name", id))


## Opens a door or a chest, or visits a house. Returns what happened: {"ok", "id", "title", "speaker", "text", "item", "opens"}.
func use(id: String) -> Dictionary:
	var o: Dictionary = _by_id[id]
	var out: Dictionary = {"ok": false, "id": id, "title": str(o["name"]), "speaker": "", "text": "", "item": "", "opens": ""}
	if done.has(id):
		out["text"] = str(o.get("again", {"door": "扉はもう開いている。", "chest": "宝箱は空になっている。"}.get(o["type"], "")))
		return out
	if o.has("needs"):
		if not bag.has(o["needs"]):
			out["text"] = "鍵がかかっている。%sがあれば開けられる。" % item_name(o["needs"])
			return out
		if bool(_rule.get("key_is_used_up", true)):
			bag.erase(o["needs"])
	done[id] = true
	out["ok"] = true
	if o.has("gives"):
		bag.append(str(o["gives"]))
		out["item"] = str(o["gives"])
	match str(o["type"]):
		"house":
			out["speaker"] = str(o.get("speaker", ""))
			out["text"] = str(o.get("line", ""))
		"chest":
			out["text"] = "宝箱を開けた。"
		"door":
			out["opens"] = str(o.get("opens_room", ""))
			out["text"] = "%sを使って扉を開けた。中に敵がいる！" % item_name(o["needs"]) if o.has("needs") else "扉を開けた。"
	return out
