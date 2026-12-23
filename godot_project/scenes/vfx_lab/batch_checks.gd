extends RefCounted
## Use the same input driver and signal history as the two original lab checks.
const Player := preload("res://scripts/vfx/vfx_player.gd")
const Mount := preload("res://scripts/vfx/mount_profile.gd")
const Physical := preload("res://scripts/vfx/physical.gd")
const Terrace := preload("res://scenes/vfx_lab/terrace.gd")
const KEYS: Array[Key] = [KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_B]

var suite: Node
var lab: Node
var room: Terrace
var player: Player
var label: String


func run(checks: Node) -> void:
	suite = checks
	lab = checks.lab
	room = checks.room
	player = checks.player
	var legacy_checks: int = suite.checks
	await _controls()
	var before: int = suite.hits.size()
	var completed: int = suite.ends.size()
	for low: bool in [false, true]:
		player.low_spec = low
		for id: StringName in lab.BATCH:
			for mount: StringName in Mount.TYPES:
				if id == &"weapon_break" and mount != &"infantry":
					continue
				await _cast(id, mount, low)
	_check(suite.hits.size() == before + 66 and suite.ends.size() == completed + 66, "66 casts")
	player.low_spec = false
	_vectors()
	_approaches()
	await _framing()
	_seed()
	await _interruptions()
	await _switch_back()
	_optional_sheets()
	_orthographic()
	await lab.get_tree().process_frame
	_check(player.get_child_count() == Player.IDLE_LIMIT + 2, "bounded pool and two lights")
	print("  batch 1: ", suite.checks - legacy_checks, " checks including 66 complete casts")


func _check(ok: bool, what: String) -> void:
	suite._check(ok, label + " / " + what)


func _controls() -> void:
	label = "controls"
	lab.configure(&"infantry", 2, 0.0)
	_check(lab.dock.get_child_count() == 16, "11 effects + 5 controls")
	for i: int in lab.dock.get_child_count():
		var rect: Rect2 = lab.dock.get_child(i).get_global_rect()
		_check(lab.get_viewport().get_visible_rect().encloses(rect), "button %d fits" % i)
		for j: int in i:
			_check(not rect.intersects(lab.dock.get_child(j).get_global_rect()), "buttons %d and %d" % [i, j])
	for i: int in KEYS.size():
		var id: StringName = lab.BATCH[i]
		suite._key(KEYS[i])
		_check(player.active_id == id, "key " + id)
		for touch: bool in [false, true]:
			var n: int = suite.poses
			await suite._press(i + 4, touch)
			_check(player.active_id == id and suite.poses == n + 1, "single activation " + id)
	for touch: bool in [false, true]:
		lab.configure(&"infantry", 2, 0.0)
		await suite._press(13, touch)
		await suite._press(14, touch)
		await suite._press(15, touch)
		_check(lab.mount == &"cavalry" and lab.distance == 3 and lab.rise == 0.5, "pointer changes layout")
		_check(room.target == Vector3(1.5, 0.5, 0) and room.caster == Vector3(-1.5, 0, 0), "3 m and raised victim")
		_check(player.sequence == null, "changing layout interrupts cast")
	suite._key(KEY_M)
	suite._key(KEY_D)
	suite._key(KEY_Y)
	_check(lab.mount == &"pegasus" and lab.distance == 4 and lab.rise == 1.0, "cycle with keyboard")
	suite._key(KEY_4)
	suite._key(KEY_R)
	suite._key(KEY_SPACE)
	_check(player.active_id == &"lance_thrust" and player.sequence.mount_type == &"wyvern", "replay in new stance")
	suite._key(KEY_ESCAPE)
	_check(player.sequence == null and room.hero.position == room.caster, "keyboard rewind")
	suite._key(KEY_H)
	_check(not lab.dock.visible, "hide dock")
	suite._key(KEY_H)
	_check(lab.dock.visible, "restore dock")
	lab.configure(&"infantry", 2, 0.0)


