extends Node
## 10 瑞凪自治領「潮待ちの鳥居道」, HD-2D version without the miniature look: scenery in native full HD, only the figures are pixel art.
## Board, rules and tide are those of the 270-line version (biome_10_mizunagi_duet); picture, camera, light and all shapes are new.
##
##   stage/  look (hours, materials), stage (bay, sea, lanterns), mirror (what the sea reflects), eye (camera), picture (HDR picture)
##   play/   board (map JSON as rules), unit (figures), marks (tile marks), panel (buttons, tide gauge)
##   tools/  the Python, C++ and GDScript sources of everything in res/
##
## Nothing outside this folder is written; only res://assets/sprites/... is read. No class_name, no autoload, no project setting.

const Look := preload("res://scenes/biome_10_mizunagi_hd2d_duet/stage/look.gd")
const Eye := preload("res://scenes/biome_10_mizunagi_hd2d_duet/stage/eye.gd")
const Mirror := preload("res://scenes/biome_10_mizunagi_hd2d_duet/stage/mirror.gd")
const Stage := preload("res://scenes/biome_10_mizunagi_hd2d_duet/stage/stage.gd")
const Picture := preload("res://scenes/biome_10_mizunagi_hd2d_duet/stage/picture.gd")
const Board := preload("res://scenes/biome_10_mizunagi_hd2d_duet/play/board.gd")
const Unit := preload("res://scenes/biome_10_mizunagi_hd2d_duet/play/unit.gd")
const Marks := preload("res://scenes/biome_10_mizunagi_hd2d_duet/play/marks.gd")
const Desk := preload("res://scenes/biome_10_mizunagi_hd2d_duet/play/panel.gd")

const VIEWS: Dictionary = {"wide": [Vector3(14.6, 0.8, 7.0), 54.0], "normal": [Vector3(13.8, 2.0, 8.0), 81.0], "close": [Vector3(13.5, 0.7, 9.4), 216.0]}
const HOURS: Dictionary = {"morning": 0.0, "noon": 0.5, "evening": 1.0}
const HOUR_NAMES: Dictionary = {"morning": "花曇りの朝", "noon": "潮の昼", "evening": "提灯の宵"}

## One round of the tide, as the region page has it: 干潮, 中潮 (rising), 満潮, 中潮 (falling), 干潮 ...
const ROUND: Array[int] = [0, 1, 2, 1]
const WARN_SECONDS: float = 1.7      ## the drum; stands for "one turn before" in the battle
const RISE_SECONDS: float = 3.0
const FALL_SECONDS: float = 3.0
const DRIFT_SECONDS: float = 2.4
const LOSS_PERCENT: int = 15         ## of the maximum HP, never below 1 HP

## sprite, tile, looks left, walk points, reach. Enemy tiles follow enemy_positions_draft, apart from the three marked ones.
const CAST: Array = [
	["elias", Vector2i(13, 9), false, 5, 1],                  # below the great torii: is carried off at 満潮
	["enemy_soldier", Vector2i(10, 9), true, 3, 1], ["enemy_armor", Vector2i(15, 9), true, 3, 1], ["enemy_soldier", Vector2i(18, 8), true, 3, 1],
	["enemy_soldier", Vector2i(11, 12), false, 4, 1],          # (test) on the mudflat: is carried off at 中潮 already
	["enemy_soldier", Vector2i(16, 8), true, 3, 1],            # (test) on a rock: stays when everything round it is flooded
	["enemy_soldier", Vector2i(8, 2), true, 4, 1], ["enemy_soldier", Vector2i(17, 3), true, 4, 1], ["enemy_soldier", Vector2i(13, 3), true, 3, 1], ["enemy_armor", Vector2i(14, 4), true, 2, 1],
	["enemy_soldier", Vector2i(20, 7), true, 3, 1], ["enemy_armor", Vector2i(20, 9), true, 2, 1], ["enemy_soldier", Vector2i(22, 7), true, 3, 1], ["enemy_armor", Vector2i(23, 9), true, 2, 1],
	["enemy_boss", Vector2i(24, 6), true, 2, 1], ["enemy_soldier", Vector2i(24, 4), true, 3, 1], ["enemy_armor", Vector2i(25, 8), true, 2, 1], ["enemy_soldier", Vector2i(23, 13), true, 3, 1],
	["enemy_soldier", Vector2i(27, 4), true, 3, 1],            # (test) behind the shrine: silhouette and see-through
]
## Whose reach the tile view shows: sandbar, mudflat, bridge, shore, terrace.
const SHOWN: Array[int] = [0, 4, 6, 10, 13]

