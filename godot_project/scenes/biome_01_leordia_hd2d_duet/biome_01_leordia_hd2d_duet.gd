extends Node
## 01 レオルディア王国「鐘橋と鐘楼・麦畑の町」（仮題）: a true HD-2D biome sample and a kit of shaders and parts for towns, roads, fields and rivers
## in a mild climate. Scenery in native full HD, only the figures are pixel art (1 pixel = 1/54 m, a figure is one metre tall). Phone rules
## built in.
##
##   stage/  look (hours, materials), stage (town, river, lamps, locked room), wheat (fields and fire), cuts (断面カット), mirror, eye, picture
##   play/   board (map JSON as rules), events (扉・宝箱・訪問), unit (figures), marks (tile marks), panel (buttons and messages)
##   shaders/  the kit; README.md says how to use each of them somewhere else
##   tools/  the Python, C++ and GDScript sources of everything in res/
##
## Nothing outside this folder is read or written. No class_name, no autoload, no project setting.

const Look := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/look.gd")
const Eye := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/eye.gd")
const Mirror := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/mirror.gd")
const Stage := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/stage.gd")
const Picture := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/picture.gd")
const Board := preload("res://scenes/biome_01_leordia_hd2d_duet/play/board.gd")
const Unit := preload("res://scenes/biome_01_leordia_hd2d_duet/play/unit.gd")
const Marks := preload("res://scenes/biome_01_leordia_hd2d_duet/play/marks.gd")
const Desk := preload("res://scenes/biome_01_leordia_hd2d_duet/play/panel.gd")
const Events := preload("res://scenes/biome_01_leordia_hd2d_duet/play/events.gd")

## Lines of the 3D picture on a phone. The interface always keeps the full resolution of the screen.
@export_enum("1080", "900", "720") var mobile_lines: String = "900"
## Frames per second on a real phone; 0 = no limit. Computers are never limited.
@export_range(0, 120) var mobile_fps_cap: int = 60
## Edge smoothing on a computer. On phones it is off, always.
@export_enum("off", "2x", "4x") var pc_msaa: String = "2x"

## ground point the camera looks at, pixels per metre, 1 = the low view that looks up
const VIEWS: Dictionary = {"wide": [Vector3(11.4, 0.9, 7.2), 50.0, 0.0], "normal": [Vector3(11.2, 1.6, 7.0), 74.0, 0.0], "close": [Vector3(8.5, 2.4, 7.5), 90.0, 1.0]}
const HOURS: Dictionary = {"morning": 0.0, "noon": 0.5, "evening": 1.0}
const HOUR_NAMES: Dictionary = {"morning": "朝霧の街道", "noon": "澄んだ昼", "evening": "蜜色の夕"}
const FIRST_HOUR: String = "noon"
const PATROL_PAUSE: float = 1.6
const PATROL_STEP: float = 0.55
const WALK_STEP: float = 0.26        ## seconds for each tile when a figure is sent to a chest, a door or a house
const READ: float = 7.0              ## seconds a message stays; a tap closes it at once
const TAP: float = 14.0              ## a finger that moves less than this taps, else it drags (canvas units)

var picture: Picture
var stage: Stage
var mirror: Mirror
var eye: Eye
var board: Board
var marks: Marks
var panel: Desk
var units: Array[Unit] = []
var events: Events
var hour_id: String = FIRST_HOUR
var tiles_on: bool = false
var low: bool = false
var phone: bool = false
var patrol_on: bool = true

var _hud: CanvasLayer
var _clock: Tween
var _fingers: Dictionary = {}
var _spread: float = 0.0
var _peek: Dictionary = {}
var actor: Unit                      ## the figure that opens and visits in this sample
var acting: bool = false             ## it is on its way or at work
var _errand: int = 0                 ## goes up when something new is asked, so that an old errand ends
var _read: float = 0.0               ## seconds until the message closes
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
	board.wheat = stage.wheat.state_of
	stage.wheat.turned.connect(_field_changed)
	events = Events.new(Look.map)
	stage.furnish(events.objects)
	_doors_changed()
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
	_set_hour(HOURS[hour_id])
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
	if c["sprite"] == Look.map.get("actor", "") and actor == null:
		actor = u
	u.room = str(c.get("room", ""))
	u.visible = events.is_open(u.room)                                # nobody learns who waits behind a locked door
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
		"morning", "noon", "evening":
			set_hour(id)
		"water":
			var order: Array = Look.map["river_rule"]["order"]
			set_water(order[(order.find(board.water) + 1) % order.size()])
		"fire":
			set_fire(not stage.wheat.alight)
		"act":
			attend(events.at(chosen))
		"next":
			next_event()
		"reset":
			reset_events()
		"message":
			panel.tell({})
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