func _cast(id: StringName, mount: StringName, low: bool) -> void:
	label = "%s %s %s" % [id, mount, "low" if low else "normal"]
	var system: bool = id == &"weapon_break"
	var tiles: int = 3 if id == &"bow_shot" else (1 if id == &"brawl_combo" else 2)
	var elevation: float = [0.0, 0.5, -0.5, 0.0][Mount.TYPES.find(mount)]
	lab.configure(mount, tiles, elevation)
	var hits: int = suite.hits.size()
	var ends: int = suite.ends.size()
	var ambient: float = room.environment.ambient_light_energy
	var key: float = room.moon.light_energy
	var fov: float = room.camera.fov
	var dof: float = lab.post.dof_strength
	lab.fire(id, system and low)
	var fx: Physical = player.sequence as Physical
	var body: ShaderMaterial = room.hero.get_child(0).material_override
	_check(player.active_id == id and player.cue.sync_attack, "registered and attack-synced")
	_check(room.hero.hit_time() == 0.25 and room.hero.clips.attack.hit == 2, "actor metadata")
	_check(is_equal_approx(player.contact, player.cue.windup + room.hero.hit_time()), "native delay")
	var length: float = player.duration()
	if system:
		_check(length >= 1.0 and length <= 1.25 and fx == null, "system tempo")
	else:
		_check(length >= 0.55 and length <= 0.90 and player.cue.stop == 0.05, "normal tempo")
		_check(fx != null and fx.mount_type == mount and fx.low == low, "stance and quality")
		_check(fx.origin == room.caster - room.target and fx.global_position == room.target, "world origin")
		if fx.approach.flight > 0.0:
			player.advance(player.contact - fx.approach.flight)
			_check(fx.path.tip.distance_to(fx.path.start) < 0.0001, "launch")
			player.advance(fx.approach.flight * 0.50)
			var mid: Vector3 = fx.path.tip
			_check(mid.is_equal_approx(fx.path.point(0.5)) and mid.y > (fx.path.start.y + fx.path.goal.y) / 2, "airborne")
		else:
			player.advance(player.contact - 0.062)
			_check(fx.path.hand.distance_to(fx.origin + fx.caster_offset + Vector3.UP * fx.approach.height
				+ fx.approach.forward * 0.105) < 0.0001, "moving grip")
		await lab.get_tree().process_frame
	player.advance(player.contact - player.age - 0.001)
	_check(suite.hits.size() == hits and lab.attack_frame == 1 and body.get_shader_parameter("frame") == 1, "pre-contact frame")
	player.advance(0.001)
	await lab.get_tree().process_frame
	_check(suite.hits.size() == hits + 1 and suite.hits.back() == id, "one primary hit")
	_check(lab.attack_frame == 2 and body.get_shader_parameter("frame") == 2, "displayed frame 2")
	_check(room.camera.fov < fov and lab.post.dof_strength >= dof, "punch-in")
	_check(player.get_node("VfxBounce").visible and player.get_node("VfxUnitRim").visible == (not low), "light budget")
	_check(player.target_flash > 0.0 and player.target_offset.x > 0.0, "flash and knockback")
	if not system:
		_check(fx.path.tip.is_equal_approx(Physical.CHEST), "3D contact")
		_check(fx._spray.multimesh.visible_instance_count == (fx.cue.low_particles if low else fx.cue.particles), "particle budget")
		_check(fx._ink.visible and fx._ink.mesh.get_surface_count() == 1, "one faceted surface")
		if mount == &"cavalry":
			_check(fx.recoil_scale > 1.0 and fx.approach.height > 0.42, "charge weight and saddle height")
		if mount in [&"pegasus", &"wyvern"]:
			_check(fx.path.axis.y < 0.0 and fx.caster_offset.y > 0.0, "dive angle and altitude")
			_check(absf(room.hero._shadow.global_position.y - room.caster.y - 0.012) < 0.001, "shadow stays grounded")
	else:
		_check(player._feedback._caption.visible and player._feedback._caption._text == ("SHIELD BREAK!!" if low else "BREAK!!"), "break lettering")
	var pose: Vector3 = room.hero.position
	var target: Vector3 = room.dummy.position
	player.advance(player.cue.stop - 0.001)
	_check(is_equal_approx(player.local_time, player.contact) and room.hero.position == pose and room.dummy.position == target, "hold")
	_check(Engine.time_scale == 1.0, "local clock")
	player.advance(0.002)
	_check(is_equal_approx(player.local_time, player.contact + 0.001), "release")
	if id == &"brawl_combo":
		player.advance(0.113)
		var first: float = player.target_flash
		player.advance(0.002)
		_check(player.target_flash > first + 0.09 and fx._echo.visible, "second punch")
	player.advance(0.073)
	await lab.get_tree().process_frame
	player.advance(length - player.age - 0.001)
	_check(player.target_offset.length() < 0.0001 and player.sequence.caster_offset.length() < 0.0001, "settled before reset")
	player.advance(0.002)
	_check(player.sequence == null and suite.ends.size() == ends + 1 and suite.ends.back() == id
		and suite.hits.size() == hits + 1, "finish without extra impacts")
	_check(room.hero.clip == "idle" and room.hero.position == room.caster and room.dummy.position == room.target, "restore poses")
	_check(room.moon.light_energy == key and room.environment.ambient_light_energy == ambient, "restore light")
	_check(lab.post.scroll_px == Vector2.ZERO and lab.post.dof_strength == dof and room.camera.fov == fov, "restore optics")
	_check(not player._feedback._overlay.visible and not player.get_node("VfxBounce").visible, "no after-image")


