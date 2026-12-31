extends Node
## 04 グランフェルド連邦「渓谷石橋と工兵砦」（仮題）: a true HD-2D biome sample and a kit of shaders and parts for high mountains, their
## gorges and the granite forts of the engineers. Scenery in native full HD, only the figures are pixel art (1 pixel = 1/54 m, a figure is one
## metre tall). Phone rules built in.
##
##   stage/  look (hours, materials), stage (gorge, fort, clouds, rocks, lift), cuts (断面カット), eye, picture, kit (部品箱)
##   play/   board (map JSON as rules), gear (落石止め・踏み車の昇降台), unit (figures), marks (tile marks, floor frames), panel (buttons and messages)
##   shaders/  the kit; README.md says how to use each of them somewhere else
##   tools/  the Python, C++ and GDScript sources of everything in res/
##
## Nothing outside this folder is read or written. No class_name, no autoload, no project setting, no worker thread.

const Look := preload("res://scenes/biome_04_granfeld_hd2d_duet/stage/look.gd")
const Eye := preload("res://scenes/biome_04_granfeld_hd2d_duet/stage/eye.gd")
const Stage := preload("res://scenes/biome_04_granfeld_hd2d_duet/stage/stage.gd")
const Picture := preload("res://scenes/biome_04_granfeld_hd2d_duet/stage/picture.gd")
const Board := preload("res://scenes/biome_04_granfeld_hd2d_duet/play/board.gd")
const Unit := preload("res://scenes/biome_04_granfeld_hd2d_duet/play/unit.gd")
const Marks := preload("res://scenes/biome_04_granfeld_hd2d_duet/play/marks.gd")
const Desk := preload("res://scenes/biome_04_granfeld_hd2d_duet/play/panel.gd")
const Gear := preload("res://scenes/biome_04_granfeld_hd2d_duet/play/gear.gd")

## Lines of the 3D picture on a phone. The interface always keeps the full resolution of the screen.
@export_enum("1080", "900", "720") var mobile_lines: String = "900"
## Frames per second on a real phone; 0 = no limit. Computers are never limited.
@export_range(0, 120) var mobile_fps_cap: int = 60
## Edge smoothing on a computer. On phones it is off, always.
@export_enum("off", "2x", "4x") var pc_msaa: String = "2x"

## ground point the camera looks at, pixels per metre, 1 = the low view that looks up
const VIEWS: Dictionary = {"wide": [Vector3(12.6, 0.4, 7.4), 45.0, 0.0], "normal": [Vector3(12.4, 1.0, 7.6), 66.0, 0.0], "close": [Vector3(11.0, 2.6, 9.0), 84.0, 1.0]}
const HOURS: Dictionary = {"morning": 0.0, "noon": 0.5, "evening": 1.0}
const HOUR_NAMES: Dictionary = {"morning": "澄んだ朝の雲海", "noon": "晴天の山の昼", "evening": "赤く染まる夕暮れ"}
const FIRST_HOUR: String = "noon"
const PATROL_PAUSE: float = 1.6
const PATROL_STEP: float = 0.55
const WALK_STEP: float = 0.26        ## seconds for each tile when a figure is sent to a winch or a rope, or steps out of the way
const READ: float = 7.0              ## seconds a message stays; a tap closes it at once
const TAP: float = 14.0              ## a finger that moves less than this taps, else it drags (canvas units)

var picture: Picture
var stage: Stage
var eye: Eye
var board: Board
var marks: Marks
var panel: Desk
var units: Array[Unit] = []
var gear: Gear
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
var actor: Unit                      ## the figure that works rocks and lift in this sample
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
	picture = Picture.new()
	picture.name = "Picture"
	picture.phone = phone
	picture.phone_lines = int(mobile_lines)
	picture.pc_msaa = {"off": Viewport.MSAA_DISABLED, "2x": Viewport.MSAA_2X, "4x": Viewport.MSAA_4X}[pc_msaa]
	add_child(picture)
	picture.setup()
	stage = Stage.new()
	stage.name = "Stage"
	stage.phone = phone
	picture.world.add_child(stage)
	stage.build()
	stage.take_guests($Guests)
	eye = Eye.new()
	eye.name = "Eye"
	picture.world.add_child(eye)
	eye.moved.connect(_follow)
	board = Board.new(Look.map)
	gear = Gear.new(Look.map)
	for g: Dictionary in gear.list:
		gear.put(g["id"], g["start"], board)
	marks = Marks.new()
	marks.name = "Marks"
	picture.world.add_child(marks)
	marks.setup(board, stage)
	var frames: Dictionary = {}                                       # floor frames instead of words over the map: amber rocks, jade lift
	for t: Vector2i in gear.spots():
		frames[t] = 0 if gear.at(t) == gear.list[0]["id"] else 1
	marks.frame(frames)
	for c: Dictionary in Look.map["units"]:
		_enlist(c)
	stage.floor_moved.connect(_ride)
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
	u.home = Vector2i(int(c["tile"][0]), int(c["tile"][1]))
	u.tile = u.home
	u.walk_points = int(c["move"])
	u.reach_tiles = int(c["reach"])
	u.hp = float(c.get("hp", 1.0))
	u.position = stage.stand(u.tile)
	units.append(u)
	if c["sprite"] == Look.map.get("actor", "") and actor == null:
		actor = u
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
	eye.aspect = float(get_window().size.x) / float(get_window().size.y)
	eye.refresh()