# --- the river and the fire ------------------------------------------------------------------------------------------------------

## 水位: "normal", "flood" or "low", as named in the map. Whoever stands where he cannot stay walks to the nearest bank, unharmed.
func set_water(id: String, seconds: float = 3.0) -> void:
	var before: String = board.water
	board.water = id
	stage.set_water(Look.map["river_rule"]["states"][id], seconds)
	_drive_out(before, seconds > 0.0)
	_repaint()


## 麦の火: starts at the places the map names and runs by itself; false brings the ripe wheat back.
func set_fire(on: bool) -> void:
	if on:
		var from: Array[Vector2i] = []
		for t: Array in Look.map["wheat_rule"]["ignite"]:
			from.append(Vector2i(int(t[0]), int(t[1])))
		stage.wheat.ignite(from)
		for u: Unit in units:
			if u != actor and stage.wheat.fields.has(u.tile):
				_send_away(u, board.water, true)
	else:
		stage.wheat.heal()
		for u: Unit in units:
			if u != actor and stage.wheat.fields.has(u.home) and u.tile != u.home and not _taken(u).has(u.home):
				_walk_to(u, u.home)
	_field_changed()


func _field_changed() -> void:
	_drive_out(board.water, true)
	_repaint()


func _drive_out(water_before: String, walking: bool) -> void:
	for u: Unit in units:
		if not board.passable(u.tile) and not board.blocked.has(u.tile) and events.is_open(u.room):
			_send_away(u, water_before, walking)


func _send_away(u: Unit, water_before: String, walking: bool) -> void:
	var to: Vector2i = board.refuge(u.tile, _taken(u))
	if to == Board.NONE:
		return
	if u == actor:
		_errand += 1
		acting = false
	if not walking:
		u.tile = to
		u.position = stage.stand(to)
		return
	var now: String = board.water                                     # the way out is the way that was open a moment ago
	board.water = water_before
	_walk_to(u, to)
	board.water = now


## Tiles where somebody else stands.
func _taken(but: Unit, only_foes: bool = false) -> Dictionary:
	var out: Dictionary = {}
	for o: Unit in units:
		if o != but and o.visible and (not only_foes or o.foe != but.foe):
			out[o.tile] = true
	return out


func _walk_to(u: Unit, to: Vector2i) -> void:
	var goals: Array[Vector2i] = [to]
	var path: PackedVector3Array = PackedVector3Array()
	for t: Vector2i in board.way(u.tile, goals):
		path.append(stage.stand(t))
	if path.is_empty():
		path.append(stage.stand(to))
	u.tile = to
	u.walk(path, WALK_STEP)


# --- 扉・宝箱・訪問 ------------------------------------------------------------------------------------------------------------------

## Sends the actor to a chest, a door or a house and uses it. Without the key, or when no way leads there, only a message tells why.
func attend(id: String) -> void:
	if id == "" or acting or actor == null or actor.busy:
		return
	var o: Dictionary = events.of(id)
	if not events.look_at(id)["ready"]:
		_report(events.use(id))
		return
	var goals: Array[Vector2i] = _free_goals(id)
	if not board.leads(actor.tile, goals, _taken(actor, true)):
		_say({"title": o["name"], "text": "いまはここまで行けない。" + ("川が増水して、浅瀬が沈んでいる。" if board.water == "flood" else "")})
		return
	_errand += 1
	var mine: int = _errand
	acting = true
	panel.tell({})
	while not goals.has(actor.tile):                                    # asked again at every tile: the river may rise on the way
		var way: Array[Vector2i] = board.way(actor.tile, _free_goals(id), _taken(actor, true))
		if way.is_empty():
			acting = false
			_say({"title": o["name"], "text": "道がふさがって、たどり着けなかった。"})
			return
		actor.tile = way[0]
		await actor.go(stage.stand(way[0]), WALK_STEP)
		if mine != _errand or not is_inside_tree():
			return
	actor.look_towards(stage.stand(events.tile(id)))
	finish(id)
	acting = false


