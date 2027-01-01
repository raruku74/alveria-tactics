extends Node3D
## The harbour town (MAP_V8): the shared rules engine, played on a stage of its own. After scenes/map_r4_hd2d/field/field.gd.
##
## rules     res://scripts/core/battle.gd            decides everything, knows nothing about pictures
## selection field/play/selection.gd  what the player has picked (battle_prototype/battle_selection.gd, shared with the other scenes) and tries on
## stage     world/stage.gd                          the town, its water, the light
## director  play/director.gd                        stages the finished events
## hud       play/hud.gd                             plates, buttons and every pointer

signal opening_done
signal turned(events: Array)             ## the battle has changed; empty after a turn back in time

const Stage := preload("res://scenes/map_v8_hd2d/field/world/stage.gd")
const Picture := preload("res://scenes/map_v8_hd2d/field/world/picture.gd")
const Options := preload("res://scenes/map_v8_hd2d/kit/options.gd")
const Eye := preload("res://scenes/map_v8_hd2d/field/world/eye.gd")
const Kit := preload("res://scenes/map_v8_hd2d/field/world/kit.gd")
const Ground := preload("res://scenes/map_v8_hd2d/field/play/ground.gd")
const Actor := preload("res://scenes/map_v8_hd2d/field/play/actor.gd")
const Tiles := preload("res://scenes/map_v8_hd2d/field/play/tiles.gd")
const Signs := preload("res://scenes/map_v8_hd2d/field/play/signs.gd")
const Wagon := preload("res://scenes/map_v8_hd2d/field/play/wagon.gd")
const Fx := preload("res://scenes/map_v8_hd2d/field/play/fx.gd")
const Marks := preload("res://scenes/map_v8_hd2d/field/play/marks.gd")
const Cutin := preload("res://scenes/map_v8_hd2d/field/play/cutin.gd")
const Director := preload("res://scenes/map_v8_hd2d/field/play/director.gd")
const Hud := preload("res://scenes/map_v8_hd2d/field/play/hud.gd")
const Battle := preload("res://scripts/core/battle.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Actions := preload("res://scripts/core/battle_actions.gd")
const Suspend := preload("res://scripts/core/battle_suspend.gd")
const Selection := preload("res://scenes/map_v8_hd2d/field/play/selection.gd")
const Player := preload("res://scripts/vfx/vfx_player.gd")
const SCREEN: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/screen.gdshader")
const SHOCK: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/shock.gdshader")
const WAR: String = "res://data/units_map_v8.json"
const CONQUEST: String = "res://data/units_map_v8_conquest.json"       ## the same ground, sharper enemies, two waves, ten turns
const CAST: String = "res://scenes/ch01_battle/cast.json"
const SLOT: String = "user://map_v8_hd2d_suspend.bin"
const CONQUEST_SLOT: String = "user://map_v8_hd2d_conquest_suspend.bin"
const PARTY: Dictionary = {"hero": "elias", "rider": "celia", "wshield": "rocco", "wbow": "lutz", "wheal": "therese", "wmage": "alma", "eshield": "bern", "ebow": "sakunosuke", "eheal": "finn", "emage": "miriam"}
const FOES: Dictionary = {"fighter": "enemy_fighter", "myrmidon": "enemy_myrmidon", "soldier": "enemy_soldier", "armor_knight": "enemy_armor", "mercenary": "enemy_mercenary", "archer": "enemy_archer", "mage": "enemy_mage", "cleric": "enemy_cleric", "cavalier": "enemy_soldier",       ## there is no drawn rider: a lancer stands for him
	"crossbowman": "enemy_archer", "shinobi": "enemy_myrmidon", "dark_mage": "enemy_mage", "general_or_captain_provisional": "enemy_boss"}
const CAPTAINS: Dictionary = {"captain": "enemy_boss"}
const BRIDGE: String = "canal"
## Where the eyes and the chin are in the pictures of the four whom cast.json does not know yet.
const FACES: Dictionary = {
	"miriam": {"left": [258, 161], "right": [316, 145], "look": -1, "chin": 265, "hair_mid": 339},
	"rocco": {"left": [275, 140], "right": [326, 124], "look": -1, "chin": 235, "hair_mid": 330},
	"sakunosuke": {"left": [260, 125], "right": [310, 104], "look": -1, "chin": 207, "hair_mid": 310},
	"finn": {"left": [284, 145], "right": [337, 121], "look": -1, "chin": 231, "hair_mid": 321},
}
const HOME: Vector3 = Vector3(6.6, 0.4, 7.8)
const HOME_PPM: float = 34.0
const WHOLE: Dictionary = {"at": Vector3(12.0, 0.4, 7.4), "ppm": 19.0, "yaw": Eye.YAW, "pitch": 44.0}      ## the whole quarter
const NONE: Vector2i = Vector2i(-1, -1)

@export var conquest: bool = false        ## which of the two battles
@export var suspend_path: String = SLOT
@export var auto_suspend: bool = true
@export var play_opening: bool = true
@export_range(0.0, 2.0, 0.05) var enemy_delay: float = 0.18

var stage: Stage
var viewport: SubViewport
var post: Picture
var game: Battle
var selection: Selection
var ground: Ground
var actors: Dictionary = {}
var tiles: Tiles
var signs: Signs
var fx: Fx
var vfx: Player
var marks: Marks
var cutin: Cutin
var director: Director
var hud: Hud
var screen: ColorRect
var opening: bool = false

var _timer: float = 0.0
var _phase: String = ""
var _phase_turn: int = 0
var _card_due: bool = false             ## the title of the enemy's turn waits until the wagons have rolled
var _hover: Vector2i = NONE
var _hover_pos: Vector2 = Vector2(-1, -1)
var _keys: Vector2 = Vector2.ZERO
var _tour: bool = false
var _edges: Dictionary = {}
var _shift: float = 0.0
var _look_through: float = 0.0
var _roofs_seen: int = 0
var _spare: bool = false                ## another battle has just been chosen: what lies in its slot stays until the first order


func _ready() -> void:
	post = Picture.new()
	post.name = "Post"
	add_child(post)
	viewport = SubViewport.new()
	viewport.name = "World"
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.positional_shadow_atlas_size = 1024
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	post.backdrop_enabled = false
	post.bind_source_viewport(viewport)
	_look()
	var root: Node3D = Node3D.new()
	viewport.add_child(root)
	stage = Stage.new()
	stage.name = "Stage"
	root.add_child(stage)
	stage.build(viewport, post)
	game = Battle.new(war())
	if game.data.error != "":
		push_error(game.data.error)
		return
	ground = Ground.open(game.data.chapter["map"])
	_muster()
	_staging(root)
	_wire()
	_start(true)


## Early morning after rain: warm low sun, open blue shadows, tilt-shift only at the rims.
func _look() -> void:
	post.contrast = 0.92
	post.saturation = 0.94
	post.exposure = 1.0
	post.shadow_tint = Color(0.97, 1.0, 1.06)
	post.highlight_tint = Color(1.03, 1.0, 0.96)
	post.vignette_strength = 0.15
	post.vignette_color = Color(0.06, 0.07, 0.09)
	post.bloom_strength = 0.30
	post.bloom_threshold = 0.86
	post.bloom_warm_bias = 0.25
	post.dof_top_end = 0.16
	post.dof_top_radius = 5.0
	post.dof_bottom_start = 0.88
	post.dof_bottom_radius = 7.0


func war() -> String:
	return CONQUEST if conquest else WAR


## The other battle on the same ground: the stage stays, the figures are new. _start() has to follow.
func change_war(on: bool) -> void:
	director.cancel(game.state.snapshot())
	director.forget()
	hud.duel_a = null
	hud.duel_b = null
	hud._duel_on = false
	conquest = on
	for a: Actor in actors.values():
		a.get_parent().remove_child(a)
		a.queue_free()
	actors.clear()                                   # the plates, the staging and the interface hold the same dictionary
	game = Battle.new(war())
	_muster()
	_spare = true


func _muster() -> void:
	var all: Array = game.state.units.values()
	for spawn: Dictionary in game.state.reserves.values():       # those who are still on their way wait unseen
		if not game.state.units.has(spawn["unit_id"]):
			all.append(Unit.new(game.data, spawn, "enemy"))
	for unit: Unit in all:
		if game.state.escorts.has(unit.id):
			var w: Wagon = Wagon.new()
			stage.add_child(w)
			w.build(unit, stage.cart, Signs.TONES.get(unit.id, Color.WHITE))
			actors[unit.id] = w
			continue
		var a: Actor = Actor.new()
		stage.add_child(a)
		a.setup(unit, PARTY.get(unit.id, CAPTAINS.get(unit.id, FOES.get(unit.job.id, "enemy_soldier"))))
		a.facing_left = unit.team != "player"
		a.visible = game.state.units.has(unit.id)
		a.alive = a.visible
		actors[unit.id] = a


func _staging(root: Node3D) -> void:
	tiles = Tiles.new()
	tiles.name = "Tiles"
	root.add_child(tiles)
	tiles.setup(ground)
	signs = Signs.new()
	signs.name = "Signs"
	root.add_child(signs)
	signs.setup(ground, game.state.escort_goals, lever(), game.state.bridges[BRIDGE].cells)
	fx = Fx.new()
	fx.name = "Fx"
	root.add_child(fx)
	fx.setup(stage, ground)
	vfx = Player.new()
	vfx.name = "Vfx"
	root.add_child(vfx)
	vfx.bind(post, stage.env, stage.sun)
	var front: ShaderMaterial = ShaderMaterial.new()
	front.shader = SHOCK
	vfx._feedback._lens.material = front             # the shared lens reads the screen texture; this one does not
	marks = Marks.new()
	marks.name = "Marks"
	marks.stage = stage
	marks.actors = actors
	_layer("Markers", 11).add_child(marks)
	screen = ColorRect.new()
	screen.name = "Screen"
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = SCREEN
	screen.material = sm
	_layer("Accents", 12).add_child(screen)
	hud = Hud.new()
	hud.name = "Hud"
	_layer("Interface", 14).add_child(hud)
	cutin = Cutin.new()
	cutin.name = "Cutin"
	_layer("CutIn", 16).add_child(cutin)
	director = Director.new()
	director.name = "Director"
	director.stage = stage
	director.ground = ground
	director.actors = actors
	director.fx = fx
	director.vfx = vfx
	director.marks = marks
	director.tiles = tiles
	director.signs = signs
	director.cutin = cutin
	director.screen = sm
	add_child(director)
	director.setup()


func _layer(layer_name: String, index: int) -> CanvasLayer:
	var l: CanvasLayer = CanvasLayer.new()
	l.name = layer_name
	l.layer = index
	add_child(l)
	return l


func _wire() -> void:
	var manifest: Dictionary = BattleHero.read_manifest()
	var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CAST))
	for id: String in PARTY:
		var hero: BattleHero = BattleHero.of_party(PARTY[id], manifest, (cast["faces"] as Dictionary).get(PARTY[id], FACES.get(PARTY[id], {})))
		hud.heroes[id] = hero
		director.heroes[id] = hero
	hud.actors = actors
	hud.command.connect(handle_command)
	hud.tapped.connect(_on_tap)
	hud.hovered.connect(func(p: Vector2) -> void: _hover_pos = p)
	hud.dragged.connect(_on_drag)
	hud.pinched.connect(func(f: float) -> void:
		if _free():
			stage.eye.smoothing = 12.0
			stage.eye.zoom_by(f))
	hud.back.connect(_back)
	director.banner.connect(hud.banner)
	director.duel.connect(hud.duel)
	director.idle.connect(_on_idle)
	director.spanned.connect(_plan)
	director.began.connect(func() -> void: hud.busy = true)
	post.quality_changed.connect(_on_quality)
	hud.resized.connect(_fit)
	_fit.call_deferred()
	cutin.warm_up(hud.heroes["hero"])


