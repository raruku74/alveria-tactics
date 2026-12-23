extends Node
## Integration probes for this isolated scene. They use the window input path and the actual
## Sprite3D / Trail3D / lighting state. No fixtures, saves or entry points in the battle tests.
const Player := preload("res://scripts/vfx/vfx_player.gd")
const Dock := preload("res://scenes/vfx_lab/controls.gd")
const Terrace := preload("res://scenes/vfx_lab/terrace.gd")
var lab: Node
var player: Player
var dock: Dock
var room: Terrace
var checks: int
var failures: int
var hits: Array[StringName] = []
var ends: Array[StringName] = []
var poses: int


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("VFX CHECK: " + what)


func run(scene: Node) -> void:
	lab = scene
	player = lab.player
	dock = lab.dock
	room = lab.room
	player.set_process(false)
	player.impact.connect(func(id: StringName) -> void: hits.append(id))
	player.finished.connect(func(id: StringName) -> void: ends.append(id))
	player.sampled.connect(func() -> void: poses += 1)
	await get_tree().process_frame
	_check(lab.post.is_pixel_grid() and lab.post.pixel_scale() == maxi(1, roundi(get_window().size.y / 270.0)), "integer grid")
	_check(room.hero.clips.idle.tex.resource_path.ends_with("elias_idle_se_4f.png"), "production idle")
	_check(room.hero.clips.attack.tex.resource_path.ends_with("elias_attack_se_4f.png"), "production attack")
	_check(room.hero.hit_time() == 0.25 and room.hero.clips.attack.hit == 2, "contact metadata")
	_check(room.hero.get_child(0).material_override.shader.resource_path.ends_with("hd2d_sprite_pixel.gdshader"), "pixel shader")
	for i: int in 4:
		var b: Control = dock.get_child(i) as Control
		_check(get_viewport().get_visible_rect().encloses(b.get_global_rect()), "button %d fits" % i)
		if i > 0:
			_check(not b.get_global_rect().intersects(dock.get_child(i - 1).get_global_rect()), "buttons do not overlap")

	_key(KEY_1)
	_check(player.active_id == &"thunderstorm", "key 1")
	_key(KEY_L)
	_check(player.low_spec and lab.post.low_spec_mode, "low-spec and compositor change together")
	_key(KEY_L)
	_key(KEY_S)
	_check(player.speed == 0.35, "slow motion")
	player.advance(0.2)
	_check(is_equal_approx(player.local_time, 0.07), "0.35 clock")
	_key(KEY_S)
	_check(player.speed == 1.0, "return to normal speed")
	_key(KEY_2)
	_check(player.active_id == &"crimson_slash" and player.age == 0, "interrupt with key 2")
	_check(not player.play(&"unknown", Vector3.ZERO, Vector3.ONE) and player.active_id == &"crimson_slash", "reject unknown cue atomically")
	player.cancel()
	_check(hits.is_empty() and ends.is_empty(), "canceled before contact")
	for touch: bool in [false, true]:
		for i: int in 4:
			var prior: int = poses
			await _press(i, touch)
			var device: String = "touch" if touch else "mouse"
			if i < 2:
				_check(poses == prior + 1 and player.active_id == lab.SLOTS[i],
					"%s launch %d exactly once (poses=%d, active=%s, screen=%s, button=%s)" % [
					device, i, poses - prior, player.active_id, get_viewport().get_visible_rect(), dock.get_child(i).get_global_rect()])
			elif i == 2:
				_check(player.low_spec, device + " toggle quality")
				player.low_spec = false
			else:
				_check(player.speed == 0.35, device + " toggle speed")
				player.speed = 1.0
			player.cancel()

	var posed: int = poses
	await _press(0, false, true)
	_check(poses == posed and player.sequence == null, "releasing outside the button cancels")

	for low: bool in [false, true]:
		player.low_spec = low
		for id: StringName in lab.SLOTS:
			await _cast(id)
	_check(hits == ends and hits.size() == 4, "one contact and one finish per complete cast")
	_timing()
	await _rapid()
	print("  legacy: ", checks, " checks, ", failures, " failures")
	var batch: RefCounted = preload("res://scenes/vfx_lab/batch_checks.gd").new()
	await batch.run(self)
	print("VFX CHECKS  ", checks, " checks  ", failures, " failures  output=", get_window().size,
		" grid=", room.get_viewport().size, " renderer=", RenderingServer.get_video_adapter_name())
	get_tree().quit(0 if failures == 0 else 1)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = code
		event.pressed = down
		get_viewport().push_input(event, true)


