extends Node
## Test player, stopwatch and camera. Created only by command-line options (after "--"):
##   --run=bridge | north | block | orders | lost_wagon | lost_hero | late | picking | windows | tools      real mouse events; with --mobile-test real touch events (run with --fixed-fps 15)
##   with --conquest the hard battle: --run=bridge | north follow the two routes of tests/test_map_v8_conquest.gd order by order;
##   --run=after (poison, seal, lunge, freeze, the raised bridge, the captain) and --run=waves (reinforcements, time, slots, the other battle)
##   --run=nominal (a blow that will miss is foretold as a hit, with the reply it risks), --run=gear (a weapon tried on, taken back, confirmed, or
##   changed after a deal), --run=bare (waiting with empty hands, the enemy's turn, time and the slot): in both battles
##   windows in parts, side by side: --view=0..2  --who=0 friend | 1 enemy | 2 wagon [--half=0|1] | 3 contours and cursor
##   --bench                                        frame times (run with --disable-vsync); --brief: only the whole quarter; --shut: with key H off (also for --shots)
##   --shots=<dir> [--only=a,b]                     stills
##   with any of them: --size=1920x1080  --mobile-test  --low  --lines=900  --album=<dir>
## The three ways to the pier follow the plan of tests/test_map_v8.gd; every order is given on the 3D board and with the keys on
## the screen, never by calling the rules. A second battle without a picture gets the same orders and must agree after each. The player's settings and suspended battle are never read or written.

const Battle := preload("res://scripts/core/battle.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Actor := preload("res://scenes/map_v8_hd2d/field/play/actor.gd")
const Options := preload("res://scenes/map_v8_hd2d/kit/options.gd")
const Tap := preload("res://scenes/map_v8_hd2d/kit/tap.gd")
const Eye := preload("res://scenes/map_v8_hd2d/field/world/eye.gd")
const Wagon := preload("res://scenes/map_v8_hd2d/field/play/wagon.gd")
const Signs := preload("res://scenes/map_v8_hd2d/field/play/signs.gd")
const LEVER: Vector2i = Vector2i(8, 8)
const DECK: Array[Vector2i] = [Vector2i(10, 7), Vector2i(10, 8), Vector2i(11, 7), Vector2i(11, 8)]
const SCREEN: Array[String] = ["rider", "wshield", "eshield", "hero", "wmage", "emage", "wbow", "ebow", "wheal", "eheal"]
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
var ways_checked: int = 0
var strangers: int = 0                   ## events of the real mouse and keyboard, which are kept out of the trial
var _mine: bool = false
var _events: Array = []
var _over: bool = false
var _rival: String = ""                  ## another foe than usual for the forecasts
var _shot: Dictionary = {}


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
			"orders": await _give_orders()
			"lost_wagon": await _lose("wagon", 7)
			"lost_hero": await _lose("hero", 3)
			"late": await _lose("late", 12)
			"after": await _aftermath()
			"waves": await _waves()
			"nominal": await _nominal()
			"gear": await _gear()
			"bare": await _bare()
			_:
				if scene.conquest:
					await _replay(args["run"] != "north")
				else:
					await _route(args["run"] != "north", args["run"] == "block")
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
	if ui == null or ui.slot == "":
		return
	for hard: bool in [false, true]:
		if FileAccess.file_exists(ui.slot_of(hard)):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(ui.slot_of(hard)))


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


## The staging nobody asks for: wagons on their way, chests that go on board. A few pictures of each for the album.
func _watch() -> void:
	if not args.has("album"):
		return
	var what: String = "loading" if not scene.director._cargo.is_empty() else ("rolling" if scene.actors.values().any(func(a: Actor) -> bool: return a is Wagon and (a as Wagon).rolling) else "")
	if what == "":
		return
	_shot[what] = int(_shot.get(what, 0)) + 1
	if _shot[what] in [5, 14, 24]:
		await _picture("%s_%d" % [what, _shot[what]])


func _still(limit: float = 240.0) -> void:
	var t: float = 0.0
	while t < limit and scene.game.state.result == "" and (ui.busy() or scene.director.busy()):
		await get_tree().process_frame
		await _watch()
		t += get_process_delta_time()
	_ok(t < limit, "the staging comes to an end")
	await _frames(3)
	if scene.game.state.result == "" and ui.busy():       # the title of the next phase has just begun
		await _still(limit - t)


# --- An independent idea of what is visible ------------------------------------------------------------------

## Level of what is seen on a tile, from the words of the map alone. Houses are left out: a tap on a wall means the tile behind it.
func _level(x: float, z: float) -> float:
	var t: Vector2i = Vector2i(floori(x), floori(z))
	if scene.game.state.grid.cells.has(t):
		return -0.80 if scene.game.state.grid.tile(t).terrain == "canal" else 0.0
	return -0.80 if t.y >= 14 or t.x >= 20 else 0.0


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


# --- Three ways to the pier ---------------------------------------------------------------------------------------

func _route(direct: bool, obstruct: bool) -> void:
	var game: Battle = scene.game
	var tag: String = "block" if obstruct else ("bridge" if direct else "north")
	twin = Battle.new(scene.war())
	await _look_round()
	if direct:
		await _move_bridge("hero", true)
	if obstruct:
		await _order({"unit": "wshield", "to": Vector2i(6, 7), "target": NONE, "slot": 0, "art": ""})
	var last: int = 7 if direct else 10
	for t: int in range(1, last + 1):
		if not _ok(game.state.turn == t and game.state.phase == "player" and game.state.result == "", "turn %d begins (%d)" % [t, game.state.turn]):
			return
		_board_agrees("turn %d" % t)
		await _hit(ui.view_key, "view")             # every turn from another angle
		await _until(func() -> bool: return absf(scene.stage.eye.pitch - scene.stage.eye.tilt) < 0.1, 3.0)
		_ok(ui.turns_left() == game.state.turn_limit + 1 - t, "%d turns are left" % ui.turns_left())
		await _screen()
		if failed > 8:
			return
		var plans: Dictionary = game.escort_preview()
		_ok(scene.signs.plans == plans, "turn %d: the lines on the floor are those of the rules" % t)
		if obstruct and t == 1:
			_ok(plans["wagon1"]["blocked_by"] == "wshield" and plans["wagon1"]["to"] == Vector2i(5, 7), "somebody of ours stands in the way: a safe stop before him")
			_ok(scene.signs.marks().any(func(m: Array) -> bool: return m[1] == Signs.BARRED), "and the floor shows it")
			_ok(ui.notes(game.state.units["wagon1"].pos).any(func(r: Array) -> bool: return r[0] == "妨害者" and r[1] == game.state.units["wshield"].title), "and the panel names him")
			await _tap_tile(game.state.units["wagon1"].pos)
			await _sit(0.5)
			await _picture(tag + "_barred")
			await _hit(ui.cancel, "back")
		if obstruct and t == 2:
			_ok(game.state.units["wshield"].pos != Vector2i(6, 7) and plans["wagon1"]["to"] == Vector2i(8, 7), "he steps aside: the wagon goes on by itself")
		if t in [2, 4]:
			await _picture("%s_turn%d" % [tag, t])
		var seen: int = _events.size()
		await _end_turn(t)
		for e: Dictionary in _events.slice(seen):
			if e["kind"] == "escort":
				ways_checked += 1
				_ok(e["path"] == plans[e["unit"]]["path"] and e["to"] == plans[e["unit"]]["to"], "turn %d: %s drove as it was drawn" % [t, e["unit"]])
		twin.end_turn()
		while twin.enemy_step():
			pass
		_ok(twin.state.snapshot() == game.state.snapshot(), "turn %d: the twin battle agrees after the enemy's turn" % t)
	var rolled: Dictionary = {}
	var home: int = 0
	for e: Dictionary in _events:
		if e["kind"] == "escort":
			home += int(e["arrived"])
			for p: Vector2i in e["path"]:
				if p in DECK:
					rolled["deck"] = true
				elif p.x == 10 and p.y <= 2:
					rolled["north"] = true
	_ok(game.state.result == "victory" and game.state.turn == last, "victory in turn %d (%s, %d)" % [last, game.state.result, game.state.turn])
	_ok(home == 2 and ui.arrived() == 2, "both wagons are on board")
	_ok(rolled.has("deck") == direct and rolled.has("north") != direct, "they went %s" % ("over the bridge" if direct else "round the north"))
	_ok(game.state.units["hero"].alive() and game.rewinds == 3, "no turn back in time was needed")
	while scene.director.busy():
		await get_tree().process_frame
		await _watch()
	_ok(await _until(func() -> bool: return ui.dialog == "result" and ui._result_t > 2.0, 30.0), "the victory is shown")
	_ok(not scene.actors["wagon1"].visible and not scene.actors["wagon2"].visible, "the wagons have left the board")
	await _picture(tag + "_victory")
	print("[ROUTE] %s turn %d result %s players %d wagons %d/%d rewinds %d orders %d; marks compared %d, drives compared %d" % [tag, game.state.turn, game.state.result, game.state.living("player").size(), game.state.units["wagon1"].hp, game.state.units["wagon2"].hp, game.rewinds, orders, marks_checked, ways_checked])


## The plan of the escort, word for word as in the test of the rules; only the orders themselves are given by hand.
func _screen() -> void:
	var s: RefCounted = scene.game.state
	var plans: Dictionary = scene.game.escort_preview()
	var lane: Dictionary = {}
	var anchor: Vector2i = plans["wagon2"]["to"]
	for plan: Dictionary in plans.values():
		if not plan["arrived"]:
			anchor = plan["route"][mini(6, plan["route"].size() - 1)]
			for p: Vector2i in plan["route"]:
				lane[p] = true
	for id: String in SCREEN:
		var actor: Unit = s.units[id]
		if not s.ready(actor):
			continue
		var best: int = -10000
		var dest: Vector2i = actor.pos
		var target: Vector2i = NONE
		var weapon: Dictionary = actor.weapon()
		for pos: Vector2i in s.destinations(actor):
			if lane.has(pos) or (not s.bridges.canal.down and pos.y > 5 and pos.x < 17 and s.turn > 2):
				continue
			var score: int = -3 * Battle.Grid.distance(pos, anchor)
			if score > best:
				best = score
				dest = pos
				target = NONE
			for other: Unit in s.living("player" if weapon.kind == "heal" else "enemy"):
				if other.id == "captain" or not s.grid.in_range(pos, other.pos, weapon):
					continue
				if not s.bridges.canal.down and s.turn > 2 and other.pos.y >= 7 and other.pos.x < 17:
					continue
				var action: Dictionary = Battle.Actions.forecast_from(s, actor, pos, other.pos, -1)
				if action.is_empty():
					continue
				var value: int = score + 3 * absi(other.hp - int(action.target_hp))
				if action.target_hp == 0:
					value += 60
				if s.escorts.has(other.id):
					value += 80
				if value > best:
					best = value
					dest = pos
					target = other.pos
		await _order({"unit": id, "to": dest, "target": target, "slot": actor.equipped, "art": ""})
		if failed > 8:
			return


## One order by hand, and the same one for the twin.
func _order(o: Dictionary) -> void:
	orders += 1
	if await _obey(o, orders) and twin != null:
		_ok(twin.act(o["unit"], o["to"], o["target"], o["slot"], o["art"]) and twin.state.snapshot() == scene.game.state.snapshot(), "order %d: the twin battle agrees" % orders)