func _follow() -> void:
	stage.follow(eye.at, eye.reach(eye.ppm), eye.raise)


# --- commands: every key and every button ends here ---------------------------------------------------------------------------

func command(id: String) -> void:
	match id:
		"wide", "normal", "close":
			view(id)
		"morning", "noon", "evening":
			set_hour(id)
		"rocks", "lift":
			move_gear(id)
		"act":
			attend(chosen)
		"reset":
			reset_gear()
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


# --- 落石止め・踏み車の昇降台 -----------------------------------------------------------------------------------------------------------------------

## Moves rocks or lift to the other state, or to a named one. Whoever stands where rocks will lie walks to the nearest firm tile, unharmed; whoever
## stands on the lift rides on it. seconds 0 = at once, for pictures and tests.
func move_gear(id: String, to: String = "", seconds: float = -1.0) -> void:
	var want: String = to if to != "" else gear.other(id)
	if want == gear.state[id]:
		return
	var long: float = float(gear.of(id)["seconds"]) if seconds < 0.0 else seconds
	_leave(id, want, long > 0.0)
	gear.put(id, want, board)
	stage.set_gear(id, 1.0 if gear.is_moved(id) else 0.0, long)
	_ride()
	_repaint()


## Everybody on tiles that are about to go away steps off, on the way that is still open.
func _leave(id: String, want: String, walking: bool) -> void:
	var was: String = gear.state[id]
	var off: Array = []
	gear.put(id, want, board)
	for u: Unit in units:
		if not board.passable(u.tile):
			gear.put(id, was, board)
			var near: Dictionary = board.reach(u.tile, 12)
			gear.put(id, want, board)
			var to: Vector2i = board.refuge(u.tile, _taken(u), near)
			if to != Board.NONE:
				off.append([u, to])
				if walking:
					gear.put(id, was, board)
					_walk_to(u, to)
					gear.put(id, want, board)
				else:
					u.halt(to, stage.stand(to))
				if u == actor:
					_errand += 1
					acting = false
	gear.put(id, was, board)


## Whoever stands on the lift goes up and down with its floor, and so do the marks that lie on it.
func _ride() -> void:
	for u: Unit in units:
		if not u.busy and stage.rides(u.tile):
			u.position = stage.stand(u.tile)
	marks.settle()
	if chosen != Board.NONE and stage.rides(chosen):
		marks.point(chosen)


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


## Sends the actor to the lever on a tile; there it moves what the lever moves. When no way leads there, a message says why.
func attend(t: Vector2i) -> void:
	var id: String = gear.at(t)
	if id == "" or acting or actor == null or actor.busy:
		return
	var goals: Array[Vector2i] = [t]
	if _taken(actor).has(t):
		_say({"title": gear.spot_name(t), "text": "ほかの者が立っている。そこが空かないと動かせない。"})
		return
	if not board.leads(actor.tile, goals, _taken(actor, true)):
		_say({"title": gear.spot_name(t), "text": "いまはここまで行けない。道が人でふさがっている。"})
		return
	_errand += 1
	var mine: int = _errand
	acting = true
	panel.tell({})
	while actor.tile != t:                                              # asked again at every tile: rocks may fall on the way
		var way: Array[Vector2i] = board.way(actor.tile, goals, _taken(actor, true))
		if way.is_empty():
			acting = false
			_say({"title": gear.spot_name(t), "text": "道が切れて、たどり着けなかった。"})
			return
		actor.tile = way[0]
		await actor.go(stage.stand(way[0]), WALK_STEP)
		if mine != _errand or not is_inside_tree():
			return
	acting = false
	move_gear(id)
	_say({"title": gear.of(id)["name"], "text": gear.of(id)["done"][gear.state[id]]})


func _say(what: Dictionary) -> void:
	panel.tell(what)
	_read = READ


## 戻す: rocks held, lift down, everybody where the map puts them.
func reset_gear(seconds: float = 1.2) -> void:
	_errand += 1
	acting = false
	for g: Dictionary in gear.list:
		gear.put(g["id"], g["start"], board)
		stage.set_gear(g["id"], 0.0, seconds)
	for u: Unit in units:
		u.halt(u.home, stage.stand(u.home))
	for p: Array in _patrols:
		p[2] = 0
		p[3] = 1
		p[4] = PATROL_PAUSE * 2.0
	if chosen != Board.NONE and not _can_choose(chosen):
		choose(chosen)
	panel.tell({})
	_repaint()


