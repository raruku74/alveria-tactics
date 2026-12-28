extends Node
## 05 ザハリア王朝「瑠璃門のオアシス」: a true HD-2D biome sample and a kit of shaders and parts for desert battlefields.
## Scenery in native full HD, only the figures are pixel art (1 pixel = 1/54 m, a figure is one metre tall). Phone rules built in.
##
##   stage/  look (hours, materials), stage (oasis, sky, pool, lamps), cuts (断面カット), mirror (what the pool reflects), eye, picture
##   play/   board (map JSON as rules), unit (figures), marks (tile marks), panel (buttons)
##   shaders/  the kit; README.md says how to use each of them somewhere else
##   tools/  the Python, C++ and GDScript sources of everything in res/
##
## Nothing outside this folder is read or written. No class_name, no autoload, no project setting.

const Look := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/look.gd")
const Eye := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/eye.gd")
const Mirror := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/mirror.gd")
const Stage := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/stage.gd")
const Picture := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/picture.gd")
const Board := preload("res://scenes/biome_05_zaharia_hd2d_duet/play/board.gd")
const Unit := preload("res://scenes/biome_05_zaharia_hd2d_duet/play/unit.gd")
const Marks := preload("res://scenes/biome_05_zaharia_hd2d_duet/play/marks.gd")
const Desk := preload("res://scenes/biome_05_zaharia_hd2d_duet/play/panel.gd")

## Lines of the 3D picture on a phone. The interface always keeps the full resolution of the screen.
@export_enum("1080", "900", "720") var mobile_lines: String = "900"
## Frames per second on a real phone; 0 = no limit. Computers are never limited.
@export_range(0, 120) var mobile_fps_cap: int = 60
## Edge smoothing on a computer. On phones it is off, always.
@export_enum("off", "2x", "4x") var pc_msaa: String = "2x"

## ground point the camera looks at, pixels per metre, 1 = the low view that looks up
const VIEWS: Dictionary = {"wide": [Vector3(11.8, 1.0, 5.6), 51.0, 0.0], "normal": [Vector3(13.2, 1.4, 6.4), 81.0, 0.0], "close": [Vector3(14.2, 2.0, 4.0), 90.0, 1.0]}
const HOURS: Dictionary = {"noon": 0.0, "dusk": 0.5, "night": 1.0}
const HOUR_NAMES: Dictionary = {"noon": "灼熱の真昼", "dusk": "紅の砂漠夕暮れ", "night": "星砂の月夜"}
const PATROL_PAUSE: float = 1.6
const PATROL_STEP: float = 0.55

var picture: Picture
var stage: Stage
var mirror: Mirror
var eye: Eye
var board: Board
var marks: Marks
var panel: Desk
var units: Array[Unit] = []
var hour_id: String = "noon"
var tiles_on: bool = false
var low: bool = false
var phone: bool = false
var patrol_on: bool = true

var _hud: CanvasLayer
var _clock: Tween
var _fingers: Dictionary = {}
var _spread: float = 0.0
var _peek: Dictionary = {}
var _shown: Array[Unit] = []         ## whose reach the tile view shows
var _patrols: Array = []             ## [unit, tiles, place in the list, direction, seconds to wait]
var _marked: Array[Vector3] = []     ## middles of the marked tiles, for the cut
var _fps_timer: float = 0.0
var _fps: int = 0
var _old_cap: int = 0


func _ready() -> void:
	phone = Picture.on_phone()
	_old_cap = Engine.max_fps
	if OS.has_feature("mobile") and mobile_fps_cap > 0:
		Engine.max_fps = mobile_fps_cap
	Look.open()
	mirror = Mirror.new()
	mirror.setup()
	picture = Picture.new()
	picture.name = "Picture"
	picture.phone = phone
	picture.phone_lines = int(mobile_lines)
	picture.pc_msaa = {"off": Viewport.MSAA_DISABLED, "2x": Viewport.MSAA_2X, "4x": Viewport.MSAA_4X}[pc_msaa]
	add_child(picture)
	picture.setup(mirror)
	stage = Stage.new()
	stage.name = "Stage"
	stage.phone = phone
	picture.world.add_child(stage)
	stage.build(mirror)
	stage.take_guests($Guests)
	eye = Eye.new()
	eye.name = "Eye"
	picture.world.add_child(eye)
	eye.moved.connect(_follow)
	board = Board.new(Look.map)
	marks = Marks.new()
	marks.name = "Marks"
	picture.world.add_child(marks)
	marks.setup(board, stage)
	for c: Dictionary in Look.map["units"]:
		_enlist(c)
	_hud = CanvasLayer.new()
	_hud.name = "Hud"
	_hud.layer = 10
	add_child(_hud)
	panel = Desk.new()
	panel.name = "Panel"
	panel.title = board.title
	_hud.add_child(panel)
	panel.chosen.connect(command)
	get_window().size_changed.connect(_fit)
	_fit()
	stage.set_low(false)
	_set_hour(0.0)
	view("normal", true)
	_repaint()