func _end_turn(t: int) -> void:
	var game: Battle = scene.game
	if game.state.phase == "player" and game.state.turn == t and not ui.all_done():
		if scene.selection.unit != null:
			await _hit(ui.cancel, "back")
		await _hit(ui.finish, "finish")
		await _dialog("accept")
	_ok(await _until(func() -> bool: return game.state.phase == "enemy" or game.state.turn > t or game.state.result != "", 8.0), "turn %d ends" % t)
	await _still()


## The bridge by hand: choose, see its four tiles beforehand, press, read the sheet, confirm, see it move.
func _move_bridge(id: String, down: bool) -> void:
	var game: Battle = scene.game
	_ok(not ui.span.visible, "nobody is chosen: no key for the bridge")
	await _tap_tile(game.state.units[id].pos)
	_ok(ui.span.visible and scene.signs.marks().any(func(m: Array) -> bool: return m[1] == Signs.DECK), "the key and the four tiles beforehand")
	await _sit(0.5)
	await _picture("bridge_key")
	await _hit(ui.span, "bridge")
	_ok(ui.dialog == "bridge", "the sheet of the lever opens")
	_cross(ui._shield.get_node("Key_dialog_close"), ui.dialog_box())
	await _picture("bridge_sheet")
	await _dialog("accept")
	var moved: bool = false
	for i: int in range(90):
		await _frames(1)
		var k: float = scene.stage.raised()
		if k > 0.2 and k < 0.8 and not moved:
			moved = true
			await _picture("bridge_moving")
	_ok(moved, "both leaves are seen on their way")
	await _still()
	_ok(game.state.bridges.canal.down == down and game.state.units[id].acted and game.state.units[id].pos == LEVER, "the bridge is %s" % ("down" if down else "up"))
	if twin != null:
		_ok(twin.toggle_bridge(id, "canal") and twin.state.snapshot() == game.state.snapshot(), "the twin battle agrees on the bridge")
	_board_agrees("after the lever")
	await _picture("bridge_after")


## A sign to the wagon beside somebody, by hand.
func _sign(id: String, wagon: String, to: Vector2i, stop: bool) -> void:
	var game: Battle = scene.game
	await _tap_tile(game.state.units[id].pos)
	if to != game.state.units[id].pos:
		await _tap_tile(to)
	_ok(ui.sign_key.visible, "%s stands beside a wagon: the key is there" % id)
	await _hit(ui.sign_key, "escort")
	_ok(ui.dialog == "escort", "the sheet of the wagons opens")
	_cross(ui._shield.get_node("Key_dialog_close"), ui.dialog_box())
	var near: Array = scene.wagons_beside(ui.place()).map(func(u: Unit) -> String: return u.id)
	if near.size() > 1:
		await _dialog("row_%d" % near.find(wagon))
	await _picture("sign_%s_%s" % [wagon, "wait" if stop else "go"])
	await _dialog("accept")
	await _still()
	_ok(game.state.escorts[wagon].paused == stop and game.state.units[id].acted, "%s %s" % [wagon, "waits" if stop else "goes on"])
	_ok((scene.actors[wagon] as Wagon).waiting == stop, "and its ring shows it")
	if twin != null:
		_ok(twin.set_escort_wait(id, wagon, stop, to) and twin.state.snapshot() == game.state.snapshot(), "the twin battle agrees on the sign")


## Picture and rules side by side: the bridge, every mark on the floor, every way, every figure.
func _board_agrees(when: String) -> void:
	var st: RefCounted = scene.game.state
	var down: bool = st.bridges.canal.down
	_ok(scene.stage.down == down and is_equal_approx(scene.stage.raised(), 0.0 if down else 1.0), "%s: the bridge is shown as it is (%s, %.2f)" % [when, down, scene.stage.raised()])
	for t: Vector2i in st.grid.cells:
		var walk: bool = st.grid.tile(t).passable.cavalry
		if (scene.ground.deep(t) or scene.ground.solid(t)) == walk:
			_ok(false, "%s: %s is %s on the picture" % [when, t, scene.ground.symbol(t)])
	var plans: Dictionary = scene.game.escort_preview()
	_ok(scene.signs.plans == plans, "%s: the ways are those of the rules" % when)
	var want: Array = [[Signs.GOAL, Vector2(23.0, 8.0)], [Signs.LEVER, Vector2(8.5, 8.5)]]
	for id: String in plans:
		var p: Dictionary = plans[id]
		if p["arrived"]:
			_ok((scene.signs._lanes[id] as MeshInstance3D).mesh == null, "%s: no way for %s" % [when, id])
			continue
		_ok(((scene.signs._lanes[id] as MeshInstance3D).mesh != null) == (p["route"].size() > 1), "%s: a way for %s" % [when, id])
		if p["path"].size() > 1:
			want.append([Signs.WHEEL, Vector2(p["to"]) + Vector2(0.5, 0.5)])
		if p["blocked_by"] != "":
			want.append([Signs.BARRED, Vector2(st.units[p["blocked_by"]].pos) + Vector2(0.5, 0.5)])
	for w: Dictionary in st.warnings:
		for t: Vector2i in w["area"]:
			want.append([Signs.WAVE, Vector2(t) + Vector2(0.5, 0.5)])
	var laid: Array = []
	for m: Array in scene.signs.marks():
		if m[1] != Signs.DECK:
			laid.append([m[1], Vector2(snappedf(m[0].x, 0.01), snappedf(m[0].z, 0.01))])
	want.sort()
	laid.sort()
	marks_checked += want.size()
	_ok(want == laid, "%s: marks %s, rules %s" % [when, laid, want])
	_ok(_figures_stand(), "%s: figures and rules agree" % when)


## Before the first order: danger zone, sheet, settings, views, windows. Each is opened and put away by hand.
func _look_round() -> void:
	await _hit(ui.danger, "danger")
	_ok(not scene.selection.danger.is_empty(), "the enemies' reach is shown")
	await _picture("danger")
	await _hit(ui.danger, "danger")
	_ok(scene.selection.danger.is_empty(), "and hidden again")
	var bow: String = "south_bow" if scene.conquest else "west_bow"
	await _tap_tile(scene.game.state.units[bow].pos)
	_ok(scene.selection.unit != null and scene.selection.unit.id == bow, "an enemy can be looked at")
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
			if plan["kind"] == "status":
				_ok(ui.forecast.model["after"].size() == 1, "order %d: the forecast says what the staff does" % n)
				await _sit(0.6)
				await _fits("the forecast of a staff that hinders")
				await _picture("forecast_status")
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
		var here: bool = u != null and scene.game.state.deployed(u)
		if a is Wagon and here and (a as Wagon).waiting != scene.game.state.escorts[id].paused:
			print("    ", id, " shows the wrong order")
			return false
		if a.alive != here or a.visible != here or here and (a.tile != u.pos or a.position.distance_to(scene.ground.stand(u.pos)) > 0.02):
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


# --- The hard battle -----------------------------------------------------------------------------------------------

## Follows a way the test of the rules has proved, order by order, all by hand; the twin battle and the board must agree after each.
func _replay(direct: bool) -> void:
	var game: Battle = scene.game
	var tag: String = "conquest_bridge" if direct else "conquest_north"
	var plan: Dictionary = (load("res://tests/test_map_v8_conquest.gd") as GDScript).get_script_constant_map()
	var turns: Array = plan["BRIDGE_ROUTE" if direct else "NORTH_ROUTE"]
	twin = Battle.new(scene.war())
	_ok(game.state.turn_limit == 10 and game.state.living("enemy").size() == 18, "the hard battle is on the field")
	await _whose_figures()
	await _look_round()
	if direct:
		await _move_bridge("hero", true)
	var kinds: Dictionary = {}
	for i: int in range(turns.size()):
		var t: int = i + 1
		if not _ok(game.state.turn == t and game.state.phase == "player" and game.state.result == "", "turn %d begins (%d, %s)" % [t, game.state.turn, game.state.result]):
			return
		_board_agrees("turn %d" % t)
		_ok(ui.turns_left() == 11 - t, "%d turns are left" % ui.turns_left())
		await _hit(ui.view_key, "view")
		await _until(func() -> bool: return absf(scene.stage.eye.pitch - scene.stage.eye.tilt) < 0.1, 3.0)
		_ok(game.state.warnings.size() == (3 if t in [3, 5] else 0), "turn %d: %d frames of reinforcements" % [t, game.state.warnings.size()])
		if t in [3, 5]:
			await _read_warnings(tag, t)
		for cmd: Array in turns[i]:
			var o: Dictionary = {"unit": cmd[0], "to": Vector2i(cmd[1], cmd[2]), "target": NONE, "slot": -1, "art": ""}
			if cmd.size() > 3:
				o["target"] = Vector2i(cmd[3], cmd[4])
				o["slot"] = cmd[5]
				o["art"] = cmd[6] if cmd.size() == 7 else ""
			await _order(o)
			if failed > 8:
				return
		var plans: Dictionary = twin.escort_preview()
		var seen: int = _events.size()
		await _end_turn(t)
		twin.end_turn()
		while twin.enemy_step():
			pass
		_ok(twin.state.snapshot() == game.state.snapshot(), "turn %d: the twin battle agrees after the enemy's turn" % t)
		for e: Dictionary in _events.slice(seen):
			kinds[e["kind"]] = int(kinds.get(e["kind"], 0)) + 1
			if e["kind"] == "escort":
				ways_checked += 1
				_ok(e["path"] == plans[e["unit"]]["path"], "turn %d: %s drove as it was drawn" % [t, e["unit"]])
	_ok(game.state.result == "victory" and game.state.turn == turns.size(), "victory in turn %d (%s, %d)" % [turns.size(), game.state.result, game.state.turn])
	_ok(ui.arrived() == 2 and game.state.units["hero"].alive() and game.rewinds == 3, "both wagons are on board, no turn back was needed")
	_ok(int(kinds.get("reinforcement", 0)) == 6, "six reinforcements came: %s" % kinds)
	_ok(await _until(func() -> bool: return ui.dialog == "result" and ui._result_t > 2.0, 60.0), "the victory is shown")
	await _picture(tag + "_victory")
	print("[ROUTE] %s turn %d result %s players %d wagons %d/%d rewinds %d orders %d; marks compared %d, drives compared %d; events of the enemy's turns %s" % [tag, game.state.turn, game.state.result, game.state.living("player").size(), game.state.units["wagon1"].hp, game.state.units["wagon2"].hp, game.rewinds, orders, marks_checked, ways_checked, kinds])


## Every enemy of this battle, those on their way included, has a figure of the empire with all its clips and a picture for the plates.
func _whose_figures() -> void:
	var st: RefCounted = scene.game.state
	var used: Dictionary = {}
	for id: String in st.units.keys() + st.reserves.keys():
		if not _ok(scene.actors.has(id) and ui._faces.has(id), "a figure and a picture for " + id):
			continue
		var a: Actor = scene.actors[id]
		if a is Wagon or a.team == "player":
			continue
		var job: String = st.units[id].job.id if st.units.has(id) else st.reserves[id]["class_id"]
		used[job] = a.who
		_ok(scene.FOES.has(job) or scene.CAPTAINS.has(id), "%s: a figure of its own choice" % job)
		var clips: Dictionary = ui.Bank.clips(a.who)
		for clip: String in ["idle", "walk", "attack", "quick"]:
			_ok(clips.has(clip) and clips[clip]["tex"] != null, "%s: %s has %s" % [id, a.who, clip])
	print("[FIGURES] ", used)


