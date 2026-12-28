extends Node3D
## One local animation clock drives the two strips, contact, sound and camera.
const Actor := preload("mount_actor.gd")
const Bridge := preload("bridge.gd")
const Physical := preload("res://scripts/vfx/physical.gd")
const Ink := preload("res://scripts/vfx/stroke_mesh.gd")
const Cue := preload("res://scripts/vfx/vfx_cue.gd")
const BOOK := preload("res://scripts/vfx/catalog.tres")
const WEAPONS := {"elias": &"sword_slash", "celia": &"lance_thrust", "bern": &"axe_cleave"}
const SOUND := {"elias": "sword_slash", "celia": "spear_thrust", "bern": "axe_heavy"}
const VIEW := Basis(Vector3.RIGHT, -0.215)
const MOVE_TIME := 1.84
const RETURN_TIME := 0.88
enum Mode { IDLE, STRIKE, MOVE }

# Physical computes its path in target space. Supply the actual animated grip in
# that same space, letting the original path keep its fixed end at the chest.
class MountedGrip extends "res://scripts/vfx/mount_profile.gd":
	var hand: Vector3
	func offset(_hit: float) -> Vector3:
		return hand - _source - Vector3.UP * height - forward * 0.105

	# The long charge and bank have their own world-space particle tracks.
	func paint(_ink: Ink, _hit: float, _low: bool) -> void:
		pass

var stage := Bridge.new()
var camera := Camera3D.new()
var unit: Actor
var enemy := Actor.new()
var lamp := OmniLight3D.new()
var wake: Ink
var weapon: Physical
var grip_track: MountedGrip
var cue: Cue
var mode := Mode.IDLE
var elapsed := 0.0
var clock := 0.0
var contact := 0.0
var lead := 0.0
var hit := -10.0
var hits := 0
var slow := false
var steep := false
var flight_seconds := 0.0
var _launch_seconds: float
var _glide_seconds: float
var low := false
var left := false
var elevation := 0
var goal: Vector3
var phase := ""
var _start_hover: float
var _wind := false
var _audio: Array[AudioStreamPlayer] = []
var _meta := Actor.read_meta()


func build() -> void:
	add_child(stage)
	stage.build()
	add_child(camera)
	camera.current = true
	camera.basis = VIEW
	camera.near = 0.12
	camera.far = 55.0
	camera.fov = 36.0
	add_child(enemy)
	enemy.infantry("enemy_soldier")
	add_child(lamp)
	lamp.hide()
	wake = Ink.new(self, VIEW)
	for i: int in 3:
		var channel := AudioStreamPlayer.new()
		channel.volume_db = -9.0 if i > 0 else -15.0
		add_child(channel)
		_audio.append(channel)
	select(1)


func select(index: int, sword: bool = false) -> void:
	if unit:
		unit.free()
	unit = Actor.new()
	flight_seconds = 0.0
	add_child(unit)
	unit.mount(_meta, index, "elias" if index == 0 and sword else Actor.RIDERS[index])
	cue = BOOK.effects[WEAPONS[unit.hero]]
	_audio[0].stream = load("res://assets/audio/se/map/map_foot_%s.wav" % ("flying" if unit.flies else "horse"))
	_audio[1].stream = load("res://assets/audio/se/battle/se_%s.wav" % SOUND[unit.hero])
	_audio[2].stream = load("res://assets/audio/se/battle/se_hit_armor_1.wav")
	set_light(stage.dusk)
	begin(Mode.IDLE)


func set_light(dusk: bool) -> void:
	stage.lighting(dusk, low)
	for person: Actor in [unit, enemy, stage.lutz]:
		person.tint(Color("fff0e0") if dusk else Color.WHITE)


