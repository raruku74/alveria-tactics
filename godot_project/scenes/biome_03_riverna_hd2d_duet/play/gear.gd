extends RefCounted
## 仕掛け: the bridge and the plank as the map JSON describes them ("gear"): where one stands to move them, what lies on which tiles, the words
## for the interface. It knows states and rules, never nodes. Swap the JSON for another map and this file needs no change.

const Board := preload("res://scenes/biome_03_riverna_hd2d_duet/play/board.gd")
const WORDS: Dictionary = {"bridge": "bridge_up", "plank": "plank_in"}      ## gear -> the state in the legend that holds when it is moved

var list: Array = []                 ## the entries of the map, in order
var state: Dictionary = {}           ## id -> name of its state now
var _by_id: Dictionary = {}
var _spots: Dictionary = {}          ## tile -> [id, name of the lever there]


func _init(map: Dictionary) -> void:
	list = map.get("gear", [])
	for g: Dictionary in list:
		_by_id[g["id"]] = g
		state[g["id"]] = g["start"]
		for s: Dictionary in g["spots"]:
			_spots[Vector2i(int(s["tile"][0]), int(s["tile"][1]))] = [g["id"], s["name"]]


func of(id: String) -> Dictionary:
	return _by_id[id]


## The gear one can move from a tile, or "".
func at(t: Vector2i) -> String:
	return _spots[t][0] if _spots.has(t) else ""


func spot_name(t: Vector2i) -> String:
	return _spots[t][1] if _spots.has(t) else ""


func spots(id: String = "") -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for t: Vector2i in _spots:
		if id == "" or _spots[t][0] == id:
			out.append(t)
	return out


func other(id: String) -> String:
	var two: Array = of(id)["states"]
	return two[1] if state[id] == two[0] else two[0]


func is_moved(id: String) -> bool:
	return state[id] != of(id)["states"][0]


## Sets a gear and tells the board which tiles changed.
func put(id: String, to: String, board: Board) -> void:
	state[id] = to
	board.moved[WORDS.get(id, id)] = is_moved(id)


func word(id: String, what: String) -> String:
	return str(of(id)[what][state[id]])
