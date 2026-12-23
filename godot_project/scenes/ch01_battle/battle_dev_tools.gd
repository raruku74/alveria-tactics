extends Node

## Checks for the integrated scene (after "--"). The player's suspend slot is never used.
##   --shots=<dir>     opening, selection, forecast and view pictures at the current window size
##   --play=<dir>      plays the 5-turn route of tests/chapter_route.gd through real taps on the 3D board,
##                     saving combat pictures; checks views against the engine after every action
##   --rewind          destroys the barricade, opens the chest, rewinds, and compares every view
##   --crit --out=<dir>  Elias strikes with a runtime-only skill of 200, to picture the cut-in and critical
##   --boss --out=<dir>  the boss announces the ultimate, then Elias removes the last shield (set up at runtime)
##   --bench           uncapped frame time, normal and low-spec
##   --touch           taps use touch events instead of the mouse

const Route := preload("res://tests/chapter_route.gd")
const NONE: Vector2i = Vector2i(-1, -1)

var scene: Ch01Battle
var _dir: String = ""
var _touch: bool = false
var _errors: PackedStringArray = PackedStringArray()
var _taps: int = 0


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_touch = args.has("--touch")
	for a: String in args:
		if a.begins_with("--shots="):
			_dir = a.trim_prefix("--shots=")
			_shots.call_deferred()
		elif a.begins_with("--play="):
			_dir = a.trim_prefix("--play=")
			_play.call_deferred()
		elif a == "--rewind":
			_rewind.call_deferred()
		elif a == "--crit":
			_crit.call_deferred()
		elif a == "--boss":
			_boss.call_deferred()
		elif a == "--bench":
			_bench.call_deferred()


func _frames(n: int) -> void:
	for _i: int in range(n):
		await get_tree().process_frame


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_dir)
	var err: Error = get_viewport().get_texture().get_image().save_png(_dir.path_join(file + ".png"))
	print("[SHOT] %s %s" % [file, error_string(err)])


func _done() -> void:
	for e: String in _errors:
		print("[FAIL] ", e)
	print("[RESULT] %s, %d taps, %d errors" % ["OK" if _errors.is_empty() else "NG", _taps, _errors.size()])
	get_tree().quit(0 if _errors.is_empty() else 1)


# --- Input --------------------------------------------------------------------------------------

func _tap(canvas_pos: Vector2) -> void:
	_taps += 1
	var p: Vector2 = get_window().get_final_transform() * canvas_pos
	for down: bool in [true, false]:
		if _touch:
			var t: InputEventScreenTouch = InputEventScreenTouch.new()
			t.position = p
			t.pressed = down
			Input.parse_input_event(t)
		else:
			var m: InputEventMouseButton = InputEventMouseButton.new()
			m.button_index = MOUSE_BUTTON_LEFT
			m.position = p
			m.global_position = p
			m.pressed = down
			Input.parse_input_event(m)
		Input.flush_buffered_events()


func _tile(t: Vector2i) -> void:
	var c: Vector3 = scene.diorama.map.tile_center(t)
	var p: Vector2 = scene.diorama.canvas_position_of(c)
	if not scene.free_area().grow(-30.0).has_point(p) or p.y < 100.0:
		scene.diorama.rig.set_target(Vector2(c.x, c.z), scene.diorama.rig.ppm, true)
		await _frames(2)
		p = scene.diorama.canvas_position_of(c)
	if scene.diorama.tile_at(p) != t:
		# The centre is hidden behind higher ground: look for a visible spot, as a player would.
		for o: Vector2 in [Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.2, 0.8), Vector2(0.8, 0.8), Vector2(0.5, 0.1), Vector2(0.9, 0.5), Vector2(0.1, 0.5)]:
			var w: Vector3 = Vector3(float(t.x) + o.x, 0.0, float(t.y) + o.y)
			w.y = scene.diorama.map.surface_height(w.x, w.z)
			if scene.diorama.tile_at(scene.diorama.canvas_position_of(w)) == t:
				p = scene.diorama.canvas_position_of(w)
				break
		if scene.diorama.tile_at(p) != t:
			_errors.append("tile %s cannot be tapped in this view" % t)
	_tap(p)
	await _frames(1)