func _vectors() -> void:
	label = "arbitrary 3D direction"
	lab.configure(&"infantry", 2, 0.0)
	var to: Vector3 = Vector3(3, 1, -2)
	for source: Vector3 in [Vector3(1, 1, 2), Vector3(-2, -1, 0), Vector3(0, 0, -3), Vector3(0, 1, 0)]:
		for id: StringName in lab.BATCH:
			if id == &"weapon_break":
				continue
			_check(player.play(id, to + source, to, {"strike_delay": 0.29}), "play " + id)
			var fx: Physical = player.sequence as Physical
			_check(fx.mount_type == &"infantry" and is_equal_approx(player.contact, fx.cue.windup + 0.29), "default and custom delay")
			_check(fx.path.axis.is_equal_approx(fx.path.start.direction_to(Physical.CHEST)), "height-aware axis")
			_check(fx.path.point(0.6).is_finite() and fx.path.tangent(0.6).is_finite(), "finite geometry")
			player.advance(player.contact + 0.4)
			_check(fx.global_position + fx.path.tip == to + Physical.CHEST and player.local_time == player.contact, "dropped frame sees contact " + id)
			player.cancel()
	for id: StringName in [&"lance_throw", &"axe_throw"]:
		for n: int in [1, 2]:
			for h: float in [-1.0, 1.0]:
				lab.configure(&"cavalry", n, h)
				lab.fire(id)
				var fx: Physical = player.sequence as Physical
				player.advance(player.contact)
				_check(fx.path.tip.is_equal_approx(Physical.CHEST) and fx.path.axis.y * h > 0, "throw slope")
				player.cancel()


func _approaches() -> void:
	label = "approach curves"
	var reaches: PackedFloat32Array = []
	var heights: PackedFloat32Array = []
	var peaks: PackedFloat32Array = []
	var recoil: PackedFloat32Array = []
	for mount: StringName in Mount.TYPES:
		lab.configure(mount, 2, 0)
		lab.fire(&"lance_thrust")
		var fx: Physical = player.sequence as Physical
		player.advance(player.contact * 0.50)
		peaks.append(fx.caster_offset.y)
		player.advance(player.contact - player.age)
		reaches.append(fx.caster_offset.x)
		heights.append(fx.path.start.y)
		recoil.append(player.target_offset.length())
		player.advance(fx.cue.stop + 0.125)
		if mount == &"pegasus":
			_check(fx.caster_offset.y > heights[2] - fx.approach.height, "float away after the dive")
		player.cancel()
	_check(reaches[0] > 0 and reaches[1] > reaches[0] and recoil[1] > recoil[0], "short step and heavier ride")
	_check(heights[0] < heights[1] and heights[1] < heights[2] and heights[2] < heights[3], "four distinct emission heights")
	_check(peaks[3] > peaks[2] and peaks[2] > heights[2] and peaks[3] > heights[3], "wyvern higher than pegasus before dive")


