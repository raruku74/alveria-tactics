class_name Ch01Battle
extends Node3D

## Chapter 1, playable: the 3D diorama as the board and the unchanged battle prototype as rules + panel.
## diorama.tile_selected -> prototype.pick_tile; the prototype's four signals drive the 3D side.
## The prototype, scripts/core, data and tests are used as they are.
##
## Tap / click: choose    drag: pan    pinch / wheel: zoom    right click / Esc: back    1-4: views    L: low-spec
## P: critical cut-in preview (see CutinPreview)
## Tapping during an animation fast-forwards it.

const DIORAMA: PackedScene = preload("res://scenes/ch01_diorama/ch01_diorama.tscn")
const PROTOTYPE: PackedScene = preload("res://scenes/battle_prototype/battle_prototype.tscn")
const Prototype := preload("res://scenes/battle_prototype/battle_prototype.gd")
const CAST_PATH: String = "res://scenes/ch01_battle/cast.json"
const NONE: Vector2i = Vector2i(-1, -1)
const HALF_SPRITE_PPM: float = 31.0  ## below this zoom (world pixels per tile) units use half-size sprites
const HOME_VIEW: Array = [Vector2(7.3, 8.0), 42.0]
const PREVIEW_HIDDEN: Array[Vector2i] = [Vector2i(6, 7), Vector2i(6, 8)]  ## behind the west lamp pillar of the bridge
const VIEWS: Array[Array] = [
	["全体", Vector2(7.5, 5.6), 25.5], ["戦場", Vector2(7.3, 8.0), 42.0],
	["石橋", Vector2(7.0, 8.9), 52.0], ["砦", Vector2(7.6, 1.7), 42.0],
]

@export var auto_suspend: bool = true
@export var enemy_delay: float = 0.30
@export_enum("cast.json", "A", "B", "C") var cutin_pattern: String = "cast.json"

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
var roster: BattleRosterFaces
var preview: CutinPreview

var _cast: Dictionary
var _view_bar: HBoxContainer
var _last_layers: Dictionary = {}
var _half_res: bool = false
var _manifest: Dictionary = {}
var _shift: float = 0.0            ## frame offset now, in world pixels
var _home_shift: float = 0.0       ## frame offset that centres the board beside the panel
var _facing_before: Dictionary = {}


func _ready() -> void:
	_read_tool_arguments()
	_cast = JSON.parse_string(FileAccess.get_file_as_string(CAST_PATH))
	_manifest = BattleHero.read_manifest()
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
	cutin.pattern = cutin_pattern if cutin_pattern != "cast.json" else str(_cast.get("cutin", "C"))
	_layer("CutIn", 30).add_child(cutin)  # over everything: the panel steps back for the moment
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
	roster = BattleRosterFaces.new()
	roster.battle = battle
	roster.views = views
	battle.hud.add_child(roster)
	_build_view_bar(ui)
	_build_preview(ui)
	var party: Array[BattleHero] = []
	for id: String in views:
		if views[id].team == "player":
			party.append(views[id].hero)
	cutin.warm_up(party)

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
	_home_shift = (full.x - area.size.x) * 0.5 * 270.0 / full.y
	_shift = _home_shift
	diorama.rig.frame_offset = Vector2i(roundi(_shift), 0)
	diorama.rig.refresh()
	diorama.foreground.right_inset = 1.0 - area.size.x / full.x
	card.free_area = area
	preview.reset_size()
	preview.position = Vector2(24.0, 100.0)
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
func _process(delta: float) -> void:
	_make_room(delta / maxf(Engine.time_scale, 0.001))
	var half: bool = diorama.rig.ppm < HALF_SPRITE_PPM
	if half != _half_res:
		_half_res = half
		for id: String in views:
			views[id].set_half_res_below(10.0 if half else 0.0)


