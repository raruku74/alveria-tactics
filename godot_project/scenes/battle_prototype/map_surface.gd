extends Control
## Flat schematic only. All rules, symbols and occupancy come from BattleState.
## This separate canvas keeps static terrain cached while the cursor moves.

const State := preload("res://scripts/core/battle_state.gd")
const CELL := 84.0
const COLORS := {
	"cliff": "222537", "valley_river": "153954", "road": "5a554c", "forest": "354f45",
	"stone_bridge": "69626a", "stairs": "9b7861", "courtyard": "655761", "pillar": "6b5d64",
	"supply_cart_obstacle": "493d46", "destructible_barricade": "655761",
	"fortress_wall": "34303f", "wooden_ladder": "433644", "rampart": "80727a",
	"corner_turret": "413747", "fortress_gate": "a18471", "fort_throne": "986054",
	"treasure_chest": "827479"
}
var state: State


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if state == null:
		return
	for pos: Vector2i in state.grid.cells:
		draw_set_transform(Vector2(pos) * CELL)
		var terrain: String = state.grid.tile(pos).terrain
		var seed_value: int = absi(pos.x * 73 + pos.y * 47 + pos.x * pos.y * 13)
		var color: Color = Color(COLORS.get(terrain, "665860")).lightened((seed_value % 7) * 0.009)
		draw_rect(Rect2(0, 0, CELL, CELL), color)
		match terrain:
			"valley_river":
				_water(seed_value)
			"cliff", "corner_turret":
				_cliff(seed_value)
				if terrain == "corner_turret":
					_tower()
			"forest":
				_tree(23, 45, 0.8)
				_tree(59, 48, 0.95)
				_tree(40, 67, 1.15)
			"fortress_wall":
				_wall()
			"stairs":
				_stairs()
			"wooden_ladder":
				_ladder()
			"stone_bridge", "rampart", "fortress_gate", "fort_throne", "treasure_chest":
				_paving(seed_value)
				if terrain == "stone_bridge":
					_kerb(pos, -1)
					_kerb(pos, 1)
				if terrain == "fortress_gate":
					_gate()
				elif terrain == "fort_throne":
					draw_rect(Rect2(12, 0, 60, 84), Color("8b363b"))
					draw_rect(Rect2(14, 0, 56, 84), Color("d9af69"), false, 2.0)
				elif state.grid.chests.has(pos):
					_chest()
			_:
				_ground(seed_value)
				if terrain == "pillar":
					_pillar()
				elif terrain == "supply_cart_obstacle":
					_cart()
				elif terrain == "destructible_barricade":
					_barricade(pos)
		draw_rect(Rect2(0, 0, CELL, CELL), Color("17152988"), false, 1.6)
		if state.grid.tile(pos).passable.infantry:
			draw_line(Vector2(2, 2), Vector2(82, 2), Color("ffdda51f"), 1)
	draw_set_transform(Vector2.ZERO)


func _water(seed_value: int) -> void:
	for i: int in 7:
		var y: float = 6 + i * 12
		var x: float = (seed_value * (i + 1) * 7) % 57
		var c: Color = Color("58b5c245") if i % 3 else Color("0c1e384d")
		draw_line(Vector2(x, y + 2), Vector2(x + 16, y), c, 2)
		draw_line(Vector2(x + 16, y), Vector2(x + 24, y + 2), c, 2)
	if seed_value % 3 == 0:
		draw_line(Vector2(14, 23), Vector2(29, 22), Color("e3b38e60"), 2)


func _cliff(seed_value: int) -> void:
	var x: float = 16 + seed_value % 40
	draw_colored_polygon(PackedVector2Array([Vector2(0, 8), Vector2(x, 32), Vector2(0, 82)]), Color("1d2031"))
	draw_colored_polygon(PackedVector2Array([Vector2(x, 32), Vector2(84, 0), Vector2(68, 56), Vector2(12, 82)]), Color("2e3043"))
	draw_colored_polygon(PackedVector2Array([Vector2(12, 82), Vector2(68, 56), Vector2(84, 80)]), Color("28283b"))
	draw_line(Vector2(x, 32), Vector2(84, 0), Color("6a57684d"), 2)


func _ground(seed_value: int) -> void:
	for i: int in 5:
		var x: float = 5 + (seed_value * 7 + i * 17) % 61
		var y: float = 9 + (seed_value * 3 + i * 11) % 68
		draw_line(Vector2(x, y), Vector2(x + 4 + seed_value % 10, y), Color("33283c49"), 3)
		draw_line(Vector2(x, y + 2), Vector2(x + 4 + seed_value % 9, y + 2), Color("e7b88426"), 1)


func _paving(seed_value: int) -> void:
	for y: int in [28, 56]:
		draw_line(Vector2(0, y), Vector2(84, y), Color("31273949"), 2)
	for i: int in 3:
		var x: float = 16 + (seed_value * 9 + i * 25) % 54
		draw_line(Vector2(x, i * 28), Vector2(x, i * 28 + 28), Color("31273949"), 2)


func _kerb(pos: Vector2i, direction: int) -> void:
	var neighbor: Dictionary = state.grid.tile(pos + Vector2i(direction, 0))
	if neighbor.get("terrain") != "valley_river":
		return
	var x: int = 1 if direction == -1 else 75
	draw_rect(Rect2(x, 0, 8, CELL), Color("443a50"))
	for y: int in [1, 29, 57]:
		draw_rect(Rect2(x, y, 8, 25), Color("af9180"))
		draw_rect(Rect2(x, y, 8, 4), Color("ddbb91"))