func _button(key: String) -> bool:
	var hud: Control = scene.battle.hud
	if not hud.buttons.has(key) or not hud.buttons[key]["enabled"]:
		_errors.append("button %s is not available" % key)
		return false
	var r: Rect2 = hud.buttons[key]["rect"]
	_tap(hud.get_global_transform_with_canvas() * r.get_center())
	await _frames(1)
	return true


func _idle() -> void:
	await _frames(2)
	while scene.director.is_busy():
		await get_tree().process_frame


## Selects, equips and aims exactly like tests/prototype_driver.gd, but on the 3D board.
func _aim(step: Dictionary) -> bool:
	var sel: RefCounted = scene.battle.selection
	await _tile(scene.battle.game.state.units[step["unit"]].pos)
	sel = scene.battle.selection
	if sel.unit == null or sel.unit.id != step["unit"]:
		_errors.append("could not select %s" % step["unit"])
		return false
	for _i: int in range(5):
		if sel.slot == step.get("slot", sel.slot):
			break
		await _button("weapon")
	for _i: int in range(4):
		if sel.art == step.get("art", ""):
			break
		await _button("art")
	await _tile(step["to"])
	if step.has("target"):
		await _tile(step["target"])
	var plan: Dictionary = sel.pending
	if plan.is_empty() or plan["to"] != step["to"] or plan["target"] != step.get("target", NONE):
		_errors.append("forecast differs for %s" % step)
		return false
	return true


func _compare(label: String) -> void:
	var snap: Dictionary = scene.battle.game.state.snapshot()
	for id: String in scene.views:
		var v: BattleUnitView = scene.views[id]
		var u: Dictionary = snap["units"][id]
		var alive: bool = str(u["lost"]) == "" and int(u["hp"]) > 0
		if v.visible != alive:
			_errors.append("%s: %s visible %s" % [label, id, v.visible])
		elif alive and (v.tile != u["pos"] or v.position.distance_to(DioramaTileSurface.stand_point(scene.diorama.map, u["pos"])) > 0.001
				or int(v.shown_hp) != int(u["hp"]) or v.shown_shields != int(u["shields"]) or v.clip != "idle"):
			_errors.append("%s: %s differs from the engine" % [label, id])
	if scene.props.barricade_standing(Vector2i(9, 5)) != (snap["obstacles"] as Dictionary).has(Vector2i(9, 5)):
		_errors.append(label + ": barricade")
	if scene.props.chest_open(Vector2i(11, 1)) == (snap["chests"] as Dictionary).has(Vector2i(11, 1)):
		_errors.append(label + ": chest")


# --- Checks -------------------------------------------------------------------------------------

func _shots() -> void:
	await _frames(40)
	await _save("01_opening")
	await _tile(Vector2i(7, 10))
	await _frames(30)
	await _save("02_move_range")
	await _tile(Vector2i(6, 8))
	await _frames(30)
	await _save("03_path")
	await _button("clear") if scene.battle.hud.buttons.has("clear") else await _frames(1)
	scene.battle.selection.reset()
	scene.battle.handle_command("danger")
	await _frames(20)
	await _save("04_danger")
	scene.battle.handle_command("danger")
	await _tile(Vector2i(7, 5))
	await _frames(30)
	await _save("05_enemy_squad")
	scene.battle.selection.reset()
	scene.battle._refresh()
	for i: int in range(Ch01Battle.VIEWS.size()):
		scene.diorama.rig.set_target(Ch01Battle.VIEWS[i][1], Ch01Battle.VIEWS[i][2], true)
		await _frames(30)
		await _save("06_view_%d" % i)
	_done()