func _free_goals(id: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var full: Dictionary = _taken(actor)
	for t: Vector2i in events.from_where(id):
		if board.passable(t) and not full.has(t) and (events.of(id)["type"] == "house" or board.joined(t, events.tile(id))):
			out.append(t)
	return out


## The moment the actor stands there: the lid opens, the door turns, the villager speaks. seconds 0 = at once, for pictures and tests.
func finish(id: String, seconds: float = 1.0) -> void:
	var got: Dictionary = events.use(id)
	if got["ok"]:
		if events.of(id)["type"] != "house":
			stage.swing(id, true, 0.7 * seconds)
		if got["opens"] != "":
			_doors_changed()
			stage.open_room(got["opens"], true, 0.9 * seconds)
			for u: Unit in units:
				if u.room == got["opens"]:
					u.visible = true
					if seconds > 0.0:
						u.flash(Color(1.0, 0.75, 0.55))
		_doors_changed()
		_repaint()
	_report(got)


func _report(got: Dictionary) -> void:
	var item: String = got["item"]
	_say({"title": got["title"], "speaker": got["speaker"], "text": got["text"], "item": events.item_name(item) if item != "" else "", "icon": str(events.items.get(item, {}).get("icon", ""))})


func _say(what: Dictionary) -> void:
	panel.tell(what)
	_read = READ


## 次へ: the nearest thing that can be used now, so that one button shows the whole chain.
func next_event() -> void:
	if acting or actor.busy:
		return
	var best: String = ""
	var least: int = 1 << 30
	var foes: Dictionary = _taken(actor, true)
	for id: String in events.known():
		if not events.look_at(id)["ready"]:
			continue
		var goals: Array[Vector2i] = _free_goals(id)
		var far: int = 0 if goals.has(actor.tile) else board.way(actor.tile, goals, foes).size()
		if (far > 0 or goals.has(actor.tile)) and far < least:
			least = far
			best = id
	if best == "":
		var left: bool = events.known().any(func(id: String) -> bool: return not events.done.has(id))
		_say({"title": "扉・宝箱・訪問", "text": "いま行ける所はもうない。川の水位を変えると行ける所がある。" if left else "すべて試した。「戻す」で最初の状態に戻る。"})
		return
	if chosen != events.tile(best):
		choose(events.tile(best))
	attend(best)


## 戻す: doors, chests and houses as they were, the actor at home, the bag as at the start.
func reset_events(seconds: float = 1.0) -> void:
	_errand += 1
	acting = false
	events.reset()
	for id: String in stage.pieces:
		stage.swing(id, false, 0.5 * seconds)
	for id: String in events.rooms:
		stage.open_room(id, false, 0.6 * seconds)
	for u: Unit in units:
		u.visible = events.is_open(u.room)
	_doors_changed()
	if actor != null:
		actor.halt(actor.home, stage.stand(actor.home))
	if chosen != Board.NONE and not _can_choose(chosen):
		choose(chosen)
	panel.tell({})
	_repaint()


func _doors_changed() -> void:
	board.blocked = events.blocked()
	board.shut = events.shut()
	for o: Dictionary in events.objects:
		if stage.pieces.has(o["id"]) and o.has("room"):
			(stage.pieces[o["id"]] as Node3D).visible = events.is_open(o["room"])


## The marks that float over things one can still use: [place on the canvas, icon, bright].
func _badges() -> Array:
	var out: Array = []
	for id: String in events.known():
		if events.done.has(id):
			continue
		var o: Dictionary = events.of(id)
		var spot: Vector3 = stage.stand(events.tile(id)) + ({"house": Vector3(0.0, 2.15, -0.55), "chest": Vector3(0.0, 0.92, 0.0), "door": Vector3(0.0, 2.15, 0.3)}[o["type"]] as Vector3)
		if eye.camera.is_position_behind(spot):
			continue
		var p: Vector2 = _canvas(eye.camera.unproject_position(spot))
		if not Rect2(Vector2.ZERO, panel.size).grow(-30.0).has_point(p) or panel.covers(p):
			continue
		var ready: bool = events.look_at(id)["ready"]
		out.append([p, "house" if o["type"] == "house" else ("lock" if not ready else o["type"]), ready, id])
	return out


## A pixel of the 3D picture -> a place on the canvas of the interface.
func _canvas(px: Vector2) -> Vector2:
	var full: Vector2 = Vector2(picture.world.size)
	return panel.size * 0.5 + (px - full * 0.5) * (panel.size.y / full.y)


# --- tiles ---------------------------------------------------------------------------------------------------------------------

func _repaint() -> void:
	var kinds: Dictionary = {}
	var steps: Dictionary = {}
	if tiles_on:
		for id: String in events.known():                                # houses: green corners on the tile where one knocks
			if events.of(id)["type"] == "house" and not events.done.has(id):
				kinds[events.tile(id)] = Marks.EVENT
				steps[events.tile(id)] = 1
		for u: Unit in _shown:
			var others: Dictionary = {}
			for o: Unit in units:
				if o != u and o.foe != u.foe and o.visible:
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
			_tap(p)
		_fingers.erase(id)
		_down_at.erase(id)
	_spread = _gap()


## A tap on a mark or a tile chooses it; a second tap on a chosen chest, door or house uses it.
func _tap(p: Vector2) -> void:
	var t: Vector2i = tile_at(_spot(p))
	for b: Array in panel.badges:
		if Rect2((b[0] as Vector2) + Vector2(-34.0, -58.0), Vector2(68.0, 70.0)).has_point(p):
			t = events.tile(b[3])
	if t != Board.NONE and t == chosen and events.at(t) != "":
		attend(events.at(t))
	else:
		choose(t)


func _can_choose(t: Vector2i) -> bool:
	return board.has(t) and (board.passable(t) or events.at(t) != "")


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
			if not _can_choose(t):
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
	if _read > 0.0 and not panel.message.is_empty():
		_read -= delta
		if _read <= 0.0:
			panel.tell({})
	_fps_timer -= delta
	if _fps_timer <= 0.0:
		_fps_timer = 0.5
		_fps = int(Engine.get_frames_per_second())
	_tell()


## A foe walks behind the mill and back, so that the cut shows itself without a battle, and a guard crosses the 鐘橋.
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
		if _taken(u).has(way[next]) or not board.passable(way[next]):
			p[4] = 0.5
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
	var river: Dictionary = Look.map["river_rule"]["states"][board.water]
	state["water"] = {"on": board.water != "normal", "note": "%s・%s" % [river["name"], {"normal": "浅瀬を渡れる", "flood": "浅瀬は渡れない", "low": "川床も歩ける"}.get(board.water, "")]}
	state["fire"] = {"on": stage.wheat.alight, "note": "実り・回避+%d" % int(Look.map["wheat_rule"]["avoid"]) if not stage.wheat.alight else ("燃えている" if not stage.wheat.burning.is_empty() else "焼け跡・押すと戻る")}
	var here: String = events.at(chosen) if chosen != Board.NONE else ""
	state["act"] = {"gone": here == ""}
	if here != "":
		var look: Dictionary = events.look_at(here)
		state["act"] = {"on": look["ready"] and not acting, "busy": acting, "name": look["verb"], "note": "向かっている" if acting else (look["why"] if look["why"] != "" else events.of(here)["name"])}
	state["next"] = {"busy": acting}
	state["tiles"] = {"on": tiles_on, "note": "青：移動　赤：攻撃" if tiles_on else "切"}
	state["cut"] = {"on": stage.cuts.auto, "note": ("自動・開いています" if stage.cuts.any() else "自動") if stage.cuts.auto else "切（シルエットだけ）"}
	state["light"] = {"on": low, "note": "入" if low else "切"}
	var draw: String = "3D %d×%d・MSAA %s" % [picture.world.size.x, picture.world.size.y, {Viewport.MSAA_DISABLED: "なし", Viewport.MSAA_2X: "2×", Viewport.MSAA_4X: "4×"}[picture.world.msaa_3d]]
	var text: PackedStringArray = PackedStringArray(["%s　／　%d×%dマス・3段　／　1段＝%.1fm" % [HOUR_NAMES[hour_id], board.size.x, board.size.y, board.step], "%d FPS　／　%s　／　1m＝%dドット" % [_fps, draw, roundi(eye.ppm * float(get_window().size.y) / 1080.0)]])
	if chosen != Board.NONE:
		if here != "" and events.of(here)["type"] != "house":
			text.append("選択：%s　／　%s" % [events.of(here)["name"], events.look_at(here)["why"] if events.look_at(here)["why"] != "" else "となりのマスから開ける"])
		else:
			text.append("選択：%s　／　高さ %sm　／　移動コスト %d%s" % [board.terrain(chosen), String.num(board.height(chosen), 2), board.cost(chosen), "　／　回避 +%d" % board.avoid(chosen) if board.avoid(chosen) > 0 else ""])
	if not events.bag.is_empty():
		var names: PackedStringArray = PackedStringArray()
		for i: String in events.bag:
			names.append(events.item_name(i))
		text.append("持ち物：%s" % "・".join(names))
	panel.update(state, text, _badges())


## A building opens a window where it really hides a figure or the chosen tile, nowhere else; crowns of trees open in a circle round it (at
## most six at once). マス表示 opens nothing. From the low view nothing is cut, because there one looks at the bell tower itself; silhouettes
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
	var feet: Array[Vector3] = []
	for u: Unit in units:
		var deep: bool = u.visible and stage.wheat.fields.has(Vector2i(floori(u.position.x), floori(u.position.z)))
		u.wade(deep)
		if deep:
			feet.append(u.position)
	stage.wheat.part(feet)
