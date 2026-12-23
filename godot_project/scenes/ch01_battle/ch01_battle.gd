class_name Ch01Battle
extends Node3D

## Chapter 1, playable: the 3D diorama as the board and the unchanged battle prototype as rules + panel.
## diorama.tile_selected -> prototype.pick_tile; the prototype's four signals drive the 3D side.
## The prototype, scripts/core, data and tests are used as they are.
##
## Tap / click: choose    drag: pan    pinch / wheel: zoom    right click / Esc: back    1-4: views    L: low-spec
## Tapping during an animation fast-forwards it.

const DIORAMA: PackedScene = preload("res://scenes/ch01_diorama/ch01_diorama.tscn")
const PROTOTYPE: PackedScene = preload("res://scenes/battle_prototype/battle_prototype.tscn")
const Prototype := preload("res://scenes/battle_prototype/battle_prototype.gd")
const CAST_PATH: String = "res://scenes/ch01_battle/cast.json"
const NONE: Vector2i = Vector2i(-1, -1)
const HALF_SPRITE_PPM: float = 31.0  ## below this zoom (world pixels per tile) units use half-size sprites
const HOME_VIEW: Array = [Vector2(7.3, 8.0), 42.0]
const VIEWS: Array[Array] = [
	["全体", Vector2(7.5, 5.6), 25.5], ["戦場", Vector2(7.3, 8.0), 42.0],
	["石橋", Vector2(7.0, 8.9), 52.0], ["砦", Vector2(7.6, 1.7), 42.0],
]

@export var auto_suspend: bool = true
@export var enemy_delay: float = 0.30

var suspend_path: String = ""
var diorama: Ch01Diorama
var battle: Prototype
var director: BattleDirector
var overlay: BattleOverlay
var props: BattleProps
var marks: BattleMarks
var card: BattleCard
var cutin: BattleCutin
var fx: BattleFx
var views: Dictionary[String, BattleUnitView] = {}

var _cast: Dictionary
var _view_bar: HBoxContainer
var _last_layers: Dictionary = {}
var _half_res: bool = false


func _ready() -> void:
	_read_tool_arguments()
	_cast = JSON.parse_string(FileAccess.get_file_as_string(CAST_PATH))
	diorama = DIORAMA.instantiate()
	diorama.standalone = false
	add_child(diorama)
	var world: Node3D = diorama.world_root()

	overlay = BattleOverlay.new()
	overlay.name = "TacticalOverlay"
	world.add_child(overlay)
	overlay.setup(diorama.map)
	fx = BattleFx.new()
	fx.name = "CombatFx"
	fx.rig = diorama.rig
	world.add_child(fx)
	props = BattleProps.new()
	props.name = "BattleProps"
	world.add_child(props)
	props.setup(diorama.map, diorama.placer, fx)

	marks = BattleMarks.new()
	marks.diorama = diorama
	marks.views = views
	_layer("Markers", 12).add_child(marks)
	marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cutin = BattleCutin.new()
	cutin.visible = false
	cutin.clip_contents = true
	_layer("CutIn", 15).add_child(cutin)
	cutin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card = BattleCard.new()
	card.views = views
	_layer("Card", 16).add_child(card)

	director = BattleDirector.new()
	director.name = "Director"
	director.diorama = diorama
	director.views = views
	director.fx = fx
	director.props = props
	director.marks = marks
	director.cutin = cutin
	director.free_center = free_area
	add_child(director)
	director.began.connect(_on_director_began)
	director.idle.connect(_on_director_idle)

	battle = PROTOTYPE.instantiate()
	battle.external_board = true
	battle.auto_suspend = auto_suspend
	if suspend_path != "":
		battle.suspend_path = suspend_path
	battle.enemy_delay = enemy_delay
	battle.battle_changed.connect(_on_battle_changed)
	battle.overlays_changed.connect(_on_overlays_changed)
	battle.unit_moved.connect(_on_unit_moved)
	battle.tile_selected.connect(_on_tile_selected)
	var ui: CanvasLayer = _layer("Panel", 20)
	ui.add_child(battle)
	_build_view_bar(ui)

	diorama.tile_selected.connect(_on_diorama_tile)
	diorama.tapped_while_locked.connect(func() -> void: director.pace = 4.0)
	battle.resized.connect(_fit)
	get_window().size_changed.connect(_fit)
	_fit.call_deferred()
	diorama.rig.set_target(HOME_VIEW[0], HOME_VIEW[1], true)


func _layer(layer_name: String, index: int) -> CanvasLayer:
	var l: CanvasLayer = CanvasLayer.new()
	l.name = layer_name
	l.layer = index
	add_child(l)
	return l


# --- Layout -------------------------------------------------------------------------------------

## The part of the canvas that the control panel leaves free.
func free_area() -> Rect2:
	var full: Vector2 = get_viewport().get_visible_rect().size
	return Rect2(0.0, 0.0, battle.hud.position.x - 12.0, full.y)


