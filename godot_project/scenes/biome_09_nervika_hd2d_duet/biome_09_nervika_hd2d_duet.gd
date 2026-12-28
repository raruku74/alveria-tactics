extends Node
## 09 ネルヴィカ公国「白銀の大冬蔵と凍湖の雪道」（仮題）: a true HD-2D biome sample and a kit of shaders and parts for winter battlefields.
## Scenery in native full HD, only the figures are pixel art (1 pixel = 1/54 m, a figure is one metre tall). Phone rules built in.
##
##   stage/  look (hours, materials), stage (village, lake, lamps, snowfall), cuts (断面カット), mirror (what the ice throws back), eye, picture
##   play/   board (map JSON as rules, 雪滑り坂 included), unit (figures), marks (tile marks), panel (buttons)
##   shaders/  the kit; README.md says how to use each of them somewhere else
##   tools/  the Python, C++ and GDScript sources of everything in res/
##
## Nothing outside this folder is read or written. No class_name, no autoload, no project setting.

const Look := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/look.gd")
const Eye := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/eye.gd")
const Mirror := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/mirror.gd")
const Stage := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/stage.gd")
const Picture := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/picture.gd")
const Board := preload("res://scenes/biome_09_nervika_hd2d_duet/play/board.gd")
const Unit := preload("res://scenes/biome_09_nervika_hd2d_duet/play/unit.gd")
const Marks := preload("res://scenes/biome_09_nervika_hd2d_duet/play/marks.gd")
const Desk := preload("res://scenes/biome_09_nervika_hd2d_duet/play/panel.gd")

## Lines of the 3D picture on a phone. The interface always keeps the full resolution of the screen.
@export_enum("1080", "900", "720") var mobile_lines: String = "900"
## Frames per second on a real phone; 0 = no limit. Computers are never limited.
@export_range(0, 120) var mobile_fps_cap: int = 60
## Edge smoothing on a computer. On phones it is off, always.
@export_enum("off", "2x", "4x") var pc_msaa: String = "2x"

## ground point the camera looks at, pixels per metre, 1 = the low view that looks up
const VIEWS: Dictionary = {"wide": [Vector3(11.6, 1.2, 5.4), 51.0, 0.0], "normal": [Vector3(12.5, 3.0, 5.0), 78.0, 0.0], "close": [Vector3(13.4, 2.4, 4.6), 90.0, 1.0]}
const HOURS: Dictionary = {"noon": 0.0, "dusk": 0.5, "night": 1.0}
const HOUR_NAMES: Dictionary = {"noon": "冬の澄んだ晴天", "dusk": "蒼氷の夕暮れ", "night": "星雪の月夜"}
const PATROL_PAUSE: float = 1.6
const PATROL_STEP: float = 0.55
const SLIDE_STEP: float = 0.20      ## seconds for each tile of the 雪滑り坂
const TAP: float = 14.0              ## a finger that moves less than this taps, else it drags (canvas units)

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
var chosen: Vector2i = Board.NONE    ## the tile under the cursor: tap or click one
var _down_at: Dictionary = {}        ## finger -> where it came down, while it may still be a tap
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
			_down_at.clear()
			if _fingers.size() == 1:
				_down_at[id] = p
	elif not panel.release(id, p):
		if _down_at.has(id):
			choose(tile_at(_spot(p)))
		_fingers.erase(id)
		_down_at.erase(id)
	_spread = _gap()


