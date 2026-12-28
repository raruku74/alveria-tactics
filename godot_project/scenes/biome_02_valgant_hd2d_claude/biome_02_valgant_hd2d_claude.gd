extends Node
## 02 ヴァルガント帝国「鉄壁の西門」 原寸HD-2D版 — the battlefield of the duet scene (same map JSON, same rules, same keys) drawn at the
## native resolution of the window, at the true scale of a fortress: figures 1 m, gate 5 m, towers 9 to 27 m.
##
##   stage/  look (hours, materials), stage (fortress, water, iron, smoke), eye (camera), picture (full-resolution picture, glow, grade)
##   play/   board (map JSON as rules), unit (figures), marks (tile panes), panel (buttons)
##   tools/  the Python, GLSL and GDScript sources of everything in res/
##
## Nothing outside this folder is written; only res://assets/sprites/... is read. No class_name, no autoload, no project setting.

const Look := preload("res://scenes/biome_02_valgant_hd2d_claude/stage/look.gd")
const Eye := preload("res://scenes/biome_02_valgant_hd2d_claude/stage/eye.gd")
const Stage := preload("res://scenes/biome_02_valgant_hd2d_claude/stage/stage.gd")
const Picture := preload("res://scenes/biome_02_valgant_hd2d_claude/stage/picture.gd")
const Board := preload("res://scenes/biome_02_valgant_hd2d_claude/play/board.gd")
const Unit := preload("res://scenes/biome_02_valgant_hd2d_claude/play/unit.gd")
const Marks := preload("res://scenes/biome_02_valgant_hd2d_claude/play/marks.gd")
const Desk := preload("res://scenes/biome_02_valgant_hd2d_claude/play/panel.gd")

## place, pixels per metre (at 1080 lines), looks up
const VIEWS: Dictionary = {"wide": [Vector3(10.0, 1.5, 11.0), 38.0, 0.0], "normal": [Vector3(10.6, 1.6, 17.4), 122.0, 0.0], "close": [Vector3(10.4, 1.2, 19.0), 232.0, 0.0], "up": [Vector3(10.6, 4.4, 19.2), 92.0, 1.0]}
const OPEN_NORTH_OF: float = 16.2    ## when the camera looks at the wards behind the gate, the gatehouse opens by itself
const HOURS: Dictionary = {"day": 0.0, "dusk": 0.5, "night": 1.0}
const HOUR_NAMES: Dictionary = {"day": "鉛色の昼", "dusk": "煤煙の赤い夕", "night": "眠らぬ炉の夜"}
const WARN_SECONDS: float = 2.6      ## stands for "one turn before" in the battle
const FLOW_SECONDS: float = 7.0
const FLOW_SPEED: float = 3.4        ## metres per second
const POUR_DAMAGE: int = 15

## sprite, tile, looks left, walk points, reach. Enemy tiles follow enemy_positions_draft, apart from the four marked ones.
const CAST: Array = [
	["elias", Vector2i(10, 19), true, 4, 1],                  # on the bridge: shows what happens when it rises
	["enemy_soldier", Vector2i(9, 15), false, 3, 1], ["enemy_armor", Vector2i(10, 15), false, 2, 1], ["enemy_fighter", Vector2i(4, 13), true, 3, 1],
	["enemy_soldier", Vector2i(12, 13), true, 3, 1],            # (test) on the runner: shows the rule of the pour
	["enemy_armor", Vector2i(14, 15), true, 2, 1],
	["enemy_soldier", Vector2i(17, 12), true, 3, 1],            # (test) behind the furnace: silhouette and see-through
	["enemy_archer", Vector2i(8, 9), true, 3, 2], ["enemy_armor", Vector2i(11, 9), false, 2, 1], ["enemy_mercenary", Vector2i(5, 10), false, 3, 1], ["enemy_mage", Vector2i(14, 10), true, 3, 2],
	["enemy_armor", Vector2i(10, 5), false, 2, 1],              # (test) on the great stair: feet on a slope
	["enemy_boss", Vector2i(9, 2), false, 2, 1], ["enemy_armor", Vector2i(7, 3), false, 2, 1], ["enemy_cleric", Vector2i(12, 3), true, 2, 1], ["enemy_myrmidon", Vector2i(17, 3), true, 3, 1],
]
## Whose reach the tile view shows: one figure on each of the four levels.
const SHOWN: Array[int] = [0, 5, 7, 12]