# --- tiles ---------------------------------------------------------------------------------------------------------------------

func _repaint() -> void:
	var kinds: Dictionary = {}
	var steps: Dictionary = {}
	if tiles_on:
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


## A tap on a tile chooses it; on a lever the interface says what it does, and a second tap sends the actor there.
func _tap(p: Vector2) -> void:
	var t: Vector2i = tile_at(_spot(p))
	if t != Board.NONE and t == chosen and gear.at(t) != "":
		attend(t)
		return
	choose(t)
	var id: String = gear.at(chosen) if chosen != Board.NONE else ""
	if id != "":
		_say({"title": gear.spot_name(chosen), "text": gear.word(id, "text")})
	elif not panel.message.is_empty():
		panel.tell({})


func _can_choose(t: Vector2i) -> bool:
	return board.has(t) and board.passable(t)


## The tile that is seen at a spot of the screen, or lies hidden behind something there. Board.NONE beside the board.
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
	var push: Vector2 = Vector2(float(Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W)))
	if push != Vector2.ZERO:
		eye.smoothing = 10.0
		eye.push(push.normalized() * delta * 620.0 / eye.ppm)
	for u: Unit in units:                                                # somebody ended a walk on the lift while it was moving
		if not u.busy and stage.rides(u.tile) and u.position.distance_squared_to(stage.stand(u.tile)) > 0.0001:
			u.position = stage.stand(u.tile)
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


## A guard walks behind the roof of the hut and back and a foe behind the barracks, so that the cut shows itself without a battle.
func _walk_patrols(delta: float) -> void:
	for p: Array in _patrols:
		var u: Unit = p[0]
		if u.busy or not patrol_on or u == actor:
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
	for g: Dictionary in gear.list:
		var id: String = g["id"]
		state[id] = {"on": gear.is_moved(id), "busy": stage.moving(id), "note": "動いている" if stage.moving(id) else gear.word(id, "short")}
	var here: String = gear.at(chosen) if chosen != Board.NONE else ""
	state["act"] = {"gone": here == ""}
	if here != "":
		state["act"] = {"on": not acting, "busy": acting, "name": gear.word(here, "verb"), "note": "向かっている" if acting else "エリアスが動かす"}
	state["tiles"] = {"on": tiles_on, "note": "青：移動　赤：攻撃" if tiles_on else "切"}
	state["cut"] = {"on": stage.cuts.auto, "note": ("自動・開いています" if stage.cuts.any() else "自動") if stage.cuts.auto else "切（シルエットだけ）"}
	var smooth: String = {Viewport.MSAA_DISABLED: "なし", Viewport.MSAA_2X: "2×", Viewport.MSAA_4X: "4×"}[picture.world.msaa_3d]
	state["light"] = {"on": low, "note": "%s　%dp・MSAA %s" % ["入" if low else "切", picture.world.size.y, smooth]}
	var text: PackedStringArray = PackedStringArray(["%s　／　%d×%dマス・3段（1段%.1fm）　／　%d FPS" % [HOUR_NAMES[hour_id], board.size.x, board.size.y, board.step, _fps]])
	if chosen != Board.NONE:
		text.append("選択：%s　／　高さ %sm　／　移動コスト %d%s" % [gear.spot_name(chosen) if here != "" else board.terrain(chosen), String.num(board.height(chosen), 2), board.cost(chosen), "" if board.passable(chosen, "cavalry") else "　／　騎兵は通れない"])
	panel.update(state, text)


## A building opens a window where it really hides a figure or the chosen tile, nowhere else; crowns of trees open in a circle round it (at
## most six at once). マス表示 opens nothing. From the low view nothing is cut, because there one looks at the trees themselves; silhouettes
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
		var leafy: bool = not low_view and (stage.crowns.behind(u.position, eye_at) != "" or stage.cuts.auto and stage.cuts.covered.get(u, false))
		_peek[u] = clampf(float(_peek.get(u, 0.0)) + (delta if leafy else -delta) * 4.0, 0.0, 1.0)
		if _peek[u] > 0.0:
			found.append([Vector2(chest.x - eye.at.x, chest.z - eye.at.z).length(), chest, _peek[u]])
	if chosen != Board.NONE:
		figures["chosen"] = stage.stand(chosen)
	stage.cuts.run(figures, eye_at, delta, not low_view)
	for u: Unit in units:
		u.ring = tiles_on or chosen == u.tile
		u.hidden_by(stage.cuts.covered.get(u, false) or float(_peek.get(u, 0.0)) > 0.0 or low_view and stage.crowns.behind(u.position, eye_at) != "")
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var spots: PackedVector4Array = PackedVector4Array()
	for f: Array in found.slice(0, 6):
		spots.append(Vector4(f[1].x, f[1].y, f[1].z, 0.95 * float(f[2])))
	stage.set_peek(spots)