## The panels sit on the right and along the bottom, so the picture is centred in what they leave free.
func _fit() -> void:
	(screen.material as ShaderMaterial).set_shader_parameter("aspect", hud.size.x / maxf(1.0, hud.size.y))
	stage.eye.frame_offset = Vector2(0.0, 0.0)
	stage.eye.refresh()


## Lines of the world, light mode, pace: what the settings say, applied without touching the battle.
func apply_options() -> void:
	director.brisk = Options.brisk
	hud.brisk = Options.brisk
	post.low_spec_mode = Options.low
	post.set_lines(Options.drawn_lines())
	_on_quality()


func _on_quality() -> void:
	fx.low = post.low_spec_mode
	cutin.low_spec = post.low_spec_mode
	hud.low_spec = post.low_spec_mode


## Everything that can happen in a fight is drawn once behind the loading screen: no blow waits for a shader or a picture.
func rehearse() -> void:
	var eye: Eye = stage.eye
	eye.look(HOME, HOME_PPM, true)
	var here: Vector3 = ground.stand(game.state.units[game.state.hero_id].pos)
	var there: Vector3 = here + Vector3(1.0, 0.0, 0.0)
	selection.toggle_danger()
	selection.inspect(game.state.units[game.state.hero_id].pos)
	_refresh()
	for clip: String in ["walk", "attack", "quick"]:
		for a: Actor in actors.values():
			a.play(clip)
			a.set_flash(Color(1, 1, 1, 0.5))
			a.set_thin(0.4)
			a.set_dissolve(0.3)
		await get_tree().process_frame
	var tone: Color = Color(1.0, 0.8, 0.5)
	(actors[game.state.hero_id] as Actor).afterimage(tone, 0.2)
	fx.circle(here, tone, 1.8, 0.1, 0.2, 0.1)
	fx.motes(here, tone, 20)
	fx.glow(here + Vector3(0, 0.6, 0), tone, 2.0, 3.0, 0.02, 0.2, 0.1)
	fx.halo(here + Vector3(0, 0.5, 0), tone, 1.2, 0.3)
	fx.glass(here, 20, 1.0)
	fx.pillar(here, tone, 0.6, 2.4, 0.3)
	fx.orb(here + Vector3(0, 1.3, 0), here, 0.5, 0.1, 0.1)
	fx.flame(here, Vector2(0.4, 0.8), 0.3)
	fx.spiral(here, tone, 0.6, 1.3, 1.5, 0.0, 0.1, 0.3)
	fx.bolt(here + Vector3(0, 5, 0), here, tone, 0.3, 0.2)
	fx.splash(here)
	fx.crown(here)
	fx.dust(here)
	fx.chips(here, 12, 1.0)
	fx.sparks(here, Vector3.UP, 12, 1.0, tone)
	fx.petals(here, 12, Vector3(0.3, 0.3, 0.3))
	fx.wave(here, tone, 1.5, 0.3)
	stage.ripple(here, 1.0)
	marks.pop(actors[game.state.hero_id], "critical", "gold")
	marks.pop(actors[game.state.hero_id], "0123456789", "white")
	director._flash = 0.1
	director._rays = 0.2
	for i: int in range(4):
		await get_tree().process_frame
	for id: StringName in Director.MELEE.values() + Director.THROWN.values():
		vfx.play(id, here, there, {"strike_delay": 0.0, "seed": 5})
		for i: int in range(5):                      # wind-up, contact and what flies off it
			vfx.advance(0.07)
			await get_tree().process_frame
	vfx.cancel()
	selection.show_danger = false
	selection.reset()
	fx.clear()
	director.cancel(game.state.snapshot())
	eye.look(HOME, HOME_PPM, true)
	_refresh()