func _framing() -> void:
	label = "airborne framing"
	for h: float in [-1.0, 1.0]:
		for d: int in [1, 2, 4]:
			lab.configure(&"wyvern", d, h)
			lab.fire(&"axe_cleave")
			var fx: Physical = player.sequence as Physical
			var top: float = 10000.0
			var bottom: float = 0.0
			for i: int in 24:
				var blade: Vector3 = room.target + fx.path.tip
				var head: Vector3 = room.hero.global_position + Vector3.UP * 0.86
				var camera: Camera3D = room.camera
				if fx.path.fraction > 0.0:
					top = minf(top, camera.unproject_position(blade).y)
				top = minf(top, camera.unproject_position(head).y)
				bottom = maxf(bottom, maxf(camera.unproject_position(room.hero.global_position).y,
					camera.unproject_position(room.dummy.global_position).y))
				player.advance(1.0 / 60.0)
			var grid: Vector2 = room.get_viewport().size
			_check(top > 0, "blade visible at h=%.1f d=%d top=%.2f" % [h,d,top])
			var panel: float = lab.dock.get_child(4).get_global_rect().position.y
			var feet: Vector2 = lab.post.world_viewport_to_screen(Vector2(grid.x * 0.5, bottom))
			_check(feet.y < panel, "feet clear the panel at h=%.1f d=%d feet=%.2f panel=%.2f" % [h,d,feet.y,panel])
			player.cancel()
			await lab.get_tree().process_frame


func _seed() -> void:
	label = "deterministic reuse"
	var samples: Array[PackedColorArray] = []
	var readback: Array[PackedColorArray] = []
	var grips: Array[Vector3] = []
	var pooled: Physical
	for value: int in [41, 41, 62, 41]:
		player.play(&"lance_throw", room.caster, room.target, {"mount_type": "pegasus", "seed": value})
		var fx: Physical = player.sequence as Physical
		if samples.size() == 1:
			_check(fx == pooled, "reuse same instance")
		pooled = fx
		player.advance(player.contact - 0.042)
		samples.append(fx._spray.seeds)
		if DisplayServer.get_name() != "headless":
			var gpu: PackedColorArray = []
			for i: int in fx._spray.seeds.size():
				var expected: Color = fx._spray.seeds[i]
				# The OpenGL Compatibility instance buffer uses four binary16 channels.
				if RenderingServer.get_current_rendering_method() == "gl_compatibility":
					var bits: PackedByteArray = [0, 0]
					for channel: int in 4:
						bits.encode_half(0, expected[channel])
						expected[channel] = bits.decode_half(0)
				gpu.append(fx._spray.multimesh.get_instance_custom_data(i))
				_check(gpu[i] == expected, "GPU instance %d" % i)
			readback.append(gpu)
		grips.append(fx.path.tip)
		player.cancel()
	_check(samples[0] == samples[1] and samples[0] != samples[2] and samples[0] == samples[3], "seeded sparks")
	if not readback.is_empty():
		_check(readback[0] == readback[1] and readback[0] != readback[2] and readback[0] == readback[3], "GPU replay")
	_check(grips.all(func(p: Vector3) -> bool: return p == grips[0]), "seed never moves the weapon")
	lab.configure(&"infantry", 2, 0.0)
	lab.fire(&"lance_throw")
	_check(player.sequence.mount_type == &"infantry", "no stale mount")


