extends RefCounted
## 仕掛け: the grass fire, the white herd and the wind as the map JSON describes them ("gear"): where one stands to work them, which states of the legend hold
## then, the words for the interface. A gear may have any number of states; it steps from one to the next and round again. It knows states and rules, never nodes. Swap the JSON for another map and this file needs no change.

const Board := preload("res://scenes/biome_08_altan_hd2d_duet/play/board.gd")

var list: Array = []                 ## the entries of the map, in order
var state: Dictionary = {}           ## id -> name of its state now
var _by_id: Dictionary = {}
var _spots: Dictionary = {}          ## tile -> [id, name of the place, its whole entry]


func _init(map: Dictionary) -> void:
	list = map.get("gear", [])
	for g: Dictionary in list:
		_by_id[g["id"]] = g
		state[g["id"]] = g["start"]
		for s: Dictionary in g["spots"]:
			_spots[Vector2i(int(s["tile"][0]), int(s["tile"][1]))] = [g["id"], s["name"], s]


func of(id: String) -> Dictionary:
	return _by_id[id]


## The gear one can move from a tile, or "".
func at(t: Vector2i) -> String:
	return _spots[t][0] if _spots.has(t) else ""


func spot_name(t: Vector2i) -> String:
	return _spots[t][1] if _spots.has(t) else ""


## The whole entry of a place: "lights" = tiles that a brand from here sets alight, "side" = the state in which this gate is the one to open.
func entry(t: Vector2i) -> Dictionary:
	return _spots[t][2]


func spots(id: String = "") -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for t: Vector2i in _spots:
		if id == "" or _spots[t][0] == id:
			out.append(t)
	return out


func other(id: String) -> String:
	var all: Array = of(id)["states"]
	return all[(all.find(state[id]) + 1) % all.size()]


func is_moved(id: String) -> bool:
	return state[id] != of(id)["states"][0]


## Sets a gear and tells the board which tiles changed.
func put(id: String, to: String, board: Board) -> void:
	state[id] = to
	var flags: Dictionary = of(id)["flags"]
	for s: String in flags:
		for f: String in flags[s]:
			board.moved[f] = f in flags[to]


func word(id: String, what: String) -> String:
	return str(of(id)[what][state[id]])