# --- Battle -------------------------------------------------------------------------------------------------

func _start(try_resume: bool) -> void:
	game = Battle.new(war())
	var resumed: bool = try_resume and auto_suspend and Suspend.resume(game, suspend_path)
	_measure()
	game.changed.connect(_on_changed)
	selection = Selection.new(game)
	director.game = game
	hud.game = game
	hud.selection = selection
	hud.open("")
	hud.notice = "中断した戦闘を再開しました" if resumed else ""
	hud.paused = resumed and game.state.phase == "enemy" and game.state.result == ""
	_tour = false
	_card_due = false
	_timer = enemy_delay
	director.cancel(game.state.snapshot())
	_plan()
	_phase = game.state.phase
	_phase_turn = game.state.turn
	stage.set_hour(hour_of(_phase_turn))
	for id: String in actors:
		(actors[id] as Actor).facing_left = (actors[id] as Actor).team != "player"
	_refresh()
	_point_wagons(true)
	if not try_resume and auto_suspend and not _spare:
		keep()
	_spare = false
	hud.busy = false
	if play_opening and not resumed:
		_opening()
	else:
		hud.cinema = 0.0
		marks.veil = 0.0
		stage.eye.look(HOME, HOME_PPM, true)
		if director.won():
			stage.eye.frame(director.KEEP, true)


