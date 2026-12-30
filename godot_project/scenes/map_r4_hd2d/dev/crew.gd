extends Node
## Test player, stopwatch and camera. Created only by command-line options (after "--"):
##   --run=route_a | route_b | field | fall | picking | windows | tools      real mouse events; with --mobile-test real touch events (run with --fixed-fps 15)
##   --bench                                        frame times (run with --disable-vsync)
##   --shots=<dir> [--only=a,b]                     stills
##   with any of them: --size=1920x1080  --mobile-test  --low  --lines=900  --album=<dir>
## The two routes follow the garrison plan of tests/test_map_r4.gd; every order is given on the 3D board and with the keys on
## the screen, never by calling the rules. A second battle without a picture gets the same orders and must agree after each. The player's settings and suspended battle are never read or written.

const Battle := preload("res://scripts/core/battle.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Actor := preload("res://scenes/map_r4_hd2d/field/play/actor.gd")
const Options := preload("res://scenes/map_r4_hd2d/kit/options.gd")
const Tap := preload("res://scenes/map_r4_hd2d/kit/tap.gd")
const Eye := preload("res://scenes/map_r4_hd2d/field/world/eye.gd")
const Omens := preload("res://scenes/map_r4_hd2d/field/play/omens.gd")
const DATA: String = "res://data/units_map_r4.json"
const WEST: Vector2i = Vector2i(5, 7)
const EAST: Vector2i = Vector2i(15, 7)
const LEVER: Vector2i = Vector2i(6, 7)
const CHANGES: Array[Vector2i] = [Vector2i(5, 4), Vector2i(6, 4), Vector2i(9, 10), Vector2i(10, 10)]
const NONE: Vector2i = Vector2i(-1, -1)
const SPOTS: Array[Vector2] = [Vector2(0.5, 0.5), Vector2(0.5, 0.8), Vector2(0.8, 0.5), Vector2(0.2, 0.5), Vector2(0.8, 0.85), Vector2(0.2, 0.85), Vector2(0.5, 0.2), Vector2(0.85, 0.2), Vector2(0.15, 0.2), Vector2(0.35, 0.65), Vector2(0.65, 0.35)]


class ErrorLog extends Logger:
	var errors: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _traces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			errors.append("%s:%d %s %s" % [file, line, code, rationale])


var app: Node
var ui: Control
var scene: Node3D
var args: Dictionary = {}
var log_errors: ErrorLog = ErrorLog.new()
var passed: int = 0
var failed: int = 0
var by_mouse: int = 0
var by_touch: int = 0
var by_key: int = 0
var asked_tiles: int = 0
var wrong_tiles: int = 0
var finger: bool = false
var views_used: Dictionary = {}
var twin: Battle                         ## the same battle without a picture
var orders: int = 0
var marks_checked: int = 0
var water_checked: int = 0
var strangers: int = 0                   ## events of the real mouse and keyboard, which are kept out of the trial
var _mine: bool = false
var _events: Array = []
var _over: bool = false


static func wanted() -> Dictionary:
	var found: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			found[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
	return found if found.has("run") or found.has("bench") or found.has("shots") else {}


func _ready() -> void:
	args = wanted()
	finger = args.has("mobile-test")
	OS.add_logger(log_errors)
	if args.has("size"):                        # a title bar would steal a few lines from the picture
		var s: PackedStringArray = str(args["size"]).split("x")
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_size(Vector2i(int(s[0]), int(s[1])))
		DisplayServer.window_set_position(Vector2i.ZERO)
	# Whoever works at this computer meanwhile keeps the mouse and the keyboard, and the trial gets only its own events.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, true)
	_go.call_deferred()


func _input(event: InputEvent) -> void:
	if not _mine:
		if not event is InputEventMouseMotion:
			strangers += 1
		get_viewport().set_input_as_handled()


## A script error would leave the check waiting for ever.
func _process(_delta: float) -> void:
	if not log_errors.errors.is_empty() and not _over:
		_over = true
		print("[ERROR] ", "\n[ERROR] ".join(log_errors.errors.slice(0, 6)))
		await get_tree().create_timer(1.0).timeout
		get_tree().quit(1)


func _go() -> void:
	while not app.loaded or app._fade_k > 0.0 or not app.Cast.ready():
		await get_tree().process_frame
	app.move_child(self, -1)                    # the last child hears of an event first
	ui = app.battle
	scene = ui.scene
	scene.turned.connect(func(events: Array) -> void: _events.append_array(events.duplicate(true)))
	if args.has("bench"):
		await _bench()
	elif args.has("shots"):
		await _shots()
	else:
		await _still()
		match args["run"]:
			"picking": await _picking()
			"windows": await _windows()
			"tools": await _tools()
			"field": await _water_play()
			"fall": await _give_up_a_place()
			_: await _route(args["run"] == "route_b")
		_done()
	for n: Node in app.get_children():            # a sound cut off by the end of the program is reported as a leak
		if n.name == "Sound":
			n.queue_free()
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 900:
		await get_tree().process_frame
	get_tree().quit(0 if failed == 0 and log_errors.errors.is_empty() else 1)


## The trial battle's slot goes with the trial.
func _exit_tree() -> void:
	if ui != null and ui.slot != "" and FileAccess.file_exists(ui.slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ui.slot))


func _ok(good: bool, what: String) -> bool:
	if good:
		passed += 1
	else:
		failed += 1
		print("  FAIL  ", what)
	return good


func _done() -> void:
	_ok(log_errors.errors.is_empty(), "script or shader errors")
	print("[CHECK] %s at %s, world %s, MSAA %d, touch %s: %d passed, %d failed, errors %d; tiles asked %d, wrong %d; pointer events: mouse %d, touch %d, keys %d, kept out %d; views %s" % [args["run"], DisplayServer.window_get_size(), scene.viewport.size,
		scene.viewport.msaa_3d, finger, passed, failed, log_errors.errors.size(), asked_tiles, wrong_tiles, by_mouse, by_touch, by_key, strangers, views_used.keys()])


# --- Real pointers ------------------------------------------------------------------------------------------

func _frames(n: int) -> void:
	for i: int in range(n):
		await get_tree().process_frame


func _sit(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _send(e: InputEvent) -> void:
	Input.flush_buffered_events()
	_mine = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	_mine = false


func _window(canvas: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * canvas


func _click(canvas: Vector2, down: bool) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = _window(canvas)
	e.global_position = e.position
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	_send(e)


func _motion(canvas: Vector2, by: Vector2, held: bool) -> void:
	var e: InputEventMouseMotion = InputEventMouseMotion.new()
	e.position = _window(canvas)
	e.global_position = e.position
	e.relative = get_tree().root.get_final_transform().basis_xform(by)
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	_send(e)


func _touch(canvas: Vector2, down: bool, index: int = 0) -> void:
	var e: InputEventScreenTouch = InputEventScreenTouch.new()
	e.index = index
	e.pressed = down
	e.position = _window(canvas)
	_send(e)


func _slide(canvas: Vector2, by: Vector2, index: int = 0) -> void:
	var e: InputEventScreenDrag = InputEventScreenDrag.new()
	e.index = index
	e.position = _window(canvas)
	e.relative = get_tree().root.get_final_transform().basis_xform(by)
	_send(e)


func _press(canvas: Vector2) -> void:
	if finger:
		_touch(canvas, true)
		_touch(canvas, false)
		by_touch += 1
	else:
		_motion(canvas, Vector2.ZERO, false)
		_click(canvas, true)
		_click(canvas, false)
		by_mouse += 1
	await _frames(2)


func _drag(from: Vector2, by: Vector2) -> void:
	if finger:
		_touch(from, true)
	else:
		_motion(from, Vector2.ZERO, false)
		_click(from, true)
	for i: int in range(6):
		if finger:
			_slide(from + by * float(i + 1) / 6.0, by / 6.0)
		else:
			_motion(from + by * float(i + 1) / 6.0, by / 6.0, true)
		await _frames(1)
	if finger:
		_touch(from + by, false)
		by_touch += 1
	else:
		_click(from + by, false)
		by_mouse += 1
	await _frames(2)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		_send(e)
	by_key += 1
	await _frames(2)


func _until(test: Callable, seconds: float) -> bool:
	var t: float = 0.0
	while not test.call() and t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()
	return test.call()


## Presses a key on the screen.
func _hit(c: Control, what: String) -> bool:
	await _until(func() -> bool: return is_instance_valid(c) and c.is_visible_in_tree() and not (c is Tap and c.disabled), 5.0)
	if not _ok(is_instance_valid(c) and c.is_visible_in_tree(), "key %s is offered" % what):
		return false
	await _press(c.get_global_rect().get_center())
	return true


func _dialog(key: String) -> bool:
	var b: Control = ui._shield.get_node_or_null("Key_" + key)
	if not _ok(b != null, "dialog key %s" % key):
		return false
	return await _hit(b, key)


func _picture(name_: String) -> void:
	if args.has("album"):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args["album"], name_])


func _still(limit: float = 240.0) -> void:
	var t: float = 0.0
	while t < limit and scene.game.state.result == "" and (ui.busy() or scene.director.busy()):
		await get_tree().process_frame
		t += get_process_delta_time()
	_ok(t < limit, "the staging comes to an end")
	await _frames(3)
	if scene.game.state.result == "" and ui.busy():       # the title of the next phase has just begun
		await _still(limit - t)


# --- An independent idea of what is visible ------------------------------------------------------------------

## Level of what is seen on a tile. Houses are left out: a tap on a wall means the tile behind it.
func _level(x: float, z: float) -> float:
	var t: Vector2i = Vector2i(floori(x), floori(z))
	if not scene.ground.channel(t):
		return 0.0
	return -0.17 if scene.ground.symbol(t) == "d" else -0.10


func _on_tile(t: Vector2i, uv: Vector2) -> Vector3:
	var x: float = float(t.x) + uv.x
	var z: float = float(t.y) + uv.y
	return Vector3(x, _level(x, z), z)


## Walks from the point towards the camera in small steps: does any bank stand in between?
func _seen(p: Vector3, slack: float = 0.012) -> bool:
	var back: Vector3 = (scene.stage.eye.camera.global_position - p).normalized()
	var s: float = 0.08
	while s < 14.0:
		var q: Vector3 = p + back * s
		if q.y > 0.05:
			return true
		if _level(q.x, q.z) > q.y + slack:
			return false
		s += 0.010
	return true


func _gather(n: Node, out: Array) -> void:
	for c: Node in n.get_children():
		if c is Tap and (c as Control).is_visible_in_tree():
			out.append(c)
		_gather(c, out)


func _free_spot(canvas: Vector2) -> bool:
	if not Rect2(Vector2(4, 4), ui.size - Vector2(8, 8)).has_point(canvas) or ui.covered(canvas):
		return false
	var all: Array = []
	_gather(ui, all)
	_gather(app.get_node("System"), all)
	return not all.any(func(c: Control) -> bool: return c.get_global_rect().has_point(canvas))


## Brings a place into the free middle of the picture with real drags.
func _bring(p: Vector3) -> void:
	for i: int in range(9):
		var c: Vector2 = scene.marks.spot(p)
		var room: Rect2 = Rect2(ui.size * Vector2(0.18, 0.24), ui.size * Vector2(0.54, 0.34))
		if room.has_point(c) and _free_spot(c):
			return
		await _drag(ui.size * Vector2(0.47, 0.42) - (room.get_center() - c).limit_length(420.0) * 0.5, (room.get_center() - c).limit_length(420.0))
		await _frames(5)


func _spot_on(t: Vector2i) -> Vector2:
	for uv: Vector2 in SPOTS:
		var p: Vector3 = _on_tile(t, uv)
		var c: Vector2 = scene.marks.spot(p)
		if _free_spot(c) and _seen(p) and scene.resolve(c) == t:
			return c
	var who: RefCounted = scene.game.state.unit_at(t)
	if who != null:
		var c: Vector2 = scene.marks.spot((scene.actors[who.id] as Actor).chest())
		if _free_spot(c) and scene.resolve(c) == t:
			return c
	return Vector2(-1, -1)


func _tap_tile(t: Vector2i) -> bool:
	await _until(func() -> bool: return scene.stage.eye.settled(), 2.0)
	await _bring(scene.ground.stand(t))
	await _frames(3)
	var c: Vector2 = _spot_on(t)
	if c.x < 0.0:                                 # hidden from here: look from above, as anybody would
		await _hit(ui.view_key, "view")
		await _until(func() -> bool: return scene.stage.eye.settled() and absf(scene.stage.eye.pitch - scene.stage.eye.tilt) < 0.1, 3.0)
		await _bring(scene.ground.stand(t))
		c = _spot_on(t)
	if not _ok(c.x >= 0.0, "tile %s can be tapped" % t):
		return false
	asked_tiles += 1
	views_used[scene.view_name()] = true
	await _press(c)
	return true


# --- The two routes ------------------------------------------------------------------------------------------

func _route(dry: bool) -> void:
	var game: Battle = scene.game
	twin = Battle.new(DATA)
	await _look_round()
	for t: int in range(1, 9):
		if not _ok(game.state.turn == t and game.state.phase == "player" and game.state.result == "", "turn %d begins (%d)" % [t, game.state.turn]):
			return
		_board_agrees("turn %d" % t)
		await _hit(ui.view_key, "view")             # every turn from another angle
		await _until(func() -> bool: return absf(scene.stage.eye.pitch - scene.stage.eye.tilt) < 0.1, 3.0)
		_ok(ui.turns_left() == 9 - t, "%d turns are left to hold" % ui.turns_left())
		if t in [2, 4]:
			await _picture("%s_turn%d" % ["B" if dry else "A", t])
		if not dry and t == 1:
			await _pull_lever("hero", true)
		for side: String in ["w", "e"]:
			var base: Vector2i = WEST if side == "w" else EAST
			var inward: Vector2i = Vector2i.RIGHT if side == "w" else Vector2i.LEFT
			await _defend(side + "shield", base, 0)
			await _defend(side + "bow", base + inward, 3)
			await _defend(side + "mage", base + inward, 3)
			await _defend(side + "heal", base + inward * (4 if t == 7 else 2), 2)
		await _defend("hero", WEST, 3)
		var post: Vector2i = EAST
		if dry and t in [3, 5]:
			post = Vector2i(10, 7)
		elif dry and t == 4:
			post = WEST
		await _defend("rider", post, 2)
		if failed > 8:
			return
		await _end_turn(t)
		twin.end_turn()
		while twin.enemy_step():
			pass
		_ok(twin.state.snapshot() == game.state.snapshot(), "turn %d: the twin battle agrees after the enemy's turn" % t)
	var kinds: Dictionary = {}
	for e: Dictionary in _events:
		kinds[e["kind"]] = int(kinds.get(e["kind"], 0)) + 1
	_ok(game.state.result == "victory" and game.state.turn == 8, "victory in turn 8 (%s, %d)" % [game.state.result, game.state.turn])
	_ok(game.state.living("player").size() == 10, "all ten live")
	_ok(int(kinds.get("reinforcement", 0)) == 12 and game.state.captured == "", "twelve arrivals, both places held")
	_ok(game.rewinds == 3 and game.state.diverted != dry, "no turn back in time was needed")
	_ok(await _until(func() -> bool: return ui.dialog == "result" and ui._result_t > 2.0, 30.0), "the victory is shown")
	await _picture("victory")
	print("[ROUTE] %s turn %d result %s allies %d arrivals %d rewinds %d orders %d; marks compared %d, water tiles compared %d" % ["B" if dry else "A", game.state.turn, game.state.result, game.state.living("player").size(), kinds.get("reinforcement", 0), game.rewinds, orders, marks_checked, water_checked])


## The plan of the garrison, word for word as in the test of the rules; only the order itself is given by hand.
func _defend(id: String, anchor: Vector2i, radius: int) -> void:
	var game: Battle = scene.game
	var s: RefCounted = game.state
	var actor: Unit = s.units[id]
	if not s.ready(actor) or s.result != "":
		return
	var best: Dictionary = {}
	var score: int = -9999
	var options: Array = Battle.Actions.options(actor)
	var danger: Dictionary = game.danger_zone()
	for pos: Vector2i in s.destinations(actor):
		var dist: int = Battle.Grid.distance(anchor, pos)
		if dist > radius:
			continue
		var penalty: int = 2 * dist + 10 * danger.get(pos, []).size()
		if -penalty > score:
			best = {"to": pos, "target": NONE, "slot": -1, "art": ""}
			score = -penalty
		for other: Unit in s.units.values():
			if not other.alive() or Battle.Grid.distance(pos, other.pos) > 3:
				continue
			for option: Dictionary in options:
				var plan: Dictionary = Battle.Actions.forecast_from(s, actor, pos, other.pos, option.slot, option.art)
				if plan.is_empty():
					continue
				var value: int = 0
				if plan.kind == "heal":
					value = int(plan.amount) * 2
				if plan.kind == "attack":
					value = 2 * (other.hp - int(plan.target_hp)) + 50 * int(plan.target_hp == 0) - (actor.hp - int(plan.hp))
				if value - penalty > score:
					best = plan
					score = value - penalty
	if best.is_empty():
		return
	orders += 1
	var o: Dictionary = {"unit": id, "to": best.to, "target": best.target, "slot": best.slot, "art": best.art}
	if await _obey(o, orders):
		_ok(twin.act(id, o["to"], o["target"], o["slot"], o["art"]) and twin.state.snapshot() == game.state.snapshot(), "order %d: the twin battle agrees" % orders)


func _end_turn(t: int) -> void:
	var game: Battle = scene.game
	if game.state.phase == "player" and game.state.turn == t and not ui.all_done():
		if scene.selection.unit != null:
			await _hit(ui.cancel, "back")
		await _hit(ui.finish, "finish")
		await _dialog("accept")
	_ok(await _until(func() -> bool: return game.state.phase == "enemy" or game.state.turn > t or game.state.result != "", 8.0), "turn %d ends" % t)
	await _still()


## 分水 by hand: choose, see the four tiles beforehand, press, read the sheet, confirm.
func _pull_lever(id: String, shoot: bool) -> void:
	var game: Battle = scene.game
	_ok(not ui.divert.visible, "nobody is chosen: no lever key")
	await _tap_tile(game.state.units[id].pos)
	_ok(ui.divert.visible and scene.omens.marks().filter(func(m: Dictionary) -> bool: return m["faint"]).size() == 4, "the lever key and the four tiles beforehand")
	if shoot:
		await _sit(0.6)
		await _picture("lever_preview")
	await _hit(ui.divert, "divert")
	_ok(ui.dialog == "divert", "the sheet of the lever opens")
	_cross(ui._shield.get_node("Key_dialog_close"), ui.dialog_box())
	await _picture("lever_sheet")
	await _dialog("accept")
	await _still()
	_ok(game.state.diverted and game.state.units[id].acted and game.state.units[id].pos == LEVER, "the lever is turned")
	_ok(game.state.warnings.any(func(w: Dictionary) -> bool: return w["type"] == "water" and w["area"].size() == 4), "four tiles are announced")
	if twin != null:
		_ok(twin.divert(id) and twin.state.snapshot() == game.state.snapshot(), "the twin battle agrees on the lever")
	_board_agrees("after the lever")
	await _picture("lever_after")


## Picture and rules side by side: every tile of water, every mark, every word, every figure.
func _board_agrees(when: String) -> void:
	var st: RefCounted = scene.game.state
	for t: Vector2i in st.grid.cells:
		if not scene.ground.channel(t) and scene.ground.symbol(t) != "b" or t == Vector2i(10, 7):
			continue
		var depth: String = str(st.grid.tile(t).get("depth", ""))
		var now: Vector3 = scene.stage.shown(t)
		var want: String = "dry" if now.x < 0.02 else ("deep" if now.y > 0.98 and now.x > 0.98 else "shallow")
		if scene.ground.symbol(t) == "b":
			continue
		water_checked += 1
		_ok(want == depth and (now.z > 0.98) == (depth != "dry"), "%s: water at %s is %s, shown %s %s" % [when, t, depth, want, now])
	var due: Dictionary = {}
	for w: Dictionary in st.warnings:
		if w["type"] == "water":
			for c: Dictionary in w["changes"]:
				due[[Vector2i(int(c["x"]), int(c["y"])), Omens.DRAIN if c["tile"] == "d" else Omens.FLOOD]] = int(w["due"])
		else:
			for t: Vector2i in w["area"]:
				due[[t, Omens.WAVE]] = int(w["due"])
	var laid: Dictionary = {}
	for m: Dictionary in scene.omens.marks():
		if not m["faint"]:
			laid[[m["tile"], m["kind"]]] = int(m["due"])
	marks_checked += due.size()
	_ok(due == laid, "%s: marks %s, rules %s" % [when, laid, due])
	_ok(scene.omens.turn == st.turn, "%s: the marks count from turn %d" % [when, st.turn])
	_ok(_figures_stand(), "%s: figures and rules agree" % when)


## Before the first order: danger zone, sheet, settings, views, windows. Each is opened and put away by hand.
func _look_round() -> void:
	await _hit(ui.danger, "danger")
	_ok(not scene.selection.danger.is_empty(), "the enemies' reach is shown")
	await _picture("danger")
	await _hit(ui.danger, "danger")
	_ok(scene.selection.danger.is_empty(), "and hidden again")
	await _tap_tile(scene.game.state.units["nw"].pos)
	_ok(scene.selection.unit != null and scene.selection.unit.id == "nw", "an enemy can be looked at")
	await _hit(ui.detail, "detail")
	_ok(ui.dossier.visible, "the sheet opens")
	for t: Vector2i in scene.game.state.grid.cells:
		var tile: Dictionary = scene.game.state.grid.tile(t)
		if ui.terrain_name(tile.terrain).to_utf8_buffer()[0] < 128:
			_ok(false, "no Japanese name for %s" % tile.terrain)
	await _picture("sheet")
	_cross(ui.dossier.close_key, ui.dossier.box())
	await _hit(ui.dossier.close_key, "close")
	_ok(not ui.dossier.visible, "its cross closes it")
	await _hit(ui.cancel, "back")
	await _hit(app.settings.gear, "gear")
	_ok(app.settings.opened, "the settings open")
	var full: Vector2i = scene.viewport.size
	await _hit(app.settings.keys["low/true"], "light mode")
	await _frames(3)
	_ok(scene.viewport.size.y == 720 and scene.viewport.msaa_3d == Viewport.MSAA_DISABLED, "light mode draws 720 lines, not %s" % scene.viewport.size)
	await _hit(app.settings.keys["low/false"], "full mode")
	await _frames(3)
	_ok(scene.viewport.size == full, "and the full picture comes back: %s" % scene.viewport.size)
	_cross(app.settings.close_key, app.settings.box())
	await _hit(app.settings.close_key, "close")
	_ok(not app.settings.opened, "their cross closes them")
	for i: int in range(3):
		await _hit(ui.view_key, "view")
		await _until(func() -> bool: return absf(scene.stage.eye.pitch - scene.stage.eye.tilt) < 0.1, 3.0)
		views_used[scene.view_name()] = true
	_ok(views_used.size() == 3 and scene.stage.eye.view == 0, "three views and back")


## The one closing key: upper right corner, at least 48 dp (112 units of the 1080-line canvas stand for 48 dp and more).
func _cross(key: Control, sheet: Rect2) -> void:
	var r: Rect2 = key.get_global_rect()
	_ok(r.size.x >= 112.0 and r.size.y >= 112.0 and r.end.x > sheet.end.x - 24.0 and r.position.y < sheet.position.y + 24.0, "the cross stands in the upper right corner: %s in %s" % [r, sheet])


func _look_at(t: Vector2i) -> void:
	await _bring(scene.ground.stand(t))
	await _sit(0.7)


## One order by hand: the unit, the square, the target, the weapon, the key.
func _obey(o: Dictionary, n: int) -> bool:
	var sel: RefCounted = scene.selection
	var game: Battle = scene.game
	var unit: Unit = game.state.units[o["unit"]]
	if sel.unit != null:
		await _hit(ui.cancel, "back")
	if not await _tap_tile(unit.pos):
		return false
	if sel.unit != unit:
		wrong_tiles += 1
		return _ok(false, "order %d: %s is chosen, not %s" % [n, o["unit"], sel.unit])
	if not await _tap_tile(o["to"]):
		return false
	if sel.pending.get("to", NONE) != o["to"]:
		wrong_tiles += 1
		return _ok(false, "order %d: %s is proposed, not %s" % [n, o["to"], sel.pending.get("to", NONE)])
	if o["target"] == NONE:
		await _hit(ui.finish, "wait")
	else:
		if not await _tap_tile(o["target"]):
			return false
		if sel.pending.get("target", NONE) != o["target"] or sel.pending.get("to", NONE) != o["to"]:
			wrong_tiles += 1
			return _ok(false, "order %d: a forecast for %s, not %s (%s)" % [n, o["target"], sel.pending.get("target", NONE), sel.hint])
		if true:
			_ok(ui.forecast.visible and not ui.forecast.model.is_empty(), "order %d: the forecast is shown" % n)
			for i: int in range(10):               # the arrows leaf through weapons and arts
				if sel.slot == int(o["slot"]) and sel.art == str(o["art"]):
					break
				await _hit(ui.forecast.newer, "next weapon")
			var plan: Dictionary = sel.pending.duplicate(true)
			if not _ok(plan.get("slot", -1) == o["slot"] and plan.get("art", "?") == o["art"] and plan["target"] == o["target"] and plan["to"] == o["to"], "order %d: the forecast is for %s, not %s" % [n, o, plan]):
				return false
			if n in [14, 31, 47]:
				await _sit(0.6)
				await _picture("forecast_%02d" % n)
			var seen: int = _events.size()
			await _hit(ui.forecast.go, "go")
			if plan["kind"] == "attack":
				for e: Dictionary in _events.slice(seen):
					if e["kind"] == "strike" and e["unit"] == o["unit"]:
						if e["hit"] and not e["critical"]:
							_ok(int(e["amount"]) == int(plan["attack"]["strikes"][0]), "order %d: forecast %d, dealt %d" % [n, plan["attack"]["strikes"][0], e["amount"]])
						break
	if not _ok(unit.acted or game.state.result != "" or game.state.phase == "enemy", "order %d is carried out" % n):
		return false
	var over: bool = game.state.result != ""
	if not over:
		await _until(func() -> bool: return not scene.director.busy(), 60.0)
		await _frames(2)
	_ok(over or _figures_stand(), "order %d: figures and rules agree" % n)
	return true


func _figures_stand() -> bool:
	for id: String in scene.actors:
		var a: Actor = scene.actors[id]
		var u: Unit = scene.game.state.units.get(id)
		if u == null:                              # still on the way
			if a.alive or a.visible:
				print("    ", id, " is seen before it has come")
				return false
			continue
		if a.alive != u.alive() or u.alive() and (a.tile != u.pos or a.position.distance_to(scene.ground.stand(u.pos)) > 0.02):
			print("    ", id, " ", a.tile, " ", u.pos, " ", a.position, " ", a.alive)
			return false
	return true


## The scroll of time, by hand: back to just before the order with this number.
func _wind_back(index: int, left: int) -> void:
	var game: Battle = scene.game
	await _hit(ui.rewind, "rewind")
	await _sit(0.4)
	_ok(ui.dialog == "rewind", "the scroll opens")
	var past: Control = ui.past
	await _until(func() -> bool: return past.settled(), 2.0)
	for i: int in range(12):                       # roll the list until the line is in sight
		if past.box(index).end.y <= past.size.y:
			break
		await _drag(past.global_position + past.size * Vector2(0.4, 0.8), Vector2(0.0, -past.size.y * 0.55))
		await _until(func() -> bool: return past.settled(), 2.0)
	await _press(past.global_position + past.box(index).get_center())
	_ok(ui.choice == index, "the moment is chosen (%d, %d)" % [ui.choice, index])
	await _picture("rewind_%d" % left)
	await _dialog("accept")
	await _still()
	_ok(game.rewinds == left, "%d turns back are left" % left)


## Left and entered again, as at the start of the program: from the file in the slot.
func _leave_and_return(when: String) -> void:
	var before: Dictionary = scene.game.state.snapshot()
	var told: Array = scene.game.history.duplicate(true)
	_ok(scene.keep(), "%s: the battle is written down" % when)
	scene._start(true)
	ui.carry_on()
	await _still()
	_ok(scene.game.state.snapshot() == before and scene.game.history == told, "%s: taken up again exactly" % when)
	_board_agrees(when + ", taken up again")


# --- Water, waves, time ---------------------------------------------------------------------------------------

## Somebody stands in the bed while the water comes, somebody blocks a marked tile, and time is turned back over both.
func _water_play() -> void:
	var game: Battle = scene.game
	var first: Dictionary = game.state.snapshot()
	_board_agrees("start")
	await _pull_lever("hero", false)
	var pending: Dictionary = game.state.snapshot()
	await _leave_and_return("after the lever")
	game = scene.game
	await _obey({"unit": "wshield", "to": CHANGES[0], "target": NONE, "slot": 0, "art": ""}, 1)
	await _obey({"unit": "rider", "to": Vector2i(9, 9), "target": NONE, "slot": 0, "art": ""}, 2)
	await _look_at(Vector2i(8, 7))
	await _picture("before_water")
	await _end_turn(1)
	_ok(game.state.turn == 2 and game.state.grid.tile(CHANGES[0]).depth == "shallow" and game.state.units["wshield"].alive(), "the occupied tile becomes a ford")
	_ok(game.state.grid.tile(CHANGES[1]).depth == "deep" and game.state.grid.tile(CHANGES[2]).depth == "dry", "the others change as announced")
	_board_agrees("after the water")
	await _look_at(Vector2i(7, 5))
	await _picture("after_water_north")
	await _look_at(Vector2i(9, 9))
	await _picture("after_water_south")
	var waves: Dictionary = game.state.snapshot()
	var index: int = game.history.size()
	var entry: Vector2i = Vector2i(9, 14)
	await _obey({"unit": "wmage", "to": WEST, "target": NONE, "slot": 0, "art": ""}, 3)
	await _obey({"unit": "eshield", "to": EAST, "target": NONE, "slot": 0, "art": ""}, 4)
	await _obey({"unit": "rider", "to": entry, "target": NONE, "slot": 0, "art": ""}, 5)
	await _end_turn(2)
	_ok(game.state.turn == 3 and not game.state.units.has("south1") and game.state.warnings.size() == 1 and int(game.state.warnings[0].due) == 4, "a blocked arrival is announced again")
	_board_agrees("a blocked arrival")
	await _look_at(entry)
	await _picture("blocked_arrival")
	await _leave_and_return("with a blocked arrival")
	game = scene.game
	await _obey({"unit": "rider", "to": Vector2i(9, 13), "target": NONE, "slot": 0, "art": ""}, 6)
	await _end_turn(3)
	_ok(game.state.turn == 4 and game.state.units.has("south1") and game.state.units["south1"].pos == entry, "it comes a turn later")
	_board_agrees("the late arrival")
	await _wind_back(index, 2)
	_ok(game.state.snapshot() == waves, "back over the arrivals: as it was")
	_board_agrees("back over the arrivals")
	await _picture("rewound_waves")
	await _wind_back(1, 1)
	_ok(game.state.snapshot() == pending, "back over the water: as it was")
	_board_agrees("back over the water")
	await _picture("rewound_water")
	await _leave_and_return("after a turn back")
	game = scene.game
	await _wind_back(0, 0)
	_ok(game.state.snapshot() == first and not game.state.diverted, "back before the lever")
	_board_agrees("before the lever")
	_ok(ui.rewind.disabled, "no fourth turn back")
	print("[FIELD] marks compared %d, water tiles compared %d, three turns back, three returns from the slot" % [marks_checked, water_checked])


## Everybody goes west: the depot falls. Then the scroll of time leads out of the defeat.
func _give_up_a_place() -> void:
	var game: Battle = scene.game
	for t: int in range(1, 3):
		for id: String in ["wshield", "wbow", "wheal", "wmage", "hero", "rider", "emage", "eheal", "ebow", "eshield"]:
			var u: Unit = game.state.units[id]
			if not game.state.ready(u):
				continue
			var closest: Vector2i = u.pos
			for p: Vector2i in game.state.destinations(u):
				if Battle.Grid.distance(p, WEST) < Battle.Grid.distance(closest, WEST):
					closest = p
			orders += 1
			await _obey({"unit": id, "to": closest, "target": NONE, "slot": 0, "art": ""}, orders)
		await _end_turn(t)
	_ok(game.state.result == "defeat" and game.state.captured == "depot" and game.state.turn == 2, "an undefended place is lost: %s %s" % [game.state.result, game.state.captured])
	_ok(await _until(func() -> bool: return ui.dialog == "result" and ui._result_t > 2.0, 30.0), "the defeat is shown")
	_ok(ui.defeat_word() == "下流倉庫を奪われた", "and its reason: " + ui.defeat_word())
	await _picture("capture_defeat")
	await _dialog("undo")
	await _sit(0.4)
	await _until(func() -> bool: return ui.past.settled(), 2.0)
	await _press(ui.past.global_position + ui.past.box(game.history.size() - 1).get_center())
	await _dialog("accept")
	await _sit(1.0)
	_ok(game.state.result == "" and game.state.captured == "" and scene.omens.captured == "", "time is turned back out of the defeat")
	_board_agrees("out of the defeat")
	print("[FALL] depot lost in turn 2, reason shown, turned back")


# --- Picking and windows ---------------------------------------------------------------------------------------

func _picking() -> void:
	scene.auto_suspend = false
	var wrong: int = 0
	var points: int = 0
	var events: int = 0
	var missed: int = 0
	var seen_tiles: Dictionary = {}
	for v: int in range(Eye.VIEWS.size()):
		if args.has("view") and int(args["view"]) != v:       # one view per run, so that they can run side by side
			continue
		scene.set_view(v, true)
		views_used[scene.view_name()] = true
		for place: Array in [[scene.HOME, 34.0], [Vector3(10.6, 0.4, 7.6), Eye.PPM.x], [Vector3(5.5, 0.4, 7.0), 46.0], [Vector3(15.5, 0.4, 7.0), 46.0], [Vector3(3.0, 0.4, 2.0), 40.0], [Vector3(18.0, 0.4, 2.0), 40.0], [Vector3(3.0, 0.4, 13.0), 40.0], [Vector3(18.0, 0.4, 13.0), 40.0]]:
			scene.stage.eye.look(place[0], place[1], true)
			await _frames(4)
			for t: Vector2i in scene.game.state.grid.cells:
				var best: Vector2 = Vector2(-1, -1)
				for uv: Vector2 in [Vector2(0.5, 0.5), Vector2(0.12, 0.12), Vector2(0.88, 0.12), Vector2(0.12, 0.88), Vector2(0.88, 0.88), Vector2(0.5, 0.12), Vector2(0.5, 0.88), Vector2(0.12, 0.5), Vector2(0.88, 0.5)]:
					var p: Vector3 = _on_tile(t, uv)
					var c: Vector2 = scene.marks.spot(p)
					if not Rect2(Vector2.ZERO, ui.size).has_point(c) or not _seen(p, -0.015) or not _seen(p, 0.015) or not _seen(p + Vector3(0.02, 0.0, 0.0), 0.0) or not _seen(p - Vector3(0.02, 0.0, 0.0), 0.0):
						continue
					points += 1
					var got: Vector2i = scene.tile_at(c)
					if got != t:
						wrong += 1
						if wrong < 12:
							print("  FAIL  %s: %s at %s named %s" % [scene.view_name(), t, uv, got])
					if best.x < 0.0 and _free_spot(c) and [Vector2.ZERO, Vector2(5, 0), Vector2(-5, 0), Vector2(0, 5), Vector2(0, -5)].all(func(o: Vector2) -> bool: return scene.resolve(c + o) == t):      # clear of a figure that breathes
						best = c
				if best.x < 0.0 or scene.ground.solid(t):
					continue
				seen_tiles[t] = true
				# a real tap: the game says which square it understood, and who stands there is chosen
				var good: bool = true
				if not finger:                        # the cursor lies on it before the click
					_motion(best, Vector2.ZERO, false)
					await _frames(1)
					good = scene.hud.hover_tile == t
				await _press(best)
				events += 1
				asked_tiles += 1
				var who: Unit = scene.game.state.unit_at(t)
				good = good and scene.selection.focus == t and scene.selection.unit == who
				var said: Vector2i = scene.selection.focus
				if who != null or scene.selection.unit != null or not scene.stage.eye.settled():      # the panel goes, and the picture comes back from whoever was chosen
					scene.selection.reset()
					await _frames(2)
					scene.stage.eye.look(place[0], place[1], true)
					await _frames(1)
				scene.selection.reset()
				if not good:
					missed += 1
					wrong_tiles += 1
					if missed < 12:
						print("  FAIL  %s: a tap on %s was understood as %s" % [scene.view_name(), t, said])
	scene.selection.reset()
	_ok(wrong == 0, "%d of %d points name the wrong tile" % [wrong, points])
	_ok(missed == 0, "%d of %d taps" % [missed, events])
	var open_tiles: int = scene.game.state.grid.cells.keys().filter(func(t: Vector2i) -> bool: return not scene.ground.solid(t)).size()
	_ok(seen_tiles.size() == open_tiles or args.has("view"), "every open tile was tapped: %d of %d" % [seen_tiles.size(), open_tiles])
	print("[PICK] %s x 8 places: %d points, wrong %d; %d real taps, wrong %d; %d of %d open tiles" % [views_used.keys(), points, wrong, events, missed, seen_tiles.size(), open_tiles])


## Somebody behind every house in turn: a window opens there, only there, and H shuts it. Then the empty tiles behind houses.
func _windows() -> void:
	if args.get("view", "0") != "0":
		return
	scene.set_view(0, true)
	var hero: Unit = scene.game.state.units["hero"]
	var eye: Eye = scene.stage.eye
	var hidden: int = 0
	var opened: int = 0
	for t: Vector2i in scene.game.state.grid.cells:
		if scene.ground.solid(t) or scene.game.state.unit_at(t) != null and scene.game.state.unit_at(t) != hero:
			continue
		hero.pos = t
		(scene.actors["hero"] as Actor).sync(hero.snapshot(), scene.ground, "sword")
		eye.look(scene.ground.stand(t), 40.0, true)
		if scene.stage.cuts.behind(scene.ground.stand(t), eye.camera.global_position) == "":
			continue
		hidden += 1
		await _until(func() -> bool: return float(scene.stage.cuts._open.get("hero", [0.0])[0]) >= 1.0, 2.0)
		if float(scene.stage.cuts._open.get("hero", [0.0])[0]) >= 1.0 and await _pixels_change(scene.ground.stand(t) + Vector3(0.0, 0.52, 0.0)):
			opened += 1
		else:
			print("  no window at %s behind %s, open %s" % [t, scene.stage.cuts.behind(scene.ground.stand(t), eye.camera.global_position), scene.stage.cuts._open.get("hero", [])])
			await _picture("nowindow_%d_%d" % [t.x, t.y])
		if hidden == 2:
			await _picture("window")
			await _hit(ui.cut_key, "windows")
			await _sit(0.6)
			_ok(not scene.stage.cuts.auto and not scene.stage.cuts.any(), "the key shuts every window")
			await _picture("window_off")
			await _key(KEY_H)
			await _sit(0.6)
			_ok(scene.stage.cuts.auto and scene.stage.cuts.any(), "H opens them again")
	_ok(hidden > 0 and hidden == opened, "%d places behind masonry, a window at %d" % [hidden, opened])
	hero.pos = hero.home
	(scene.actors["hero"] as Actor).sync(hero.snapshot(), scene.ground, "sword")
	eye.look(scene.HOME, 40.0, true)
	await _sit(1.0)
	# nobody stands there, but it can be reached: its contour shows through the wall
	var ghosts: int = 0
	var wrongly: int = 0
	for id: String in ["hero", "rider", "wmage", "ebow"]:
		var u: Unit = scene.game.state.units[id]
		await _tap_tile(u.pos)
		eye.look(scene.ground.stand(u.pos), 34.0, true)
		await _sit(1.0)
		var seen: Array[Vector2i] = scene.tiles.ghosts()
		for t: Vector2i in scene.tiles._cells:
			var reach: bool = scene.selection.moves.has(t)
			var masked: bool = scene.stage.cuts.hides(scene.ground.center(t) + Vector3(0.0, 0.04, 0.0), eye.camera.global_position) != "" and scene.stage.cuts.hides(scene.ground.center(t) + Vector3(-0.3, 0.04, 0.0), eye.camera.global_position) != ""
			if reach and masked and not seen.has(t):
				wrongly += 1
		for t: Vector2i in seen:
			ghosts += 1
			if not scene.selection.moves.has(t) and not scene.tiles._kind.has(2):
				wrongly += 1
		if id == "rider":
			await _picture("contours")
		await _hit(ui.cancel, "back")
		await _sit(0.3)
		_ok(scene.tiles.ghosts().is_empty(), "no contour is left behind")
	_ok(ghosts > 0 and wrongly == 0, "%d hidden tiles with a contour, %d wrong" % [ghosts, wrongly])
	print("[CUTS] places behind masonry %d, windows opened %d, H toggles; contours of hidden tiles %d, wrong %d" % [hidden, opened, ghosts, wrongly])


## Is the window really in the picture? The same patch of the world with the windows shut and open again.
func _pixels_change(at: Vector3) -> bool:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var c: Vector2 = scene.stage.eye.camera.unproject_position(at)
	var patch: Rect2i = Rect2i(Vector2i(c) - Vector2i(48, 48), Vector2i(96, 96)).intersection(Rect2i(Vector2i.ZERO, scene.viewport.size))
	var one: Image = scene.viewport.get_texture().get_image().get_region(patch)
	var mats: Array = scene.stage.cuts._mats["house"]
	var kept: Variant = mats[0].get_shader_parameter("window")
	for m: ShaderMaterial in mats:
		m.set_shader_parameter("window", scene.stage.cuts._four([]))
	await _frames(3)
	await RenderingServer.frame_post_draw
	var two: Image = scene.viewport.get_texture().get_image().get_region(patch)
	for m: ShaderMaterial in mats:
		m.set_shader_parameter("window", kept)
	var other: int = 0
	for y: int in range(0, patch.size.y, 3):
		for x: int in range(0, patch.size.x, 3):
			var a: Color = one.get_pixel(x, y)
			var b: Color = two.get_pixel(x, y)
			other += int(absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.10)
	if other <= 40:
		print("  only %d of 1024 samples differ in %s; window %s" % [other, patch, kept])
	return other > 40


# --- Tools, belongings, defeat ----------------------------------------------------------------------------------

func _put(id: String, t: Vector2i) -> void:
	var u: Unit = scene.game.state.units[id]
	u.pos = t
	(scene.actors[id] as Actor).sync(u.snapshot(), scene.ground, str(u.weapon().get("family", "")))


func _tools() -> void:
	var game: Battle = scene.game
	var tank: Unit = game.state.units["wshield"]
	tank.hp = 12                                  # a wound to heal; everything after it is done by hand
	_put("wshield", tank.pos)
	await _tap_tile(tank.pos)
	await _hit(ui.tools, "tools")
	_ok(ui.dialog == "item", "the bag opens")
	await _picture("tools")
	await _dialog("accept")
	await _still()
	_ok(tank.hp > 12 and tank.acted, "the draught heals")
	_put("hero", Vector2i(8, 8))                  # next to the mage
	await _tap_tile(game.state.units["hero"].pos)
	await _hit(ui.trade, "trade")
	_ok(ui.exchange.visible, "belongings can be exchanged")
	await _picture("trade")
	_cross(ui.exchange.close_key, ui.exchange.box())
	await _hit(ui.exchange.close_key, "close")
	await _hit(ui.supply, "convoy")
	_ok(ui.exchange.visible, "the convoy opens")
	await _picture("convoy")
	await _hit(ui.exchange.close_key, "close")
	_ok(not ui.exchange.visible, "and closes")
	await _hit(ui.cancel, "back")
	game.state.units["wbow"].hp = 9
	_put("wbow", game.state.units["wbow"].pos)
	await _tap_tile(game.state.units["wheal"].pos)
	await _tap_tile(game.state.units["wheal"].pos)
	await _tap_tile(game.state.units["wbow"].pos)
	_ok(ui.forecast.visible and scene.selection.pending.get("kind", "") == "heal", "the staff is offered")
	await _picture("staff")
	await _hit(ui.forecast.go, "heal")
	await _still()
	_ok(game.state.units["wbow"].hp > 9, "the staff heals")
	for key: String in ["sandstone_lane", "flat_roof_house", "cropland", "ford", "irrigation_canal", "sluice_channel", "dry_riverbed", "footbridge", "divider", "downstream_depot", "sluice_lever"]:
		_ok(ui.TERRAINS.has(key), "the terrain %s has a name" % key)
	for t: Vector2i in game.state.grid.cells:
		_ok(ui.TERRAINS.has(game.state.grid.tile(t).terrain), "a name for %s" % t)
	# the protagonist falls: defeat, and time turned back out of it
	var hero: Unit = game.state.units["hero"]
	hero.hp = 1
	hero.stats["avoid"] = hero.stats.get("avoid", 0)
	_put("hero", Vector2i(4, 5))
	for turn: int in range(6):
		if game.state.result != "":
			break
		await _hit(ui.finish, "finish")
		await _dialog("accept")
		await _still()
	_ok(game.state.result == "defeat", "the battle is lost when the protagonist falls")
	_ok(await _until(func() -> bool: return ui.dialog == "result" and ui._result_t > 2.0, 20.0), "the defeat is shown")
	await _picture("defeat")
	await _dialog("undo")
	await _sit(0.4)
	await _until(func() -> bool: return ui.past.settled(), 2.0)
	await _press(ui.past.global_position + ui.past.box(game.history.size() - 1).get_center())
	await _dialog("accept")
	await _sit(1.0)
	_ok(game.state.result == "" and hero.alive(), "time is turned back out of the defeat")
	# left in the middle and taken up again
	var there: Battle = Battle.new("res://data/units_map_r4.json")
	_ok(scene.Suspend.resume(there, ui.slot) and there.state.snapshot() == game.state.snapshot(), "the battle can be left and taken up again")


# --- Frame times --------------------------------------------------------------------------------------------------

func _bench() -> void:
	await _still()
	var all: PackedFloat32Array = PackedFloat32Array()
	for v: int in range(3):
		scene.set_view(v, true)
		all.append_array(await _time("board at rest, " + scene.view_name(), 3.0))
	scene.set_view(0, true)
	scene.stage.eye.frame(scene.WHOLE, true)
	all.append_array(await _time("the whole village", 3.0))
	for i: int in range(3):
		scene.stage.eye.smoothing = 2.0
		scene.stage.eye.look([Vector3(5.5, 0.4, 6.0), Vector3(15.5, 0.4, 7.4), scene.HOME][i], [38.0, 50.0, 34.0][i])
		all.append_array(await _time("camera travels %d" % i, 2.0))
	await _hit(ui.danger, "danger")
	all.append_array(await _time("danger zone", 2.0))
	await _hit(ui.danger, "danger")
	for i: int in range(ui.CASES.size()):
		ui.show_case(i)
		all.append_array(await _time("forecast %d" % i, 1.5))
		ui.forecast.go.pressed.emit()
		all.append_array(await _time("blow %d" % i, 20.0, true))
	_tell("ALL", all)
	print("[BENCH] %s  window %s  world %s  msaa %d  low %s  phone path %s  draws %d  tris %d  video %.0f MB" % [RenderingServer.get_video_adapter_name(), DisplayServer.window_get_size(), scene.viewport.size, scene.viewport.msaa_3d, Options.low, Options.mobile,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / 1048576.0])


func _time(what: String, seconds: float, till_idle: bool = false) -> PackedFloat32Array:
	var ms: PackedFloat32Array = PackedFloat32Array()
	await _frames(2)
	var last: int = Time.get_ticks_usec()
	var end: int = last + int(seconds * 1e6)
	while last < end and not (till_idle and not scene.director.busy()):
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		ms.append(float(now - last) / 1000.0)
		last = now
	_tell(what, ms)
	return ms


func _tell(what: String, ms: PackedFloat32Array) -> void:
	if ms.is_empty():
		return
	var s: PackedFloat32Array = ms.duplicate()
	s.sort()
	var sum: float = 0.0
	var late: int = 0
	for v: float in s:
		sum += v
		late += int(v > 16.7)
	print("[BENCH] %-28s %6.1f fps  p50 %5.2f  p95 %5.2f  p99 %5.2f  max %6.2f ms  over 16.7: %d / %d" % [what, 1000.0 * float(s.size()) / sum, s[s.size() / 2], s[int(s.size() * 0.95)], s[int(s.size() * 0.99)], s[-1], late, s.size()])


# --- Stills ---------------------------------------------------------------------------------------------------------

func _shots() -> void:
	await _still()
	scene.auto_suspend = false
	var eye: Eye = scene.stage.eye
	var plans: Dictionary = {
		"whole": [scene.WHOLE, {}],
		"canal": [{"at": Vector3(14.6, 0.5, 4.9), "ppm": 52.0, "yaw": -44.0, "pitch": 24.0}, {"hero": Vector2i(15, 4), "emage": Vector2i(14, 5)}],
		"above": [{"at": Vector3(10.6, 0.4, 7.6), "ppm": 20.0, "yaw": Eye.YAW, "pitch": 60.0}, {}],
		"divider": [{"at": Vector3(5.8, 0.5, 7.0), "ppm": 54.0, "yaw": Eye.YAW, "pitch": 34.0}, {}],
		"depot": [{"at": Vector3(15.6, 0.5, 7.4), "ppm": 54.0, "yaw": Eye.YAW, "pitch": 34.0}, {}],
		"rim": [{"at": Vector3(19.2, 0.4, 1.4), "ppm": 34.0, "yaw": Eye.YAW, "pitch": 30.0}, {}],
	}
	for id: String in plans:
		if args.has("only") and not id in str(args["only"]).split(","):
			continue
		for u: Unit in scene.game.state.units.values():
			_put(u.id, u.home)
		for who: String in plans[id][1]:
			_put(who, plans[id][1][who])
		eye.frame(plans[id][0], true)
		await _sit(1.2)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args["shots"], id])
	for id: String in ["emage", "wshield", "ebow", "eheal"]:            # the four whose cut-in is new
		if args.has("only") and not "cutin" in str(args["only"]):
			break
		scene.cutin.start(scene.hud.heroes[id], func() -> Array: return [ui.size * Vector2(0.35, 0.6), ui.size * Vector2(0.62, 0.55)])
		await _sit(0.45)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/cutin_%s.png" % [args["shots"], id])
		scene.cutin.stop()
		await _frames(3)
	print("[SHOTS] done")