var picture: Picture
var stage: Stage
var eye: Eye
var board: Board
var marks: Marks
var panel: Desk
var units: Array[Unit] = []
var hour_id: String = "day"
var tiles_on: bool = false
var low: bool = false
var pour_phase: String = "off"       ## off, warn, flow, stop
var bridge_phase: String = "down"    ## down, rising, up, falling

var _hud: CanvasLayer
var _clock: Tween
var _bridge_tween: Tween
var _timer: float = 0.0
var _front: float = 0.0
var _tail: float = 0.0
var _warn: float = 0.0
var _fingers: Dictionary = {}
var _spread: float = 0.0
var _peek: Dictionary = {}
var _exiles: Dictionary = {}         ## unit index -> why it stands away from home
var _view: String = "normal"
var _cut_mode: String = "auto"      ## auto, open, full
var _fps_timer: float = 0.0
var _fps: int = 0


func _ready() -> void:
	Look.open()
	picture = Picture.new()
	picture.name = "Picture"
	add_child(picture)
	picture.setup()
	stage = Stage.new()
	stage.name = "Stage"
	picture.world.add_child(stage)
	stage.build()
	stage.take_slots($TripoSlots)
	eye = Eye.new()
	eye.name = "Eye"
	picture.world.add_child(eye)
	eye.moved.connect(_follow)
	board = Board.new(Look.map)
	marks = Marks.new()
	marks.name = "Marks"
	picture.world.add_child(marks)
	marks.setup(board)
	for c: Array in CAST:
		var u: Unit = Unit.new()
		picture.world.add_child(u)
		u.setup(c[0], c[2])
		u.home = c[1]
		u.tile = c[1]
		u.walk_points = c[3]
		u.reach_tiles = c[4]
		u.position = board.stand(u.tile)
		units.append(u)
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
	_open_up()
	stage.settle_cuts()


func _exit_tree() -> void:
	Look.close()


func _fit() -> void:
	eye.lines = picture.fit(get_window().size)
	eye.refresh()


func _follow() -> void:
	stage.set_eye(eye.distance(), eye.up)


# --- commands: every key and every button ends here ---------------------------------------------------------------------------

func command(id: String) -> void:
	match id:
		"wide", "normal", "close", "up":
			view(id)
		"day", "dusk", "night":
			set_hour(id)
		"bridge":
			toggle_bridge()
		"pour":
			toggle_pour()
		"tiles":
			tiles_on = not tiles_on
			_repaint()
		"cut":
			_cut_mode = {"auto": "open", "open": "full", "full": "auto"}[_cut_mode]
		"light":
			low = not low
			stage.set_low(low)
			picture.set_low(low)


func view(id: String, instant: bool = false) -> void:
	var from: String = _view
	_view = id
	eye.smoothing = 5.0
	var at: Vector3 = VIEWS[id][0]
	if not instant and id in ["normal", "close"] and from in ["normal", "close"]:
		at = eye.goal_at()                       # between the two near views the place stays the same
	eye.look(at, VIEWS[id][1], instant, VIEWS[id][2])


func set_hour(id: String, seconds: float = 1.2) -> void:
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


# --- the drawbridge -----------------------------------------------------------------------------------------------------------

## Rule of the draft: while the bridge is up its tiles are moat, and whoever stood on it is put back on the near bank.
func toggle_bridge() -> void:
	if bridge_phase in ["rising", "falling"]:
		return
	if bridge_phase == "down":
		bridge_phase = "rising"
		var waited: bool = false
		for i: int in range(units.size()):
			if board.plain(units[i].tile) == "D":
				waited = true
				_send_away(i, "bridge", func(t: Vector2i) -> float: return 0.0 if board.height(t) < 0.1 and t.y >= 21 else 1000.0, 0.30)
		board.bridge_up = true
		_repaint()
		if waited:
			await get_tree().create_timer(0.55).timeout
		await _swing(1.0, 1.9)
		bridge_phase = "up"
	else:
		bridge_phase = "falling"
		await _swing(0.0, 1.5)
		bridge_phase = "down"
		board.bridge_up = false
		_repaint()
		_bring_home("bridge")