## The frames on the floor and the panel that a tap opens. Words may stand on plates only, never over the board.
func _read_warnings(tag: String, t: int) -> void:
	var st: RefCounted = scene.game.state
	for w: Dictionary in st.warnings:
		var at: Vector2i = w["area"][0]
		_ok(not scene.actors[w["unit"]].visible and not st.units.has(w["unit"]), "%s is announced, not here yet" % w["unit"])
		await _tap_tile(at)
		await _sit(0.3)
		var rows: Array = ui.notes(at)
		var words: String = "|".join(rows.map(func(r: Array) -> String: return "%s=%s" % [r[0], r[1]]))
		_ok(words.contains("増援予告=" + str(st.reserves[w["unit"]]["name"])) and words.contains("第%dターン" % (t + 1)) and words.contains("武器="), "the panel says who and when: " + words)
		_ok(scene.hud.hover_tile == at, "and it is the tile that was tapped")
		await _fits("the panel of a reinforcement")
	_ok(_labels(scene.get_tree().root) == 0, "no words float over the board")
	await _picture("%s_warning_%d" % [tag, t])
	if scene.selection.unit != null:
		await _hit(ui.cancel, "back")


## Labels in the 3D world: there must be none.
func _labels(n: Node) -> int:
	var sum: int = int(n is Label3D and (n as Label3D).visible)
	for c: Node in n.get_children():
		sum += _labels(c)
	return sum


## No line on the plates is cut off or runs over its edge.
func _fits(what: String) -> void:
	ui.Ink.words.clear()
	ui.Ink.auditing = true
	ui.dossier.queue_redraw()
	ui.dossier._ribbon.queue_redraw()
	ui.dossier.roll.queue_redraw()
	ui.forecast._ink.queue_redraw()
	await _frames(2)
	ui.Ink.auditing = false
	var foot: float = ui.dossier.box().end.y if ui.dossier.visible else INF
	var over: Array = ui.Ink.words.filter(func(w: Dictionary) -> bool: return w["over"] or w["rect"].end.y > foot and w["who"] in ["UnitSheet", "Ribbon"]).map(func(w: Dictionary) -> String: return w["text"])
	_ok(over.is_empty(), "%s: too long %s" % [what, over])
	ui.Ink.words.clear()


## Lets the staging run and looks at every picture of it.
func _follow(look: Callable, limit: float = 90.0) -> void:
	var t: float = 0.0
	await _frames(1)
	while t < limit and (scene.director.busy() or ui.band.running()):
		look.call()
		await get_tree().process_frame
		t += get_process_delta_time()
	_ok(t < limit, "the staging comes to an end")


## A new hard battle; the twin starts with it, and both are changed in the same way before the orders.
func _fresh(change: Callable) -> void:
	scene.play_opening = false
	ui.begin()
	twin = Battle.new(scene.war())
	scene.hud.paused = true                       # an enemy's turn waits until it is looked at
	for b: Battle in [scene.game, twin]:
		change.call(b)
	scene.hud.paused = scene.game.state.phase == "enemy"
	scene.director.cancel(scene.game.state.snapshot())
	scene._plan()
	scene._refresh()
	await _still()


## The enemy's turn begins at once, and only these few move.
func _only(ids: Array) -> Callable:
	return func(b: Battle) -> void:
		b.state.change_phase()
		for foe: Unit in b.state.living("enemy"):
			foe.active = foe.id in ids


## The enemy moves until this kind of event has been staged. Returns the event.
func _enemy_does(kind: String, look: Callable) -> Dictionary:
	var seen: int = _events.size()
	scene._phase = "enemy"
	scene.hud.paused = false
	var got: Callable = func() -> Array: return _events.slice(seen).filter(func(e: Dictionary) -> bool: return e["kind"] == kind)
	for i: int in range(3000):
		look.call()
		await get_tree().process_frame
		if not (got.call() as Array).is_empty() and not scene.director.busy():
			break
		if scene.game.state.phase != "enemy":
			break
	scene.hud.paused = true                       # the rest of the enemy waits while the board is examined
	var found: Array = got.call()
	return found[0] if not found.is_empty() else {}


func _aftermath() -> void:
	var game: Battle = scene.game
	if not _ok(scene.conquest, "this run needs --conquest"):
		return
	# 1. all three effects at once, by hand
	await _fresh(func(b: Battle) -> void: b.state.units["hero"].set_skills(["poison_strike", "seal_def", "lunge"]))
	game = scene.game
	await _tap_tile(game.state.units["hero"].pos)
	await _tap_tile(Vector2i(8, 10))
	await _tap_tile(game.state.units["winch"].pos)
	var plan: Dictionary = scene.selection.pending.duplicate(true)
	_ok(plan.get("post_combat", []).size() == 3, "three effects are foretold")
	_ok(ui.forecast.model["after"].map(func(e: Dictionary) -> String: return e["short"]) == ["蛇毒 -7", "敵守備 -4", "位置入替"], "and the forecast names them: %s" % [ui.forecast.model["after"]])
	_ok(int(ui.forecast.model["right"]["after"]) == int(plan["target_hp"]), "the life after it counts the poison")
	await _sit(0.9)
	await _fits("the forecast with three effects")
	await _picture("after_forecast")
	var hero: Actor = scene.actors["hero"]
	var foe: Actor = scene.actors["winch"]
	var pics: Dictionary = {}
	var pops: Dictionary = {}
	var middle: Array = [0]
	await _hit(ui.forecast.go, "go")
	await _follow(func() -> void:
		for p: Dictionary in scene.marks._pops:
			pops[p["what"]] = p["tone"]
			for key: String in ["蛇毒", "守備"]:
				if str(p["what"]).begins_with(key) and p["t"] > 0.22 and not pics.has(key):
					pics[key] = true
					_picture("after_" + ("poison" if key == "蛇毒" else "seal"))
		if absf(hero.position.z - 11.0) < 0.35 and absf(foe.position.z - 11.0) < 0.35 and hero.position.distance_to(foe.position) > 0.3:
			middle[0] += 1
			if not pics.has("lunge"):
				pics["lunge"] = true
				_picture("after_lunge"))
	_ok(pops.get("蛇毒 -7", "") == "venom" and pops.get("守備 -4", "") == "seal", "both numbers leap up: %s" % pops)
	_ok(middle[0] > 0, "both are under way at the same time and pass each other")
	await _still()
	twin.act("hero", Vector2i(8, 10), Vector2i(8, 11))
	_ok(twin.state.snapshot() == game.state.snapshot() and game.state.units["hero"].pos == Vector2i(8, 11) and game.state.units["winch"].pos == Vector2i(8, 10), "they have changed places")
	_ok(_figures_stand() and is_equal_approx(foe.shown_hp, float(plan["target_hp"])), "figures and life agree with the forecast")
	for a: Actor in [hero, foe]:
		var spot: Vector2 = scene.marks.spot(scene.ground.stand(game.state.units[a.id].pos))
		_ok(ui.feet.foot_of(a).distance_to(spot) < 1.0, "the ring lies at the new feet of " + a.id)
	await _sit(0.3)
	var stand: Vector4 = scene.stage.roofs._last[0]["hero"]
	_ok(Vector2(stand.x, stand.z).distance_to(Vector2(8.5, 11.5)) < 0.02, "the houses ask about the new place")
	_board_agrees("after the lunge")
	await _open_sheet("winch")
	_ok(ui.dossier._things.any(func(t: Dictionary) -> bool: return t.get("name", "") == "切り込み" and t["tag"] == "戦闘後" and str(t["more"]) != ""), "the sheet explains the skill")
	_ok(ui.dossier._condition().contains("守備封じ") and ui.dossier.saboteur() and ui.squad_name(ui.dossier.unit) == "倉庫街・橋操作班", "seal, squad and trade are on the sheet: " + ui.dossier._condition())
	await _fits("the sheet of the saboteur")
	await _picture("after_sheet")
	await _hit(ui.dossier.close_key, "close")
	await _hit(ui.cancel, "back")
	await _leave_and_return("after the lunge")
	await _wind_back(0, 2)
	twin.rewind(0)
	_ok(scene.game.state.snapshot() == twin.state.snapshot() and scene.actors["hero"].tile == Vector2i(4, 8) or scene.actors["hero"].tile == scene.game.state.units["hero"].pos, "back before the lunge")
	_board_agrees("before the lunge")
	# 2. the enemy's own lunge, poison and staff
	await _fresh(func(b: Battle) -> void:
		b.state.units["hero"].pos = Vector2i(8, 9)
		_only(["winch"]).call(b))
	var e: Dictionary = await _enemy_does("lunge", func() -> void: pass)
	_ok(not e.is_empty() and e["unit"] == "winch" and _figures_stand(), "the enemy lunges: %s" % e)
	twin.enemy_step()
	_ok(twin.state.snapshot() == scene.game.state.snapshot(), "the twin battle agrees on it")
	await _picture("after_enemy_lunge")
	await _leave_and_return("after the enemy's lunge")
	await _fresh(func(b: Battle) -> void:
		b.state.units["hero"].pos = Vector2i(6, 2)
		_only(["north_blade"]).call(b))
	var hp: Array = [false]
	e = await _enemy_does("poison_strike", func() -> void:
		for p: Dictionary in scene.marks._pops:
			if str(p["what"]).begins_with("蛇毒") and p["t"] > 0.2 and not hp[0]:
				hp[0] = true
				_picture("after_enemy_poison"))
	_ok(not e.is_empty() and hp[0] and is_equal_approx(scene.actors["hero"].shown_hp, float(scene.game.state.units["hero"].hp)) and int(e["hp"]) == scene.game.state.units["hero"].hp, "the enemy's poison: %s" % e)
	await _fresh(func(b: Battle) -> void:
		b.state.units["rider"].pos = Vector2i(17, 9)
		_only(["frost", "quay_sword"]).call(b))
	var ice: Array = [false]
	e = await _enemy_does("status", func() -> void:
		for p: Dictionary in scene.marks._pops:
			if p["what"] == "移動不可" and p["t"] > 0.2 and not ice[0]:
				ice[0] = true
				_picture("after_freeze"))
	var rider: Unit = scene.game.state.units["rider"]
	_ok(not e.is_empty() and bool(e["hit"]) and ice[0] and scene.game.state.movement_budget(rider) == 0, "the staff roots the rider to the spot: %s" % e)
	_ok(ui.Dossier.ails(rider).has("移動不可"), "and the plates say so")
	await _leave_and_return("while she is frozen")
	# 3. the enemy raises the bridge
	await _sabotage()
	# 4. the captain
	await _fresh(func(b: Battle) -> void:
		b.state.units["hero"].pos = Vector2i(13, 7)
		_only(["captain"]).call(b))
	e = await _enemy_does("telegraph", func() -> void: pass)
	_ok(e.has("area") and scene.actors["captain"].shown_charge, "the captain raises his axe")
	scene._refresh()
	await _frames(3)
	await _picture("captain_warns")
	for b: Battle in [scene.game, twin]:
		b.state.change_phase()
		b.state.change_phase()
	var blow: Array = [0]
	e = await _enemy_does("ultimate", func() -> void:
		if scene.actors["captain"].lift > 0.4:
			blow[0] += 1
			if blow[0] == 2:
				_picture("captain_leaps"))
	_ok(not e.is_empty() and blow[0] > 0 and _figures_stand(), "and lets it fall")
	_ok(ui.told(scene.game.history[-1]).contains("奥義を放つ"), "the scroll of time calls it by its name: " + ui.told(scene.game.history[-1]))
	# 5. every enemy has a sheet on which everything finds room, the marked squad and the skills included
	await _fresh(func(b: Battle) -> void: b.state.units["pike"].timed["mov"] = {"amount": 99, "turns": 2, "skip_decay": false})
	await _open_sheet("captain")
	await _picture("sheet_captain")
	for i: int in range(scene.game.state.living("enemy").size()):
		var u: Unit = ui.dossier.unit
		await _fits("the sheet of " + u.id)
		_ok(ui.squad_name(u) != "" and ui.dossier._things.filter(func(t: Dictionary) -> bool: return t.get("kind", "") == "skill").size() == u.skill_details().size() + int(u.break_immune()), "%s: squad and skills" % u.id)
		if u.id in ["north_blade", "pike"]:
			await _picture("sheet_" + u.id)
		await _hit(ui.dossier.next, "next")
		while ui.dossier.own():
			await _hit(ui.dossier.next, "next")
	_ok(ui.dossier.unit.id == "captain", "once round")
	print("[AFTER] three effects by hand, the enemy's lunge, poison and staff, the raised bridge, the captain's blow")


