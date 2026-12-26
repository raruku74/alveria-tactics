extends Node
## Acceptance checks on the running scene, driven only by window events (mouse and touch), never by calling the rules.
##   --check=picking    every tile, several cameras: which tile does a click or a tap on it name?
##   --check=play       a whole battle to the fall of the boss through real pointers (run with --fixed-fps 12)
##   --check=bench      frame times without VSync: resting board, camera travel, staged blows  [--low]

const Pilot := preload("res://scenes/ch01_playable_hd2d/field/dev/pilot.gd")
const Actor := preload("res://scenes/ch01_playable_hd2d/field/play/actor.gd")
const Studio := preload("res://scenes/ch01_playable_hd2d/field/dev/studio.gd")
const Suspend := preload("res://scripts/core/battle_suspend.gd")
const Battle := preload("res://scripts/core/battle.gd")
const NONE: Vector2i = Vector2i(-1, -1)


class ErrorLog extends Logger:
	var errors: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _traces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			errors.append("%s:%d %s %s" % [file, line, code, rationale])


var scene: Node3D
var args: Dictionary = {}
var log_errors: ErrorLog = ErrorLog.new()
var passed: int = 0
var failed: int = 0
var by_mouse: int = 0
var by_touch: int = 0
var by_key: int = 0
var _touch: bool = false
var _tapped: Vector2 = Vector2(-1, -1)
var _events: Array = []
var _over: bool = false


func _ready() -> void:
	args = Studio.wanted()
	OS.add_logger(log_errors)
	Studio.frameless(args)
	match args["check"]:
		"picking":
			_picking.call_deferred()
		"play":
			_play.call_deferred()
		"bench":
			_bench.call_deferred()


## A script error would leave the check waiting for ever.
func _process(_delta: float) -> void:
	if not log_errors.errors.is_empty() and not _over:
		_over = true
		print("[ERROR] ", "\n[ERROR] ".join(log_errors.errors.slice(0, 5)))
		await get_tree().create_timer(1.0).timeout
		get_tree().quit(1)


func _ok(good: bool, what: String) -> bool:
	if good:
		passed += 1
	else:
		failed += 1
		print("  FAIL  ", what)
	return good


func _done(name_: String) -> void:
	_ok(log_errors.errors.is_empty(), "script or shader errors: %s" % [log_errors.errors.slice(0, 4)])
	print("[CHECK] %s at %s: %d passed, %d failed, errors %d" % [name_, DisplayServer.window_get_size(), passed, failed, log_errors.errors.size()])
	get_tree().quit(0 if failed == 0 else 1)


func _frames(n: int) -> void:
	for i: int in range(n):
		await get_tree().process_frame