## From the ship at the pier over the raised bridge back to the two wagons and the ten beside them.
func _opening() -> void:
	opening = true
	hud.cinema = 1.0
	hud._cinema_now = 1.0
	marks.veil = 1.0
	hud.title_card()
	var eye: Eye = stage.eye
	eye.frame({"at": Vector3(21.5, 0.9, 7.6), "ppm": 36.0, "yaw": -38.0, "pitch": 22.0}, true)
	eye.smoothing = 0.55
	eye.frame({"at": Vector3(11.0, 0.7, 7.6), "ppm": 30.0, "yaw": -28.0, "pitch": 32.0})
	await _pause(3.6)
	if opening:
		eye.smoothing = 1.5
		eye.frame({"at": Vector3(HOME.x, HOME.y, HOME.z), "ppm": HOME_PPM, "yaw": Eye.YAW, "pitch": eye.tilt})
		await _pause(2.5)
	if opening:
		_end_opening()


func _pause(seconds: float) -> void:
	var t: float = 0.0
	while t < seconds and opening:
		await get_tree().process_frame
		t += get_process_delta_time()


func _end_opening() -> void:
	opening = false
	hud.title_done()
	hud.cinema = 0.0
	marks.veil = 0.0
	stage.eye.smoothing = 7.0
	stage.eye.look(HOME, HOME_PPM)
	hud.phase_card(true, game.state.turn)
	opening_done.emit()


func keep() -> bool:
	return Suspend.save(game, suspend_path) == OK


func _measure() -> void:
	for id: String in actors:
		if game.state.units.has(id):
			(actors[id] as Actor).max_hp = int(game.state.units[id].stats.hp)


func _on_changed(events: Array) -> void:
	turned.emit(events)
	if events.is_empty() or not events.any(func(e: Dictionary) -> bool: return e["kind"] in ["escort", "bridge"]):
		_plan()                                      # otherwise the lines stay until every wagon has rolled along its own, or the bridge moves
	if auto_suspend and not keep():
		hud.notice = "中断データを書き込めませんでした"
	else:
		hud.notice = ""
	if events.is_empty() and game.state.phase == _phase and game.state.turn == _phase_turn:
		director.cancel(game.state.snapshot())       # a rewind: nothing is ever replayed
	elif events.is_empty():
		_card_due = false
		director.cancel(game.state.snapshot())
	elif events.any(func(e: Dictionary) -> bool: return e["kind"] in ["trade", "supply"] and e.has("give")):
		director.cancel(game.state.snapshot())       # behind the open sheet: everybody stands there at once, in the new arms
	else:
		director.push(game.state.snapshot(), events.duplicate(true))
	_note_phase()