func _swing(to: float, seconds: float) -> Signal:
	_bridge_tween = create_tween()
	_bridge_tween.tween_method(stage.set_raised, stage.raised, to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT if to > 0.5 else Tween.EASE_IN)
	return _bridge_tween.finished


# --- the pour -----------------------------------------------------------------------------------------------------------------

## Warning (tiles and runner blink) -> flow (runner tiles closed) -> the tap shuts, the rest drains, tiles open again.
## Rule of the draft: whoever is still on the runner loses 15 HP; here the figure also jumps to the nearest free tile.
func toggle_pour() -> void:
	match pour_phase:
		"off":
			pour_phase = "warn"
			_timer = WARN_SECONDS
			_front = 0.0
			_tail = 0.0
		"warn":
			pour_phase = "off"                    # the tap wheel holds the pour back
		"flow":
			pour_phase = "stop"
	_repaint()


func _run_pour(delta: float) -> void:
	match pour_phase:
		"warn":
			_warn = minf(_warn + delta * 3.0, 1.0)
			_timer -= delta
			if _timer <= 0.0:
				pour_phase = "flow"
				_timer = FLOW_SECONDS
				for i: int in range(units.size()):
					if board.plain(units[i].tile) == "m":
						_hurt(units[i], POUR_DAMAGE)
						_send_away(i, "pour", Callable(), 0.42)
				board.pouring = true
				_repaint()
		"flow":
			_warn = maxf(_warn - delta * 2.0, 0.0)
			_front = minf(_front + delta * FLOW_SPEED, stage.flow_length + 1.0)
			_timer -= delta
			if _timer <= 0.0:
				pour_phase = "stop"
		"stop":
			_front = minf(_front + delta * FLOW_SPEED, stage.flow_length + 1.0)
			_tail += delta * FLOW_SPEED * 0.9
			if _tail > stage.flow_length + 2.0:
				pour_phase = "off"
				_front = 0.0
				_tail = 0.0
				board.pouring = false
				_repaint()
				_bring_home("pour")
		"off":
			_warn = maxf(_warn - delta * 2.0, 0.0)
	stage.set_flow(_front, _tail, _warn)


func _taken(skip: int) -> Dictionary:
	var out: Dictionary = {}
	for i: int in range(units.size()):
		if i != skip:
			out[units[i].tile] = true
			out[units[i].home] = true
	return out


func _send_away(i: int, why: String, prefer: Callable, hop: float) -> void:
	var u: Unit = units[i]
	var to: Vector2i = board.refuge(u.tile, _taken(i), prefer)
	if to == Board.NONE:
		return
	u.tile = to
	_exiles[i] = why
	u.go(board.stand(to), 0.42, hop)


func _bring_home(why: String) -> void:
	for i: int in _exiles.keys():
		if _exiles[i] == why:
			_exiles.erase(i)
			units[i].tile = units[i].home
			units[i].go(board.stand(units[i].home), 0.9)
	_repaint()


func _hurt(u: Unit, amount: int) -> void:
	u.flash(Color(1.0, 0.55, 0.2))
	var l: Label = Label.new()
	l.text = "−%d" % amount
	l.add_theme_font_override("font", load(Look.HOME + "res/font_text.res"))
	l.add_theme_font_size_override("font_size", 46)
	l.add_theme_color_override("font_color", Color("#ffd9a0"))
	l.add_theme_color_override("font_outline_color", Color("#3a0f08"))
	l.add_theme_constant_override("outline_size", 12)
	_hud.add_child(l)
	var from: Vector2 = _on_canvas(u.position + Vector3(0.0, 1.15, 0.0)) - Vector2(40.0, 30.0)
	l.position = from
	var tw: Tween = create_tween()
	tw.tween_property(l, "position", from - Vector2(0.0, 70.0), 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.6)
	tw.tween_callback(l.queue_free)


func _on_canvas(p: Vector3) -> Vector2:
	return eye.camera.unproject_position(p) * panel.size.x / float(maxi(1, picture.world.size.x))


# --- tiles ---------------------------------------------------------------------------------------------------------------------

