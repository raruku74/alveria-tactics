extends "res://scenes/battle_prototype/tap_surface.gd"

signal tile_pressed(x: int, y: int)

const Surface := preload("res://scenes/battle_prototype/map_surface.gd")
const Ink := preload("res://scenes/battle_prototype/ink.gd")
const State := preload("res://scripts/core/battle_state.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Grid := preload("res://scripts/core/battle_grid.gd")
const CELL := Surface.CELL

var state: State
var layers: Dictionary = {}
var terrain: Surface = Surface.new()
var typeface: Font = Ink.font(true)
var last_unit: String = ""


func _ready() -> void:
	super()
	terrain.show_behind_parent = true
	add_child(terrain)
	tapped.connect(_on_tap)


func update_view(model: State, overlays: Dictionary, terrain_changed: bool) -> void:
	state = model
	layers = overlays
	size = Vector2(state.grid.size) * CELL
	terrain.size = size
	terrain.state = state
	if terrain_changed:
		terrain.queue_redraw()
	queue_redraw()


func cell_at(point: Vector2) -> Vector2i:
	return Vector2i((point / CELL).floor())


func _on_tap(pos: Vector2) -> void:
	var cell: Vector2i = cell_at(pos)
	if cell == cell_at(pressed_at) and state.grid.cells.has(cell):
		tile_pressed.emit(cell.x, cell.y)


func _draw() -> void:
	if state == null or layers.is_empty():
		return
	var border: Rect2 = Rect2(Vector2.ZERO, size).grow(6)
	draw_rect(border, Color("a68d66"), false, 2)
	Ink.frame(self, border.grow(3), Ink.GOLD, 36, 3)
	for cell: Vector2i in state.grid.cells:
		_overlay(cell)
	_path()
	for actor: Unit in state.units.values():
		if actor.alive():
			_piece(actor)
	for cell: Vector2i in layers.warnings:
		var rect: Rect2 = _box(cell)
		Ink.frame(self, rect.grow(-4), Color("fff093"), 21, 5)
		var center: Vector2 = rect.position + Vector2(70, 13)
		Ink.diamond(self, center, 14, Color("ff492d"))
		draw_string(typeface, center + Vector2(-11, 7), "!", HORIZONTAL_ALIGNMENT_CENTER, 22, 20, Color.WHITE)
	if layers.selected != Grid.NONE:
		Ink.frame(self, _box(layers.selected).grow(-2), Ink.GOLD, 20, 5)
	if not layers.path.is_empty():
		Ink.frame(self, _box(layers.path.back()).grow(-6), Color("fff6b2"), 24, 4)
	if layers.target != Grid.NONE:
		Ink.frame(self, _box(layers.target).grow(-4), Color.WHITE, 24, 5)
	if layers.canto_to != Grid.NONE:
		Ink.frame(self, _box(layers.canto_to).grow(-3), Ink.GREEN, 20, 4)
	if Rect2(Vector2.ZERO, size).has_point(hovered):
		draw_rect(_box(cell_at(hovered)).grow(-3), Color("fff8df88"), false, 2)


func _box(cell: Vector2i) -> Rect2:
	return Rect2(Vector2(cell) * CELL, Vector2.ONE * CELL)


func _overlay(cell: Vector2i) -> void:
	var r: Rect2 = _box(cell).grow(-2)
	if layers.danger.has(cell):
		draw_rect(r, Color("bb284462"))
		for i: int in [0, 20, 40, 60]:
			draw_line(r.position + Vector2(i, 80), r.position + Vector2(80, i), Color("ff8d7966"), 2)
			if i != 0:
				draw_line(r.position + Vector2(0, i), r.position + Vector2(i, 0), Color("ff8d7966"), 2)
	if layers.move.has(cell):
		draw_rect(r, Color("2699e230") if layers.origin_locked else Color("2699e274"))
		draw_rect(r, Color("92e2ff80") if layers.origin_locked else Color("92e2ffb9"), false, 2)
		if layers.danger.has(cell):
			Ink.diamond(self, r.position + Vector2(11, 11), 7.5, Ink.RED)
	if layers.range.has(cell) and (layers.origin_locked or not layers.move.has(cell)):
		var color: Color = Ink.GREEN if layers.healing else Color("ff9674")
		draw_rect(r, Color(color, 0.22))
		draw_rect(r, Color(color, 0.77), false, 2.5)
	if layers.canto.has(cell):
		draw_rect(r.grow(-4), Color("93e6bc99"), false, 4)
	if layers.squad.has(cell):
		Ink.frame(self, r, Color("ffbb87"), 14, 3)
	if layers.warnings.has(cell):
		draw_rect(r, Color("ff4a2f9f"))
		for d: int in [-1, 1]:
			draw_line(r.get_center() + Vector2(32, d * 32), r.get_center() - Vector2(32, d * 32), Color("ffd470"), 5)


func _path() -> void:
	for i: int in range(1, layers.path.size()):
		var a: Vector2 = _box(layers.path[i - 1]).get_center()
		var b: Vector2 = _box(layers.path[i]).get_center()
		var p: Vector2 = a.lerp(b, 0.58)
		var d: Vector2 = a.direction_to(b)
		draw_line(a, b, Color("322e3cc2"), 9)
		draw_line(a, b, Ink.GOLD, 4)
		draw_polyline(PackedVector2Array([p - d * 10 + d.orthogonal() * 10, p,
			p - d * 10 - d.orthogonal() * 10]), Ink.LIGHT, 4)


func _piece(actor: Unit) -> void:
	var center: Vector2 = _box(actor.pos).get_center() - Vector2(0, 4)
	var ally: bool = actor.team == "player"
	var spent: bool = ally and actor.acted
	var special: bool = actor.id in [state.hero_id, state.boss_id]
	var fill: Color = Color("1b6192") if ally else Color("9e3844")
	var edge: Color = Ink.BLUE if ally else Ink.RED
	if spent:
		fill = Color("3f5063")
		edge = Color("8f9ca7")
	if special:
		edge = Ink.GOLD
	draw_circle(center + Vector2(1, 4), 35, Color("100f20ae"), true, -1, true)
	var r: Rect2 = _box(actor.pos)
	if ally:
		draw_circle(center, 34, Ink.DARK, true, -1, true)
		draw_circle(center, 31, fill, true, -1, true)
		draw_arc(center, 30, 0, TAU, 32, edge, 3, true)
		draw_arc(center, 25, PI + 0.4, TAU - 0.4, 16, Color("d4f6ff4d"), 1, true)
	else:
		var polygon: PackedVector2Array = PackedVector2Array()
		for xy: Vector2 in [Vector2(-29, -28), Vector2(29, -28), Vector2(29, 12),
				Vector2(21, 22), Vector2(0, 33), Vector2(-21, 22), Vector2(-29, 12)]:
			polygon.append(center + xy)
		draw_colored_polygon(polygon, fill)
		polygon.append(polygon[0])
		draw_polyline(polygon, Ink.DARK, 7, true)
		draw_polyline(polygon, edge, 3, true)
		var group: String = state.data.chapter.squads.get(actor.squad, "")
		if actor.ai == "squad_linked":
			draw_circle(center + Vector2(-28, -22), 12, Color("381c28"))
			draw_string(typeface, center + Vector2(-40, -15), group.left(1), HORIZONTAL_ALIGNMENT_CENTER, 24, 19, Ink.GOLD)
	var symbol: String = actor.job.symbol
	draw_string(typeface, center + Vector2(-29, 14), symbol, HORIZONTAL_ALIGNMENT_CENTER, 58, 36, Color("282035"))
	draw_string(typeface, center + Vector2(-29, 12), symbol, HORIZONTAL_ALIGNMENT_CENTER, 58, 36,
			Color("b6c1cc") if spent else Ink.LIGHT)
	if special:
		Ink.diamond(self, center - Vector2(0, 30), 7, Ink.GOLD)
	if actor.max_shields > 0:
		for i: int in actor.max_shields:
			var p: Vector2 = center + Vector2((i - (actor.max_shields - 1) * 0.5) * 18, -29)
			Ink.diamond(self, p, 11, Ink.DARK)
			Ink.diamond(self, p, 8, Ink.GOLD if i < actor.shields else Ink.LINE)
	var fraction: float = clampf(float(actor.hp) / float(actor.stats.hp), 0.0, 1.0)
	draw_rect(Rect2(center + Vector2(-32, 29), Vector2(64, 11)), Color("101421"))
	draw_rect(Rect2(center + Vector2(-30, 31), Vector2(60 * fraction, 7)),
			(Color("63e3b0") if ally else Color("ff8670")) if fraction > 0.3 else Color("ffbe41"))
	if actor.broken > 0 or actor.shield_broken():
		draw_circle(center + Vector2(27, -21), 12, Color("f7bc54"))
		draw_string(typeface, center + Vector2(15, -14), "破", HORIZONTAL_ALIGNMENT_CENTER, 24, 19, Ink.DARK)
	if actor.id == last_unit and state.phase == "enemy":
		Ink.frame(self, r.grow(-2), Color("ffd88a"), 22, 5)