func _note_phase() -> void:
	if game.state.phase != _phase or game.state.turn != _phase_turn:
		if game.state.turn != _phase_turn:
			stage.set_hour(hour_of(game.state.turn), 5.0)
		_phase = game.state.phase
		_phase_turn = game.state.turn
		_timer = 1.15
		if game.state.result == "" and not hud.paused:
			_card_due = _phase == "enemy" and director.busy()
			if not _card_due:
				hud.phase_card(_phase == "player", _phase_turn)
			if _phase == "player":
				var elias: Unit = game.state.units[game.state.hero_id]
				if elias.alive():
					stage.eye.smoothing = 5.0
					stage.eye.look(ground.stand(elias.pos))


func _on_idle() -> void:
	hud.busy = false
	_plan()
	if _card_due and game.state.phase == "enemy" and game.state.result == "" and not hud.paused:
		hud.phase_card(false, _phase_turn)
		_timer = 1.15
	_card_due = false
	_timer = maxf(_timer, enemy_delay)
	_refresh()


func _refresh() -> void:
	selection.refresh_danger()
	_near_places()
	var l: Dictionary = selection.overlays()
	if selection.actionable() and selection.pending.get("target", NONE) == NONE:
		l["range"] = _whole_reach()
	tiles.show_layers(l)
	marks.forecast = {}
	var plan: Dictionary = selection.pending
	if not plan.is_empty() and str(plan.get("other", "")) != "":
		if plan.kind == "attack":
			marks.forecast[plan.other] = maxi(0, int(plan.target_hp))
			marks.forecast[plan.unit] = maxi(0, int(plan.hp))
		elif plan.kind == "heal":
			marks.forecast[plan.other] = mini(int(game.state.units[plan.other].stats.hp), int(game.state.units[plan.other].hp) + int(plan.amount))
	_outline(l)


## What the wagons will do at the end of this turn: asked of the rules after everything that has happened, drawn as it is told.
func _plan() -> void:
	var plans: Dictionary = game.escort_preview()
	var bars: Dictionary = {}
	for id: String in plans:
		var who: String = str(plans[id]["blocked_by"])
		if who != "" and game.state.units.has(who):
			bars[id] = game.state.units[who].pos
	signs.plan(plans, bars)
	_point_wagons()


## A standing wagon looks where it will go.
func _point_wagons(at_once: bool = false) -> void:
	for id: String in signs.plans:
		var way: Array = signs.plans[id]["route"]
		if way.size() > 1 and actors.has(id) and not (actors[id] as Wagon).rolling:
			(actors[id] as Wagon).aim(ground.stand(way[1]) - ground.stand(way[0]), at_once)


## The pier is in danger while an enemy could walk onto it within a turn or so.
func _near_places() -> void:
	signs.threatened = game.state.living("enemy").any(func(foe: Unit) -> bool:
		return game.state.escort_goals.any(func(at: Vector2i) -> bool: return absi(foe.pos.x - at.x) + absi(foe.pos.y - at.y) <= 4))


## A coloured contour on the chosen fighter, and on everybody who can be reached.
func _outline(l: Dictionary) -> void:
	var beat: Dictionary = {}
	if selection.unit != null:
		beat[selection.unit.id] = Color(1.0, 0.92, 0.62, 1.0) if selection.actionable() else (Color(1.0, 0.45, 0.35, 1.0) if selection.unit.team == "enemy" else Color(0.6, 0.7, 0.9, 1.0))
		if selection.actionable():
			for id: String in actors:
				var a: Actor = actors[id]
				if a.alive and id != selection.unit.id and (l["range"] as Dictionary).has(a.tile):
					if l["healing"] and a.team == "player" and a.shown_hp < float(a.max_hp):
						beat[id] = Color(0.45, 1.0, 0.62, 1.0)
					elif not l["healing"] and a.team == "enemy":
						beat[id] = Color(1.0, 0.42, 0.24, 1.0)
	for id: String in actors:
		(actors[id] as Actor).set_edge(beat.get(id, Color(1, 1, 1, 0)))
	_edges = beat


func _process(delta: float) -> void:
	if game == null or hud == null:
		return
	_open_view(delta)
	_veil(delta)
	_keyboard(delta)
	_point()
	hud.busy = director.busy() or opening
	if opening or director.busy() or hud.paused or hud.mode != "" or game.state.phase != "enemy" or game.state.result != "":
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = enemy_delay
		game.enemy_step()
		_refresh()


func _free() -> bool:
	return not opening and not director.busy() and hud.mode == "" or _tour