func _sit(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


# --- Real pointers ------------------------------------------------------------------------------------------

func _window(canvas: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * canvas


func _send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _mouse(canvas: Vector2, down: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	e.position = _window(canvas)
	e.global_position = e.position
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down and button == MOUSE_BUTTON_LEFT else 0
	_send(e)


func _motion(canvas: Vector2, by: Vector2, held: bool) -> void:
	var e: InputEventMouseMotion = InputEventMouseMotion.new()
	e.position = _window(canvas)
	e.global_position = e.position
	e.relative = get_tree().root.get_final_transform().basis_xform(by)
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	_send(e)


func _finger(canvas: Vector2, down: bool, index: int = 0) -> void:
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


## One click or one tap, whichever is this step's turn.
func _press(canvas: Vector2) -> void:
	if _touch:
		_finger(canvas, true)
		_finger(canvas, false)
		by_touch += 1
	else:
		_motion(canvas, Vector2.ZERO, false)
		_mouse(canvas, true)
		_mouse(canvas, false)
		by_mouse += 1
	await _frames(2)


func _drag(from: Vector2, by: Vector2) -> void:
	if _touch:
		_finger(from, true)
		for i: int in range(6):
			_slide(from + by * float(i + 1) / 6.0, by / 6.0)
			await _frames(1)
		_finger(from + by, false)
		by_touch += 1
	else:
		_motion(from, Vector2.ZERO, false)
		_mouse(from, true)
		for i: int in range(6):
			_motion(from + by * float(i + 1) / 6.0, by / 6.0, true)
			await _frames(1)
		_mouse(from + by, false)
		by_mouse += 1
	await _frames(2)


func _button(key: String) -> bool:
	for i: int in range(40):       # drawn, and past its fade-in
		if scene.hud.buttons.has(key) and scene.hud.buttons[key]["enabled"]:
			break
		await _frames(1)
	if not _ok(scene.hud.buttons.has(key) and scene.hud.buttons[key]["enabled"], "button %s is offered" % key):
		return false
	await _press((scene.hud.buttons[key]["rect"] as Rect2).get_center())
	return true


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		_send(e)
	by_key += 1
	await _frames(2)


# --- An independent idea of what is visible ------------------------------------------------------------------

func _level(x: float, z: float) -> float:
	var t: Vector2i = Vector2i(floori(x), floori(z))
	if t.x < 0 or t.y < 0 or t.x >= scene.ground.size.x or t.y >= scene.ground.size.y:
		return -10.0
	var e: Vector2 = scene.ground.edges(t)
	return lerpf(e.x, e.y, z - float(t.y))


func _on_tile(t: Vector2i, u: float, v: float) -> Vector3:
	var x: float = float(t.x) + u
	var z: float = float(t.y) + v
	return Vector3(x, _level(x, z), z)


## Walks from the point towards the camera in small steps: does any higher tile stand in between?
func _seen(p: Vector3, slack: float = 0.012) -> bool:
	var back: Vector3 = (scene.stage.eye.camera.global_position - p).normalized()
	var s: float = 0.08
	while s < 9.0:
		var q: Vector3 = p + back * s
		if q.y > 4.0:
			return true
		if _level(q.x, q.z) > q.y + slack:
			return false
		s += 0.008
	return true


func _free_spot(canvas: Vector2) -> bool:
	return Rect2(Vector2(4, 4), scene.hud.size - Vector2(8, 8)).has_point(canvas) and not scene.hud._plate_at(canvas)


# --- Picking ------------------------------------------------------------------------------------------------

func _picking() -> void:
	await _sit(1.0)
	var hud: Control = scene.hud
	hud.tapped.disconnect(scene._on_tap)
	hud.tapped.connect(func(p: Vector2) -> void: _tapped = p)
	var views: Array = [["home", scene.HOME, 40.0], ["far", Vector3(8.5, 0.8, 7.5), scene.Eye.PPM.x], ["near", Vector3(8.0, 0.8, 9.0), scene.Eye.PPM.y], ["altar", Vector3(8.5, 1.7, 2.8), 44.0],
		["west", Vector3(3.6, 0.6, 7.0), 48.0], ["east", Vector3(13.6, 0.8, 7.0), 48.0], ["south", Vector3(7.5, 0.0, 13.0), 46.0]]
	var wrong: int = 0
	var points: int = 0
	var hidden: int = 0
	var rim: int = 0
	var events: int = 0
	var missed: int = 0
	var tiles_seen: Dictionary = {}
	for view: Array in views:
		scene.stage.eye.look(view[1], view[2], true)
		await _frames(4)
		for t: Vector2i in scene.game.state.grid.cells:
			var centre: Vector2 = Vector2(-1, -1)
			for uv: Vector2 in [Vector2(0.5, 0.5), Vector2(0.15, 0.15), Vector2(0.85, 0.15), Vector2(0.15, 0.85), Vector2(0.85, 0.85), Vector2(0.5, 0.12), Vector2(0.5, 0.88), Vector2(0.12, 0.5), Vector2(0.88, 0.5)]:
				var p: Vector3 = _on_tile(t, uv.x, uv.y)
				var c: Vector2 = scene.marks.spot(p)
				if not Rect2(Vector2.ZERO, hud.size).has_point(c):
					continue
				var clear: bool = _seen(p, -0.015)
				if clear != _seen(p, 0.015):        # exactly on an outline: a centimetre and a half decides, about a pixel
					rim += 1
					continue
				if not clear:
					hidden += 1
					continue
				points += 1
				var got: Vector2i = scene.tile_at(c)
				if got != t:
					wrong += 1
					if wrong < 12:
						print("  FAIL  %s: %s at %s named %s" % [view[0], t, uv, got])
				if centre.x < 0.0 and _free_spot(c):
					centre = c
			if centre.x < 0.0:
				continue
			tiles_seen[t] = true
			for finger: bool in [false, true]:      # the same tile through the window: a click, then a tap
				_touch = finger
				_tapped = Vector2(-1, -1)
				if _touch:
					_finger(centre, true)
					_finger(centre, false)
				else:
					_mouse(centre, true)
					_mouse(centre, false)
				events += 1
				if _tapped.x < 0.0 or scene.tile_at(_tapped) != t:
					missed += 1
					if missed < 12:
						print("  FAIL  %s: %s by %s arrived at %s -> %s" % [view[0], t, "touch" if finger else "mouse", _tapped, scene.tile_at(_tapped)])
			if events % 40 == 0:
				await _frames(1)
	# people: a tap on the drawn chest names the person, unless somebody stands in front
	scene.stage.eye.look(scene.HOME, 34.0, true)
	await _frames(4)
	var people: int = 0
	var strangers: int = 0
	for a: Actor in scene.actors.values():
		var c: Vector2 = scene.marks.spot(a.chest() - Vector3(0.0, 0.12, 0.0))
		if not _free_spot(c):
			continue
		var front: Actor = scene.actor_at(c)
		if front == null or front != a:
			continue
		people += 1
		_tapped = Vector2(-1, -1)
		_mouse(c, true)
		_mouse(c, false)
		if scene.resolve(_tapped) != a.tile:
			strangers += 1
			print("  FAIL  figure %s named %s" % [a.id, scene.resolve(_tapped)])
	_ok(wrong == 0, "%d of %d points name the wrong tile" % [wrong, points])
	_ok(missed == 0, "%d of %d pointer events name the wrong tile" % [missed, events])
	_ok(strangers == 0, "%d figures" % strangers)
	print("[PICK] %d views, %d tiles, %d visible points (left out: %d hidden, %d on an outline), wrong %d; real events %d (mouse and touch), wrong %d; figures %d, wrong %d" % [views.size(), tiles_seen.size(), points, hidden, rim, wrong, events, missed, people, strangers])
	_done("picking")


# --- A whole battle -----------------------------------------------------------------------------------------

## Brings a place into the free middle of the picture with real drags.
func _bring(p: Vector3) -> void:
	for i: int in range(8):
		var c: Vector2 = scene.marks.spot(p)
		var room: Rect2 = Rect2(scene.hud.size * Vector2(0.18, 0.20), scene.hud.size * Vector2(0.56, 0.36))
		if room.has_point(c) and _free_spot(c):
			return
		var by: Vector2 = (room.get_center() - c).limit_length(420.0)
		var from: Vector2 = scene.hud.size * Vector2(0.47, 0.42) - by * 0.5
		await _drag(from, by)
		await _frames(6)


func _spot_on(t: Vector2i) -> Vector2:
	for uv: Vector2 in [Vector2(0.5, 0.5), Vector2(0.5, 0.8), Vector2(0.8, 0.5), Vector2(0.2, 0.5), Vector2(0.8, 0.85), Vector2(0.2, 0.85), Vector2(0.5, 0.2), Vector2(0.85, 0.2), Vector2(0.15, 0.2)]:
		var p: Vector3 = _on_tile(t, uv.x, uv.y)
		var c: Vector2 = scene.marks.spot(p)
		if _free_spot(c) and _seen(p) and scene.resolve(c) == t:
			return c
	return Vector2(-1, -1)


func _tap_tile(t: Vector2i) -> bool:
	await _bring(scene.ground.stand(t))
	var c: Vector2 = _spot_on(t)
	if c.x < 0.0:
		var who: RefCounted = scene.game.state.unit_at(t)
		if who != null:
			c = scene.marks.spot((scene.actors[who.id] as Actor).chest())
	if not _ok(c.x >= 0.0 and scene.resolve(c) == t, "tile %s can be tapped" % t):
		return false
	await _press(c)
	return true


func _idle(limit: float = 60.0) -> void:
	var t: float = 0.0
	while (scene.director.busy() or scene.opening) and t < limit:
		await get_tree().process_frame
		t += get_process_delta_time()
	await _frames(2)
	_ok(t < limit, "the staging comes to an end")


func _play() -> void:
	await _sit(0.6)
	var began: int = Time.get_ticks_msec()
	scene.suspend_path = "user://ch01_playable_hd2d_field_check_%d.bin" % OS.get_process_id()      # two checks may run side by side
	scene.auto_suspend = true
	scene.play_opening = true
	scene._start(false)
	await _sit(1.0)
	_ok(scene.opening, "the opening plays")
	await _press(scene.hud.size * 0.5)
	_ok(not scene.opening, "a click ends the opening")
	await _sit(1.5)
	scene.game.changed.connect(func(events: Array) -> void: _events.append_array(events.duplicate(true)))
	await _camera()
	await _menus()
	var pilot: Pilot = Pilot.new()
	pilot.care = 1.3
	var orders: int = 0
	var kinds: Dictionary = {}
	var rewound: bool = false
	while scene.game.state.result == "" and scene.game.state.turn < 20 and failed < 8:
		if scene.game.state.phase != "player":
			await _enemy_phase()
			continue
		var o: Dictionary = pilot.order(scene.game)
		if o.is_empty():
			_touch = not _touch
			await _end_turn()
			continue
		orders += 1
		_touch = orders % 2 == 0
		var before: Dictionary = scene.game.state.snapshot()
		var seen: int = _events.size()
		if not await _carry_out(o, orders):
			break
		await _idle()
		for e: Dictionary in _events.slice(seen):
			kinds[e["kind"]] = int(kinds.get(e["kind"], 0)) + 1
			if e.get("break", "") != "":
				kinds[e["break"]] = int(kinds.get(e["break"], 0)) + 1
		if orders == 8 and not rewound:
			rewound = true
			await _turn_back(before)
			orders -= 1
		if orders == 14:
			var copy: Battle = Battle.new(scene.CHAPTER)
			_ok(Suspend.resume(copy, scene.suspend_path) and copy.state.snapshot() == scene.game.state.snapshot(), "a suspended battle resumes exactly")
	_ok(scene.game.state.result == "victory", "the boss falls (%s, turn %d)" % [scene.game.state.result, scene.game.state.turn])
	await _sit(2.5)
	_ok(scene.hud.buttons.has("retry"), "the victory screen offers another battle")
	await RenderingServer.frame_post_draw
	if args.has("shot"):
		get_viewport().get_texture().get_image().save_png(args["shot"])
	for e: Dictionary in _events:
		if e["kind"] in ["telegraph", "ultimate", "cancel", "lost", "chest"]:
			kinds["all_" + e["kind"]] = int(kinds.get("all_" + e["kind"], 0)) + 1
	print("[PLAY] %s in turn %d, %d orders, mouse %d, touch %d, keys %d, rewinds left %d, %.0f s, events %s" % [scene.game.state.result, scene.game.state.turn, orders, by_mouse, by_touch, by_key, scene.game.rewinds, float(Time.get_ticks_msec() - began) / 1000.0, kinds])
	await _again()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.suspend_path))
	_done("play")


## The end picture, a look round, and a second battle: nothing of the first may be left over.
func _again() -> void:
	var eye: Node = scene.stage.eye
	var altar: Dictionary = scene.director.ALTAR
	_ok((eye.goal()["at"] as Vector3).distance_to(altar["at"]) < 0.01, "the victory is shown under the rose window")
	_ok(scene.actors.values().all(func(a: Actor) -> bool: return a.team == "player" or not a.visible), "the garrison has fled")
	if await _button("tour"):
		await _sit(0.4)
		await _press(scene.hud.size * 0.5)
		await _sit(0.4)
		_ok((eye.goal()["at"] as Vector3).distance_to(altar["at"]) < 0.01, "the tour comes back to the window")
	if await _button("retry") and await _button("accept"):
		await _sit(0.6)
		_ok(scene.game.state.result == "" and scene.game.state.turn == 1 and scene.game.rewinds == 3, "a second battle starts afresh")
		_ok(scene.actors.values().all(func(a: Actor) -> bool: return a.alive and a.visible), "everybody is back on the board")
		if scene.opening:                # the title plays again; a tap skips it
			await _press(scene.hud.size * 0.5)
			await _sit(0.6)
			_ok(not scene.opening, "a tap skips the title")
		_ok(absf(float(eye.goal()["ppm"]) - scene.HOME_PPM) < 0.01 and (eye.goal()["at"] as Vector3).distance_to(scene.HOME) < 0.6, "the camera is back over the pier")


func _camera() -> void:
	var eye: Node = scene.stage.eye
	for finger: bool in [false, true]:
		_touch = finger
		var at: Vector3 = eye.goal()["at"]
		await _drag(scene.hud.size * Vector2(0.45, 0.45), Vector2(-160, 60))
		_ok(at.distance_to(eye.goal()["at"]) > 0.5, "a %s drag moves the camera" % ("touch" if finger else "mouse"))
	var ppm: float = eye.goal()["ppm"]
	_mouse(scene.hud.size * 0.5, true, MOUSE_BUTTON_WHEEL_UP)
	_mouse(scene.hud.size * 0.5, false, MOUSE_BUTTON_WHEEL_UP)
	await _frames(2)
	_ok(eye.goal()["ppm"] > ppm, "the wheel zooms in")
	ppm = eye.goal()["ppm"]
	var c: Vector2 = scene.hud.size * 0.5
	_finger(c - Vector2(200, 0), true, 0)
	_finger(c + Vector2(200, 0), true, 1)
	for i: int in range(5):
		_slide(c - Vector2(200 - i * 14, 0), Vector2(14, 0), 0)
		_slide(c + Vector2(200 - i * 14, 0), Vector2(-14, 0), 1)
		await _frames(1)
	_finger(c, false, 1)
	_finger(c, false, 0)
	by_touch += 1
	await _frames(2)
	_ok(eye.goal()["ppm"] < ppm, "a pinch zooms out")
	_ok(scene.selection.unit == null, "a gesture selects nobody")
	eye.look(scene.HOME, scene.HOME_PPM, true)
	await _frames(3)


func _menus() -> void:
	_touch = false
	await _button("danger")
	_ok(not scene.selection.danger.is_empty(), "the enemies' reach is shown")
	_touch = true
	await _button("danger")
	_ok(scene.selection.danger.is_empty(), "and hidden again")
	await _button("guide")
	_ok(scene.hud.mode == "guide", "the menu opens")
	await _button("close")
	_ok(scene.hud.mode == "", "the menu closes")
	_touch = false
	await _button("unit/ally_lance")
	_ok(scene.selection.unit != null and scene.selection.unit.id == "ally_lance", "a portrait selects its owner")
	_mouse(scene.hud.size * 0.5, true, MOUSE_BUTTON_RIGHT)
	_mouse(scene.hud.size * 0.5, false, MOUSE_BUTTON_RIGHT)
	await _frames(2)
	_ok(scene.selection.unit == null, "the right button takes it back")
	await _key(KEY_TAB)
	_ok(scene.selection.unit != null, "Tab selects the next one")
	await _key(KEY_ESCAPE)
	_ok(scene.selection.unit == null, "Escape takes it back")


func _carry_out(o: Dictionary, n: int) -> bool:
	var game: Battle = scene.game
	var sel: RefCounted = scene.selection
	var unit: RefCounted = game.state.units[o["unit"]]
	if n % 3 == 0:
		if not await _button("unit/" + str(o["unit"])):
			return false
	elif not await _tap_tile(unit.pos):
		return false
	if not _ok(sel.unit == unit, "%s is selected" % o["unit"]):
		return false
	if o["target"] != NONE and int(o["slot"]) != sel.slot:
		if not await _button("slot/%d" % o["slot"]):
			return false
	if o["target"] != NONE and str(o["art"]) != sel.art:
		if not await _button("art/%s" % (o["art"] if o["art"] != "" else sel.art)):
			return false
	if not await _tap_tile(o["to"]):
		return false
	if o["target"] == NONE:
		if not _ok(sel.pending.get("kind", "") == "wait" and sel.pending["to"] == o["to"], "order %d: walking to %s is proposed" % [n, o["to"]]):
			return false
		if n % 4 < 2:
			await _button("confirm")
		else:
			await _tap_tile(o["to"])
	else:
		if not await _tap_tile(o["target"]):
			return false
		var plan: Dictionary = sel.pending.duplicate(true)
		if not _ok(plan.get("target", NONE) == o["target"] and plan["to"] == o["to"] and plan["slot"] == o["slot"] and plan["art"] == o["art"], "order %d: the forecast shows %s -> %s" % [n, o, plan.get("target", NONE)]):
			return false
		_ok(scene.marks.forecast.has(plan["other"]), "the forecast is drawn on the life bars")
		var seen: int = _events.size()
		if n % 4 < 2:
			await _button("confirm")
		else:
			await _tap_tile(o["target"])
		if plan["kind"] == "attack":
			for e: Dictionary in _events.slice(seen):
				if e["kind"] == "strike" and e["unit"] == o["unit"]:
					if e["hit"] and not e["critical"]:
						_ok(int(e["amount"]) == int(plan["attack"]["strikes"][0]), "order %d: forecast %d, dealt %d" % [n, plan["attack"]["strikes"][0], e["amount"]])
					break
	return _ok(unit.acted and (unit.pos == o["to"] or not unit.alive()) or game.state.result != "" or game.state.phase == "enemy", "order %d is carried out" % n)


func _turn_back(before: Dictionary) -> void:
	var left: int = scene.game.rewinds
	_touch = true
	if not await _button("rewind"):
		return
	await _sit(0.3)
	var rows: Array = scene.hud.buttons.keys().filter(func(k: String) -> bool: return k.begins_with("row/"))
	var last: int = -1
	for k: String in rows:
		last = maxi(last, int(k.get_slice("/", 1)))
	await _button("row/%d" % last)
	await _button("accept")
	await _sit(0.4)
	_ok(scene.game.rewinds == left - 1, "a rewind is spent")
	_ok(scene.game.state.snapshot() == before, "the battle stands exactly as before the order")
	for id: String in scene.actors:
		var a: Actor = scene.actors[id]
		_ok(a.tile == scene.game.state.units[id].pos and a.alive == scene.game.state.units[id].alive(), "%s stands where the rules say" % id)


func _end_turn() -> void:
	if await _button("end"):
		await _sit(0.2)
		await _button("accept")
		await _idle()


func _enemy_phase() -> void:
	var t: float = 0.0
	while scene.game.state.phase == "enemy" and scene.game.state.result == "" and t < 200.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	_ok(t < 200.0, "the enemy phase ends")
	await _idle()
	await _sit(1.3)
	for id: String in scene.actors:
		var a: Actor = scene.actors[id]
		if a.alive and a.tile != scene.game.state.units[id].pos:
			_ok(false, "%s stands where the rules say" % id)


# --- Frame times --------------------------------------------------------------------------------------------

func _bench() -> void:
	scene.apply_options()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var crew: Studio = Studio.new()
	crew.scene = scene
	crew.args = {}
	scene.stage.eye.look(scene.HOME, scene.HOME_PPM, true)
	await _sit(3.0)
	var all: PackedFloat64Array = PackedFloat64Array()
	all.append_array(await _measure("resting board", 6.0))
	var route: Array = [Vector3(8.5, 1.7, 2.8), Vector3(13.0, 0.8, 7.0), Vector3(3.6, 0.6, 7.0), scene.HOME]
	scene.stage.eye.smoothing = 1.6
	var tw: Tween = create_tween()
	for i: int in range(route.size()):
		tw.tween_callback(func() -> void: scene.stage.eye.look(route[i], [34.0, 48.0, 26.0, 40.0][i]))
		tw.tween_interval(2.0)
	all.append_array(await _measure("camera travel", 8.0))
	scene.stage.eye.look(scene.HOME, scene.HOME_PPM, true)
	for take: String in ["slash", "crit", "fire", "ultimate", "finale"]:
		scene._start(false)
		var events: Array = crew._take(take)
		scene.director.push(scene.game.state.snapshot(), events)
		all.append_array(await _measure("blow: " + take, 60.0, true))
	_report("ALL", all)
	print("[BENCH] %s, %s, low_spec %s, world %s, draws %d, tris %d, video %.0f MB" % [RenderingServer.get_video_adapter_name(), DisplayServer.window_get_size(), scene.post.low_spec_mode, scene.viewport.size,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / 1048576.0])
	crew.free()
	_done("bench")


func _measure(what: String, seconds: float, till_idle: bool = false) -> PackedFloat64Array:
	var ms: PackedFloat64Array = PackedFloat64Array()
	await get_tree().process_frame
	var last: int = Time.get_ticks_usec()
	var end: int = last + int(seconds * 1e6)
	while last < end and not (till_idle and not scene.director.busy()):
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		ms.append(float(now - last) / 1000.0)
		last = now
	_report(what, ms)
	return ms


func _report(what: String, ms: PackedFloat64Array) -> void:
	var s: PackedFloat64Array = ms.duplicate()
	s.sort()
	var total: float = 0.0
	var late: int = 0
	for v: float in s:
		total += v
		late += int(v > 16.7)
	var n: int = s.size()
	print("[BENCH] %-16s %5d frames  mean %6.1f fps  p50 %5.2f  p95 %5.2f  p99 %5.2f  max %6.2f ms  over 16.7 ms: %d (%.2f%%)" % [what, n, 1000.0 * float(n) / total, s[n / 2], s[int(float(n) * 0.95)], s[int(float(n) * 0.99)], s[n - 1], late, 100.0 * float(late) / float(n)])