func begin(next: Mode) -> void:
	if weapon:
		weapon.retire()
		weapon.free()
		weapon = null
	for channel: AudioStreamPlayer in _audio:
		channel.stop()
	mode = next
	hits = 0
	_wind = false
	elapsed = 0.0
	hit = -10.0
	stage.set_layout(-1.0 if left else 1.0, elevation, mode == Mode.MOVE)
	goal = Vector3(Bridge.GOAL * stage.sign_x, elevation, 0)
	_start_hover = _hover(clock)
	if mode != Mode.IDLE:
		_audio[0].play()
	if mode == Mode.STRIKE:
		if unit.flies:
			lead = 0.55 if unit.heavy else 0.42
			contact = lead + (0.38 if unit.heavy else 0.34)
			# Take off from the current wing pose. Finish a forward stroke
			# into the broad F1 glide, even when triggered halfway through F1.
			var fps := float(unit.motions[Actor.FLIGHT].fps)
			var cycle := unit.count / fps
			_launch_seconds = fposmod(flight_seconds, cycle)
			var spread := 1.5 / fps
			_glide_seconds = spread + cycle * ceilf((_launch_seconds + 0.72 * lead - spread) / cycle)
		else:
			lead = 0.38
			contact = lead + float(unit.motions.attack.hit_frame) / float(unit.motions.attack.fps)
		var source := Vector3(-stage.sign_x * 2.18, -elevation, 0.0)
		weapon = Physical.new()
		add_child(weapon)
		weapon.position = goal
		weapon.mount_type = (&"wyvern" if unit.heavy else &"pegasus") if unit.flies else &"cavalry"
		weapon.configure(cue, source, VIEW, contact, cue.seed_value)
		weapon.build()
		grip_track = MountedGrip.new(weapon.mount_type, source, contact, 0.0, cue.tail, 0)
		weapon.approach = grip_track
		lamp.light_color = cue.light_color
		lamp.omni_range = cue.light_radius
	advance(0.0)


func _hover(time: float) -> float:
	if unit.heavy:
		return 1.25 + sin(time * 3.8) * 0.116 + sin(time * 7.6) * 0.039
	return 1.15 + sin(time * 3.1) * 0.082 if unit.flies else 0.0


func advance(delta: float) -> void:
	var dt := delta * (0.35 if slow else 1.0)
	var t := elapsed + dt
	var held := 0.0
	if mode == Mode.STRIKE:
		if hits == 0 and t + 0.000001 >= contact:
			t = clampf(t, contact, contact + cue.stop)
			hits = 1
			_audio[2].play()
		if not _wind and t >= contact - (0.14 if unit.hero == "bern" else 0.096):
			_wind = true
			_audio[1].play()
		held = clampf(t - contact, 0.0, cue.stop)
		clock += (t - held) - (elapsed - clampf(elapsed - contact, 0.0, cue.stop))
		hit = t - held - contact
		if hits == 1 and t <= contact + cue.stop:
			hit = 0.0
		if unit.flies:
			flight_seconds = lerpf(_launch_seconds, _glide_seconds, minf(t / lead, 1.0))
			if hit > 0.0:
				# Integral of a 1.9x downbeat easing back to 1x over 0.5 s.
				var boost := minf(hit, 0.5)
				flight_seconds += hit + 0.9 * boost * (1.0 - boost)
	else:
		clock += dt
		if unit.flies:
			flight_seconds += dt
	elapsed = t
	if (mode == Mode.STRIKE and hit >= RETURN_TIME) or (mode == Mode.MOVE and t >= MOVE_TIME):
		begin(Mode.IDLE)
		return
	wake.begin()
	lamp.visible = false
	var push := 0.0
	var flash := 0.0
	var recoil := 0.0
	var kick := 0.0
	var dir := stage.sign_x
	match mode:
		Mode.IDLE:
			phase = "待機"
			_pose("idle", clock, Bridge.HOME, 0.0, _hover(clock), 0.0, false)
		Mode.MOVE:
			_move(t)
		Mode.STRIKE:
			_strike(t - held)
			push = smoothstep(-0.25, 0.015, hit) * (1 - smoothstep(0.07, 0.54, hit))
			grip_track.hand = unit.grip() - goal
			weapon.low = low
			weapon.sample(t - held, hit)
			lamp.visible = weapon.light_envelope > 0.01
			lamp.position = goal + weapon.light_position
			lamp.light_energy = weapon.light_envelope * cue.light_power
			if hit >= 0.0:
				flash = exp(-hit * 17.0)
				kick = exp(-hit * 14.0) * (0.092 if unit.heavy else (0.06 if unit.hero == "bern" else 0.039))
				recoil = (0.16 + 0.84 * (1 - exp(-hit * 32.0))) * (1 - smoothstep(0.11, 0.49, hit))
				recoil *= cue.recoil * weapon.recoil_scale * 1.42
				_ring(hit)
	wake.end()
	enemy.position = goal + Vector3.RIGHT * dir * recoil
	enemy.stand(VIEW, clock, not left, flash, recoil * 0.23)
	stage.lutz.stand(VIEW, clock, left)
	_camera(push, kick)


