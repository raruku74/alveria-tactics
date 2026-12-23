extends Node
## Everything the test range promises, driven through the same input path a player uses.
const STEP: float = 1.0 / 60.0
const SLOTS: Array[StringName] = [&"blizzard", &"silver_pierce"]
var lab: Node
var fx: Node3D
var passed: int
var failed: int
var hits: Array[StringName] = []
var ends: Array[StringName] = []


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		printerr("  FAIL  ", what)


func run(scene: Node) -> void:
	lab = scene
	fx = lab.fx
	fx.set_process(false)
	fx.impact.connect(func(id: StringName) -> void: hits.append(id))
	fx.finished.connect(func(id: StringName) -> void: ends.append(id))
	await _frames(30)     # the window reaches its final size a few frames after start
	await _pipeline()
	await _controls()
	for low: bool in [false, true]:
		fx.low_spec = low
		for id: StringName in SLOTS:
			await _timeline(id, low)
	fx.low_spec = false
	await _sync()
	await _robust()
	await _screens()
	print("CLAUDE VFX CHECKS  %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed else 0)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
	Input.flush_buffered_events()
	await _frames(1)


func _tap(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = get_viewport().get_screen_transform() * at
		event.global_position = event.position
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await _frames(1)


func _state() -> Array:
	var stage: Node3D = lab.stage
	return [stage.environment.ambient_light_energy, stage.moon.light_energy, lab.post.scroll_px,
		stage.water.get_shader_parameter("frost_amount"), stage.rime.get_shader_parameter("frost_amount"),
		stage.hero.position, stage.foe.position, fx._layer.visible, fx._lamp.visible, fx._edge.visible,
		Engine.time_scale]


func _pipeline() -> void:
	var grid: SubViewport = lab.get_node("PixelGrid")
	check(grid.size == Vector2i(480, 270), "world is drawn on the 480x270 grid, got %s" % grid.size)
	check(lab.post is HD2DPostProcessor, "HD2DPostProcessor is in charge")
	check(ProjectSettings.get_setting("application/run/main_scene") != lab.scene_file_path, "main scene untouched")
	check(DisplayServer.get_name() != "headless", "checked on a real renderer")


func _controls() -> void:
	for i: int in 2:
		await _key([KEY_1, KEY_2][i])
		check(fx.active_id == SLOTS[i], "key %d fires %s" % [i + 1, SLOTS[i]])
		fx.advance(0.3)
		await _key([KEY_1, KEY_2][i])
		check(fx.active_id == SLOTS[i] and fx.age < 0.05, "key %d restarts at once" % (i + 1))
	fx.cancel()
	await _key(KEY_S)
	check(is_equal_approx(fx.speed, 0.35), "S slows down")
	await _key(KEY_1)
	fx.advance(0.1)
	check(is_equal_approx(fx.age, 0.035), "slow motion moves the clock at 0.35x")
	await _key(KEY_S)
	check(fx.speed == 1.0, "S again returns to full speed")
	await _key(KEY_L)
	check(fx.low_spec and lab.post.low_spec_mode, "L switches skill and pipeline to Low-Spec, also mid-cast")
	await _key(KEY_L)
	check(not fx.low_spec and not lab.post.low_spec_mode, "L again switches back")
	await _key(KEY_H)
	check(not lab.dock.visible, "H hides the panel")
	await _key(KEY_H)
	fx.cancel()
	var before: Array = []
	for i: int in 4:
		var tile: Control = lab.dock.buttons[i]
		var box: Rect2 = tile.get_global_rect()
		check(minf(box.size.x, box.size.y) >= 88.0, "button %d is finger sized" % i)
		check(get_viewport().get_visible_rect().encloses(box), "button %d is on screen" % i)
		await _tap(box.get_center())
		before.append([fx.active_id, fx.low_spec, fx.speed])
	check(before[0][0] == SLOTS[0] and before[1][0] == SLOTS[1], "buttons 1 and 2 fire")
	check(before[2][1] and is_equal_approx(before[3][2], 0.35), "buttons L and S toggle")
	fx.low_spec = false
	fx.speed = 1.0
	fx.cancel()


func _timeline(id: StringName, low: bool) -> void:
	var tag: String = "%s %s: " % [id, "low" if low else "normal"]
	lab.stage.show_set(id)
	lab._release()
	var start: Array = _state()
	seed(77)
	var expected: float = randf()
	seed(77)
	hits.clear()
	ends.clear()
	check(lab.fire(id), tag + "fires")
	check(fx.cast.low == low, tag + "quality reaches the skill")
	var life: float = fx.duration()
	var seen_hold: int = 0
	var hit_frame: int = -1
	var steps: int = 0
	while fx.cast != null and steps < 900:
		await RenderingServer.frame_post_draw
		if hits.size() == 1 and hit_frame < 0:
			hit_frame = steps
			check(is_equal_approx(fx.local_time, fx.cast.contact), tag + "impact is sent on the held contact picture")
		seen_hold += int(fx.holding >= 0.0)
		if steps % 40 == 0:
			check(fx.cast.caster_offset.is_finite() and lab.post.scroll_px.is_finite(), tag + "finite pose")
		fx.advance(STEP)
		steps += 1
	check(hits.size() == 1 and hits[0] == id, tag + "exactly one impact")
	check(ends.size() == 1 and ends[0] == id, tag + "exactly one finished")
	check(absi(steps - ceili(life * 60.0)) <= 2, tag + "lasts as long as announced (%d frames, %.2f s)" % [steps, life])
	check(seen_hold >= 5, tag + "hit stop is held (%d frames)" % seen_hold)
	check(is_equal_approx(randf(), expected), tag + "global random numbers untouched")
	var after: Array = _state()
	for i: int in start.size():
		check(start[i] == after[i] or (start[i] is float and is_equal_approx(start[i], after[i])), tag + "scene value %d restored: %s -> %s" % [i, start[i], after[i]])


func _sync() -> void:
	var celia: DioramaUnitSprite = lab.stage.celia
	lab.fire(&"silver_pierce")
	check(is_equal_approx(fx.cast.strike_delay, celia.hit_time()), "strike delay comes from celia_sprite_meta.json")
	var early: bool = false
	while hits.size() < 5 and fx.holding < 0.0:
		early = early or int(fx.cast.get_meta("frame")) >= 2
		fx.advance(STEP)
	check(not early, "no thrust pose before contact")
	check(int(fx.cast.get_meta("frame")) == 2 and lab._posed == "attack2", "contact shows hit_frame 2 of the official sheet")
	var gap: float = lab.stage.target.distance_to(lab.stage.caster)
	check(is_equal_approx(gap, 1.0), "silver pierce is adjacent (1 tile)")
	check(fx.cast.caster_offset.dot(fx.cast.dir) > 0.3, "Celia has stepped in at contact")
	fx.cancel()
	lab.fire(&"blizzard")
	gap = lab.stage.target.distance_to(lab.stage.caster)
	check(gap >= 3.0 and gap <= 10.0, "blizzard is cast from %.0f tiles" % gap)
	fx.cancel()


func _robust() -> void:
	var opt: Dictionary = lab.options(&"blizzard")
	for id: StringName in SLOTS:
		lab.fire(id)
		var start: Array = [lab.stage.caster, lab.stage.target]
		hits.clear()
		ends.clear()
		fx.advance(9.0)
		check(hits.size() == 1 and fx.cast != null, "%s: a 9 s stall still shows contact" % id)
		fx.cancel()
		fx.advance(9.0)
		check(ends.is_empty() and fx.active_id == &"", "%s: cancelled skill stays silent" % id)
		lab.fire(id)
		fx.advance(0.4)
		hits.clear()
		fx.cancel()
		check(hits.is_empty() and lab.stage.hero.position == start[0] and lab.stage.foe.position == start[1], "%s: cancel puts units back" % id)
	check(not fx.play(&"unknown", Vector3.ZERO, Vector3.RIGHT), "unknown skill is refused")
	check(not fx.play(&"blizzard", Vector3.ZERO, Vector3.ZERO), "zero distance is refused")
	check(not fx.play(&"blizzard", Vector3.ZERO, Vector3(NAN, 0, 0)), "broken position is refused")
	# other ranges, directions and heights
	lab.stage.show_set(&"blizzard")
	for to: Vector3 in [Vector3(0, 0, 0), Vector3(7, 0.8, 0), Vector3(-9, 0, 1), Vector3(-3, 0, -4)]:
		hits.clear()
		check(fx.play(&"blizzard", Vector3(-3, 0, 0), to, opt), "blizzard towards %s" % to)
		var ok: bool = true
		while fx.cast != null:
			fx.advance(0.05)
			ok = ok and (fx.cast == null or fx.cast.light_at.is_finite())
		check(ok and hits.size() == 1, "blizzard towards %s plays through" % to)
	lab.stage.show_set(&"silver_pierce")
	for step: Vector3 in [Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3(1, 0.4, 0)]:
		hits.clear()
		check(fx.play(&"silver_pierce", Vector3(4.7, 0, 0), Vector3(4.7, 0, 0) + step, lab.options(&"silver_pierce")), "pierce towards %s" % step)
		while fx.cast != null:
			fx.advance(0.05)
		check(hits.size() == 1, "pierce towards %s plays through" % step)
	await _frames(2)
	# leaks: twenty casts must not add nodes
	lab.fire(SLOTS[0])
	lab.fire(SLOTS[1])
	await _frames(2)
	var nodes: int = get_tree().get_node_count()
	for i: int in 20:
		lab.fire(SLOTS[i % 2])
		fx.advance(1.0)
	await _frames(2)
	check(get_tree().get_node_count() == nodes, "20 casts leave no nodes behind")
	fx.cancel()


func _screens() -> void:
	var window: Window = get_window()
	var before: Vector2i = window.size
	window.size = Vector2i(1872, 864)     # Galaxy S26 Ultra ratio
	await _frames(4)
	for tile: Control in lab.dock.buttons:
		check(get_viewport().get_visible_rect().encloses(tile.get_global_rect()), "wide phone: button on screen")
	lab.fire(SLOTS[0])
	fx.advance(3.0)
	await _frames(2)
	check(fx._lens.size.is_equal_approx(get_viewport().get_visible_rect().size), "wide phone: lens covers the picture")
	fx.cancel()
	window.size = before
	await _frames(3)