func _open_sheet(id: String) -> void:
	await _tap_tile(scene.game.state.units[id].pos)
	await _hit(ui.detail, "detail")
	_ok(ui.dossier.visible and ui.dossier.unit.id == id, "the sheet of " + id)
	await _sit(0.4)


## The planks lie, the lever is left alone, and the man at the winch takes the chance.
func _sabotage() -> void:
	await _fresh(func(_b: Battle) -> void: pass)
	var game: Battle = scene.game
	await _tap_tile(LEVER)
	await _sit(0.3)
	_ok(ui.notes(LEVER).any(func(r: Array) -> bool: return r[0] == "敵の操作" and r[1] == "敵も橋を上げられる") and ui.notes(LEVER).any(func(r: Array) -> bool: return r[0] == "工作兵" and str(r[1]).contains("工作兵")), "the panel of the lever warns: %s" % [ui.notes(LEVER)])
	await _fits("the panel of the lever")
	await _picture("lever_panel")
	if scene.selection.unit != null:
		await _hit(ui.cancel, "back")
	await _move_bridge("hero", true)
	await _end_turn(1)
	twin.end_turn()
	while twin.enemy_step():
		pass
	_ok(twin.state.snapshot() == game.state.snapshot(), "the twin battle agrees after turn 1")
	await _order({"unit": "hero", "to": Vector2i(9, 7), "target": NONE, "slot": -1, "art": ""})
	await _order({"unit": "wbow", "to": Vector2i(9, 6), "target": Vector2i(11, 8), "slot": 2, "art": "aim"})
	await _order({"unit": "rider", "to": Vector2i(12, 7), "target": Vector2i(11, 8), "slot": 0, "art": "thrust"})
	var before: Dictionary = scene.signs.plans.duplicate(true)
	var at: int = game.history.size()
	var part: Array = [0, 0, {}]
	await _hit(ui.finish, "finish")
	await _dialog("accept")
	var e: Dictionary = await _enemy_does("bridge", func() -> void:
		var k: float = scene.stage.raised()
		if k > 0.15 and k < 0.85:
			part[0] += 1
			part[1] += int(scene.signs.plans == game.escort_preview() and scene.signs.plans["wagon1"]["route"].has(Vector2i(10, 2)))
			if part[0] == 6:
				_picture("enemy_raises"))
	_ok(e.get("unit", "") == "winch" and not game.state.bridges.canal.down, "the enemy raises the bridge: %s" % e)
	_ok(part[0] >= 4 and part[1] == part[0], "both leaves rise smoothly (%d pictures), the ways are the new ones in %d of them" % [part[0], part[1]])
	_ok(before["wagon1"]["route"] != scene.signs.plans["wagon1"]["route"], "another way for the wagon")
	twin.end_turn()
	twin.enemy_step()
	_ok(twin.state.snapshot() == game.state.snapshot(), "the twin battle agrees on it")
	_board_agrees("after the enemy at the lever")
	await _picture("enemy_raised")
	await _leave_and_return("after the enemy at the lever")
	var index: int = -1
	for i: int in range(at, scene.game.history.size()):
		if scene.game.history[i]["kind"] == "bridge":
			index = i
	_ok(ui.told(scene.game.history[index]).contains("跳ね橋を操作"), "the scroll of time tells it")
	await _wind_back(index, 2)
	_ok(scene.game.state.bridges.canal.down, "back: the planks lie again")
	_board_agrees("back before the enemy at the lever")


## Announced, arrived, gone again with time, back from the slot; then the usual battle with one tap, each with a slot of its own.
func _waves() -> void:
	var game: Battle = scene.game
	if not _ok(scene.conquest, "this run needs --conquest"):
		return
	var turns: Array = (load("res://tests/test_map_v8_conquest.gd") as GDScript).get_script_constant_map()["NORTH_ROUTE"]
	twin = Battle.new(scene.war())
	for i: int in range(3):
		if i == 2:
			_ok(game.state.warnings.size() == 3, "three frames in turn 3")
			_board_agrees("announced")
			await _picture("waves_announced")
			await _leave_and_return("while a wave is announced")
			game = scene.game
			await _read_warnings("waves", 3)
		for cmd: Array in turns[i]:
			await _order({"unit": cmd[0], "to": Vector2i(cmd[1], cmd[2]), "target": Vector2i(cmd[3], cmd[4]) if cmd.size() > 3 else NONE, "slot": cmd[5] if cmd.size() > 3 else -1, "art": cmd[6] if cmd.size() == 7 else ""})
		await _end_turn(i + 1)
		twin.end_turn()
		while twin.enemy_step():
			pass
		_ok(twin.state.snapshot() == game.state.snapshot(), "turn %d: the twin battle agrees" % (i + 1))
	var last: int = -1
	for k: int in range(game.history.size()):
		if game.history[k]["phase"] == "player" and game.history[k]["turn"] == 3:
			last = k
	for id: String in ["rear_rider", "rear_blade", "rear_bow"]:
		_ok(scene.actors[id].visible and game.state.units[id].alive(), id + " has come")
	_board_agrees("arrived")
	await _picture("waves_arrived")
	await _leave_and_return("after the wave has come")
	await _wind_back(last, 2)
	game = scene.game
	_ok(game.state.turn == 3 and not scene.actors["rear_rider"].visible, "time takes them back")
	_board_agrees("before the wave")
	await _picture("waves_rewound")
	# the usual battle, one tap, and back
	var kept: PackedByteArray = FileAccess.get_file_as_bytes(ui.slot_of(true))
	_ok(kept.size() > 0 and not FileAccess.file_exists(ui.slot_of(false)), "the hard battle lies in its own slot")
	scene.play_opening = false
	await _hit(app.settings.gear, "gear")
	await _fits("the settings")
	await _picture("settings")
	await _hit(app.settings.keys["conquest/false"], "the usual battle")
	await _still()
	_ok(not app.settings.opened and not scene.conquest and scene.game.state.turn_limit == 12 and scene.game.state.turn == 1 and scene.game.history.is_empty(), "the usual battle begins anew")
	_ok(scene.actors.size() == scene.game.state.units.size() and scene.actors.has("runner") and not scene.actors.has("rear_rider"), "with its own figures")
	twin = Battle.new(scene.war())
	_board_agrees("the usual battle")
	await _picture("usual")
	await _order({"unit": "wshield", "to": Vector2i(6, 7), "target": NONE, "slot": 0, "art": ""})
	_ok(FileAccess.file_exists(ui.slot_of(false)) and FileAccess.get_file_as_bytes(ui.slot_of(true)) == kept, "it is written into the other slot, and the hard one is untouched")
	await _leave_and_return("the usual battle")
	await _hit(app.settings.gear, "gear")
	await _hit(app.settings.keys["conquest/true"], "the hard battle")
	await _still()
	_ok(scene.conquest and scene.game.state.turn_limit == 10 and scene.game.history.is_empty(), "the hard battle begins anew")
	_ok(FileAccess.get_file_as_bytes(ui.slot_of(true)) == kept, "what was left there stays until the first order")
	twin = Battle.new(scene.war())
	_board_agrees("the hard battle again")
	await _order({"unit": "wshield", "to": Vector2i(6, 7), "target": NONE, "slot": -1, "art": ""})
	_ok(FileAccess.get_file_as_bytes(ui.slot_of(true)) != kept, "and is replaced by it")
	print("[WAVES] announced, arrived, taken back, taken up again; both battles with slots of their own")


# --- Signs, the locked bridge, time ------------------------------------------------------------------------------

func _give_orders() -> void:
	var game: Battle = scene.game
	twin = Battle.new(scene.war())
	var first: Dictionary = game.state.snapshot()
	_board_agrees("start")
	await _tap_tile(game.state.units["wagon1"].pos)
	_ok(scene.selection.unit.id == "wagon1" and not scene.selection.actionable() and not ui.sign_key.visible, "a wagon can be looked at and takes no orders itself")
	await _sit(0.5)
	await _picture("wagon_panel")
	await _hit(ui.detail, "detail")
	_ok(ui.dossier.visible, "it has a sheet, too")
	await _sit(0.4)
	await _picture("wagon_sheet")
	await _hit(ui.dossier.close_key, "close")
	await _hit(ui.cancel, "back")
	await _tap_tile(game.state.units["rider"].pos)
	_ok(not ui.sign_key.visible, "nobody gives signs from afar")
	await _hit(ui.cancel, "back")
	await _sign("wbow", "wagon1", Vector2i(4, 6), true)
	_ok(scene.signs.plans["wagon1"]["path"].size() == 1, "a waiting wagon has no next stretch")
	_board_agrees("wagon1 waits")
	await _picture("waiting")
	await _leave_and_return("while a wagon waits")
	game = scene.game
	await _move_bridge("hero", true)
	await _end_turn(1)
	twin.end_turn()
	while twin.enemy_step():
		pass
	_ok(twin.state.snapshot() == game.state.snapshot(), "the twin battle agrees after turn 1")
	_ok(game.state.units["wagon1"].pos == Vector2i(4, 7), "wagon1 has not moved")
	_board_agrees("turn 2")
	await _sign("wbow", "wagon1", game.state.units["wbow"].pos, false)
	_ok(scene.signs.plans["wagon1"]["to"] == Vector2i(7, 7), "and rolls on")
	var before: int = game.history.size()
	# somebody of ours on the planks: the key answers with the reason
	await _order({"unit": "rider", "to": Vector2i(10, 8), "target": NONE, "slot": game.state.units["rider"].equipped, "art": ""})
	var locked: Dictionary = game.state.snapshot()
	await _tap_tile(game.state.units["hero"].pos)
	_ok(ui.span.visible and scene.bridge_reason() != "", "the key stays while the bridge is in use")
	await _hit(ui.span, "bridge")
	_ok(ui.dialog == "" and scene.hud.notice.contains(game.state.units["rider"].title) and game.state.snapshot() == locked and game.history.size() == before + 1, "refused, with the reason: " + scene.hud.notice)
	_ok(ui.notes(LEVER).any(func(r: Array) -> bool: return r[0] == "橋の上" and str(r[1]).contains("動かせない")), "the panel says so, too")
	await _sit(0.3)
	await _picture("refused")
	await _hit(ui.cancel, "back")
	_board_agrees("a locked bridge")
	await _leave_and_return("with a locked bridge")
	game = scene.game
	await _wind_back(before, 2)
	twin.rewind(before)
	_ok(game.state.snapshot() == twin.state.snapshot(), "back before the rider: as it was")
	_board_agrees("before the rider")
	await _move_bridge("hero", false)
	_ok(scene.signs.plans["wagon1"]["route"].size() == 29, "the way leads round the north again")
	var up: Dictionary = game.state.snapshot()
	await _wind_back(before, 1)
	_ok(game.state.bridges.canal.down, "back: the bridge lies again")
	_board_agrees("the bridge lies again")
	_ok(game.state.snapshot() != up, "and the lever was not touched")
	await _picture("rewound")
	await _wind_back(0, 0)
	_ok(game.state.snapshot() == first, "back to the first moment")
	_board_agrees("the first moment")
	_ok(ui.rewind.disabled, "no fourth turn back")
	print("[ORDERS] marks compared %d, two signs, three moves of the bridge, one refusal, three turns back, two returns from the slot" % marks_checked)