var picture: Picture
var stage: Stage
var mirror: Mirror
var eye: Eye
var board: Board
var marks: Marks
var panel: Desk
var units: Array[Unit] = []
var hour_id: String = "morning"
var tiles_on: bool = false
var low: bool = false
var tide_phase: String = "still"     ## still, warn, rising, falling
var tide_step: int = 0               ## place in ROUND

var _hud: CanvasLayer
var _clock: Tween
var _sea_tween: Tween
var _timer: float = 0.0
var _beats: int = 0
var _again: bool = false             ## one press while the sea moves is kept for afterwards
var _fingers: Dictionary = {}
var _spread: float = 0.0
var _peek: Dictionary = {}
var _exiles: Dictionary = {}         ## unit index -> true, while it stands away from home
var _fps_timer: float = 0.0
var _fps: int = 0


func _ready() -> void:
	Look.open()
	mirror = Mirror.new()
	mirror.setup()
	picture = Picture.new()
	picture.name = "Picture"
	add_child(picture)
	picture.setup(mirror)
	stage = Stage.new()
	stage.name = "Stage"
	picture.world.add_child(stage)
	stage.build(mirror)
	stage.take_slots($TripoSlots)
	eye = Eye.new()
	eye.name = "Eye"
	picture.world.add_child(eye)
	eye.moved.connect(_follow)
	board = Board.new(Look.map)
	marks = Marks.new()
	marks.name = "Marks"
	picture.world.add_child(marks)
	marks.setup(board, stage)
	for c: Array in CAST:
		var u: Unit = Unit.new()
		picture.world.add_child(u)
		u.setup(c[0], c[2])
		mirror.add_child(u.twin)
		u.home = c[1]
		u.tile = c[1]
		u.walk_points = c[3]
		u.reach_tiles = c[4]
		u.position = stage.stand(u.tile)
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


func _exit_tree() -> void:
	Look.close()


func _mirror_size() -> Vector2i:
	var div: int = 3 if Picture.is_mobile() else 2
	return (picture.world.size / div).max(Vector2i(8, 8))


func _fit() -> void:
	picture.fit(get_window().size)
	mirror.size = _mirror_size()
	eye.aspect = float(get_window().size.x) / float(get_window().size.y)
	eye.refresh()


func _follow() -> void:
	mirror.follow(eye.camera, stage.level)
	stage.follow(eye.reach(eye.ppm))


# --- commands: every key and every button ends here ---------------------------------------------------------------------------

func command(id: String) -> void:
	match id:
		"wide", "normal", "close":
			view(id)
		"morning", "noon", "evening":
			set_hour(id)
		"tide":
			next_tide()
		"tiles":
			tiles_on = not tiles_on
			_repaint()
		"light":
			low = not low
			stage.set_low(low)
			picture.set_low(low)
			mirror.size = _mirror_size()


func view(id: String, instant: bool = false) -> void:
	eye.smoothing = 5.0
	var at: Vector3 = VIEWS[id][0]
	if not instant and id != "wide" and eye.goal_ppm() > 70.0:
		at = Vector3(eye.goal_at().x, at.y, eye.goal_at().z)       # between the two near views the place stays the same
	eye.look(at, VIEWS[id][1], instant)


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


# --- the tide -----------------------------------------------------------------------------------------------------------------