func _tree(x: int, y: int, scale_factor: float) -> void:
	draw_rect(Rect2(x - 3, y - 12, 6, 16), Color("382c38"))
	for i: int in 3:
		var w: float = (19 - i * 3) * scale_factor
		var base: float = y - i * 9 * scale_factor
		draw_colored_polygon(PackedVector2Array([Vector2(x - w, base), Vector2(x, base - 26 * scale_factor),
				Vector2(x + w, base)]), Color("183739"))
		draw_colored_polygon(PackedVector2Array([Vector2(x - w + 2, base - 2), Vector2(x, base - 25 * scale_factor),
				Vector2(x + w, base - 5)]), Color("507760") if i < 2 else Color("84a06e"))


func _wall() -> void:
	for i: int in 3:
		draw_rect(Rect2(1, i * 23 + 8, 82, 21), Color("514554"))
		draw_line(Vector2(21 + (i % 2) * 42, i * 23 + 8), Vector2(21 + (i % 2) * 42, i * 23 + 29), Color("2e2939"), 2)
	draw_rect(Rect2(0, 60, 84, 24), Color("231e305e"))
	draw_rect(Rect2(0, 12, 84, 7), Color("9f8180"))
	for x: int in [4, 46]:
		draw_rect(Rect2(x, 0, 33, 13), Color("836e70"))
		draw_rect(Rect2(x, 0, 33, 4), Color("c2a08b"))


func _tower() -> void:
	draw_circle(Vector2(42, 40), 36, Color("1c1b2c"))
	draw_circle(Vector2(42, 38), 34, Color("977a70"))
	draw_circle(Vector2(42, 38), 25, Color("504052"))
	for i: int in 8:
		var p: Vector2 = Vector2(42, 38) + Vector2.from_angle(i * PI / 4.0) * 29
		draw_rect(Rect2(p - Vector2(6, 6), Vector2(12, 12)), Color("d2ac8e"))


func _stairs() -> void:
	for y: int in range(0, 84, 14):
		draw_rect(Rect2(1, y, 82, 9), Color("c7a58a"))
		draw_line(Vector2(2, y + 10), Vector2(82, y + 10), Color("665160"), 4)
	for y: int in [29, 47]:
		draw_polyline(PackedVector2Array([Vector2(30, y + 8), Vector2(42, y), Vector2(54, y + 8)]), Color("503f4d"), 4)


func _ladder() -> void:
	for x: int in [22, 58]:
		draw_rect(Rect2(x - 3, 0, 10, 84), Color("251d2b"))
		draw_rect(Rect2(x, 0, 6, 84), Color("d39757"))
	for y: int in range(7, 84, 15):
		draw_rect(Rect2(24, y, 36, 5), Color("ffd689"))


func _chest() -> void:
	draw_rect(Rect2(12, 21, 60, 47), Color("342038"))
	draw_rect(Rect2(15, 24, 54, 39), Color("a45c31"))
	draw_rect(Rect2(15, 24, 54, 39), Color("f4bd65"), false, 3)
	draw_rect(Rect2(15, 38, 54, 5), Color("48232b"))
	for x: int in [23, 57]:
		draw_rect(Rect2(x, 25, 4, 38), Color("ffdb78"))
	draw_rect(Rect2(36, 37, 12, 14), Color("ffdf7a"))
	draw_rect(Rect2(40, 40, 4, 7), Color("503345"))
	draw_line(Vector2(43, 7), Vector2(43, 17), Color("fff3ad"), 3)
	draw_line(Vector2(38, 12), Vector2(48, 12), Color("fff3ad"), 3)


func _gate() -> void:
	for x: int in [2, 72]:
		draw_rect(Rect2(x, 0, 10, 84), Color("594654"))
		draw_rect(Rect2(x, 0, 4, 84), Color("ebc283"))


func _pillar() -> void:
	draw_rect(Rect2(17, 58, 52, 14), Color("3c3445"))
	draw_rect(Rect2(20, 53, 44, 12), Color("a09288"))
	draw_rect(Rect2(25, 24, 34, 33), Color("574d5b"))
	draw_rect(Rect2(28, 24, 21, 32), Color("958380"))
	draw_rect(Rect2(30, 24, 6, 30), Color("c2ab94"))
	draw_rect(Rect2(22, 14, 42, 14), Color("c9ad93"))
	draw_rect(Rect2(22, 23, 42, 6), Color("655565"))


func _cart() -> void:
	for y: int in [13, 26, 39]:
		draw_rect(Rect2(10, y, 64, 11), Color("9c633e"))
	for x: int in [23, 61]:
		draw_rect(Rect2(x - 3, 11, 6, 44), Color("4b3435"))
		draw_circle(Vector2(x, 54), 16, Color("2b2431"))
		draw_arc(Vector2(x, 54), 13, 0, TAU, 16, Color("bf8d5c"), 4)
		draw_circle(Vector2(x, 54), 4, Color("d1a66d"))


func _barricade(pos: Vector2i) -> void:
	draw_rect(Rect2(7, 24, 70, 11), Color("e49b51"))
	draw_rect(Rect2(7, 47, 70, 11), Color("e49b51"))
	for x: int in [25, 60]:
		for d: int in [-1, 1]:
			draw_line(Vector2(x + 12 * d, 13), Vector2(x - 12 * d, 65), Color("4e2b35"), 12)
			draw_line(Vector2(x + 12 * d, 14), Vector2(x - 12 * d, 64), Color("ba6c3c"), 7)
	draw_rect(Rect2(11, 70, 62, 8), Color("211f2c"))
	draw_rect(Rect2(13, 72, 58.0 * state.grid.obstacles[pos] / state.grid.tile(pos).destructible_hp, 4), Color("ffbc6d"))