## The three ways to lose, every one with its reason, and the way out through the scroll of time.
func _lose(how: String, last: int) -> void:
	var game: Battle = scene.game
	twin = Battle.new(scene.war())
	if how == "hero":
		await _move_bridge("hero", true)
	elif how == "late":
		await _sign("wbow", "wagon1", Vector2i(4, 6), true)
		await _sign("wheal", "wagon2", Vector2i(3, 6), true)
	for t: int in range(1, last + 1):
		_ok(game.state.turn == t and game.state.result == "", "turn %d begins" % t)
		await _end_turn(t)
		twin.end_turn()
		while twin.enemy_step():
			pass
		_ok(twin.state.snapshot() == game.state.snapshot(), "turn %d: the twin battle agrees" % t)
		if game.state.result != "":
			break
	_ok(game.state.result == "defeat" and game.state.turn == last, "defeat in turn %d (%s, %d)" % [last, game.state.result, game.state.turn])
	_ok(await _until(func() -> bool: return ui.dialog == "result" and ui._result_t > 2.0, 30.0), "the defeat is shown")
	var word: String = {"wagon": "荷馬車1が壊された", "hero": "主人公が倒れた", "late": "12ターンが過ぎ、船が出てしまった"}[how]
	_ok(ui.defeat_word() == word, "and its reason: " + ui.defeat_word())
	await _picture("lost_" + how)
	await _dialog("undo")
	await _sit(0.4)
	await _until(func() -> bool: return ui.past.settled(), 2.0)
	await _press(ui.past.global_position + ui.past.box(game.history.size() - 1).get_center())
	await _dialog("accept")
	await _sit(1.0)
	await _still()
	_ok(game.state.result == "" and game.rewinds == 2, "time is turned back out of the defeat")
	_board_agrees("out of the defeat")
	print("[LOST] %s in turn %d: %s" % [how, last, word])


# --- Picking and windows ---------------------------------------------------------------------------------------

func _picking() -> void:
	scene.auto_suspend = false
	if args.has("down"):                          # the same with the bridge down
		scene.game.toggle_bridge("hero", "canal")
		await _still()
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
		for place: Array in [[scene.HOME, 34.0], [Vector3(12.0, 0.4, 7.4), Eye.PPM.x], [Vector3(9.5, 0.4, 7.6), 46.0], [Vector3(17.5, 0.4, 7.0), 46.0], [Vector3(3.0, 0.4, 2.0), 40.0], [Vector3(20.0, 0.4, 2.0), 40.0], [Vector3(3.0, 0.4, 13.0), 40.0], [Vector3(20.0, 0.4, 13.0), 40.0]]:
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


## Friend, enemy and wagon behind every house in turn, two of the three with nobody chosen. H on: every house in front of them opens, no other
## one does, and they look exactly as they would without any house. H off: all houses are whole and a bright shape in the colour of the side
## stands out from the tiles. Then the round window of the cursor and the contours of empty tiles.
func _windows() -> void:
	var v: int = int(args.get("view", "0"))
	scene.set_view(v, true)
	var eye: Eye = scene.stage.eye
	var roofs: RefCounted = scene.stage.roofs
	var ids: Array[String] = ["hero", "runner", "wagon2"]
	var places: Array[Array] = [[], [], []]
	for t: Vector2i in scene.game.state.grid.cells:
		if scene.ground.solid(t) or scene.ground.deep(t) or scene.game.state.unit_at(t) != null:
			continue
		eye.look(scene.ground.stand(t), 40.0, true)
		var p: Vector3 = scene.ground.stand(t)
		for i: int in range(3):
			roofs._look({"x": Vector4(p.x, p.y, p.z, 0.42 if i == 2 else 0.20)}, eye.camera.global_position)
			if int(roofs.masked["x"]) >= roofs.ENOUGH:
				places[i].append(t)
	var only: int = int(args.get("who", "-1"))       # 0 friend, 1 enemy, 2 wagon, 3 contours and cursor: one per run, side by side
	var hero_places: Array = places[0].duplicate()
	for i: int in range(3):
		if only >= 0 and only != i:
			places[i].clear()
		if args.has("half"):                        # every other place, for two runs side by side
			places[i] = range(places[i].size()).filter(func(k: int) -> bool: return k % 2 == int(args["half"])).map(func(k: int) -> Vector2i: return places[i][k])
	var opened: Array[int] = [0, 0, 0]
	var clear: Array[int] = [0, 0, 0]
	var vivid: Array[int] = [0, 0, 0]
	var strange: int = 0
	var weakest: Array[float] = [9.0, 9.0, 9.0]
	var least: float = 1.0
	for on: bool in [true, false]:
		if on != scene.stage.cuts.auto:
			await _hit(ui.cut_key, "windows")
			_ok(scene.stage.cuts.auto == on, "the key shuts the houses")
			await _sit(0.6)
			_ok(not roofs.any() and not scene.stage.cuts.any(), "every house is whole again")
		for i: int in range(3):
			for k: int in range(places[i].size()):
				var t: Vector2i = places[i][k]
				var a: Actor = scene.actors[ids[i]]
				eye.look(scene.ground.stand(t), 40.0, true)
				_put(ids[i], t)
				roofs._last.clear()                    # this check asks about other places in between
				if i == 0:
					scene.selection.inspect(t)
				await _sit(0.14)
				if on:
					var all_open: Callable = func() -> bool: return not (roofs.behind.get(a.id, []) as Array).is_empty() and (roofs.behind[a.id] as Array).all(func(h: int) -> bool: return roofs.share[h] >= 1.0)
					var full: bool = await _until(all_open, 2.0)
					opened[i] += int(full)
					var need: Dictionary = {}
					for who: Variant in roofs.behind:
						for h: int in roofs.behind[who]:
							need[h] = true
					await _until(func() -> bool: return range(roofs.share.size()).all(func(h: int) -> bool: return need.has(h) or roofs.share[h] <= 0.0), 2.0)
					for h: int in range(roofs.share.size()):
						strange += int(roofs.share[h] > 0.0 and not need.has(h))
					var same: float = await _true_look(a)
					least = minf(least, same)
					clear[i] += int(same > 0.75)
					if not full or same <= 0.75:
						print("  no clear view of %s at %s: %.2f of the figure, houses %s" % [a.id, t, same, roofs.behind.get(a.id)])
						await _picture("dim_%s_%d_%d" % [a.id, t.x, t.y])
				else:
					await _until(func() -> bool: return a.loud > 0.999, 1.0)
					var c: float = await _stands_out(a, i)
					weakest[i] = minf(weakest[i], c)
					vivid[i] += int(c > 0.14)
					if c <= 0.14:
						print("  no bright shape of %s at %s: %.2f" % [a.id, t, c])
						await _picture("pale_%s_%d_%d" % [a.id, t.x, t.y])
				if k == 1:
					await _picture(("window" if on else "shape") + "_" + a.id)
				if i == 0:
					scene.selection.reset()
				_put(ids[i], scene.game.state.units[ids[i]].home)
	eye.frame(scene.WHOLE, true)                       # the houses are whole: a wheel or a sword that they hide is as bright as a whole figure
	await _sit(0.6)
	var touched: int = 0
	for a: Actor in scene.actors.values():
		if not (roofs.behind.get(a.id, []) as Array).is_empty() or not (roofs.grazed.get(a.id, []) as Array).is_empty():
			touched += 1
			_ok(a.loud > 0.999, "%s: whatever a house hides of it is bright" % a.id)
	_ok(touched > 0, "%d stand at a house from the start" % touched)
	var many: Array[int] = [places[0].size(), places[1].size(), places[2].size()]
	_ok((many.min() > 0 or only >= 0) and opened == many, "%s places behind houses, open at %s" % [many, opened])
	_ok(clear == many, "clear view at %s of %s" % [clear, many])
	_ok(strange == 0, "%d houses open for nobody" % strange)
	_ok(vivid == many, "bright shapes at %s of %s" % [vivid, many])
	print("[ROOFS] %s: places %s (friend, enemy, wagon); houses open %s, clear view %s (least %.2f of the figure), open for nobody %d; H off: bright shapes %s, weakest contrast %.2f %.2f %.2f" % [scene.view_name(), many, opened, clear, least, strange, vivid, weakest[0], weakest[1], weakest[2]])
	if only < 0 or only == 3:
		await _contours(false)
	await _key(KEY_H)
	_ok(scene.stage.cuts.auto, "H opens them again")
	await _sit(0.8)
	if only >= 0 and only != 3:
		return
	await _contours(true)
	if not finger:                                 # an empty tile under the cursor behind a whole house
		var tried: int = 0
		var found: int = 0
		scene.selection.reset()
		for t: Vector2i in hero_places:
			if tried >= 5:
				break
			eye.look(scene.ground.stand(t), 40.0, true)
			await _sit(1.2)
			if not roofs.hides(scene.ground.center(t) + Vector3(0.0, 0.3, 0.0), eye.camera.global_position) or scene.stage.cuts.behind(scene.ground.center(t), eye.camera.global_position) == "":
				continue
			var c: Vector2 = scene.marks.spot(scene.ground.center(t))
			if not _free_spot(c) or scene.resolve(c) != t:
				continue
			_motion(c, Vector2.ZERO, false)
			await _sit(0.6)
			tried += 1
			found += int(scene.stage.cuts.any() and await _pixels_change(scene.ground.center(t) + Vector3(0.0, 0.52, 0.0)))
		_ok(tried == found, "round windows of the cursor: %d of %d" % [found, tried])
		print("[CURSOR] empty tiles behind whole houses %d, round windows %d" % [tried, found])