## 干潮 -> 中潮 -> 満潮 -> 中潮 -> 干潮. The board is always the stricter one of the two while the sea moves: tiles close before the
## water comes and open only after it has gone. Before a rise the drum is beaten and the wave lines grow loud.
func next_tide() -> void:
	if tide_phase != "still":
		_again = true
		return
	if ROUND[(tide_step + 1) % 4] > board.tide:
		tide_phase = "warn"
		_timer = WARN_SECONDS
		_beats = 0
		_repaint()
	else:
		tide_phase = "falling"
		_move_sea(FALL_SECONDS)


func _run_tide(delta: float) -> void:
	if tide_phase != "warn":
		return
	_timer -= delta
	var due: int = int((WARN_SECONDS - _timer) / 0.55)
	if due > _beats and _beats < 3:
		_beats += 1
		stage.beat()
	if _timer <= 0.0:
		tide_phase = "rising"
		board.tide = ROUND[(tide_step + 1) % 4]
		_sweep()
		_repaint()
		_move_sea(RISE_SECONDS)


func _move_sea(seconds: float) -> void:
	_sea_tween = create_tween()
	_sea_tween.tween_method(stage.set_level, stage.level, stage.levels[ROUND[(tide_step + 1) % 4]], seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sea_tween.finished.connect(_settle)


func _settle() -> void:
	tide_step = (tide_step + 1) % 4
	board.tide = ROUND[tide_step]
	tide_phase = "still"
	_bring_home()
	_repaint()
	if _again:
		_again = false
		next_tide()


## The rule of the tide: whoever stands on a tile when it sinks drifts to the nearest safe place and loses 15 % of the maximum HP.
func _sweep() -> void:
	var swept: Array[Vector2i] = []
	var taken: Dictionary = {}
	var who: Dictionary = {}
	for i: int in range(units.size()):
		if board.passable(units[i].tile):
			taken[units[i].tile] = true
		else:
			swept.append(units[i].tile)
			who[units[i].tile] = i
	var to: Dictionary = board.havens(swept, taken)
	for from: Vector2i in to:
		var i: int = who[from]
		units[i].tile = to[from]
		_exiles[i] = true
		_loss(units[i])
		units[i].drift(stage.stand(to[from]), DRIFT_SECONDS, func() -> float: return stage.level)


## In this test everybody walks back as soon as the own tile is dry again, so that the tide can be tried over and over.
func _bring_home() -> void:
	for i: int in _exiles.keys():
		if board.passable(units[i].home):
			_exiles.erase(i)
			units[i].tile = units[i].home
			units[i].go(stage.stand(units[i].home), 1.1)


## The tiles that sink with the next change of the tide (empty while the next change is an ebb).
func sinking() -> Dictionary:
	var out: Dictionary = {}
	var next: int = ROUND[(tide_step + 1) % 4]
	if tide_phase in ["rising", "falling"] or next <= board.tide:
		return out
	for y: int in range(board.size.y):
		for x: int in range(board.size.x):
			var t: Vector2i = Vector2i(x, y)
			if board.passable(t) and board.sinks_at(t) <= next:
				out[t] = true
	return out


func _loss(u: Unit) -> void:
	u.flash(Color(0.55, 0.85, 1.0))
	var l: Label = Label.new()
	l.text = "HP −%d%%" % LOSS_PERCENT
	l.add_theme_font_override("font", load(Look.HOME + "res/font_text.res"))
	l.add_theme_font_size_override("font_size", 40)
	l.add_theme_color_override("font_color", Color("#dff4ff"))
	l.add_theme_color_override("font_outline_color", Color("#0b2740"))
	l.add_theme_constant_override("outline_size", 12)
	_hud.add_child(l)
	var from: Vector2 = _on_canvas(u.position + Vector3(0.0, 1.15, 0.0)) - Vector2(74.0, 30.0)
	l.position = from
	var tw: Tween = create_tween()
	tw.tween_property(l, "position", from - Vector2(0.0, 70.0), 1.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.4).set_delay(1.0)
	tw.tween_callback(l.queue_free)


func _on_canvas(p: Vector3) -> Vector2:
	var px: Vector2 = picture.from_world_px(eye.camera.unproject_position(p))
	return px * panel.size.x / float(get_window().size.x)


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
		for y: int in range(board.size.y):
			for x: int in range(board.size.x):
				if board.passable(Vector2i(x, y), "infantry", 0) and not board.passable(Vector2i(x, y)):
					kinds[Vector2i(x, y)] = Marks.CLOSED
	marks.paint(kinds, steps, sinking(), tide_phase == "warn")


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
	_run_tide(delta)
	mirror.follow(eye.camera, stage.level)
	var push: Vector2 = Vector2(float(Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W)))
	if push != Vector2.ZERO:
		eye.smoothing = 10.0
		eye.push(push.normalized() * delta * 620.0 / eye.ppm)
	_see_through(delta)
	_fps_timer -= delta
	if _fps_timer <= 0.0:
		_fps_timer = 0.5
		_fps = int(Engine.get_frames_per_second())
	_tell()