func _enlist(c: Dictionary) -> void:
	var u: Unit = Unit.new()
	picture.world.add_child(u)
	u.setup(c["sprite"], c["side"] == "foe", c.get("left", false))
	mirror.add_child(u.twin)
	u.home = Vector2i(int(c["tile"][0]), int(c["tile"][1]))
	u.tile = u.home
	u.walk_points = int(c["move"])
	u.reach_tiles = int(c["reach"])
	u.position = stage.stand(u.tile)
	units.append(u)
	if c.get("show", false):
		_shown.append(u)
	if c.has("patrol"):
		var way: Array[Vector2i] = []
		for t: Array in c["patrol"]:
			way.append(Vector2i(int(t[0]), int(t[1])))
		_patrols.append([u, way, 0, 1, PATROL_PAUSE * 2.0])


func _exit_tree() -> void:
	Engine.max_fps = _old_cap
	Look.close()


func _fit() -> void:
	picture.fit(get_window().size)
	mirror.size = picture.world.size / Mirror.SHARE
	eye.aspect = float(get_window().size.x) / float(get_window().size.y)
	eye.refresh()


func _follow() -> void:
	mirror.follow(eye.camera, stage.level)
	stage.follow(eye.at, eye.reach(eye.ppm), eye.raise)


# --- commands: every key and every button ends here ---------------------------------------------------------------------------

func command(id: String) -> void:
	match id:
		"wide", "normal", "close":
			view(id)
		"noon", "dusk", "night":
			set_hour(id)
		"tiles":
			tiles_on = not tiles_on
			_repaint()
		"cut":
			stage.cuts.auto = not stage.cuts.auto
		"light":
			low = not low
			stage.set_low(low)
			picture.set_low(low)
			mirror.size = picture.world.size / Mirror.SHARE


func view(id: String, instant: bool = false) -> void:
	eye.smoothing = 5.0
	eye.look(VIEWS[id][0], VIEWS[id][1], instant, VIEWS[id][2])