## Nobody stands there, but it can be reached: its contour shows through a whole house, and only through a whole one.
func _contours(on: bool) -> void:
	var eye: Eye = scene.stage.eye
	eye.look(scene.HOME, 40.0, true)
	await _sit(1.0)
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
			var at: Vector3 = scene.ground.center(t) + Vector3(0.0, 0.04, 0.0)
			var covered: bool = scene.stage.roofs.hides(at, eye.camera.global_position) and scene.stage.roofs.hides(at + Vector3(-0.3, 0.0, 0.0), eye.camera.global_position)
			if reach and covered and not seen.has(t):
				wrongly += 1
		for t: Vector2i in seen:
			ghosts += 1
			if not scene.selection.moves.has(t) and not scene.tiles._kind.has(2):
				wrongly += 1
		if id == "rider":
			await _picture("contours" if on else "contours_shut")
		await _hit(ui.cancel, "back")
		await _sit(0.3)
		_ok(scene.tiles.ghosts().is_empty(), "no contour is left behind")
	_ok((ghosts > 0 or on) and wrongly == 0, "%d hidden tiles with a contour, %d wrong" % [ghosts, wrongly])
	print("[CONTOURS] H %s: hidden tiles %d, wrong %d" % ["on" if on else "off", ghosts, wrongly])


func _patch_of(a: Actor) -> Rect2i:
	var c: Vector2 = scene.stage.eye.camera.unproject_position(a.chest())
	return Rect2i(Vector2i(c) - Vector2i(66, 100), Vector2i(132, 200)).intersection(Rect2i(Vector2i.ZERO, scene.viewport.size))


func _shoot(patch: Rect2i) -> Image:
	await _frames(1)
	await RenderingServer.frame_post_draw
	return scene.viewport.get_texture().get_image().get_region(patch)


## The share of a figure that looks just as it would if there were no house at all.
func _true_look(a: Actor) -> float:
	var patch: Rect2i = _patch_of(a)
	get_tree().paused = true                       # nobody breathes between the two pictures
	var one: Image = await _shoot(patch)
	var away: Array[Node] = scene.stage.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and n.visible and (n as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and (String(n.name).begins_with("house") or scene.stage.roofs.films.any(func(f: Array) -> bool: return f[0] == n)))
	for n: Node in away:
		(n as MeshInstance3D).visible = false
	var two: Image = await _shoot(patch)
	var calm: Variant = a._mat.get_shader_parameter("flash")
	a._mat.set_shader_parameter("flash", Color(0.0, 0.0, 1.0, 1.0))      # its own pixels and nothing of the floor between the wheels
	var three: Image = await _shoot(patch)
	a._mat.set_shader_parameter("flash", calm)
	for n: Node in away:
		(n as MeshInstance3D).visible = true
	get_tree().paused = false
	var all: int = 0
	var same: int = 0
	for y: int in range(0, patch.size.y, 2):
		for x: int in range(0, patch.size.x, 2):
			var p: Color = one.get_pixel(x, y)
			var q: Color = two.get_pixel(x, y)
			var o: Color = three.get_pixel(x, y)
			if absf(o.r - q.r) + absf(o.g - q.g) + absf(o.b - q.b) > 0.15:
				all += 1
				same += int(absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) < 0.10)
	return float(same) / float(maxi(1, all))


## How far the shape of somebody behind a whole house stands out from the tiles it is drawn on (mean difference per channel), 0 when its colour
## is not the one of its side (blue, red, gold) or when the dark outline is missing.
func _stands_out(a: Actor, side: int) -> float:
	var patch: Rect2i = _patch_of(a)
	get_tree().paused = true
	var tone: Color = a._veil.get_shader_parameter("tone")
	var one: Image = await _shoot(patch)
	a._veil.set_shader_parameter("tone", Color(tone, 0.0))
	if a is Wagon:                                 # its outline is a pass of its own
		(a as Wagon)._hull.set_shader_parameter("loud", 0.0)
	var two: Image = await _shoot(patch)
	a._veil.set_shader_parameter("tone", tone)
	if a is Wagon:
		(a as Wagon)._hull.set_shader_parameter("loud", a.loud)
	get_tree().paused = false
	var n: int = 0
	var far: float = 0.0
	var dark: int = 0
	var mean: Vector3 = Vector3.ZERO
	for y: int in range(0, patch.size.y, 2):
		for x: int in range(0, patch.size.x, 2):
			var p: Color = one.get_pixel(x, y)
			var q: Color = two.get_pixel(x, y)
			var d: float = (absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b)) / 3.0
			if d > 0.02:
				n += 1
				far += d
				if p.get_luminance() < 0.12 and q.get_luminance() > p.get_luminance() + 0.05:
					dark += 1
				elif p.get_luminance() > 0.12:            # the outline is dark for everybody
					mean += Vector3(p.r, p.g, p.b)
	if int(scene.stage.roofs.masked.get(a.id, 0)) < 4:      # only an arm or a sword is hidden: that bit is there and has its outline
		return far / float(n) if n >= 12 and dark > 0 else 0.0
	if n < 40 or dark < n / 25:
		return 0.0
	var right: bool = [mean.z > mean.x * 1.25, mean.x > mean.y * 1.5 and mean.x > mean.z * 1.8, mean.x > mean.y * 1.1 and mean.y > mean.z * 1.4][side]
	return far / float(n) if right else 0.0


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
	_put("hero", Vector2i(5, 8))                  # next to the shield bearer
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
	_put("wbow", Vector2i(3, 6))
	await _tap_tile(game.state.units["wheal"].pos)
	await _tap_tile(game.state.units["wheal"].pos)
	await _tap_tile(game.state.units["wbow"].pos)
	_ok(ui.forecast.visible and scene.selection.pending.get("kind", "") == "heal", "the staff is offered")
	await _picture("staff")
	await _hit(ui.forecast.go, "heal")
	await _still()
	_ok(game.state.units["wbow"].hp > 9, "the staff heals")
	game.state.units["wagon2"].hp = 20
	_put("wagon2", game.state.units["wagon2"].pos)
	await _obey({"unit": "eheal", "to": Vector2i(3, 8), "target": Vector2i(3, 7), "slot": game.state.units["eheal"].equipped, "art": ""}, 1)
	_ok(game.state.units["wagon2"].hp > 20, "a staff mends a wagon")
	for t: Vector2i in game.state.grid.cells:
		_ok(ui.TERRAINS.has(game.state.grid.tile(t).terrain), "a name for %s" % t)
	# left in the middle and taken up again
	var there: Battle = Battle.new(scene.war())
	_ok(scene.Suspend.resume(there, ui.slot) and there.state.snapshot() == game.state.snapshot(), "the battle can be left and taken up again")


# --- Forecasts without foresight, and the bag ----------------------------------------------------------------------

const Combat := preload("res://scripts/core/battle_actions.gd")
const Sheet := preload("res://scenes/map_v8_hd2d/screens/unit_sheet.gd")


## Every word that stands on the plates and the sheets in the next pictures.
func _words() -> Array:
	ui.Ink.words.clear()
	ui.Ink.auditing = true
	for c: Control in [ui._plates, ui._shield, ui.forecast._ink, ui.dossier, ui.dossier.roll, ui.past]:
		c.queue_redraw()
	for b: Control in ui._dialog_taps:
		b.queue_redraw()
	await _frames(2)
	ui.Ink.auditing = false
	var over: Array = ui.Ink.words.filter(func(w: Dictionary) -> bool: return w["over"]).map(func(w: Dictionary) -> String: return w["text"])
	_ok(over.is_empty(), "words that do not fit: %s" % [over])
	var out: Array = ui.Ink.words.map(func(w: Dictionary) -> String: return w["text"])
	ui.Ink.words.clear()
	return out


func _foe() -> String:
	return _rival if _rival != "" else ("winch" if scene.conquest else "runner")


## The hero at home (5, 8), three steps from a foe who stands alone, the same in every copy of the battle.
func _face_off(b: Battle, seed_: int, hp: int) -> void:
	b.state.units[_foe()].pos = Vector2i(8, 9)
	b.state.units[_foe()].hp = hp
	if args["run"] == "nominal" and not scene.conquest:      # nobody in the normal battle can be missed by the hero: a lucky foe
		b.state.units[_foe()].stats.lck = 30
	b.state.rng.seed = seed_


func _aim_at(from: Vector2i) -> Dictionary:
	await _tap_tile(scene.game.state.units["hero"].pos)
	await _tap_tile(from)
	await _tap_tile(Vector2i(8, 9))
	await _sit(0.9)
	_ok(scene.selection.unit != null and scene.selection.unit.id == "hero", "the hero is chosen")
	return scene.selection.pending.duplicate(true)


func _strikes(from: int, who: String) -> Array:
	return _events.slice(from).filter(func(e: Dictionary) -> bool: return e["kind"] == "strike" and e["unit"] == who)