func _fit() -> void:
	var full: Vector2 = get_viewport().get_visible_rect().size
	var area: Rect2 = free_area()
	# Centre the camera on the free area: half of the covered width, in world pixels at 270 lines.
	diorama.rig.frame_offset = Vector2i(roundi((full.x - area.size.x) * 0.5 * 270.0 / full.y), 0)
	diorama.rig.refresh()
	diorama.foreground.right_inset = 1.0 - area.size.x / full.x
	card.free_area = area
	cutin.free_area = area
	cutin.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	cutin.position = Vector2.ZERO
	cutin.size = area.size + Vector2(12.0, 0.0)
	_refresh_card()


func _build_view_bar(parent: Node) -> void:
	_view_bar = HBoxContainer.new()
	_view_bar.position = Vector2(24, 24)
	_view_bar.add_theme_constant_override("separation", 10)
	parent.add_child(_view_bar)
	for v: Array in VIEWS:
		_view_button(v[0]).pressed.connect(func() -> void: diorama.rig.set_target(v[1], v[2]))
	_view_button("軽量").pressed.connect(func() -> void: diorama.post.low_spec_mode = not diorama.post.low_spec_mode)


func _view_button(text: String) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(98, 64)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", preload("res://scenes/battle_prototype/ink.gd").font(true))
	b.add_theme_font_size_override("font_size", 25)
	b.add_theme_color_override("font_color", Color("f7edda"))
	for state: String in ["normal", "hover", "pressed"]:
		var s: StyleBoxFlat = StyleBoxFlat.new()
		s.bg_color = Color(0.067, 0.09, 0.145, 0.84) if state == "normal" else Color(0.20, 0.25, 0.36, 0.95)
		s.border_color = Color(0.94, 0.79, 0.50, 0.55 if state == "normal" else 1.0)
		s.set_border_width_all(2)
		b.add_theme_stylebox_override(state, s)
	_view_bar.add_child(b)
	return b


## Zoomed out, every unit switches to the half-size sprite at once: mixed sizes would look like giants.
func _process(_delta: float) -> void:
	var half: bool = diorama.rig.ppm < HALF_SPRITE_PPM
	if half != _half_res:
		_half_res = half
		for id: String in views:
			views[id].set_half_res_below(10.0 if half else 0.0)


# --- Diorama -> battle --------------------------------------------------------------------------

func _on_diorama_tile(tile: Vector2i) -> void:
	battle.pick_tile(tile.x, tile.y)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and not director.is_busy():
		battle.handle_command("back")


# --- Battle -> diorama --------------------------------------------------------------------------

func _on_battle_changed(snapshot: Dictionary, events: Array) -> void:
	if director.game != battle.game:
		_bind_game()
	if events.is_empty():
		director.cancel(snapshot)  # new battle, resume or rewind: no attack is ever replayed
	else:
		director.push(snapshot, events)


## A (re)started battle: names from the cast list, one view per unit.
func _bind_game() -> void:
	director.game = battle.game
	var units: Dictionary = battle.game.state.units
	for id: String in units:
		var entry: Dictionary = _cast["units"].get(id, {"sheet": _cast["fallback"][units[id].team]})
		if entry.has("name"):
			units[id].title = str(entry["name"])  # display text of the panel only
		if not views.has(id):
			var v: BattleUnitView = BattleUnitView.new()
			diorama.world_root().add_child(v)
			v.bind(units[id], entry, _cast["squads"], diorama.placer)
			v.set_half_res_below(0.0)
			views[id] = v


func _on_unit_moved(unit_id: String, x: int, y: int) -> void:
	# The walk itself is played from the matching "move" event; the cursor already waits at the goal.
	if views[unit_id].team == "player":
		diorama.mark_tile(Vector2i(x, y))


func _on_tile_selected(x: int, y: int) -> void:
	if diorama.selected != Vector2i(x, y):
		diorama.mark_tile(Vector2i(x, y))


func _on_overlays_changed(layers: Dictionary) -> void:
	_last_layers = layers
	overlay.show_layers(layers, battle.selection.destination)
	var focus: Vector2i = layers["selected"]
	if focus != diorama.selected:
		diorama.mark_tile(focus)
	if focus != NONE and not director.is_busy() and not free_area().grow(-70.0).has_point(diorama.canvas_position_of(diorama.map.tile_center(focus))):
		diorama.rig.set_target(Vector2(focus) + Vector2(0.5, 0.5), diorama.rig.ppm)
	_refresh_card()


func _refresh_card() -> void:
	if battle.selection == null or _last_layers.is_empty():
		return
	var pts: PackedVector2Array = PackedVector2Array()
	for t: Vector2i in [_last_layers["selected"], _last_layers["target"], battle.selection.destination]:
		if t != NONE:
			pts.append(diorama.canvas_position_of(diorama.map.tile_center(t)))
	card.refresh(battle, pts)


func _on_director_began() -> void:
	battle.set_process(false)  # the prototype's enemy timer waits until the board has caught up
	diorama.input_locked = true
	overlay.visible = false


func _on_director_idle() -> void:
	battle.set_process(true)
	diorama.input_locked = false
	overlay.visible = true


func _read_tool_arguments() -> void:
	if OS.get_cmdline_user_args().is_empty():
		return
	auto_suspend = false  # checks never touch the player's suspended battle
	var tools: Node = (load("res://scenes/ch01_battle/battle_dev_tools.gd") as GDScript).new()
	tools.set("scene", self)
	add_child(tools)