func _interruptions() -> void:
	label = "interruption"
	player.cancel()
	var hits: int = suite.hits.size()
	var ends: int = suite.ends.size()
	var fov: float = room.camera.fov
	var dof: float = lab.post.dof_strength
	for id: StringName in lab.BATCH:
		lab.fire(id)
		player.advance(player.contact - 0.025)
		var cast: Node = player.sequence
		_check(not player.play(&"bow_shot", room.caster, room.target, {"mount_type": "unknown"})
			and player.sequence == cast, "reject invalid stance before cancelling")
		var t: float = player.local_time
		player.low_spec = true
		player.low_spec = false
		_check(t == player.local_time and room.camera.fov < fov, "quality change at same instant")
		player.cancel()
		player.advance(1.0)
		_check(not cast.visible and room.camera.fov == fov and lab.post.dof_strength == dof, "rewind optics")
		_check(room.hero.position == room.caster and room.dummy.position == room.target, "rewind poses")
	_check(suite.hits.size() == hits and suite.ends.size() == ends, "no delayed signals")
	player.speed = 0.35
	lab.fire(&"axe_throw")
	player.advance(player.contact / player.speed)
	_check(lab.attack_frame == 2 and suite.hits.size() == hits + 1, "slow motion contact")
	room.camera.fov = 27.5
	lab.post.dof_strength = 0.33
	player.advance(0.015)
	player.cancel()
	_check(room.camera.fov == 27.5 and lab.post.dof_strength == 0.33, "camera retains new host values")
	room.camera.fov = fov
	lab.post.dof_strength = dof
	player.speed = 1.0
	lab.fire(&"weapon_break", true)
	player.advance(player.contact)
	player.cancel()
	_check(not player._feedback._overlay.visible and suite.ends.size() == ends, "cancel break at contact")
	# A rewind requested by a pose subscriber on the hit frame must preempt impact.
	hits = suite.hits.size()
	lab.fire(&"lance_thrust")
	player.sampled.connect(player.cancel, CONNECT_ONE_SHOT)
	player.advance(player.contact)
	_check(player.sequence == null and suite.hits.size() == hits, "cancel while sampling contact")
	var previous: int = suite.ends.size()
	for id: StringName in [&"lance_throw", &"axe_throw", &"bow_shot", &"shuriken_throw"]:
		lab.fire(id)
		player.advance(player.contact - 0.042)
		await lab.get_tree().process_frame
		var fx: Physical = player.sequence as Physical
		player.cancel()
		_check(not fx.path._trail.emitting and fx.path._trail.get_current_length() == 0.0, "discard trail " + id)
	_check(suite.ends.size() == previous and suite.hits.size() == hits, "no stale projectiles")


func _switch_back() -> void:
	# Interrupt a mounted attack and a live shield caption with the original hotkeys.
	lab.configure(&"wyvern", 2, 0.0)
	var fov: float = room.camera.fov
	var dof: float = lab.post.dof_strength
	for id: StringName in lab.SLOTS:
		label = "switch back to " + id
		var storm: bool = id == &"thunderstorm"
		lab.fire(&"axe_throw" if storm else &"weapon_break", not storm)
		player.advance(player.contact)
		var hits: int = suite.hits.size()
		var ends: int = suite.ends.size()
		suite._key(KEY_1 if storm else KEY_2)
		_check(player.active_id == id and is_equal_approx(player.contact, 0.70 if storm else 0.50), "original timing")
		_check(room.caster == Terrace.CASTER and room.target == Terrace.TARGET and room.camera.position == Vector3(0, 3.60, 8.10), "original framing")
		_check(room.camera.fov == fov and lab.post.dof_strength == dof, "no retained punch-in")
		player.advance(player.contact)
		await lab.get_tree().process_frame
		var body: ShaderMaterial = room.hero.get_child(0).material_override
		var tex: Texture2D = body.get_shader_parameter("albedo_tex")
		_check(tex.resource_path.ends_with("elias_attack_se_4f.png") and body.get_shader_parameter("frame") == 2, "Elias contact")
		_check(player._feedback._banner.visible and player._feedback._banner._cue == player.cue
			and player._feedback._veil.visible and not player._feedback._caption.visible, "original title and veil")
		player.advance(player.duration())
		_check(suite.hits.size() == hits + 1 and suite.hits.back() == id
			and suite.ends.size() == ends + 1 and suite.ends.back() == id, "only the new cast finishes")


func _optional_sheets() -> void:
	label = "guest sheets unavailable"
	# Model a checkout with only the original actor. No changes to textures or files.
	var saved: Dictionary[StringName, Dictionary] = room._clips
	room._clips = {&"elias": saved[&"elias"]}
	lab.configure(&"infantry", 2, 0.0)
	for id: StringName in lab.ACTORS:
		lab.fire(id)
		player.advance(player.contact)
		_check(room.hero.clips.attack.tex.resource_path.ends_with("elias_attack_se_4f.png")
			and lab.attack_frame == 2 and player.active_id == id, "fallback " + id)
		player.cancel()
	room._clips = saved


func _orthographic() -> void:
	label = "orthographic board"
	var size: float = room.camera.size
	var projection: Camera3D.ProjectionType = room.camera.projection
	room.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	lab.fire(&"lance_thrust")
	player.advance(player.contact)
	_check(room.camera.size < size, "orthographic punch-in")
	player.cancel()
	_check(room.camera.size == size, "restore orthographic scale")
	room.camera.projection = projection