func _nominal() -> void:
	_rival = "south_blade" if scene.conquest else ""      # 85 to hit, as the data has it
	var foe: String = _foe()
	var at: Vector2i = Vector2i(7, 9)
	# 1. a blow that would kill by its numbers and misses in truth, and a longer exchange that begins with a miss
	for hp: int in [6, 0]:
		var full: int = int(scene.game.state.units[foe].stats.hp)
		var life: int = hp if hp > 0 else full
		var luck: int = -1
		for k: int in range(4000):
			var probe: Battle = Battle.new(scene.war())
			_face_off(probe, k, life)
			if not probe.act("hero", at, Vector2i(8, 9)):
				break
			var blows: Array = probe.state.events.filter(func(e: Dictionary) -> bool: return e["kind"] == "strike")
			if blows.size() >= 2 and not blows[0]["hit"] and blows[1]["unit"] == foe and blows[1]["hit"] and probe.state.units["hero"].alive():
				luck = k
				break
		if not _ok(luck >= 0, "a seed whose first blow misses and whose reply lands"):
			return
		await _fresh(func(b: Battle) -> void: _face_off(b, luck, life))
		var game: Battle = scene.game
		for u: Unit in [game.state.units["hero"], game.state.units[foe]]:
			_put(u.id, u.pos)
		var plan: Dictionary = await _aim_at(at)
		if not _ok(plan.get("kind", "") == "attack" and int(plan["attack"]["hit"]) < 100, "a forecast with less than 100: %s" % [plan.get("attack", {})]):
			return
		var m: Dictionary = ui.forecast.model
		var dealt: int = int(plan["attack"]["damage"])
		_ok(dealt > 0 and m["rows"][0]["label"] == "攻撃" and m["rows"][0]["value"] == str(dealt), "the first arrow shows the damage of a hit: %s" % [m["rows"]])
		_ok(int(m["right"]["after"]) == int(plan["target_hp"]) and int(m["right"]["after"]) <= maxi(0, life - dealt), "the bar counts the hit: %d of %d" % [m["right"]["after"], life])
		var words: Array = await _words()
		var b: Dictionary = plan["counter"]
		_ok(m["right"]["cells"][0]["value"] == str(int(b["damage"])) and m["right"]["cells"][1]["value"] == str(int(b["hit"])) and m["right"]["cells"][2]["value"] == str(int(b["crit"])), "damage, hit and crit of the reply on the right: %s" % [m["right"]["cells"]])
		if hp > 0:
			_ok(int(plan["target_hp"]) == 0 and not plan["countered"] and plan["can_reply"], "killed by the numbers, no reply in the exchange")
			_ok(m["right"].get("risk", false) and words.has("外した場合の反撃") and words.has("反撃ダメージ") and words.has("反撃命中") and words.has("反撃必殺"), "the risk after a miss is written on the right")
			_ok(m["rows"].all(func(row: Dictionary) -> bool: return row["ours"]) and int(m["left"]["after"]) == game.state.units["hero"].hp, "and is in no arrow and in no bar")
		else:
			_ok(plan["countered"] and not m["right"].get("risk", false) and not words.has("外した場合の反撃"), "an exchange with a reply has no separate risk")
		await _fits("the forecast")
		await _picture("nominal_%s" % ("risk" if hp > 0 else "reply"))
		var mine: int = game.state.units["hero"].hp
		var seen: int = _events.size()
		await _hit(ui.forecast.go, "go")
		await _still()
		var ours: Array = _strikes(seen, "hero")
		var theirs: Array = _strikes(seen, foe)
		_ok(not ours.is_empty() and not ours[0]["hit"] and not theirs.is_empty() and theirs[0]["hit"], "in truth it misses, and the reply lands")
		_ok(game.state.units["hero"].hp < mine and (hp == 0 or int(theirs[0]["amount"]) in [int(b["damage"]), 3 * int(b["damage"])]), "the reply costs life: %d → %d" % [mine, game.state.units["hero"].hp])
		_ok(twin.act("hero", at, Vector2i(8, 9)) and twin.state.snapshot() == game.state.snapshot(), "the twin battle agrees")
		print("[NOMINAL] seed %d, hit %d, foretold %d, in truth %s, reply %s" % [luck, plan["attack"]["hit"], dealt, ours.map(func(e: Dictionary) -> int: return e["amount"]), theirs.map(func(e: Dictionary) -> int: return e["amount"])])
	# 2. nobody who could strike back: a dash as before
	_rival = ""
	foe = _foe()
	for case: String in ["far", "bare", "broken", "sure"]:
		await _fresh(func(b: Battle) -> void:
			_face_off(b, 1, 6)
			var u: Unit = b.state.units[foe]
			var h: Unit = b.state.units["hero"]
			if case == "far":
				b.state.units["wbow"].pos = Vector2i(5, 7)
			elif case == "bare":
				u.equipped = -1
			elif case == "broken":
				u.broken = 1
			else:                                  # a weapon with the advantage that cannot miss: broken for certain
				h.inventory[0] = b.data.new_item("iron_lance" if u.weapon().family == "sword" else ("iron_axe" if u.weapon().family == "lance" else "iron_sword"))
				h.job = h.job.duplicate()
				h.job.families = ["sword", "lance", "axe"]
				h.proficiency["lance"] = 999.0
				h.proficiency["axe"] = 999.0
				h.stats.skl = 90
				u.hp = int(u.stats.hp))
		for id: String in ["hero", "wbow", foe]:
			_put(id, scene.game.state.units[id].pos)
		if case == "far":
			await _tap_tile(Vector2i(5, 7))
			await _tap_tile(Vector2i(6, 9))
			await _tap_tile(Vector2i(8, 9))
			await _sit(0.6)
		else:
			await _aim_at(at)
		var plan: Dictionary = scene.selection.pending
		if not _ok(plan.get("kind", "") == "attack", "%s: a forecast" % case):
			continue
		_ok(plan["unit"] == ("wbow" if case == "far" else "hero") and not plan["can_reply"], "%s: no reply by the rules" % case)
		if case == "sure":
			_ok(int(plan["attack"]["hit"]) == 100 and plan["target_broken"], "sure: broken for certain")
		var cells: Array = ui.forecast.model["right"]["cells"]
		_ok(cells.all(func(cell: Dictionary) -> bool: return cell["value"] == "—") and not ui.forecast.model["right"].get("risk", false), "%s: dashes on the right" % case)
		var words: Array = await _words()
		_ok(not words.has("外した場合の反撃"), "%s: and no risk" % case)
		if case == "bare":
			_ok(words.has("装備なし"), "empty hands are named in the forecast")
			await _picture("nominal_bare")


## A place to walk to where nobody of ours stands next to it.
func _lonely(id: String) -> Vector2i:
	var st: RefCounted = scene.game.state
	var best: Vector2i = NONE
	var area: Dictionary = st.destinations(st.units[id])
	for t: Vector2i in area:
		if t != st.units[id].pos and not st.adjacent_ally(st.units[id], t) and st.grid.tile(t).terrain in ["wet_cobble", "market_street"] and (best == NONE or Battle.Grid.distance(t, Vector2i(7, 8)) < Battle.Grid.distance(best, Vector2i(7, 8))):
			best = t
	return best


func _open_bag() -> void:
	_ok(ui.tools.visible and ui.tools.label == "持ち物", "the bag is offered")
	await _hit(ui.tools, "bag")
	_ok(ui.dialog == "item", "the bag opens")
	_cross(ui._shield.get_node("Key_dialog_close"), ui.dialog_box())


func _accept_word() -> String:
	return ui._shield.get_node("Key_accept").label


## What the strip says must be what the rules would say of somebody who really holds this (slot of the rules; -3: nothing).
func _strip_says(id: String, what: int) -> void:
	await _sit(0.4)
	var real: Battle = Battle.new(scene.war())
	real.state.restore(scene.game.state.snapshot())
	if what != -1:
		_ok(real.equip_from(id, scene.game.state.units[id].pos, what), "the rules allow it")
	var u: Unit = real.state.units[id]
	var f: Dictionary = Sheet.figures(real.state, u)
	var words: Array = await _words()
	_ok(words.has(str(u.weapon().get("name", "装備なし"))), "the strip names %s" % u.weapon().get("name", "装備なし"))
	for key: String in ["attack", "hit", "speed", "avoid"]:
		_ok(words.has(str(f.get(key, "－"))), "the strip: %s %s" % [key, f.get(key, "－")])
	_ok(words.has("仮装備") == (scene.selection.gear != -1), "and says whether it is only tried on")


func _untouched(before: Dictionary, size_: int, left: int, when: String) -> void:
	_ok(scene.game.state.snapshot() == before and scene.game.history.size() == size_ and scene.game.rewinds == left, "%s: the battle, its history and the turns back are as they were" % when)


func _gear() -> void:
	await _fresh(func(_b: Battle) -> void: pass)
	var game: Battle = scene.game
	var rider: Unit = game.state.units["rider"]
	var first: Dictionary = game.state.snapshot()
	var steel: String = rider.weapon(1)["name"]
	var iron: String = rider.weapon(0)["name"]
	var to: Vector2i = _lonely("rider")
	# 1. walk, another lance, back: nothing has happened
	await _tap_tile(rider.pos)
	_ok(ui.tools.visible and rider.hp == int(rider.stats.hp) and ui.usable().is_empty(), "the bag is there before walking, with nothing to drink")
	await _strip_says("rider", -1)
	await _tap_tile(to)
	_ok(not ui.trade.visible and not ui.supply.visible, "nobody stands next to %s" % to)
	await _open_bag()
	var rows: Array = ui._dialog_taps.filter(func(b: Tap) -> bool: return str(b.name).begins_with("Key_row_"))
	_ok(rows.size() == rider.inventory.size() and rows.all(func(b: Tap) -> bool: return b.size.y >= 112.0), "a row for each of the %d things" % rows.size())
	await _dialog("row_0")
	_ok(_accept_word() == "装備を外す" and not ui._shield.get_node("Key_accept").disabled, "what is in hand can be put away")
	await _dialog("row_2")
	_ok(_accept_word() == "使う" and ui._shield.get_node("Key_accept").disabled, "a draught without a wound cannot be used")
	await _dialog("row_1")
	_ok(_accept_word() == "装備する", "another weapon can be wielded")
	var words: Array = await _words()
	_ok(words.has("装備中") and words.any(func(w: String) -> bool: return w.contains("攻撃 ") and w.contains("→")), "the bag says what changes")
	await _sit(0.3)
	await _picture("gear_bag")
	await _dialog("accept")
	_ok(ui.dialog == "" and scene.selection.gear == 1 and scene.selection.pending["slot"] == 1 and scene.selection.destination == to, "tried on, still at the same square")
	_untouched(first, 0, 3, "tried on")
	await _strip_says("rider", 1)
	_ok(scene.tiles != null and scene._whole_reach() == Combat.range_from(game.state, rider, {to: 0}, 1), "the reach on the floor is the one of this weapon from here")
	await _picture("gear_tried")
	await _hit(ui.detail, "detail")
	words = await _words()
	_ok(ui.dossier.visible and words.has("仮装備と地形") and words.has(steel), "the sheet knows it, too")
	await _hit(ui.dossier.close_key, "close")
	_ok(scene.selection.gear == 1, "and looking does not drop it")
	await _hit(ui.cancel, "back")
	_ok(scene.selection.unit == rider and scene.selection.destination == NONE and scene.selection.gear == -1 and scene.selection.pending.is_empty(), "back: neither walk nor weapon")
	_untouched(first, 0, 3, "back")
	await _strip_says("rider", -1)
	_ok(_figures_stand(), "the figure has not moved")
	await _hit(ui.cancel, "back")
	# 2. tried on before walking, then a walk and the wait: one line of history
	await _tap_tile(rider.pos)
	await _open_bag()
	await _dialog("row_1")
	await _dialog("accept")
	_ok(scene.selection.gear == 1 and scene.selection.destination == NONE and ui.finish.label == "待機", "tried on before walking: the wait is offered at once")
	await _tap_tile(to)
	_ok(scene.selection.pending["slot"] == 1, "it stays on while a square is chosen")
	await _hit(ui.finish, "wait")
	await _still()
	_ok(twin.act("rider", to, NONE, 1) and twin.state.snapshot() == game.state.snapshot() and game.history.size() == 1, "walk, weapon and wait are one order")
	_ok(rider.weapon()["name"] == steel and rider.acted, "and it is in hand")
	_ok(ui.told(game.history[0]) == "%s：%sに持ち替えて待機" % [rider.title, steel], "the history says: " + ui.told(game.history[0]))
	# 3. a weapon that was only looked at in a forecast is not put on by the wait
	await _fresh(func(b: Battle) -> void: _face_off(b, 1, int(b.state.units[_foe()].stats.hp)))
	game = scene.game
	for id: String in ["hero", _foe()]:
		_put(id, game.state.units[id].pos)
	await _tap_tile(Vector2i(5, 8))
	await _tap_tile(Vector2i(7, 9))
	await _tap_tile(Vector2i(8, 9))
	if ui.forecast.newer.visible:
		await _hit(ui.forecast.newer, "next weapon")
	await _hit(ui.forecast.back, "back")
	_ok(scene.selection.pending.get("kind", "") == "wait" and scene.selection.pending["slot"] == -1, "back from the forecast: a wait that changes nothing")
	await _hit(ui.finish, "wait")
	await _still()
	_ok(twin.act("hero", Vector2i(7, 9)) and twin.state.snapshot() == game.state.snapshot(), "the twin battle agrees on the plain wait")
	_ok(ui.told(game.history[0]).ends_with("：待機"), "the history says: " + ui.told(game.history[0]))
	# 4. after a deal the walk is settled: changes are carried out at once, and everything else stays open
	await _fresh(func(b: Battle) -> void:
		_face_off(b, 3, int(b.state.units[_foe()].stats.hp))
		b.state.units["wshield"].pos = Vector2i(7, 8))
	game = scene.game
	for id: String in ["hero", "wshield", _foe()]:
		_put(id, game.state.units[id].pos)
	var hero: Unit = game.state.units["hero"]
	await _tap_tile(Vector2i(5, 8))
	await _tap_tile(Vector2i(7, 9))
	await _open_bag()
	await _dialog("row_0")
	await _dialog("accept")
	_ok(scene.selection.gear == Battle.UNEQUIP, "empty hands are only tried on")
	await _hit(ui.trade, "trade")
	await _hit(ui.exchange.own[1], "own 1")
	await _hit(ui.exchange.other[4], "a free place")
	await _hit(ui.exchange.close_key, "close")
	await _still()
	_ok(hero.move_locked and hero.pos == Vector2i(7, 9) and hero.equipped == 0 and scene.selection.gear == -1, "the deal settles the walk and nothing else")
	_ok(scene.hud.notice.contains("取り消されました"), "and it is said that the trial is over: " + scene.hud.notice)
	_ok(twin.trade("hero", Vector2i(7, 9), "wshield", 1, -1) and twin.state.snapshot() == game.state.snapshot(), "the twin battle agrees on the deal")
	await _open_bag()
	words = await _words()
	_ok(words.has("移動は確定済みです"), "the bag says that the walk is settled")
	await _dialog("row_0")
	await _dialog("accept")
	await _still()
	_ok(hero.equipped == -1 and not hero.acted and scene.selection.unit == hero, "put away at once, the order stays open")
	_ok(twin.equip_from("hero", Vector2i(7, 9), Battle.UNEQUIP) and twin.state.snapshot() == game.state.snapshot(), "the twin battle agrees on empty hands")
	_ok(ui.told(game.history[-1]) == hero.title + "：装備を外す", "the history says: " + ui.told(game.history[-1]))
	await _strip_says("hero", -1)
	_ok(ui.trade.visible and ui.finish.label == "待機", "another deal and the wait stay open")
	await _picture("gear_locked_bare")
	await _open_bag()
	await _dialog("row_0")
	_ok(_accept_word() == "装備する", "it can be taken up again")
	await _dialog("accept")
	await _still()
	_ok(hero.equipped == 0 and twin.equip_from("hero", Vector2i(7, 9), 0) and twin.state.snapshot() == game.state.snapshot(), "and is")
	_ok(ui.told(game.history[-1]).ends_with("を装備"), "the history says: " + ui.told(game.history[-1]))
	await _open_bag()
	await _dialog("row_0")
	await _dialog("accept")
	await _still()
	twin.equip_from("hero", Vector2i(7, 9), Battle.UNEQUIP)
	await _tap_tile(Vector2i(8, 9))
	_ok(scene.selection.pending.get("kind", "") == "attack" and scene.selection.pending["slot"] == 0 and ui.forecast.model["left"]["item"] == hero.weapon(0)["name"], "with empty hands an enemy is attacked with a named weapon")
	await _hit(ui.forecast.go, "go")
	await _still()
	_ok(hero.acted and twin.act("hero", Vector2i(7, 9), Vector2i(8, 9), 0) and twin.state.snapshot() == game.state.snapshot(), "the twin battle agrees on the blow")
	await _hit(ui.rewind, "rewind")
	await _sit(0.5)
	words = await _words()
	_ok(words.has(hero.title + "：装備を外す"), "the scroll shows it: %s" % [words])
	await _picture("gear_history")
	await _hit(ui._shield.get_node("Key_dialog_close"), "close")
	print("[GEAR] tried on and taken back; before and after walking; settled by a deal: %s / %s" % [iron, steel])