func _tell() -> void:
	var here: String = Board.TIDES[board.tide]
	var next: int = ROUND[(tide_step + 1) % 4]
	var note: String = "次は%s（%s）" % [Board.TIDES[next], "満ちる" if next > board.tide else "引く"]
	match tide_phase:
		"warn":
			note = "太鼓の予告・まもなく満ちる"
		"rising":
			note = "満ちています"
		"falling":
			note = "引いています"
	if _again:
		note += "・続けて次へ"
	var near: String = "wide" if eye.goal_ppm() < 67.0 else ("normal" if eye.goal_ppm() < 140.0 else "close")
	var state: Dictionary = {}
	for id: String in ["wide", "normal", "close"]:
		state[id] = {"on": near == id and absf(eye.goal_ppm() - float(VIEWS[id][1])) < 0.5}
	for id: String in ["morning", "noon", "evening"]:
		state[id] = {"on": hour_id == id}
	state["tide"] = {"on": board.tide > 0, "name": "潮：" + here, "note": note, "busy": tide_phase != "still"}
	state["tiles"] = {"on": tiles_on, "note": "青：移動　赤：攻撃" if tiles_on else "切"}
	state["light"] = {"on": low, "note": "入" if low else "切"}
	var open: String = {0: "砂州と干潟を渡れる", 1: "砂州だけ渡れる", 2: "北の反橋だけ渡れる"}[board.tide]
	panel.gauge = (stage.level - stage.levels[0]) / (stage.levels[2] - stage.levels[0])
	var perf_line: String = "%d FPS　／　1m＝%dドット　／　1段＝%.1fm・3段" % [_fps, roundi(eye.ppm * float(get_window().size.y) / 1080.0), board.step]
	if Picture.is_mobile():
		perf_line = "%d FPS　／　3D %d×%d　／　3段" % [_fps, picture.world.size.x, picture.world.size.y]
	panel.update(state, PackedStringArray(["%s　／　%s・%s" % [HOUR_NAMES[hour_id], here, open], perf_line]))


## Crowns of trees in front of a figure open in a circle around it (at most six at once, the ones nearest to the middle).
func _see_through(delta: float) -> void:
	var spots: PackedVector4Array = PackedVector4Array()
	var back: Vector3 = eye.camera.global_basis.z
	var found: Array = []
	for u: Unit in units:
		var chest: Vector3 = u.position + Vector3(0.0, 0.55, 0.0)
		var on: bool = stage.covered(chest, back)
		_peek[u] = clampf(float(_peek.get(u, 0.0)) + (delta if on else -delta) * 4.0, 0.0, 1.0)
		if _peek[u] > 0.0:
			found.append([Vector2(chest.x - eye.at.x, chest.z - eye.at.z).length(), chest, _peek[u]])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for f: Array in found.slice(0, 6):
		spots.append(Vector4(f[1].x, f[1].y, f[1].z, 0.95 * float(f[2])))
	stage.set_peek(spots)