func _repaint() -> void:
	var kinds: Dictionary = {}
	var steps: Dictionary = {}
	if tiles_on:
		for i: int in SHOWN:
			var u: Unit = units[i]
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
	if pour_phase == "warn":
		for y: int in range(board.size.y):
			for x: int in range(board.size.x):
				if board.plain(Vector2i(x, y)) == "m":
					kinds[Vector2i(x, y)] = Marks.DOOM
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
	var k: float = float(get_window().size.x) / panel.size.x
	eye.pan_by((_middle() - before) * k)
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
	var k: float = float(get_window().size.x) / panel.size.x
	eye.zoom_by(factor, (p - panel.size * 0.5) * k)


# --- every frame ------------------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_run_pour(delta)
	var push: Vector2 = Vector2(float(Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W)))
	if push != Vector2.ZERO:
		eye.smoothing = 10.0
		eye.pan_by(-push.normalized() * delta * 1100.0, false)
	_open_up()
	_see_through(delta)
	_fps_timer -= delta
	if _fps_timer <= 0.0:
		_fps_timer = 0.5
		_fps = int(Engine.get_frames_per_second())
	_tell()


func _tell() -> void:
	var bridge: Dictionary = {"down": "下・通れる", "rising": "上げています", "up": "上・通れない", "falling": "下ろしています"}
	var pour: Dictionary = {"off": "停止・通れる", "warn": "予告", "flow": "流下・通れない", "stop": "止めています"}
	var state: Dictionary = {}
	for id: String in ["wide", "normal", "close", "up"]:
		state[id] = {"on": absf(eye.goal_ppm() - float(VIEWS[id][1])) < 0.5 and absf(eye.goal_up() - float(VIEWS[id][2])) < 0.5}
	for id: String in ["day", "dusk", "night"]:
		state[id] = {"on": hour_id == id}
	state["bridge"] = {"on": bridge_phase == "up", "note": bridge[bridge_phase], "busy": bridge_phase in ["rising", "falling"]}
	state["pour"] = {"on": pour_phase in ["flow", "stop"], "note": pour[pour_phase], "busy": pour_phase == "warn"}
	state["tiles"] = {"on": tiles_on, "note": "青：移動　赤：攻撃" if tiles_on else "切"}
	state["cut"] = {"on": stage.is_open("gate"), "note": {"auto": "自動", "open": "常に開く", "full": "常に全体"}[_cut_mode]}
	state["light"] = {"on": low, "note": "入" if low else "切"}
	var res_tag: String = "%d×%d 原寸" % [picture.world.size.x, picture.world.size.y]
	if picture.world.size != get_window().size:
		res_tag = "3D %d×%d" % [picture.world.size.x, picture.world.size.y]
	panel.update(state, PackedStringArray(["%s　／　1段＝%.1fm・4段" % [HOUR_NAMES[hour_id], board.step], "%d FPS　／　%s" % [_fps, res_tag]]))


## The gatehouse and the furnace open at the ground floor when the play behind them has to be seen: tiles on, or the camera
## near the wards behind them. From afar and from the south they stand in full height.
func _open_up() -> void:
	var near: bool = eye.goal_ppm() > 62.0 and eye.goal_up() < 0.5
	var back_yard: bool = near and eye.goal_at().z < OPEN_NORTH_OF
	var on: bool = tiles_on or back_yard
	if _cut_mode != "auto":
		on = _cut_mode == "open"
	stage.open("gate", on and eye.goal_up() < 0.5)
	stage.open("furn", (on and (tiles_on or _cut_mode == "open" or eye.goal_at().z < 14.0)) and eye.goal_up() < 0.5)


## A figure behind a wall or tower that is still closed shows its outline.
func _see_through(delta: float) -> void:
	var back: Vector3 = eye.camera.global_basis.z
	for u: Unit in units:
		var chest: Vector3 = u.position + Vector3(0.0, 0.5, 0.0)
		var on: bool = stage.covered(chest, back, "base") or stage.covered(chest, back, "east") or (not stage.is_open("gate") and stage.covered(chest, back, "gate")) or (not stage.is_open("furn") and stage.covered(chest, back, "furn"))
		var was: float = float(_peek.get(u, 0.0))
		_peek[u] = clampf(was + (delta if on else -delta) * 4.0, 0.0, 1.0)
		if _peek[u] != was:
			u.veil(_peek[u])