func _press(index: int, touch: bool, drag_out: bool = false) -> void:
	var p: Vector2 = dock.get_child(index).get_global_rect().get_center()
	for down: bool in [true, false]:
		if touch:
			var finger: InputEventScreenTouch = InputEventScreenTouch.new()
			finger.position = p
			finger.pressed = down
			get_viewport().push_input(finger, true)
		else:
			# Windows can report the real desktop cursor between the synthetic down and up
			# on fullscreen startup. Supply the whole pointer path without warping that cursor.
			if not down and drag_out:
				p.y -= 150
			var motion: InputEventMouseMotion = InputEventMouseMotion.new()
			motion.position = p
			motion.global_position = p
			if not down:
				motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			get_viewport().push_input(motion, true)
			var button: InputEventMouseButton = InputEventMouseButton.new()
			button.button_index = MOUSE_BUTTON_LEFT
			if down:
				button.button_mask = MOUSE_BUTTON_MASK_LEFT
			button.position = p
			button.global_position = p
			button.pressed = down
			get_viewport().push_input(button, true)
		await get_tree().process_frame


func _cast(id: StringName) -> void:
	var ambient: float = room.environment.ambient_light_energy
	var key_energy: float = room.moon.light_energy
	var prev_hits: int = hits.size()
	var old_scroll: Vector2 = Vector2(0.23, -0.13)
	lab.post.scroll_px = old_scroll
	lab.fire(id)
	var fire: bool = id == &"crimson_slash"
	var stop: float = 0.05 if fire else 0.06
	_check(is_equal_approx(player.cue.stop, stop), "hold " + id)
	var body: ShaderMaterial = room.hero.get_child(0).material_override
	var target: ShaderMaterial = room.dummy.get_child(0).material_override
	var elapsed: float = 0
	while elapsed + 0.01667 < player.contact:
		player.advance(1.0 / 60.0)
		elapsed += 1.0 / 60.0
		await get_tree().process_frame
	player.advance(player.contact - elapsed - 0.001)
	_check(hits.size() == prev_hits, "no early impact " + id)
	_check(room.environment.ambient_light_energy < ambient and room.moon.light_energy < key_energy, "wind-up darkens room")
	if fire:
		_check(body.get_shader_parameter("frame") == 1, "frame immediately before contact")
		var trails: Array[Node] = player.sequence.find_children("*", "Trail3D", true, false)
		var trail: Trail3D = trails[0] as Trail3D if not trails.is_empty() else null
		_check(trail != null and trail.get_current_length() > 0.6, "live trail length")
	player.advance(0.001)
	_check(hits.size() == prev_hits + 1 and hits.back() == id, "single impact " + id)
	_check(body.get_shader_parameter("frame") == 2 and lab.attack_frame == 2, "displayed impact frame")
	_check(room.dummy.position.x > Terrace.TARGET.x and target.get_shader_parameter("flash").a > 0.0, "recoil and white flash")
	_check(player.get_node("VfxBounce").light_energy > 3.0 and player.get_node("VfxBounce").visible, "illuminate floor")
	_check(lab.post.scroll_px.distance_to(old_scroll) > 1.0, "shake")
	_check(Engine.time_scale == 1.0, "no global hit-stop")
	var held: Vector3 = room.dummy.position
	player.advance(stop - 0.001)
	_check(is_equal_approx(player.local_time, player.contact) and room.dummy.position.is_equal_approx(held), "stopped through penultimate millisecond")
	player.advance(0.002)
	_check(is_equal_approx(player.local_time, player.contact + 0.001), "clock after hit-stop")
	player.advance(player.duration() - player.age + 0.001)
	_check(player.sequence == null and ends.back() == id, "finished and idle")
	_check(is_equal_approx(ambient, room.environment.ambient_light_energy) and is_equal_approx(key_energy, room.moon.light_energy), "restore light")
	_check(not player.get_node("VfxBounce").visible and lab.post.scroll_px.is_equal_approx(old_scroll), "restore pan")
	_check(room.hero.clip == "idle" and room.hero.position == Terrace.CASTER and room.dummy.position == Terrace.TARGET, "restore sprites")
	_check(room.hero.speed == 1.0 and room.dummy.speed == 1.0, "resume idle loops")
	lab.post.scroll_px = Vector2.ZERO