func _bare() -> void:
	var at: Vector2i = Vector2i(6, 9)
	var foe: String = _foe()
	var setup: Callable = func(b: Battle) -> void:
		b.state.units[foe].pos = Vector2i(8, 9)
		b.state.units[foe].active = true
	await _fresh(setup)
	var game: Battle = scene.game
	for id: String in ["wshield", foe]:
		_put(id, game.state.units[id].pos)
	var tank: Unit = game.state.units["wshield"]
	var first: Dictionary = game.state.snapshot()
	# the same wait with the axe in hand: this one strikes back
	var armed: Battle = Battle.new(scene.war())
	setup.call(armed)
	armed.act("wshield", at)
	armed.end_turn()
	var replies: Array = [0]
	armed.changed.connect(func(events: Array) -> void: replies[0] += events.filter(func(e: Dictionary) -> bool: return e["kind"] == "strike" and e["unit"] == "wshield").size())
	while armed.enemy_step():
		pass
	_ok(replies[0] > 0, "with the axe in hand there are %d replies" % replies[0])
	await _tap_tile(tank.pos)
	await _tap_tile(at)
	await _open_bag()
	await _dialog("row_0")
	_ok(_accept_word() == "装備を外す", "the axe can be put away")
	await _sit(0.3)
	await _picture("bare_bag")
	await _dialog("accept")
	_ok(scene.selection.pending["slot"] == Battle.UNEQUIP and (scene._whole_reach() as Dictionary).is_empty(), "empty hands, no reach")
	_untouched(first, 0, 3, "empty hands tried on")
	await _strip_says("wshield", Battle.UNEQUIP)
	await _picture("bare_strip")
	await _hit(ui.finish, "wait")
	await _still()
	var bag: Array = tank.inventory.duplicate(true)
	_ok(tank.equipped == -1 and tank.acted and tank.pos == at and game.history.size() == 1, "waits with empty hands, one line of history")
	_ok(bag == first["units"]["wshield"]["inventory"], "the bag keeps its order")
	_ok(twin.act("wshield", at, NONE, Battle.UNEQUIP) and twin.state.snapshot() == game.state.snapshot(), "the twin battle agrees")
	_ok(ui.told(game.history[0]) == tank.title + "：装備を外して待機", "the history says: " + ui.told(game.history[0]))
	await _leave_and_return("waiting with empty hands")
	game = scene.game
	tank = game.state.units["wshield"]
	_ok(tank.equipped == -1, "still empty hands from the slot")
	await _open_sheet("wshield")
	var words: Array = await _words()
	_ok(words.any(func(w: String) -> bool: return w.begins_with("装備なし")) and not words.has("装備"), "the sheet says that nothing is in hand")
	await _fits("the sheet of empty hands")
	await _picture("bare_sheet")
	await _hit(ui.dossier.close_key, "close")
	await _hit(ui.cancel, "back")
	# the enemy's turn
	var seen: int = _events.size()
	await _end_turn(1)
	twin.end_turn()
	while twin.enemy_step():
		pass
	var after: Dictionary = game.state.snapshot()
	_ok(twin.state.snapshot() == after, "the twin battle agrees after the enemy's turn")
	var blows: int = _events.slice(seen).filter(func(e: Dictionary) -> bool: return e["kind"] == "strike" and e["target"] == "wshield").size()
	_ok(blows > 0 and _strikes(seen, "wshield").is_empty(), "%d blows against empty hands, no reply" % blows)
	_ok(tank.alive() and tank.equipped == -1, "and the hands stay empty")
	_board_agrees("turn 2")
	await _leave_and_return("after the enemy's turn")
	game = scene.game
	# time back to before the wait, and the same once more
	await _hit(ui.rewind, "rewind")
	await _sit(0.4)
	await _until(func() -> bool: return ui.past.settled(), 2.0)
	for i: int in range(12):                       # the oldest line is at the end of the scroll
		if ui.past.box(0).end.y <= ui.past.size.y:
			break
		await _drag(ui.past.global_position + ui.past.size * Vector2(0.4, 0.8), Vector2(0.0, -ui.past.size.y * 0.55))
		await _until(func() -> bool: return ui.past.settled(), 2.0)
	words = await _words()
	_ok(words.has(game.state.units["wshield"].title + "：装備を外して待機"), "the scroll shows the wait with empty hands")
	await _picture("bare_history")
	await _hit(ui._shield.get_node("Key_dialog_close"), "close")
	await _wind_back(0, 2)
	twin.rewind(0)
	_ok(game.state.snapshot() == first and twin.state.snapshot() == first, "back: the axe is in hand, the walk not done")
	_ok(game.state.units["wshield"].equipped == 0, "armed again")
	await _leave_and_return("after the turn back")
	game = scene.game
	await _tap_tile(game.state.units["wshield"].pos)
	await _strip_says("wshield", -1)
	await _tap_tile(at)
	await _open_bag()
	await _dialog("row_0")
	await _dialog("accept")
	await _hit(ui.finish, "wait")
	await _still()
	await _end_turn(1)
	_ok(game.state.snapshot() == after, "the same orders bring the same turn, blow by blow")
	print("[BARE] %d blows taken without a reply (armed: %d replies); slot, time and repetition agree" % [blows, replies[0]])


# --- Frame times --------------------------------------------------------------------------------------------------

func _bench() -> void:
	await _still()
	scene.stage.cuts.auto = not args.has("shut")
	if args.has("brief"):                          # only the picture that the graphics card limits, for comparing
		scene.stage.eye.frame(scene.WHOLE, true)
		await _sit(1.0)
		await _time("the whole quarter", 6.0)
		return
	var all: PackedFloat32Array = PackedFloat32Array()
	for v: int in range(3):
		scene.set_view(v, true)
		all.append_array(await _time("board at rest, " + scene.view_name(), 3.0))
	scene.set_view(0, true)
	scene.stage.eye.frame(scene.WHOLE, true)
	all.append_array(await _time("the whole quarter", 3.0))
	for i: int in range(3):
		scene.stage.eye.smoothing = 2.0
		scene.stage.eye.look([Vector3(4.5, 0.4, 6.0), Vector3(19.0, 0.4, 7.4), scene.HOME][i], [38.0, 50.0, 34.0][i])
		all.append_array(await _time("camera travels %d" % i, 2.0))
	await _hit(ui.danger, "danger")
	all.append_array(await _time("danger zone", 2.0))
	await _hit(ui.danger, "danger")
	scene.game.toggle_bridge("hero", "canal")
	all.append_array(await _time("the bridge comes down", 20.0, true))
	scene.game.end_turn()
	all.append_array(await _time("the wagons roll", 20.0, true))
	for i: int in range(0 if scene.conquest else ui.CASES.size()):      # the prepared blows belong to the usual battle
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
	scene.stage.cuts.auto = not args.has("shut")
	ui._refresh()
	var eye: Eye = scene.stage.eye
	var plans: Dictionary = {
		"whole": [scene.WHOLE, {}],
		"above": [{"at": Vector3(12.0, 0.4, 7.4), "ppm": 21.0, "yaw": Eye.YAW, "pitch": 60.0}, {}],
		"low": [{"at": Vector3(12.0, 0.4, 7.4), "ppm": 26.0, "yaw": Eye.YAW, "pitch": 21.0}, {}],
		"street": [{"at": Vector3(5.0, 0.4, 7.9), "ppm": 56.0, "yaw": Eye.YAW, "pitch": 34.0}, {}],
		"pier": [{"at": Vector3(21.4, 0.4, 7.6), "ppm": 44.0, "yaw": Eye.YAW, "pitch": 34.0}, {"wagon1": Vector2i(20, 7), "hero": Vector2i(20, 8)}],
		"lever": [{"at": Vector3(9.4, 0.4, 7.8), "ppm": 60.0, "yaw": Eye.YAW, "pitch": 34.0}, {"hero": Vector2i(8, 8)}],
		"rim": [{"at": Vector3(23.0, 0.4, 1.4), "ppm": 30.0, "yaw": Eye.YAW, "pitch": 30.0}, {}],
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