## A house in front of anybody, friend, enemy or wagon, opens its roof (key H); shut, whoever is behind shows as a bright shape. Crowns give way
## to the chosen one and to those who fight. An empty tile under the cursor gets a small round window.
func _open_view(delta: float) -> void:
	var at: Dictionary = {}
	var who: Array = [selection.unit.id] if selection.unit != null else []
	if selection.pending.has("other"):
		who.append(selection.pending["other"])
	for a: Actor in actors.values():               # a wagon on its way is what everybody looks at
		if a is Wagon and (a as Wagon).rolling:
			who.append(a.id)
	for a: Actor in [hud.duel_a, hud.duel_b]:
		if a != null:
			who.append(a.id)
	for id: String in who:
		var a: Actor = actors.get(id)
		if a != null and a.alive and a.visible:
			at[id] = a.position + a.shift
	var eye_at: Vector3 = stage.eye.camera.global_position
	if stage.roofs.run(_standing, eye_at, delta, stage.cuts.auto and not opening):
		for a: Actor in actors.values():
			var hid: bool = not opening and int(stage.roofs.masked.get(a.id, 0)) > 0
			a.set_masked(hid, 0.0 if opening else stage.roofs.shut(a.id))
	var spot: Dictionary = {}
	if _hover != NONE and not director.busy() and game.state.unit_at(_hover) == null and stage.roofs.hides(ground.center(_hover) + Vector3(0.0, 0.3, 0.0), eye_at):
		spot["cursor"] = ground.center(_hover)
	stage.uncover(at, spot, delta, not opening)
	if _roofs_seen != stage.roofs.turned:
		_roofs_seen = stage.roofs.turned
		tiles.look_again()
	_look_through -= delta
	if _look_through <= 0.0 and tiles.wants_look(stage.eye.camera.global_position):
		_look_through = 0.12
		tiles.look_behind(stage.eye.camera.global_position, func(p: Vector3, eye_: Vector3) -> bool: return stage.roofs.hides(p, eye_))
	signs.preview = selection.unit != null and not director.busy() and can_bridge()


## Everybody on the board: place of the feet and half the width.
func _standing() -> Dictionary:
	var out: Dictionary = {}
	for a: Actor in actors.values():
		if a.alive and a.visible:
			var p: Vector3 = a.position + a.shift
			out[a.id] = Vector4(p.x, p.y, p.z, 0.42 if a is Wagon else 0.20)
	return out


func lever() -> Vector2i:
	return game.state.bridges[BRIDGE].lever


## The chosen one could go to the lever from here and has an action left; whether the bridge is free is another question.
func at_lever() -> bool:
	return selection.actionable() and not selection.pending.has("other") and not game.preview(selection.unit.id, lever()).is_empty()


func can_bridge() -> bool:
	return selection.actionable() and not selection.pending.has("other") and game.can_toggle_bridge(selection.unit.id, BRIDGE)


## Why the bridge cannot move now, or "".
func bridge_reason() -> String:
	if game.state.bridge_clear(BRIDGE):
		return ""
	var names: PackedStringArray = PackedStringArray()
	for t: Vector2i in game.state.bridges[BRIDGE].cells:
		var u: Unit = game.state.unit_at(t)
		if u != null:
			names.append(u.title)
	return "橋の上に%sがいるため動かせません" % "・".join(names)


## The wagons somebody at this place could give a sign to.
func wagons_beside(place: Vector2i) -> Array[Unit]:
	var out: Array[Unit] = []
	for id: String in game.state.escorts:
		var w: Unit = game.state.units[id]
		if game.state.deployed(w) and absi(w.pos.x - place.x) + absi(w.pos.y - place.y) == 1:
			out.append(w)
	return out


# --- Views ----------------------------------------------------------------------------------------------------

## From above, as usual, from below: one after the other. The place looked at stays where it is.
func next_view() -> void:
	set_view((stage.eye.view + 1) % Eye.VIEWS.size())


func set_view(i: int, instant: bool = false) -> void:
	stage.eye.smoothing = 7.0
	stage.eye.set_view(i, instant)


func view_name() -> String:
	return Eye.VIEWS[stage.eye.view][0]


func toggle_cuts() -> void:
	stage.cuts.auto = not stage.cuts.auto


func _veil(delta: float) -> void:
	var v: float = cutin.veil()
	marks.modulate.a = 1.0 - v if cutin.time_left() > 0.0 else 1.0
	hud.modulate.a = 1.0 - v
	var x: float = cutin.board_x()
	if x >= 0.0 and director._near:      # a close-up is wide: keep the attacker clear of the upright word
		x += -0.07 if x < 0.5 else 0.07
	var goal: float = 0.0 if x < 0.0 else (0.5 - x) * hud.size.x * 270.0 / hud.size.y
	if absf(goal - _shift) > 0.05:
		_shift = lerpf(_shift, goal, 1.0 - exp(-20.0 * delta / maxf(Engine.time_scale, 0.03)))
		if absf(goal - _shift) < 0.1:
			_shift = goal
		stage.eye.frame_offset = Vector2(_shift, 0.0)
	tiles.veil(1.0 if not director.busy() and not opening and not _tour else 0.0)
	marks.veil = move_toward(marks.veil, 1.0 if opening or _tour or (hud._over()) else 0.0, delta * 4.0)
	(screen.material as ShaderMaterial).set_shader_parameter("centre", (marks.spot((director._vb if director._vb != null else (hud.duel_b if hud.duel_b != null else null)).chest()) / hud.size) if hud.duel_b != null else Vector2(0.5, 0.5))


# --- Pointer ------------------------------------------------------------------------------------------------