## The interface fades out behind a cut-in, and one of them asks for the board to move aside.
func _make_room(real: float) -> void:
	var veil: float = cutin.veil()
	battle.modulate.a = 1.0 - veil
	_view_bar.modulate.a = 1.0 - veil
	preview.modulate.a = 1.0 - veil
	marks.modulate.a = 1.0 - veil if cutin.time_left() > 0.0 else 1.0  # damage numbers belong to the blow
	(card.get_parent() as CanvasLayer).visible = veil < 0.5
	var full: Vector2 = get_viewport().get_visible_rect().size
	var x: float = cutin.board_x()
	var goal: float = _home_shift if x < 0.0 else (0.5 - x) * full.x * 270.0 / full.y
	if absf(goal - _shift) < 0.05:
		return
	_shift = lerpf(_shift, goal, 1.0 - exp(-20.0 * real))
	if absf(goal - _shift) < 0.5:
		_shift = goal
	diorama.rig.frame_offset = Vector2i(roundi(_shift), 0)
	diorama.rig.refresh()


# --- Cut-in preview -----------------------------------------------------------------------------

func _build_preview(parent: Node) -> void:
	var party: Array[String] = []
	for id: String in views:
		if views[id].team == "player":
			party.append(id)
	preview = CutinPreview.new()
	parent.add_child(preview)
	preview.build(self, party)
	preview.chosen.connect(preview_critical)
	_view_button("必殺").pressed.connect(preview.toggle)


## Plays a critical hit of `id` on the nearest enemy as a pure picture: the event goes to the director only, and
## the unchanged snapshot puts every unit back afterwards.
func preview_critical(id: String) -> bool:
	if director.is_busy() or battle.game.state.phase != "player" or battle.game.state.result != "":
		return false
	var a: BattleUnitView = views[id]
	var bag: Array = battle.game.state.units[id].inventory
	var slot: int = maxi(0, battle.game.state.units[id].equipped)
	var item: String = str(bag[slot]["id"]) if slot < bag.size() else ""
	var family: String = str(battle.game.data.weapons.get(item, {}).get("family", "sword"))
	var reach: int = 2 if BattleFx.FAMILY_COLOR.has(family) or family == "bow" else 1
	var foe: BattleUnitView = null
	var stand: Vector2i = NONE
	var best: int = 9999
	for other: String in views:
		var v: BattleUnitView = views[other]
		if v.team == "player" or not v.alive or v.is_boss:
			continue
		for d: Vector2i in [Vector2i(0, reach), Vector2i(-reach, 0), Vector2i(reach, 0), Vector2i(0, -reach)]:
			var t: Vector2i = v.tile + d
			var far: int = absi(t.x - a.tile.x) + absi(t.y - a.tile.y) + (20 if t in PREVIEW_HIDDEN else 0)
			if far < best and battle.game.state.grid.cells.has(t) and _is_open(t, a):
				best = far
				foe = v
				stand = t
	if foe == null:
		return false
	_facing_before = {a: a.facing_left, foe: foe.facing_left}
	a.visible = true
	a.set_spent(false)
	a.position = DioramaTileSurface.stand_point(diorama.map, stand)
	var event: Dictionary = {"kind": "strike", "unit": id, "target": foe.id, "item": item, "hit": true, "critical": true, "amount": 27, "hp": maxi(1, int(foe.shown_hp) - 27)}
	director.push(battle.game.state.snapshot(), [event])
	return true


func _is_open(t: Vector2i, but: BattleUnitView) -> bool:
	if battle.game.state.grid.obstacles.has(t):
		return false
	for id: String in views:
		if views[id] != but and views[id].alive and views[id].tile == t:
			return false
	return true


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
		var who: BattleHero = views[id].hero if views.has(id) else null
		if who == null and _manifest.has(entry.get("char", "")):
			who = BattleHero.of_party(entry["char"], _manifest, _cast["faces"].get(entry["char"], {}))
		if who != null and _manifest.has(who.id):
			units[id].title = who.short_name  # display text of the panel only
		if not views.has(id):
			var v: BattleUnitView = BattleUnitView.new()
			diorama.world_root().add_child(v)
			v.bind(units[id], entry, _cast["squads"], diorama.placer, who)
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
	if roster != null:
		roster.queue_redraw()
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
	for v: BattleUnitView in _facing_before:
		v.facing_left = _facing_before[v]
	_facing_before = {}


func _read_tool_arguments() -> void:
	if OS.get_cmdline_user_args().is_empty():
		return
	auto_suspend = false  # checks never touch the player's suspended battle
	var tools: Node = (load("res://scenes/ch01_battle/battle_dev_tools.gd") as GDScript).new()
	tools.set("scene", self)
	add_child(tools)
