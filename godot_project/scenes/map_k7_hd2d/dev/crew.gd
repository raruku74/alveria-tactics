extends Node
## Test player, stopwatch and camera. Created only by command-line options (after "--"):
##   --run=route_a | route_b | picking | tools      real mouse events; with --mobile-test real touch events (run with --fixed-fps 15)
##   --bench                                        frame times (run with --disable-vsync)
##   --shots=<dir> [--only=a,b]                     stills
##   with any of them: --size=1920x1080  --mobile-test  --low  --lines=900  --album=<dir>
## The two routes are the very lists of tests/test_map_k7.gd; every order is given on the 3D board and with the keys on
## the screen, never by calling the rules. The player's settings and suspended battle are never read or written.

const Battle := preload("res://scripts/core/battle.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Actor := preload("res://scenes/map_k7_hd2d/field/play/actor.gd")
const Options := preload("res://scenes/map_k7_hd2d/kit/options.gd")
const Tap := preload("res://scenes/map_k7_hd2d/kit/tap.gd")
const Eye := preload("res://scenes/map_k7_hd2d/field/world/eye.gd")
const ROUTES: String = "res://tests/test_map_k7.gd"
const FENCE: Vector2i = Vector2i(12, 7)
const LADDER: Vector2i = Vector2i(13, 5)
const CHEST: Vector2i = Vector2i(14, 3)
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
	_go.call_deferred()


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
			"tools": await _tools()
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
	print("[CHECK] %s at %s, world %s, MSAA %d, touch %s: %d passed, %d failed, errors %d; tiles asked %d, wrong %d; pointer events: mouse %d, touch %d, keys %d; views %s" % [args["run"], DisplayServer.window_get_size(), scene.viewport.size,
		scene.viewport.msaa_3d, finger, passed, failed, log_errors.errors.size(), asked_tiles, wrong_tiles, by_mouse, by_touch, by_key, views_used.keys()])


# --- Real pointers ------------------------------------------------------------------------------------------

func _frames(n: int) -> void:
	for i: int in range(n):
		await get_tree().process_frame


func _sit(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()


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

func _level(x: float, z: float) -> float:
	var t: Vector2i = Vector2i(floori(x), floori(z))
	if t.x < 0 or t.y < 0 or t.x >= scene.ground.size.x or t.y >= scene.ground.size.y:
		return -10.0
	var e: Vector2 = scene.ground.edges(t)
	return lerpf(e.x, e.y, z - float(t.y))


func _on_tile(t: Vector2i, uv: Vector2) -> Vector3:
	var x: float = float(t.x) + uv.x
	var z: float = float(t.y) + uv.y
	return Vector3(x, _level(x, z), z)


## Walks from the point towards the camera in small steps: does any higher tile stand in between?
func _seen(p: Vector3, slack: float = 0.012) -> bool:
	var back: Vector3 = (scene.stage.eye.camera.global_position - p).normalized()
	var s: float = 0.08
	while s < 14.0:
		var q: Vector3 = p + back * s
		if q.y > 2.2:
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

func _route(flank: bool) -> void:
	var lists: GDScript = load(ROUTES)
	var route: Array = lists.BRIDGE + (lists.FLANK if flank else lists.FRONT)
	var game: Battle = scene.game
	var boss: Unit = game.state.units["captain"]
	await _look_round()
	var number: int = 0
	var walked: Dictionary = {}
	for turn: int in range(route.size()):
		_ok(game.state.turn == turn + 1 and game.state.phase == "player", "turn %d begins (%d)" % [turn + 1, game.state.turn])
		if turn == 3:
			await _wind_back()
		await _hit(ui.view_key, "view")             # every turn from another angle
		await _until(func() -> bool: return absf(scene.stage.eye.pitch - scene.stage.eye.tilt) < 0.1, 3.0)
		for cmd: Array in route[turn]:
			number += 1
			var target: Vector2i = NONE
			if cmd.size() > 2:
				target = FENCE if cmd[2] == "B" else game.state.units[cmd[2]].pos
			var o: Dictionary = {"unit": cmd[0], "to": cmd[1], "target": target, "slot": cmd[3] if cmd.size() > 3 else 0, "art": cmd[4] if cmd.size() > 4 else ""}
			for t: Vector2i in game.state.path_of(game.state.units[cmd[0]], cmd[1]) if game.state.has_method("path_of") else []:
				walked[t] = true
			if not await _obey(o, number):
				return
			await _after(cmd, flank)
			if game.state.result != "":
				break
		if game.state.result != "":
			break
		if not ui.all_done() or not Options.auto_end:
			if game.state.phase == "player" and not ui.all_done():
				await _hit(ui.finish, "finish")
				await _dialog("accept")
		_ok(await _until(func() -> bool: return game.state.phase == "enemy" or game.state.turn > turn + 1, 6.0), "turn %d ends" % (turn + 1))
		await _still()
		if not boss.stance.is_empty():
			_ok(scene.tiles._kind.has(5), "the three marked squares are laid out")
			await _look_at(boss.pos)
			await _picture("warning")
	var strikes: Array = _events.filter(func(e: Dictionary) -> bool: return e["kind"] == "strike" and e["target"] == "captain" and e["hit"] and e["break"] in ["shield", "shield_break"]).map(func(e: Dictionary) -> int: return int(e["shields"]))
	_ok(game.state.result == "victory" and not boss.alive(), "victory")
	_ok(game.state.turn == route.size(), "in turn %d (%d)" % [route.size(), game.state.turn])
	_ok(game.state.living("player").size() == 6, "all six live")
	_ok(strikes == [2, 1, 0], "the shield breaks one by one: %s" % [strikes])
	_ok(_events.any(func(e: Dictionary) -> bool: return e["kind"] == "telegraph" and e["unit"] == "captain") and _events.any(func(e: Dictionary) -> bool: return e["kind"] == "cancel"), "the warned blow is interrupted")
	_ok(not _events.any(func(e: Dictionary) -> bool: return e["kind"] == "ultimate"), "and never falls")
	_ok(game.rewinds == 2, "one turn back in time was used")
	_ok(scene.stage.props["fence"].visible != flank and scene.stage.chest_open() == flank, "fence and chest on the stage at the end")
	if flank:
		_ok(_events.any(func(e: Dictionary) -> bool: return e["kind"] == "strike" and e["target"] == "captain" and e["item"] == "armorslayer" and int(e["hp"]) == 0), "the blade from the chest fells the captain")
	_ok(await _until(func() -> bool: return ui.dialog == "result" and ui._result_t > 2.0, 20.0), "the victory is shown")
	await _picture("victory")
	print("[ROUTE] %s turn %d result %s allies %d enemies %d shields %s orders %d" % ["B" if flank else "A", game.state.turn, game.state.result, game.state.living("player").size(), game.state.living("enemy").size(), strikes, number])


## Before the first order: danger zone, sheet, settings, views, windows. Each is opened and put away by hand.
func _look_round() -> void:
	await _hit(ui.danger, "danger")
	_ok(not scene.selection.danger.is_empty(), "the enemies' reach is shown")
	await _picture("danger")
	await _hit(ui.danger, "danger")
	_ok(scene.selection.danger.is_empty(), "and hidden again")
	await _tap_tile(scene.game.state.units["axe"].pos)
	_ok(scene.selection.unit != null and scene.selection.unit.id == "axe", "an enemy can be looked at")
	await _hit(ui.detail, "detail")
	_ok(ui.dossier.visible, "the sheet opens")
	await _picture("sheet")
	_cross(ui.dossier.close_key, ui.dossier.box())
	await _hit(ui.dossier.close_key, "close")
	_ok(not ui.dossier.visible, "its cross closes it")
	await _hit(ui.cancel, "back")
	await _hit(app.settings.gear, "gear")
	_ok(app.settings.opened, "the settings open")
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
		if sel.pending["kind"] == "barricade":
			await _weapon_for_fence(o)
			await _picture("fence_before")
			await _hit(ui.finish, "strike the fence")
		else:
			_ok(ui.forecast.visible and not ui.forecast.model.is_empty(), "order %d: the forecast is shown" % n)
			for i: int in range(10):               # the arrows leaf through weapons and arts
				if sel.slot == int(o["slot"]) and sel.art == str(o["art"]):
					break
				await _hit(ui.forecast.newer, "next weapon")
			var plan: Dictionary = sel.pending.duplicate(true)
			if not _ok(plan.get("slot", -1) == o["slot"] and plan.get("art", "?") == o["art"] and plan["target"] == o["target"] and plan["to"] == o["to"], "order %d: the forecast is for %s, not %s" % [n, o, plan]):
				return false
			if n in [9, 24, 25, 38, 39] or plan["other"] == "captain":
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


## A fence has no forecast sheet: the weapon is changed with a key of its own.
func _weapon_for_fence(o: Dictionary) -> void:
	for i: int in range(10):
		if scene.selection.slot == int(o["slot"]) and scene.selection.art == str(o["art"]):
			return
		await _hit(ui.arm, "another weapon")
	_ok(scene.selection.slot == int(o["slot"]) and scene.selection.art == str(o["art"]), "the weapon for the fence")


func _figures_stand() -> bool:
	for id: String in scene.actors:
		var a: Actor = scene.actors[id]
		var u: Unit = scene.game.state.units[id]
		if a.alive != u.alive() or u.alive() and (a.tile != u.pos or a.position.distance_to(scene.ground.stand(u.pos)) > 0.02):
			print("    ", id, " ", a.tile, " ", u.pos, " ", a.position, " ", a.alive)
			return false
	return true


## What the board has to show right after certain orders.
func _after(cmd: Array, flank: bool) -> void:
	var g: RefCounted = scene.game.state.grid
	_ok(scene.stage.props["fence"].visible == g.obstacles.has(FENCE) and scene.stage.chest_open() != g.chests.has(CHEST), "fence and chest follow the rules")
	if flank and cmd.size() > 2 and cmd[2] is String and cmd[2] == "B":
		_ok(not g.obstacles.has(FENCE) and not scene.stage.props["fence"].visible, "the fence falls on the stage as in the rules")
		await _picture("fence_after")
	if flank and cmd[1] == LADDER and cmd[0] == "hero":
		await _look_at(LADDER)
		await _picture("ladder")
	if flank and cmd[1] == CHEST:
		_ok(not g.chests.has(CHEST) and scene.stage.chest_open(), "the chest is open on the stage as in the rules")
		_ok(scene.game.state.units["hero"].inventory.any(func(i: Dictionary) -> bool: return i["id"] == "armorslayer"), "the blade is in the bag")
		await _look_at(CHEST)
		await _picture("chest")


## Two orders are given, taken back through the scroll, and everything stands as before.
func _wind_back() -> void:
	var game: Battle = scene.game
	var before: Dictionary = game.state.snapshot()
	var n: int = game.history.size()
	var kept: int = _events.size()
	await _obey({"unit": "heal", "to": game.state.units["heal"].pos, "target": NONE, "slot": 0, "art": ""}, 0)
	await _hit(ui.rewind, "rewind")
	await _sit(0.4)
	_ok(ui.dialog == "rewind", "the scroll opens")
	var past: Control = ui.past
	await _until(func() -> bool: return past.settled(), 2.0)
	var r: Rect2 = past.box(n)
	await _press(past.global_position + r.get_center())
	_ok(ui.choice == n, "the moment is chosen (%d, %d)" % [ui.choice, n])
	await _picture("rewind")
	await _dialog("accept")
	await _still()
	_ok(game.rewinds == 2 and game.state.snapshot() == before, "the battle stands exactly as before")
	_ok(_figures_stand(), "so do the figures")
	_events.resize(kept)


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
		for place: Array in [[scene.HOME, 40.0], [Vector3(8.8, 1.0, 6.4), Eye.PPM.x], [Vector3(8.0, 0.8, 6.0), Eye.PPM.y], [Vector3(9.0, 2.0, 2.6), 44.0], [Vector3(4.5, 1.5, 5.0), 46.0], [Vector3(13.0, 1.4, 5.0), 50.0], [Vector3(8.0, 0.0, 12.6), 46.0]]:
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
				if best.x < 0.0 or scene.ground.symbol(t) in "WCVR":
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
	var open_tiles: int = scene.game.state.grid.cells.keys().filter(func(t: Vector2i) -> bool: return not scene.ground.symbol(t) in "WCVR").size()
	_ok(seen_tiles.size() == open_tiles or args.has("view"), "every open tile was tapped: %d of %d" % [seen_tiles.size(), open_tiles])
	print("[PICK] %s x 7 places: %d points, wrong %d; %d real taps, wrong %d; %d of %d open tiles" % [views_used.keys(), points, wrong, events, missed, seen_tiles.size(), open_tiles])
	await _windows()


## Somebody behind the gate, behind the wall and behind a tree: a window opens there, only there, and H shuts it.
func _windows() -> void:
	if args.get("view", "0") != "0":
		return
	scene.set_view(0, true)
	var hero: Unit = scene.game.state.units["hero"]
	var eye: Eye = scene.stage.eye
	var hidden: int = 0
	var opened: int = 0
	for t: Vector2i in scene.game.state.grid.cells:
		if scene.ground.symbol(t) in "WCVR" or scene.game.state.unit_at(t) != null and scene.game.state.unit_at(t) != hero:
			continue
		hero.pos = t
		(scene.actors["hero"] as Actor).sync(hero.snapshot(), scene.ground, "sword")
		eye.look(scene.ground.stand(t), 40.0, true)
		if scene.stage.cuts.behind(scene.ground.stand(t), eye.camera.global_position) == "":
			continue
		hidden += 1
		await _until(func() -> bool: return float(scene.stage.cuts._open.get("hero", [0.0])[0]) >= 1.0, 2.0)
		if float(scene.stage.cuts._open.get("hero", [0.0])[0]) >= 1.0:
			opened += 1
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
	print("[CUTS] places behind masonry %d, windows opened %d, H toggles" % [hidden, opened])


# --- Tools, belongings, defeat ----------------------------------------------------------------------------------

func _put(id: String, t: Vector2i) -> void:
	var u: Unit = scene.game.state.units[id]
	u.pos = t
	(scene.actors[id] as Actor).sync(u.snapshot(), scene.ground, str(u.weapon().get("family", "")))


func _tools() -> void:
	var game: Battle = scene.game
	var tank: Unit = game.state.units["tank"]
	tank.hp = 12                                  # a wound to heal; everything after it is done by hand
	_put("tank", tank.pos)
	await _tap_tile(tank.pos)
	await _hit(ui.tools, "tools")
	_ok(ui.dialog == "item", "the bag opens")
	await _picture("tools")
	await _dialog("accept")
	await _still()
	_ok(tank.hp > 12 and tank.acted, "the draught heals")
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
	await _tap_tile(game.state.units["heal"].pos)
	game.state.units["horse"].hp = 9
	_put("horse", game.state.units["horse"].pos)
	await _tap_tile(Vector2i(7, 11))
	await _tap_tile(game.state.units["horse"].pos)
	_ok(ui.forecast.visible and scene.selection.pending.get("kind", "") == "heal", "the staff is offered")
	await _picture("staff")
	await _hit(ui.forecast.go, "heal")
	await _still()
	_ok(game.state.units["horse"].hp > 9, "the staff heals")
	# the protagonist falls: defeat, and time turned back out of it
	var hero: Unit = game.state.units["hero"]
	hero.hp = 1
	hero.stats["avoid"] = hero.stats.get("avoid", 0)
	_put("hero", Vector2i(8, 7))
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
	var there: Battle = Battle.new("res://data/units_map_k7.json")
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
	all.append_array(await _time("the whole fort", 3.0))
	for i: int in range(3):
		scene.stage.eye.smoothing = 2.0
		scene.stage.eye.look([Vector3(9.0, 2.0, 2.6), Vector3(13.4, 1.4, 5.4), scene.HOME][i], [38.0, 50.0, 40.0][i])
		all.append_array(await _time("camera travels %d" % i, 2.0))
	await _hit(ui.danger, "danger")
	all.append_array(await _time("danger zone", 2.0))
	await _hit(ui.danger, "danger")
	for i: int in range(4):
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
		"whole": [scene.WHOLE, {}, 0.15],
		"bridge": [{"at": Vector3(8.4, 0.5, 10.6), "ppm": 44.0, "yaw": Eye.YAW, "pitch": 30.0}, {"tank": Vector2i(8, 9), "hero": Vector2i(7, 10), "horse": Vector2i(9, 10), "bow": Vector2i(7, 11), "mage": Vector2i(9, 11), "heal": Vector2i(8, 11)}, 0.7],
		"court": [{"at": Vector3(9.4, 1.0, 7.2), "ppm": 48.0, "yaw": Eye.YAW, "pitch": 36.0}, {"hero": Vector2i(11, 7), "tank": Vector2i(10, 7), "heal": Vector2i(10, 6), "mage": Vector2i(9, 7), "bow": Vector2i(8, 6), "throw": Vector2i(13, 7)}, 0.35],
		"east": [{"at": Vector3(13.2, 1.5, 5.2), "ppm": 58.0, "yaw": Eye.YAW, "pitch": 36.0}, {"hero": Vector2i(13, 5), "tank": Vector2i(13, 6), "mage": Vector2i(13, 4), "heal": Vector2i(12, 7)}, 0.45],
		"above": [{"at": Vector3(8.6, 1.0, 6.4), "ppm": 26.0, "yaw": Eye.YAW, "pitch": 60.0}, {}, 0.3],
		"below": [{"at": Vector3(8.6, 1.6, 6.0), "ppm": 34.0, "yaw": Eye.YAW, "pitch": 21.0}, {}, 0.6],
		"keep": [{"at": Vector3(9.8, 2.2, 2.4), "ppm": 46.0, "yaw": Eye.YAW, "pitch": 30.0}, {"hero": Vector2i(9, 2), "horse": Vector2i(8, 2)}, 0.8],
		"gate": [{"at": Vector3(7.8, 1.8, 4.6), "ppm": 54.0, "yaw": Eye.YAW, "pitch": 36.0}, {"hero": Vector2i(8, 3), "tank": Vector2i(7, 3), "bow": Vector2i(9, 3)}, 0.5],
	}
	for id: String in plans:
		if args.has("only") and not id in str(args["only"]).split(","):
			continue
		for u: Unit in scene.game.state.units.values():
			_put(u.id, u.home)
		for who: String in plans[id][1]:
			_put(who, plans[id][1][who])
		if plans[id][1].has("throw"):
			scene.game.state.units["throw"].pos = plans[id][1]["throw"]
		scene.stage.set_hour(plans[id][2])
		eye.frame(plans[id][0], true)
		await _sit(1.2)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args["shots"], id])
	print("[SHOTS] done")