func _play() -> void:
	await _frames(30)
	for turn: int in range(Route.TURNS.size()):
		for n: int in range(Route.TURNS[turn].size()):
			var step: Dictionary = Route.TURNS[turn][n]
			if not await _aim(step):
				_done()
				return
			var tag: String = "t%d_%d_%s" % [turn + 1, n + 1, step["unit"]]
			if step.has("target"):
				await _frames(12)
				await _save(tag + "_a_forecast")
			await _button("confirm")
			await _watch(tag)
			_compare(tag)
		if scene.battle.game.state.result != "":
			break
		await _button("end")
		await _button("accept")
		var guard: int = 0
		while scene.battle.game.state.phase == "enemy" and scene.battle.game.state.result == "" and guard < 6000:
			await _watch("t%d_enemy" % (turn + 1))
			await _frames(1)
			guard += 1
		_compare("after enemy turn %d" % (turn + 1))
	print("[PLAY] result '%s' on turn %d" % [scene.battle.game.state.result, scene.battle.game.state.turn])
	if scene.battle.game.state.result != "victory":
		_errors.append("the route did not end in victory")
	await _frames(20)
	await _save("t9_victory")
	_done()


var _shot_count: Dictionary = {}

## Follows one action; takes a picture on walks, slashes, cut-ins and breaks (bounded per kind).
func _watch(tag: String) -> void:
	await _frames(1)
	var last: Dictionary = {}
	while scene.director.is_busy():
		await get_tree().process_frame
		if tag.begins_with("t2") or tag.begins_with("t3") or tag.contains("enemy"):
			scene.director.pace = 3.0  # the picture turns run at normal speed
		var now: String = ""
		var kind: String = ""
		if scene.cutin.active() and scene.cutin._t > 0.40:
			kind = "cutin"
		elif scene.fx.find_children("*", "Trail3D", true, false).size() > 0 and Engine.time_scale < 0.5:
			kind = "slash"
		elif scene.marks._popups.any(func(p: Dictionary) -> bool: return str(p["text"]).contains("BREAK") and float(p["t"]) > 0.55):
			kind = "break"
		elif scene.views["protag_sword"].clip == "walk":
			kind = "walk" if scene.views["protag_sword"].position.z < 9.2 else ""
		now = tag + "_" + kind
		if kind != "" and not last.has(now) and int(_shot_count.get(kind, 0)) < {"cutin": 3, "slash": 14, "break": 8, "walk": 4}[kind]:
			last[now] = true
			_shot_count[kind] = int(_shot_count.get(kind, 0)) + 1
			await _save(now)


func _rewind() -> void:
	await _frames(20)
	var before: Dictionary = scene.battle.game.state.snapshot()
	# Drive the engine directly to reach the two gimmicks quickly, then use the real rewind command.
	var game: RefCounted = scene.battle.game
	var hero: RefCounted = game.state.units["protag_sword"]
	hero.pos = Vector2i(9, 6)
	hero.stats.str = 40
	game.state.units["ally_lance"].pos = Vector2i(11, 2)
	scene.director.cancel(game.state.snapshot())
	var base: Dictionary = game.state.snapshot()
	if not game.act("protag_sword", Vector2i(9, 6), Vector2i(9, 5)):
		_errors.append("barricade attack refused")
	await _idle()
	if scene.props.barricade_standing(Vector2i(9, 5)):
		_errors.append("barricade still stands")
	_compare("barricade broken")
	if _dir_for_rewind() != "":
		await _save("barricade_broken")
	if not game.act("ally_lance", Vector2i(11, 1)):
		_errors.append("chest move refused")
	await _idle()
	if not scene.props.chest_open(Vector2i(11, 1)):
		_errors.append("chest still closed")
	_compare("chest open")
	if _dir != "":
		scene.diorama.rig.set_target(Vector2(11.0, 1.5), 50.0, true)
		await _frames(20)
		await _save("chest_open")
	# Rewind in the middle of an attack animation
	game.state.units["ally_archer"].pos = Vector2i(8, 8)
	scene.director.cancel(game.state.snapshot())
	game.act("ally_archer", Vector2i(8, 8), Vector2i(8, 6))
	scene.battle._refresh()  # game.act() was called directly, so the panel has to be told
	await _frames(3)
	await _button("rewind")
	await _button("row/0")
	if not scene.director.is_busy():
		_errors.append("no animation was running")
	await _button("accept")
	if scene.director.is_busy() or scene.marks.popup_count() > 0 or Engine.time_scale != 1.0:
		_errors.append("something still plays right after the rewind")
	_compare("one frame after the rewind")
	await _frames(40)
	_compare("40 frames after the rewind")
	if game.state.snapshot()["units"]["protag_sword"] != base["units"]["protag_sword"] or not scene.props.barricade_standing(Vector2i(9, 5)) or scene.props.chest_open(Vector2i(11, 1)):
		_errors.append("the first state was not restored")
	if _dir != "":
		await _save("after_rewind")
	print("[REWIND] units at start %d" % before["units"].size())
	_done()