func _camera(push: float, shake: float) -> void:
	var dir := stage.sign_x
	# Frame the entire vertical span before pushing in. Keep both the high
	# rider and the low defender inside the mobile HUD's clear centre.
	var height := unit.position.y + unit.altitude
	if unit.flies:
		# Ignore idle bob in the camera, including both joins to the idle loop.
		var rest := 1.25 if unit.heavy else 1.15
		if mode == Mode.IDLE:
			height = rest
		elif mode == Mode.MOVE:
			height += rest - _hover(clock)
		elif hit < 0.0:
			height += (rest - _start_hover) * (1.0 - smoothstep(0.0, lead, elapsed))
		else:
			height += (rest - _hover(clock)) * smoothstep(0.0, 0.52, hit)
	var top := maxf(1.16 + elevation, height + (1.91 if unit.heavy else 1.69))
	var bottom := minf(0.0, elevation)
	var center := (top + bottom) * 0.49
	var focus := Vector3(dir * 1.50 * push, center, 0.0)
	if mode == Mode.MOVE:
		focus.x = -dir * 0.37
	focus += Vector3(dir * sin(hit * 109 + 0.65), cos(hit * 89.0), 0) * shake
	var distance := (8.05 if unit.flies else 7.40) + absf(elevation) * 0.6
	var span := (top - bottom) * 2.47 + 0.36
	camera.position = focus + VIEW.z * maxf(span, lerpf(distance, 5.25 + absf(elevation) * 0.96, push))


func _pose(key: String, seconds: float, x: float, z: float, height: float, pitch: float, reverse: bool) -> void:
	var world_x := x * stage.sign_x
	unit.position = Vector3(world_x, stage.floor_at(world_x, z), z)
	unit.pose(VIEW, key, seconds, clock, left != reverse, height - unit.position.y, pitch, flight_seconds)


func _move(t: float) -> void:
	phase = "段越え" if unit.flies else "迂回"
	var reverse := t > MOVE_TIME * 0.5
	var u := smoothstep(0.0, 0.80, minf(t, MOVE_TIME - t))
	var x := Bridge.HOME + u * 3.0
	var z := 0.0 if unit.flies else smoothstep(0.0, 0.29, minf(u, 1.0 - u)) * 1.13
	var height := _hover(clock) + (0.59 * sin(PI * u) if unit.flies else 0.0)
	_pose("move", t, x, z, height, -0.086 * sin(PI * u), reverse)
	_speed(sin(PI * u), reverse)