func set_hour(id: String, seconds: float = 1.8) -> void:
	hour_id = id
	if _clock != null:
		_clock.kill()
	if seconds <= 0.0:
		_set_hour(HOURS[id])
		return
	_clock = create_tween()
	_clock.tween_method(_set_hour, stage.hour, float(HOURS[id]), seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _set_hour(h: float) -> void:
	stage.set_hour(h)
	picture.grade(Look.now)
	for u: Unit in units:
		u.face_sun(Look.now["sun_dir"])


# --- tiles ---------------------------------------------------------------------------------------------------------------------

func _repaint() -> void:
	var kinds: Dictionary = {}
	var steps: Dictionary = {}
	_marked.clear()
	if tiles_on:
		for u: Unit in _shown:
			var others: Dictionary = {}
			for o: Unit in units:
				if o != u and o.foe != u.foe:
					others[o.tile] = true
			var moves: Dictionary = board.reach(u.tile, u.walk_points, others)
			for t: Vector2i in board.strike(moves, u.reach_tiles):
				if not kinds.has(t):
					kinds[t] = Marks.STRIKE
					steps[t] = u.walk_points + 1
			for t: Vector2i in moves:
				kinds[t] = Marks.MOVE
				steps[t] = int(moves[t])
		for t: Vector2i in kinds:
			_marked.append(marks.seat(t).origin + Vector3(0.0, 0.1, 0.0))
	marks.paint(kinds, steps)


# --- input ---------------------------------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k: InputEventKey = event
		if k.pressed and not k.echo:
			for b: Dictionary in Desk.KEYS:
				if OS.find_keycode_from_string(b["key"]) in [k.keycode, k.physical_keycode] or (str(b["key"]).is_valid_int() and k.keycode == KEY_KP_0 + int(b["key"])):
					command(b["id"])
					return
	elif event is InputEventScreenTouch:
		_finger(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var m: InputEventMouseButton = event
		if m.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
			_finger(-1, m.position, m.pressed)
		elif m.pressed and m.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom(1.12 if m.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12, m.position)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		_drag(-1, (event as InputEventMouseMotion).position)
	elif event is InputEventMagnifyGesture:
		_zoom((event as InputEventMagnifyGesture).factor, (event as InputEventMagnifyGesture).position)


func _finger(id: int, p: Vector2, down: bool) -> void:
	if down:
		if not panel.press(id, p):
			_fingers[id] = p
	elif not panel.release(id, p):
		_fingers.erase(id)
	_spread = _gap()


func _drag(id: int, p: Vector2) -> void:
	if not _fingers.has(id):
		return
	var before: Vector2 = _middle()
	_fingers[id] = p
	eye.drag(_spot(before), _spot(_middle()))
	var gap: float = _gap()
	if gap > 1.0 and _spread > 1.0:
		_zoom(gap / _spread, _middle())
		_spread = gap


func _middle() -> Vector2:
	var c: Vector2 = Vector2.ZERO
	for p: Vector2 in _fingers.values():
		c += p
	return c / maxf(1.0, float(_fingers.size()))


func _gap() -> float:
	return (_fingers.values()[0] as Vector2).distance_to(_fingers.values()[1]) if _fingers.size() >= 2 else 0.0


func _zoom(factor: float, p: Vector2) -> void:
	eye.smoothing = 14.0
	eye.zoom_by(factor, _spot(p))


## Canvas position -> offset from the middle of the screen in halves of its height.
func _spot(p: Vector2) -> Vector2:
	return (p - panel.size * 0.5) / (panel.size.y * 0.5)


# --- every frame ------------------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	mirror.follow(eye.camera, stage.level)
	var push: Vector2 = Vector2(float(Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W)))
	if push != Vector2.ZERO:
		eye.smoothing = 10.0
		eye.push(push.normalized() * delta * 620.0 / eye.ppm)
	_walk_patrols(delta)
	_see_through(delta)
	_fps_timer -= delta
	if _fps_timer <= 0.0:
		_fps_timer = 0.5
		_fps = int(Engine.get_frames_per_second())
	_tell()


## A guard walks through the gate and back, so that the cut shows itself without a battle.
func _walk_patrols(delta: float) -> void:
	for p: Array in _patrols:
		var u: Unit = p[0]
		if u.busy or not patrol_on:
			continue
		p[4] = float(p[4]) - delta
		if float(p[4]) > 0.0:
			continue
		var way: Array[Vector2i] = p[1]
		var next: int = int(p[2]) + int(p[3])
		if next < 0 or next >= way.size():
			p[3] = -int(p[3])
			p[4] = PATROL_PAUSE * 2.0
			continue
		p[2] = next
		u.tile = way[next]
		u.go(stage.stand(u.tile), PATROL_STEP)


func _tell() -> void:
	var state: Dictionary = {}
	for id: String in VIEWS:
		state[id] = {"on": absf(eye.goal_ppm() - float(VIEWS[id][1])) < 0.5 and absf(eye.goal_raise() - float(VIEWS[id][2])) < 0.01}
	for id: String in HOURS:
		state[id] = {"on": hour_id == id}
	state["tiles"] = {"on": tiles_on, "note": "青：移動　赤：攻撃" if tiles_on else "切"}
	state["cut"] = {"on": stage.cuts.auto, "note": ("自動・開いています" if stage.cuts.any() else "自動") if stage.cuts.auto else "切（シルエットだけ）"}
	state["light"] = {"on": low, "note": "入" if low else "切"}
	var draw: String = "3D %d×%d・MSAA %s" % [picture.world.size.x, picture.world.size.y, {Viewport.MSAA_DISABLED: "なし", Viewport.MSAA_2X: "2×", Viewport.MSAA_4X: "4×"}[picture.world.msaa_3d]]
	panel.update(state, PackedStringArray(["%s　／　%d×%dマス・3段　／　1段＝%.1fm" % [HOUR_NAMES[hour_id], board.size.x, board.size.y, board.step], "%d FPS　／　%s　／　1m＝%dドット" % [_fps, draw, roundi(eye.ppm * float(get_window().size.y) / 1080.0)]]))


## Walls and awnings in front of a figure are cut, crowns of palms open in a circle round it (at most six at once). From the low view
## nothing is cut, because there one looks at the gate itself; silhouettes still show who stands behind it.
func _see_through(delta: float) -> void:
	var back: Vector3 = eye.camera.global_basis.z
	var wanted: Dictionary = {}
	var found: Array = []
	for u: Unit in units:
		var chest: Vector3 = u.position + Vector3(0.0, 0.55, 0.0)
		if eye.raise < 0.5 and u.visible:
			wanted.merge(stage.cuts.between(chest, back))
		_peek[u] = clampf(float(_peek.get(u, 0.0)) + (delta if u.visible and stage.leafy(chest, back) else -delta) * 4.0, 0.0, 1.0)
		if _peek[u] > 0.0:
			found.append([Vector2(chest.x - eye.at.x, chest.z - eye.at.z).length(), chest, _peek[u]])
	if tiles_on and eye.raise < 0.5:
		for p: Vector3 in _marked:
			wanted.merge(stage.cuts.between(p, back))
	stage.cuts.run(wanted, delta)
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var spots: PackedVector4Array = PackedVector4Array()
	for f: Array in found.slice(0, 6):
		spots.append(Vector4(f[1].x, f[1].y, f[1].z, 0.95 * float(f[2])))
	stage.set_peek(spots)