func _crit() -> void:
	_dir_for_rewind()
	await _frames(20)
	var game: RefCounted = scene.battle.game
	var hero: RefCounted = game.state.units["protag_sword"]
	if not OS.get_cmdline_user_args().has("--plain"):
		hero.stats.skl = 200
	hero.pos = Vector2i(7, 7)
	scene.director.cancel(game.state.snapshot())
	scene.battle._refresh()
	await _tile(Vector2i(7, 7))
	await _tile(Vector2i(7, 5))
	await _frames(30)
	await _save("crit_forecast")
	await _button("confirm")
	await _watch("crit")
	_compare("critical")
	_done()


func _boss() -> void:
	_dir_for_rewind()
	await _frames(20)
	var game: RefCounted = scene.battle.game
	var boss: RefCounted = game.state.units["ch01_boss"]
	game.state.units["protag_sword"].pos = Vector2i(7, 3)
	boss.shields = 1
	scene.director.cancel(game.state.snapshot())
	scene.diorama.rig.set_target(Vector2(7.5, 2.0), 46.0, true)
	game.state.events = []
	(load("res://scripts/core/combat.gd") as GDScript).telegraph(game.state, boss)
	game.changed.emit(game.state.events)
	scene.battle._refresh()
	await _frames(20)
	await _save("boss_telegraph_flash")
	await _idle()
	await _frames(30)
	await _save("boss_telegraph_area")
	_compare("telegraph")
	await _tile(Vector2i(7, 3))
	await _tile(boss.pos)
	await _frames(20)
	await _save("boss_forecast")
	await _button("confirm")
	await _watch("boss")
	_compare("shield break")
	if boss.shields != 0 or not boss.stance.is_empty():
		_errors.append("the shield break did not cancel the ultimate")
	await _frames(20)
	await _save("boss_after")
	_done()


func _dir_for_rewind() -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_dir = a.trim_prefix("--out=")
	return _dir


func _bench() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	print("[BENCH] window %s, world %s, %s" % [get_window().size, scene.diorama.world_viewport.size, RenderingServer.get_video_adapter_name()])
	scene.battle.handle_command("danger")
	for low: bool in [false, true]:
		scene.diorama.post.low_spec_mode = low
		for i: int in range(Ch01Battle.VIEWS.size()):
			scene.diorama.rig.set_target(Ch01Battle.VIEWS[i][1], Ch01Battle.VIEWS[i][2], true)
			await _frames(40)
			var times: PackedFloat32Array = PackedFloat32Array()
			var t0: int = Time.get_ticks_usec()
			var last: int = t0
			while Time.get_ticks_usec() - t0 < 4_000_000:
				await get_tree().process_frame
				var now: int = Time.get_ticks_usec()
				times.append(float(now - last) / 1000.0)
				last = now
			var ms: float = float(last - t0) / 1000.0 / float(times.size())
			times.sort()
			print("[BENCH] %s low=%-5s avg %.2f ms (%.0f fps)  p99 %.2f ms  draws %d" % [Ch01Battle.VIEWS[i][0], low, ms, 1000.0 / ms, times[int(float(times.size()) * 0.99)], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	_done()