## The tile that is seen at a spot of the screen, or lies hidden behind a building there. Board.NONE beside the board.
func tile_at(spot: Vector2) -> Vector2i:
	var px: Vector2 = Vector2(picture.world.size) * 0.5 + spot * float(picture.world.size.y) * 0.5
	var from: Vector3 = eye.camera.project_ray_origin(px)
	var dir: Vector3 = eye.camera.project_ray_normal(px)
	var best: Vector2i = Board.NONE
	var near: float = INF
	for y: int in range(board.size.y):
		for x: int in range(board.size.x):
			var t: Vector2i = Vector2i(x, y)
			if not board.passable(t):
				continue
			var s: Transform3D = marks.seat(t)
			var hit: Variant = Plane(s.basis.x.cross(s.basis.z) * -1.0, s.origin).intersects_ray(from, dir)
			if hit != null and absf(hit.x - s.origin.x) <= 0.5 and absf(hit.z - s.origin.z) <= 0.5 and from.distance_to(hit) < near:
				near = from.distance_to(hit)
				best = t
	return best


## Puts the cursor on a tile; the same tile again, or none, takes it away.
func choose(t: Vector2i) -> void:
	chosen = Board.NONE if t == chosen else t
	marks.point(chosen)


func _drag(id: int, p: Vector2) -> void:
	if not _fingers.has(id):
		return
	if _down_at.has(id) and (_down_at[id] as Vector2).distance_to(p) < TAP:
		return
	_down_at.erase(id)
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


## A foe walks behind the store and back, so that the cut shows itself without a battle, and a guard uses the 雪滑り坂.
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
		var foot: Vector2i = board.slide_end(u.tile, way[next])
		if foot != Board.NONE and way.has(foot):
			var path: PackedVector3Array = PackedVector3Array()
			while u.tile != foot:
				u.tile += way[next] - way[next - 1]
				path.append(stage.stand(u.tile))
			p[2] = way.find(foot)
			u.glide(path, SLIDE_STEP * float(path.size()))
			continue
		p[2] = next
		var slow: float = 1.5 if board.is_slide(way[next]) else 1.0
		u.tile = way[next]
		u.go(stage.stand(u.tile), PATROL_STEP * slow)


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
	var text: PackedStringArray = PackedStringArray(["%s　／　%d×%dマス・3段　／　1段＝%.1fm" % [HOUR_NAMES[hour_id], board.size.x, board.size.y, board.step], "%d FPS　／　%s　／　1m＝%dドット" % [_fps, draw, roundi(eye.ppm * float(get_window().size.y) / 1080.0)]])
	if chosen != Board.NONE:
		text.append("選択：%s　／　高さ %sm　／　移動コスト %d" % [board.terrain(chosen), String.num(board.height(chosen), 2), board.cost(chosen)])
	panel.update(state, text)


## A building opens a window where it really hides a figure or the chosen tile, nowhere else; crowns of trees open in a circle round it (at
## most six at once). マス表示 opens nothing. From the low view nothing is cut, because there one looks at the store itself; silhouettes
## still show who stands behind it.
func _see_through(delta: float) -> void:
	var eye_at: Vector3 = eye.camera.global_position
	var low_view: bool = eye.raise > 0.5
	var figures: Dictionary = {}
	var found: Array = []
	for u: Unit in units:
		if not u.visible:
			continue
		figures[u] = u.position
		var chest: Vector3 = u.position + Vector3(0.0, 0.55, 0.0)
		var leafy: bool = not low_view and stage.crowns.behind(u.position, eye_at) != ""
		_peek[u] = clampf(float(_peek.get(u, 0.0)) + (delta if leafy else -delta) * 4.0, 0.0, 1.0)
		if _peek[u] > 0.0:
			found.append([Vector2(chest.x - eye.at.x, chest.z - eye.at.z).length(), chest, _peek[u]])
	if chosen != Board.NONE:
		figures["chosen"] = stage.stand(chosen)
	stage.cuts.run(figures, eye_at, delta, not low_view)
	for u: Unit in units:
		u.hidden_by(stage.cuts.covered.get(u, false) or float(_peek.get(u, 0.0)) > 0.0 or low_view and stage.crowns.behind(u.position, eye_at) != "")
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var spots: PackedVector4Array = PackedVector4Array()
	for f: Array in found.slice(0, 6):
		spots.append(Vector4(f[1].x, f[1].y, f[1].z, 0.95 * float(f[2])))
	stage.set_peek(spots)