func tile_at(canvas: Vector2) -> Vector2i:
	var px: Vector2 = post.screen_to_world_viewport(canvas)
	var cam: Camera3D = stage.eye.camera
	return ground.pick(cam.project_ray_origin(px), cam.project_ray_normal(px))


## The figure under the pointer, nearest to the camera first. Only opaque texels count.
func actor_at(canvas: Vector2) -> Actor:
	var px: Vector2 = post.screen_to_world_viewport(canvas)
	var best: Actor = null
	for a: Actor in actors.values():
		if a.alive and a.visible and a.covers(px, stage.eye.camera):
			if best == null or a.position.z * cos(deg_to_rad(stage.eye.yaw)) + a.position.x * sin(deg_to_rad(stage.eye.yaw)) > best.position.z * cos(deg_to_rad(stage.eye.yaw)) + best.position.x * sin(deg_to_rad(stage.eye.yaw)):
				best = a
	return best


## The tile under the finger, except on a drawn body: heads reach over the tile behind, and nobody means that tile
## unless it is a legal order of its own.
func resolve(canvas: Vector2) -> Vector2i:
	var t: Vector2i = tile_at(canvas)
	var who: Actor = actor_at(canvas)
	if who == null or who.tile == t:
		return t
	if game.state.unit_at(t) != null or (selection.actionable() and (selection.moves.has(t) or selection.reach.has(t) and not selection.pending.is_empty())):
		return t
	return who.tile


func _on_tap(pos: Vector2) -> void:
	if opening:
		_end_opening()
		return
	if _tour:
		handle_command("tour")
		return
	if director.busy() or game.state.phase != "player" or game.state.result != "":
		director.pace = 3.0
		return
	pick_tile(resolve(pos))


func pick_tile(t: Vector2i) -> void:
	if hud.mode != "" or director.busy() or game.state.phase != "player" or game.state.result != "" or not game.state.grid.cells.has(t):
		return
	hud.notice = ""
	var friend: Unit = game.state.unit_at(t)          # from a chosen square a friend further off can be reached with another staff
	if selection.actionable() and selection.destination != NONE and friend != null and friend != selection.unit and friend.team == "player" and not selection.reach.has(t) and _other_weapon(t):
		_attend()
		_refresh()
		return
	selection.pick(t)
	if selection.hint != "" and selection.actionable():
		_other_weapon(t)
	if not director.busy():
		_attend()
		_refresh()


## The weapon in hand does not reach: take the first one that does, as the forecast can still be changed.
func _other_weapon(t: Vector2i) -> bool:
	var was: Array = [selection.slot, selection.art]
	for o: Dictionary in Actions.options(selection.unit):
		selection.slot = o["slot"]
		selection.art = o["art"]
		selection._update_reach()
		if selection._target(t):
			selection.hint = ""
			return true
	selection.slot = was[0]
	selection.art = was[1]
	selection._update_reach()
	return false


## Everything that can be reached with anything in the bag, not only with the weapon in hand. While something is tried on, only what that reaches.
func _whole_reach() -> Dictionary:
	if selection.gear != Selection.KEEP:
		return selection.reach
	var all: Dictionary = {}
	var kind: String = selection.unit.weapon(selection.slot).get("kind", "")
	var from: Dictionary = selection.moves if selection.destination == NONE else {selection.destination: 0}
	for o: Dictionary in Actions.options(selection.unit):
		if (selection.unit.weapon(o["slot"]).get("kind", "") == "heal") == (kind == "heal"):
			all.merge(Actions.range_from(game.state, selection.unit, from, o["slot"], o["art"]))
	return all


## Keeps the people concerned inside the free part of the picture.
func _attend() -> void:
	if selection.unit == null:
		return
	var at: Vector3 = ground.stand(selection.unit.pos)
	var plan: Dictionary = selection.pending
	if not plan.is_empty() and plan.target != NONE:
		at = (ground.center(plan.to) + ground.center(plan.target)) * 0.5
	elif not plan.is_empty():
		at = ground.center(plan.to)
	var p: Vector2 = marks.spot(at)
	var room: Rect2 = Rect2(hud.size.x * 0.14, hud.size.y * 0.16, hud.size.x * 0.66, hud.size.y * 0.42)
	if not room.has_point(p):
		var over: Vector2 = p - p.clamp(room.position, room.end)
		stage.eye.smoothing = 7.0
		var before: Vector3 = stage.eye.at
		stage.eye.pan_by_screen(-over, hud.size.y)
		stage.eye.at = before
		stage.eye.refresh()


func _on_drag(delta: Vector2) -> void:
	if _free():
		stage.eye.pan_by_screen(delta, hud.size.y)


func _point() -> void:
	var t: Vector2i = NONE
	if _hover_pos.x >= 0.0 and _free() and not hud._plate_at(_hover_pos) and game.state.phase == "player":
		t = resolve(_hover_pos)
		if not game.state.grid.cells.has(t) or ground.solid(t) and game.state.unit_at(t) == null:
			t = NONE
	if director.busy() or opening:
		t = NONE
	elif t == NONE and selection.focus != NONE:
		t = selection.focus
	if t != _hover:
		_hover = t
		hud.hover_tile = t
		tiles.cursor(t)