func _timing() -> void:
	var before: int = hits.size()
	var light: OmniLight3D = player.get_node("VfxBounce")
	player.low_spec = false
	lab.fire(&"thunderstorm")
	player.advance(player.contact)
	_check(player.cue.echoes.size() == 2, "two return strokes")
	var previous: float = 0.0
	for echo: float in player.cue.echoes:
		var hold: float = player.cue.stop if previous == 0.0 else 0.0
		player.advance(hold + echo - previous - 0.001)
		var dim: float = light.light_energy
		player.advance(0.002)
		_check(light.light_energy > dim + 2.0 and player.target_flash > 0.1, "return flash at %.3f" % echo)
		previous = echo + 0.001
	_check(hits.size() == before + 1, "echoes do not deal extra hits")
	player.speed = 0.35
	lab.fire(&"crimson_slash")
	player.advance((player.contact - 0.001) / player.speed)
	_check(lab.attack_frame == 1 and hits.size() == before + 1, "slow pre-contact")
	player.advance(0.002 / player.speed)
	_check(lab.attack_frame == 2 and hits.size() == before + 2, "slow contact")
	player.advance(0.047 / player.speed)
	_check(is_equal_approx(player.local_time, player.contact), "slow hit-stop")
	player.speed = 1.0
	lab.fire(&"crimson_slash")
	player.advance(player.contact + 0.3)
	_check(lab.attack_frame == 2 and hits.size() == before + 3, "a dropped frame cannot skip contact")
	player.cancel()


func _rapid() -> void:
	var count: int = player.get_child_count()
	var ended: int = ends.size()
	for i: int in 24:
		var id: StringName = lab.SLOTS[i % 2]
		lab.fire(id)
		player.advance(player.contact)
		player.low_spec = not player.low_spec
		player.cancel()
		await get_tree().process_frame
	_check(player.get_child_count() == count, "retrigger does not leak nodes")
	_check(ends.size() == ended, "no stale callbacks")
	_check(lab.post.scroll_px.is_zero_approx() and not player.get_node("VfxBounce").visible, "cancel during contact")
	var origin: Vector3 = Terrace.TARGET + Vector3(0, 1, 0)
	var destination: Vector3 = Terrace.CASTER + Vector3(0, 1, 0)
	_check(player.play(&"crimson_slash", origin, destination, {"seed": 38, "strike_delay": 0.29}), "alternate origin and timing")
	_check(player.sequence.global_position == destination and player.sequence.right.x < 0 and is_equal_approx(player.contact, 0.54), "world-space target and mirror")
	player.advance(player.contact)
	var pan: Vector2 = Vector2(-0.33, 0.42)
	lab.post.scroll_px = pan
	player.advance(0.062)
	player.cancel()
	_check(lab.post.scroll_px == pan, "camera pan during shake survives cleanup")
	lab.fire(&"thunderstorm")
	player.advance(player.contact)
	lab.post.scroll_px = Vector2.ZERO
	player.cancel()
	_check(lab.post.scroll_px == Vector2.ZERO, "rewind after a host camera reset")