func _strike(t: float) -> void:
	var air := unit.flies
	var key := "move"
	var seconds := t
	var x := Bridge.HOME
	var z := 0.0
	var h := 0.0
	var pitch := 0.0
	var turn := false
	var force := 0.0
	var reach := Bridge.GOAL - (1.46 if unit.heavy else 1.23)
	var peak := 2.30 if unit.heavy else 2.10
	# The leading wing extends past the ledge before the shadow crosses it.
	# On uphill hits keep the clearance plane above the defender's deck.
	var low_point := maxf(0.21, elevation + 0.06) if air else 0.0
	if air and t >= lead and hit < 0.30:
		key = "attack"
		seconds = hit
	elif not air and t >= lead and t < lead + unit.count / float(unit.motions.attack.fps):
		key = "attack"
		seconds = t - lead
	if hit < 0.0:
		var lift := smoothstep(0.0, lead, t)
		var u := clampf((t - lead) / (contact - lead), 0.0, 1.0)
		if air:
			phase = "上昇" if t < lead else "急降下"
			var plunge := pow(u, 2.25 if unit.heavy else 1.68)
			h = lerpf(lerpf(_start_hover, peak, lift), low_point, plunge)
			x = lerpf(Bridge.HOME - 0.32 * lift, reach, plunge)
			force = smoothstep(0.0, 0.72, u)
			pitch = 0.19 * sin(PI * lift) - (0.58 if steep else 0.42) * sin(PI * pow(u, 1.5))
			pitch -= 0.13 * plunge
		else:
			phase = "疾走" if t < lead else "踏み込み"
			x += 2.15 * smoothstep(0.0, lead + 0.09, t)
			x = lerpf(x, reach, smoothstep(0.52, 1.0, u))
			pitch = 0.35 * sin(PI * smoothstep(0.04, 1.0, u))
			force = maxf(sin(PI * lift), u)
	else:
		phase = "命中" if hit < 0.08 else "帰還"
		var u := smoothstep(0.075, RETURN_TIME, hit)
		turn = hit > 0.33 and hit < RETURN_TIME - 0.07
		x = lerpf(reach, Bridge.HOME, u)
		z = sin(PI * u) * (0.63 if air else 0.29)
		if air:
			if hit >= 0.08 and hit < 0.45:
				phase = "引き上げ"
			h = lerpf(low_point, _hover(clock), smoothstep(0.0, 0.52, hit)) + 0.75 * sin(PI * u)
			pitch = -0.13 + 0.13 * smoothstep(0.02, 0.16, hit) + 0.25 * sin(PI * smoothstep(0.04, 0.54, hit))
		else:
			pitch = 0.09 * sin(PI * smoothstep(0.04, 0.25, hit))
		force = maxf(1.0 - smoothstep(0.0, 0.18, hit), sin(u * PI) * 0.73)
	_pose(key, seconds, x, z, h, pitch, turn)
	_speed(force, turn)


func _speed(strength: float, reverse: bool) -> void:
	if strength < 0.005:
		return
	var dir := -stage.sign_x if reverse else stage.sign_x
	var p := unit.position + Vector3.UP * unit.altitude
	var run := Vector3.RIGHT * dir
	if unit.flies:
		var fall := mode == Mode.STRIKE and hit <= 0.05
		var trail := -run * 1.56 + Vector3.UP * (1.08 if fall else -0.28)
		for i: int in (3 if low else 6):
			var at := p + Vector3.UP * (0.36 + 0.10 * i) + VIEW.z * (0.13 if i % 2 == 0 else -0.08)
			at -= run * (0.31 + 0.11 * sin(i * 33.0))
			var tail := at + trail * strength * (0.80 + 0.24 * sin(clock * 14.0 + i * 5.0))
			wake.flick(at, tail, VIEW.y * 0.058, strength * (0.033 if i % 3 else 0.064),
				Color("ffe8ab" if unit.heavy else "c1fbff", 0.83 * strength))
	else:
		for i: int in (10 if low else 20):
			var u := fposmod(clock * 2.65 + i * 0.37, 1.0)
			var at := p - run * (0.38 + u * (0.79 + 0.41 * cos(i * 13.0)))
			at += Vector3(0, 0.03 + sin(PI * u) * (0.095 + 0.086 * sin(i * 7.0)), 0.22 * sin(i * 19.0))
			var r := (1.0 - u) * (0.021 + 0.033 * (i % 3)) * strength
			var a := VIEW.x * r
			var b := VIEW.y * r
			wake.quad(at-a-b, at+a-b, at+a+b, at-a+b, Color("ffd594", 0.72 * strength))


func _ring(age: float) -> void:
	var u := age / 0.34
	if u >= 1.0:
		return
	var radius := (1.0 - pow(1.0 - u, 3.0)) * (1.75 if unit.heavy else 1.09) + 0.23
	for i: int in 3:
		wake.arc(goal + Vector3.UP * 0.032, Vector3.RIGHT * radius, Vector3.BACK * radius,
			u + i * TAU/3, 2.03, (1 - u) * (0.135 if unit.heavy else 0.078), Color(cue.accent, 1.0-u))