func _keyboard(delta: float) -> void:
	if _free() and _keys != Vector2.ZERO:
		stage.eye.pan_by_axis(_keys, delta)


func _unhandled_key_input(event: InputEvent) -> void:
	var e: InputEventKey = event as InputEventKey
	if e == null or e.echo:
		return
	_keys = Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	if not e.pressed:
		return
	if opening:
		_end_opening()
		return
	match e.keycode:
		KEY_ESCAPE, KEY_BACKSPACE:
			_back()
		KEY_ENTER, KEY_SPACE:
			if director.busy():
				director.pace = 3.0
			else:
				handle_command("accept" if hud.mode != "" else "confirm")
		KEY_TAB:
			if _free():
				selection.select_next()
				_attend()
				_refresh()
		KEY_E:
			stage.eye.zoom_by(1.15)
		KEY_Q:
			stage.eye.zoom_by(1.0 / 1.15)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_keys = Vector2.ZERO


# --- Commands -----------------------------------------------------------------------------------------------

func _back() -> void:
	if opening:
		_end_opening()
	elif _tour:
		handle_command("tour")
	elif hud.mode != "":
		hud.open("")
	elif not director.busy():
		selection.back()
		_refresh()


func handle_command(key: String) -> void:
	if key != "tour" and (not hud.buttons.has(key) or not hud.buttons[key]["enabled"]):
		return
	if director.busy() or opening:
		return
	hud.notice = ""
	match key:
		"back":
			_back()
			return
		"clear":
			selection.reset()
		"confirm":
			selection.confirm()
		"danger":
			selection.toggle_danger()
		"guide", "retry", "end", "rewind", "supply":
			hud.open(key)
		"close":
			hud.open("")
		"undo_defeat":
			hud.open("rewind")
			hud.choice = game.history.size() - 1
		"older", "newer":
			hud.page += 1 if key == "older" else -1
			hud.choice = -1
		"speed":
			director.brisk = not director.brisk
			hud.brisk = director.brisk
		"quality":
			post.low_spec_mode = not post.low_spec_mode
			_on_quality()
		"resume":
			hud.paused = false
			_timer = enemy_delay
		"tour":
			_tour = not _tour
			hud.open("")
			hud.cinema = 1.0 if _tour else 0.0
			stage.eye.smoothing = 2.4
			if _tour:
				stage.eye.frame(WHOLE)
			elif director.won():
				stage.eye.frame(director.KEEP)
			else:
				stage.eye.look(HOME, HOME_PPM)
		"accept":
			_accept()
		_:
			if key.begins_with("unit/"):
				selection.inspect(game.state.units[key.get_slice("/", 1)].pos)
				stage.eye.smoothing = 7.0
				_attend()
			elif key.begins_with("slot/"):
				_equip(int(key.get_slice("/", 1)))
			elif key.begins_with("art/"):
				var art: String = key.get_slice("/", 1)
				selection.art = "" if selection.art == art else art
				selection._refresh_preview()
			elif key.begins_with("row/"):
				hud.choice = int(key.get_slice("/", 1))
	if not director.busy():
		_refresh()


func _equip(slot: int) -> void:
	if not selection.actionable() or not slot in selection.selectable_slots():
		return
	selection.slot = slot
	if not selection.unit.can_use_art(selection.art, slot):
		selection.art = ""
	selection._refresh_preview()


func _accept() -> void:
	var mode: String = hud.mode
	var pick: int = hud.choice
	hud.open("")
	match mode:
		"end":
			selection.reset()
			game.end_turn()
			_timer = 1.15
		"rewind":
			if pick >= 0 and game.rewind(pick):
				selection.reset()
				_phase = game.state.phase
				_phase_turn = game.state.turn
				hud.paused = game.state.phase == "enemy"
				hud.notice = "時を戻しました"
				_rewound()
		"retry":
			_start(false)
		"supply":
			if selection.unit != null and game.supply(selection.unit.id, -1, pick):
				selection.reset()
			else:
				hud.notice = "所持品に空きがありません"


## How high the sun stands: the morning goes on with every turn.
static func hour_of(turn: int) -> float:
	return clampf(float(turn - 1) / 11.0, 0.0, 1.0)


## Time runs backwards: a cold flash, rings on the water, and the sun goes back to where it was.
func _rewound() -> void:
	stage.set_hour(hour_of(game.state.turn), 0.9)
	director._flash = 0.7
	for a: Actor in actors.values():
		if a.alive:
			a.afterimage(Color(0.55, 0.78, 1.0), 0.6)
	for at: Vector2 in [Vector2(10.9, 6.4), Vector2(11.2, 11.0), Vector2(21.4, 10.2), Vector2(6.0, 15.2)]:
		stage.ripple(Vector3(at.x, -0.8, at.y), 1.0)
	_point_wagons(true)
