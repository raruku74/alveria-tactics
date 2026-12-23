extends "res://scripts/vfx_claude/cast.gd"
## ブリザード: the cold is drawn to a point, runs across the water, holds its breath - and closes.
##   0.00 a snow crystal reasons itself into shape, lanterns shrink
##   0.50 release: the ground and the canal freeze along the line of fire, the storm follows
##   ~1.15 arrival: every flake stops in mid-air
##   contact: needles of ice shut around the target; +0.80 s they shatter; the canal stays frozen a while longer
const RELEASE: float = 0.50
const STILL: float = 0.27
const SHATTER: float = 0.80
const ICE: Color = Color(0.46, 0.80, 1.0)
const STEP: float = 1.0 / 120.0
## offset right, offset to viewer, height, width, lean (deg, + = right), birth delay
const NEEDLES: Array[Array] = [
	[-0.08, -0.46, 2.45, 0.50, 3.0, 0.000], [0.40, -0.40, 1.95, 0.42, 15.0, 0.012], [-0.52, -0.34, 1.60, 0.38, -13.0, 0.012],
	[0.12, -0.72, 1.70, 0.40, 8.0, 0.025], [0.74, -0.10, 1.38, 0.34, 28.0, 0.025], [-0.78, -0.02, 1.08, 0.32, -26.0, 0.030],
	[1.02, -0.32, 0.98, 0.28, 38.0, 0.045], [-1.02, -0.28, 0.74, 0.26, -36.0, 0.050], [-0.34, 0.34, 0.84, 0.28, -15.0, 0.015],
	[0.32, 0.38, 1.02, 0.31, 17.0, 0.020], [0.00, 0.50, 0.58, 0.24, 2.0, 0.030], [0.70, 0.36, 0.66, 0.24, 36.0, 0.040],
	[-0.70, 0.38, 0.50, 0.22, -34.0, 0.045], [1.28, 0.04, 0.52, 0.20, 46.0, 0.060], [-0.20, 0.72, 0.30, 0.16, -14.0, 0.055],
	[0.42, 0.74, 0.34, 0.17, 24.0, 0.055],
]
var _arrive: float
var _travel: PackedFloat32Array = []
var _fall: PackedFloat32Array = []
var _flower: MeshInstance3D
var _flower_mat: ShaderMaterial
var _mark: MeshInstance3D
var _mark_mat: ShaderMaterial
var _breath: MeshInstance3D
var _breath_mat: ShaderMaterial
var _wind: MultiMeshInstance3D
var _wind_mat: ShaderMaterial
var _veils: Array[MeshInstance3D] = []
var _tomb: MultiMeshInstance3D
var _tomb_mat: ShaderMaterial
var _spark: MeshInstance3D
var _spark_mat: ShaderMaterial
var _thorns: MultiMeshInstance3D
var _wave: MeshInstance3D
var _wave_mat: ShaderMaterial
var _thorn_mat: ShaderMaterial
var _clouds: Array[MultiMeshInstance3D] = []
var _splinters: MultiMeshInstance3D
var _stars: Array[MultiMeshInstance3D] = []


func configure() -> void:
	title = "ブリザード"
	caption = "上級氷魔法　　射程 3 – 10"
	tone = ICE
	_arrive = RELEASE + 0.46 + 0.034 * reach
	contact = _arrive + STILL
	tail = 3.05
	holds = [Vector2(0.0, 0.085), Vector2(SHATTER, 0.05)]
	light = ICE
	light_range = 4.8


## When the freezing edge passes `d` metres from the caster.
func _passes(d: float) -> float:
	return lerpf(RELEASE, _arrive, -0.5 + sqrt(0.25 + 2.0 * clampf(d / reach, 0.0, 1.0)))


func _front(t: float) -> float:
	var x: float = Kit.ramp(t, RELEASE, _arrive)
	return reach * (0.5 * x * x + 0.5 * x)


func _gust(t: float) -> float:
	var h: float = t - contact
	if h < 0.0:
		return 0.35 + 10.5 * smoothstep(RELEASE - 0.12, RELEASE + 0.30, t) * (1.0 - smoothstep(_arrive - 0.05, _arrive + 0.05, t)) * 1.0 \
			- 0.30 * smoothstep(_arrive - 0.05, _arrive + 0.05, t)
	return 0.30 + 11.0 * exp(-h * 3.4) + (3.2 * exp(-(h - SHATTER) * 4.0) if h > SHATTER else 0.0)


func build() -> void:
	var total: float = contact + tail
	var a: float = 0.0
	var b: float = 0.0
	for i: int in ceili(total / STEP) + 2:
		_travel.append(a)
		_fall.append(b)
		var t: float = i * STEP
		a += _gust(t) * STEP
		b += (0.34 if t < _arrive or t > contact else 0.02) * STEP
	var right: Vector3 = view.x
	var side: Vector3 = dir.cross(Vector3.UP)
	var middle: Vector3 = (from + to) * 0.5

	_flower_mat = Kit.material(preload("res://scripts/vfx_claude/snowflower.gdshader"), 12, {"cells": 58.0})
	_flower = Kit.card(self, Vector2.ONE * 1.06, _flower_mat, Transform3D(view, from + dir * 0.62 + Vector3.UP * 0.86 + view.z * 0.35))
	_mark_mat = Kit.material(preload("res://scripts/vfx_claude/snowflower.gdshader"), 1, {"cells": 132.0})
	_mark = Kit.card(self, Vector2.ONE * 2.7, _mark_mat, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), to + Vector3.UP * 0.026))
	_breath_mat = Kit.material(preload("res://scripts/vfx_claude/breath.gdshader"), 11, {"noise_tex": Kit.NOISE})
	var face: Basis = Basis(view.x if right.dot(dir) >= 0.0 else -view.x, view.y, view.z)
	_breath = Kit.card(self, Vector2(0.50, 0.24), _breath_mat, Transform3D(face, from + dir * 0.36 + Vector3.UP * 0.69 + view.z * 0.2))

	# storm
	_wind_mat = Kit.material(preload("res://scripts/vfx_claude/snow_wind.gdshader"), 9, {
		"origin": middle, "wind": dir, "across": side, "box": Vector3(reach + 6.4, 4.2, 5.4), "eye": to,
	})
	var flakes: Array[Transform3D] = []
	for i: int in 620:
		var size: float = 1.05 if rng.randf() < 0.62 else (2.05 if rng.randf() < 0.80 else 3.05)
		flakes.append(Transform3D(Basis(Vector3(rng.randf(), rng.randf(), rng.randf()),
			Vector3(size, rng.randf(), rng.randf()), Vector3(rng.randf(), 0, 0)), Vector3.ZERO))
	_wind = Kit.swarm(self, Kit.quad(), _wind_mat, flakes)
	for i: int in 6:
		var length: float = reach + 5.6
		var high: float = [1.3, 1.6, 0.55, 1.8, 1.0, 1.4][i]
		var at: Vector3 = middle - dir * length * 0.5 + side * [-1.5, -0.6, 1.1, -2.1, -0.35, -1.0][i] + Vector3.UP * [0.55, 1.45, -0.10, 2.15, 0.25, 0.95][i]
		var mat: ShaderMaterial = Kit.material(preload("res://scripts/vfx_claude/snow_veil.gdshader"), 6 + (i % 2), {
			"noise_tex": Kit.NOISE, "seed": i * 0.37 + 0.11, "amp": 0.18, "grid": Vector2(length * 56.0, high * 56.0),
		})
		_veils.append(Kit.mesh(self, Kit.ribbon(40), mat, Transform3D(Basis(dir * length, Vector3.UP * high, side), at)))

	# ice
	var spawn: Array[Vector4] = []   # point on a needle, size
	_tomb_mat = Kit.material(preload("res://scripts/vfx_claude/ice_crystal.gdshader"), 4)
	var tomb: Array = []
	for n: Array in NEEDLES:
		var lean: float = deg_to_rad(float(n[4]) + 5.0 * signf(right.dot(dir)))
		var axis: Vector3 = (Vector3.UP * cos(lean) + right * sin(lean) + Vector3.BACK * float(n[1]) * 0.30).normalized()
		var foot: Vector3 = ground(to + right * float(n[0]) + Vector3.BACK * float(n[1]))
		tomb.append([foot, axis, float(n[2]), float(n[3]), -0.045 + float(n[5]), 0.105, 0.0])
		for i: int in maxi(4, roundi(float(n[2]) * float(n[3]) * 24.0)):
			var u: float = pow(rng.randf(), 0.8)
			var off: Vector3 = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * float(n[3]) * 0.35 * (1.0 - u * 0.6)
			var p: Vector3 = foot + axis * float(n[2]) * u + off
			spawn.append(Vector4(p.x, p.y, p.z, (0.09 + 0.30 * pow(rng.randf(), 2.2)) * (0.65 + float(n[3]))))
	_tomb = _grove(tomb, _tomb_mat)
	# where the sweeping highlight leaves the tallest needle
	_spark_mat = Kit.material(preload("res://scripts/vfx_claude/star.gdshader"), 15, {"cells": 61.0, "tilt": 0.0})
	_spark = Kit.card(self, Vector2.ONE * 61.0 / 55.0, _spark_mat, Transform3D(view, tomb[0][0] + tomb[0][1] * (NEEDLES[0][2] * 0.97) + view.z * 0.4))
	# rim of blown snow running out over the paving
	_wave_mat = Kit.material(preload("res://scripts/vfx_claude/pressure_ring.gdshader"), 5, {"noise_tex": Kit.NOISE, "seed": 0.31})
	_wave = Kit.mesh(self, Kit.ring(), _wave_mat, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), to + Vector3.UP * 0.05))
	_thorn_mat = Kit.material(preload("res://scripts/vfx_claude/ice_crystal.gdshader"), 3)
	var thorns: Array = []
	var d: float = 0.75
	while d < reach - 0.75:
		var near: float = d / reach
		for twin: int in 2:
			var off: float = rng.randf_range(0.10, 0.62) * (1.0 if (twin + int(d * 10.0)) % 2 == 0 else -1.0)
			var foot: Vector3 = ground(from + dir * (d + rng.randf_range(-0.1, 0.1)) + side * off)
			var axis: Vector3 = (Vector3.UP + dir * rng.randf_range(0.35, 0.95) + side * off * 0.5).normalized()
			var tall: float = rng.randf_range(0.14, 0.30) + 0.30 * near * rng.randf()
			thorns.append([foot, axis, tall, tall * rng.randf_range(0.34, 0.46), _passes(d) - contact, 0.09, 1.55 + rng.randf() * 0.7])
		d += 0.30
	_thorns = _grove(thorns, _thorn_mat)

	# powder: along the lane, at the closing of the needles, at the shatter
	var lane: Array[Transform3D] = []
	for i: int in 90:
		var at: float = reach * (i + rng.randf()) / 90.0
		var s: float = rng.randf_range(-1.0, 1.0)
		lane.append(Kit.fleck(dir * rng.randf_range(0.8, 2.6) + side * s * 1.3 + Vector3.UP * rng.randf_range(0.2, 1.1),
			rng.randf_range(0.07, 0.17), _passes(at) - contact, rng.randf_range(0.28, 0.55), rng.randf(), 3.0, 0.4,
			ground(from + dir * at + side * s * 0.45) + Vector3.UP * 0.06))
	var burst: Array[Transform3D] = []
	for i: int in 120:
		var a_: float = TAU * (i + rng.randf()) / 120.0
		var out: Vector3 = Vector3(cos(a_), 0, sin(a_) * 0.85)
		burst.append(Kit.fleck(out * rng.randf_range(1.6, 5.6) + dir * 0.9 + Vector3.UP * rng.randf_range(0.2, 2.4),
			rng.randf_range(0.09, 0.27), rng.randf_range(-0.03, 0.03), rng.randf_range(0.35, 0.80), rng.randf(), 3.6, 0.5,
			to + out * rng.randf_range(0.25, 0.7) + Vector3.UP * 0.08))
	var crash: Array[Transform3D] = []
	for i: int in 64:
		var a_: float = TAU * rng.randf()
		var out: Vector3 = Vector3(cos(a_), 0, sin(a_) * 0.8)
		crash.append(Kit.fleck(out * rng.randf_range(0.5, 2.6) + dir * 0.5 + Vector3.UP * rng.randf_range(0.1, 1.5),
			rng.randf_range(0.10, 0.23), SHATTER + rng.randf_range(0.03, 0.13), rng.randf_range(0.35, 0.75), rng.randf(), 2.6, 0.7,
			to + out * rng.randf_range(0.1, 0.6) + Vector3.UP * rng.randf_range(0.1, 1.5)))
	for set_: Array[Transform3D] in [lane, burst, crash]:
		_clouds.append(Kit.swarm(self, Kit.quad(), Kit.material(preload("res://scripts/vfx_claude/puff.gdshader"), 0, {
			"noise_tex": Kit.NOISE, "floor_y": to.y}), set_))

	var pieces: Array[Transform3D] = []
	for p: Vector4 in spawn:
		var at: Vector3 = Vector3(p.x, p.y, p.z)
		var away: Vector3 = (at - to - Vector3.UP * 0.7)
		var v: Vector3 = Vector3(away.x, 0, away.z).normalized() * rng.randf_range(0.7, 3.3) + dir * rng.randf_range(0.2, 1.5) \
			+ Vector3.UP * (rng.randf_range(0.2, 2.9) + away.y * 0.6)
		pieces.append(Kit.fleck(v, p.w, SHATTER, rng.randf_range(0.75, 1.35), rng.randf(), 0.7, 8.2, at))
	_shuffle(pieces)
	_splinters = Kit.swarm(self, Kit.splinter(rng), Kit.material(preload("res://scripts/vfx_claude/shard.gdshader"), 0, {
		"floor_y": to.y,
		"inks": PackedVector3Array([Vector3(0.09, 0.20, 0.40), Vector3(0.16, 0.38, 0.60), Vector3(0.36, 0.67, 0.84), Vector3(0.62, 0.87, 0.98), Vector3(0.86, 0.97, 1.0)]),
	}), pieces)

	var spray: Array[Transform3D] = []
	for i: int in 170:
		var late: bool = i >= 64
		var v: Vector3 = Vector3(rng.randfn(), 0, rng.randfn() * 0.7).normalized() * rng.randf_range(1.2, 7.0 if not late else 4.6)
		v += dir * 1.2 + Vector3.UP * rng.randf_range(0.4, 6.0 if not late else 3.6)
		spray.append(Kit.fleck(v, 0.030, SHATTER if late else -0.01, rng.randf_range(0.30, 0.85), rng.randf(), 2.4, 6.0,
			to + v.normalized() * 0.3 + Vector3.UP * rng.randf_range(0.2, 0.5 if not late else 1.7)))
	var dust: Array[Transform3D] = []
	for i: int in 210:
		var close: bool = i % 5 < 3
		var spot: Vector3 = to if close else middle + dir * rng.randf_range(-0.55, 0.45) * reach
		var spread: float = 1.35 if close else 1.6
		dust.append(Kit.fleck(Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.05, 0.5) if close else 0.0, 0),
			0.018, SHATTER + rng.randf_range(0.02, 0.75), rng.randf_range(1.0, 1.75), rng.randf(), 1.6, 0.42,
			spot + Vector3(rng.randfn() * spread * 0.55, rng.randf_range(0.5, 2.5), rng.randfn() * 0.75)))
	_stars.append(Kit.swarm(self, Kit.quad(), Kit.material(preload("res://scripts/vfx_claude/glint.gdshader"), 14, {
		"floor_y": to.y, "stretch": 0.045}), spray))
	var glow: Array = get_meta("options").get("lanterns", [])
	_stars.append(Kit.swarm(self, Kit.quad(), Kit.material(preload("res://scripts/vfx_claude/glint.gdshader"), 14, {
		"floor_y": -9.0, "twinkle": 1.0, "wander": 0.10, "cool": Vector3(0.55, 0.80, 0.98),
		"lamp_pos": [glow[0] if glow.size() > 0 else Vector4(), glow[1] if glow.size() > 1 else Vector4()]}), dust))


func _shuffle(items: Array[Transform3D]) -> void:
	for i: int in range(items.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var keep: Transform3D = items[i]
		items[i] = items[j]
		items[j] = keep


## [foot, axis, height, width, birth, growth, melt]
func _grove(items: Array, mat: ShaderMaterial) -> MultiMeshInstance3D:
	var grove: MultiMesh = MultiMesh.new()
	grove.transform_format = MultiMesh.TRANSFORM_3D
	grove.use_custom_data = true
	grove.mesh = Kit.crystal(rng)
	grove.instance_count = items.size()
	for i: int in items.size():
		var n: Array = items[i]
		var up: Vector3 = n[1]
		var x: Vector3 = up.cross(Vector3.BACK).normalized().rotated(up, rng.randf() * TAU)
		grove.set_instance_transform(i, Transform3D(Basis(x * n[3], up * n[2], x.cross(up) * n[3]), n[0]))
		grove.set_instance_custom_data(i, Color(n[4], n[5], rng.randf(), n[6]))
	grove.custom_aabb = AABB(Vector3(-20, -4, -20), Vector3(40, 24, 40))
	var out: MultiMeshInstance3D = MultiMeshInstance3D.new()
	out.multimesh = grove
	out.material_override = mat
	out.layers = 2
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(out)
	return out


func sample(t: float, h: float) -> void:
	var share: float = 0.42 if low else 1.0
	var still: float = smoothstep(_arrive, _arrive + 0.10, t) * (1.0 - smoothstep(0.0, 0.02, h))
	var slot: int = clampi(int(t / STEP), 0, _travel.size() - 2)

	# --- the crystal in her hand
	var grown: float = Kit.out_cubic(Kit.ramp(t, 0.05, 0.40))
	var gone: float = Kit.ramp(t, RELEASE, RELEASE + 0.15)
	_flower.visible = t > 0.04 and gone < 1.0
	_flower.scale = Vector3.ONE * (1.0 + 0.10 * sin(PI * Kit.ramp(t, 0.36, 0.52)) * -1.0 + 1.25 * Kit.out_cubic(gone))
	_flower_mat.set_shader_parameter("grow", grown if gone <= 0.0 else 1.0)
	_flower_mat.set_shader_parameter("turn", 0.10 + 0.35 * t + gone * 0.5)
	_flower_mat.set_shader_parameter("thin", gone)
	_flower_mat.set_shader_parameter("power", 1.0 - gone * gone)
	_breath.visible = t > 0.10 and t < 0.66
	_breath_mat.set_shader_parameter("age", Kit.ramp(t, 0.10, 0.66))

	# --- the same crystal, laid out under the enemy while the air stands still
	var law: float = Kit.out_cubic(Kit.ramp(t, _arrive - 0.02, contact - 0.05))
	_mark.visible = law > 0.0 and h < 0.10
	_mark_mat.set_shader_parameter("grow", law)
	_mark_mat.set_shader_parameter("turn", 0.26)

	# --- storm
	var density: float = 0.10 * smoothstep(0.0, 0.3, t) + 0.90 * smoothstep(RELEASE, _arrive, t)
	density *= 1.0 - 0.72 * smoothstep(0.35, 1.0, h)
	density *= 1.0 - smoothstep(1.7, tail - 0.1, h)
	_wind.visible = density > 0.004
	Kit.portion(_wind, 0.45 if low else 1.0)
	_wind_mat.set_shader_parameter("travel", _travel[slot] + 4.0)
	_wind_mat.set_shader_parameter("fall", _fall[slot])
	_wind_mat.set_shader_parameter("gust", _gust(t) if still < 0.5 or h >= 0.0 else 0.0)
	_wind_mat.set_shader_parameter("density", density)
	_wind_mat.set_shader_parameter("seconds", t if still <= 0.0 else _arrive)
	_wind_mat.set_shader_parameter("whirl", smoothstep(_arrive - 0.35, _arrive, t) * (1.0 - smoothstep(0.1, 0.7, h)))
	var sheet: float = smoothstep(RELEASE + 0.05, _arrive - 0.12, t) * (1.0 - smoothstep(_arrive - 0.02, _arrive + 0.12, t))
	sheet = maxf(sheet, 0.95 * Kit.hit(h, 3.6))
	for i: int in _veils.size():
		var on: bool = sheet > 0.03 and (not low or i < 2)
		_veils[i].visible = on
		if on:
			var mat: ShaderMaterial = _veils[i].material_override
			mat.set_shader_parameter("travel", _travel[slot])
			mat.set_shader_parameter("power", sheet)
			mat.set_shader_parameter("front", 1.2 if t > _arrive else (_front(t) + 3.6) / (reach + 5.6))

	# --- ice
	_tomb.visible = h > -0.05 and h < SHATTER
	_tomb_mat.set_shader_parameter("clock", h)
	_tomb_mat.set_shader_parameter("refraction", not low)
	_tomb_mat.set_shader_parameter("heat", maxf(0.62 * Kit.hit(h, 11.0), 0.0) + (0.5 if h < 0.0 else 0.0) + 0.55 * Kit.in_cubic(Kit.ramp(h, SHATTER - 0.10, SHATTER)))
	_tomb_mat.set_shader_parameter("sweep", lerpf(-0.8, 3.6, Kit.ramp(h, 0.20, 0.56)))
	_tomb_mat.set_shader_parameter("crack", Kit.ramp(h, SHATTER - 0.26, SHATTER - 0.02))
	var wink: float = sin(PI * pow(Kit.ramp(h, 0.40, 0.66), 0.5))
	_spark.visible = wink > 0.02 and h < 0.66
	_spark_mat.set_shader_parameter("arms", Vector2(0.75, 0.95) * wink)
	_spark_mat.set_shader_parameter("heart", 0.10 * wink)
	var k: float = Kit.ramp(h, 0.0, 0.40)
	_wave.visible = k > 0.0 and k < 1.0
	_wave_mat.set_shader_parameter("k", k)
	_wave_mat.set_shader_parameter("radius", 2.5 * (0.22 + 0.78 * Kit.out_cubic(k)))
	_wave_mat.set_shader_parameter("band", 0.17 * (1.0 - k) + 0.02)
	_thorns.visible = t > RELEASE and h < 2.7
	_thorn_mat.set_shader_parameter("clock", h)
	_thorn_mat.set_shader_parameter("refraction", not low)
	_thorn_mat.set_shader_parameter("sweep", -9.0)
	_splinters.visible = h >= SHATTER and h < SHATTER + 1.4
	Kit.portion(_splinters, share)
	(_splinters.material_override as ShaderMaterial).set_shader_parameter("clock", h)
	for i: int in 3:
		var cloud: MultiMeshInstance3D = _clouds[i]
		cloud.visible = [t > RELEASE and h < 0.2, h > -0.04 and h < 1.05, h > SHATTER - 0.02 and h < SHATTER + 1.35][i]
		Kit.portion(cloud, share)
		(cloud.material_override as ShaderMaterial).set_shader_parameter("clock", h)
	for i: int in 2:
		_stars[i].visible = h > -0.02
		Kit.portion(_stars[i], share)
		(_stars[i].material_override as ShaderMaterial).set_shader_parameter("clock", h)

	# --- what the scene is asked to do
	var broken: float = h - SHATTER
	dim = 0.55 * smoothstep(0.0, 0.40, t) + 0.30 * smoothstep(_arrive - 0.05, _arrive + 0.12, t)
	dim *= 1.0 - 0.55 * smoothstep(0.0, 0.10, h)
	dim *= 1.0 - smoothstep(0.7, 1.9, h)
	lamps = 1.0 - 0.62 * smoothstep(0.05, 0.50, t) - 0.26 * smoothstep(_arrive - 0.1, _arrive + 0.1, t)
	lamps = lerpf(lamps, 1.0, smoothstep(1.15, 2.35, h))
	var hand: Vector3 = from + dir * 0.55 + Vector3.UP * 0.75
	var run: Vector3 = ground(from + dir * _front(t)) + Vector3.UP * 0.42
	if t < RELEASE:
		light_at = hand
		light_power = 1.5 * grown
	elif h < 0.0:
		light_at = hand.lerp(run, Kit.ramp(t, RELEASE, RELEASE + 0.12))
		light_power = lerpf(2.1, 0.85, still)
	else:
		light_at = to + Vector3(0, 0.75, 0.55)
		light_power = 1.05 + 5.2 * Kit.hit(h, 8.5)
		if broken >= 0.0:
			light_power = 3.6 * Kit.hit(broken, 6.0) + 0.50 * (1.0 - smoothstep(0.1, 1.2, broken))
	glow_from = Vector4(hand.x, hand.y, hand.z, 0.7 * grown * (1.0 - gone))
	frost = {
		"frost_from": from, "frost_to": to,
		"frost_front": _front(t) if t > RELEASE else -9.0,
		"frost_width": 0.78,
		"frost_burst": 1.75 * Kit.out_cubic(Kit.ramp(h, -0.03, 0.26)),
		"frost_amount": (1.0 - smoothstep(1.45, 2.85, h)) if t > RELEASE else 0.0,
		"frost_fresh": maxf(1.0 - smoothstep(_arrive, _arrive + 0.2, t), 0.75 * Kit.hit(h, 5.0)) if t > RELEASE else 0.0,
	}
	shake = Vector2(cos(h * 96.0) * 0.45, cos(h * 118.0 + 0.4)) * 3.4 * Kit.hit(h, 9.0)
	shake += Vector2(cos(broken * 104.0), cos(broken * 90.0) * 0.6) * 1.7 * Kit.hit(broken, 11.0)
	framing.x = -0.22 * smoothstep(0.0, 0.42, t) + 0.66 * smoothstep(RELEASE, _arrive + 0.12, t) - 0.44 * smoothstep(1.3, 2.7, h)
	framing.y = 0.10 * smoothstep(RELEASE, contact, t) * (1.0 - smoothstep(1.3, 2.7, h))
	shock_age = h if h > 0.025 and h < 0.5 else (broken if broken > 0.025 and broken < 0.4 else -1.0)
	shock_power = 1.0 if h < 0.5 else 0.45

	caster_clip = &"cast" if t > 0.12 and h < 0.55 else &"idle"
	caster_nudge = Vector2(roundf(2.0 * sin(PI * Kit.ramp(t, RELEASE - 0.03, RELEASE + 0.34))), 0)
	caster_flash = Color(ICE, 0.03 * grown * (1.0 - gone))
	var chill: float = 0.30 * smoothstep(_arrive - 0.05, contact, t)
	target_flash = Color(0.14, 0.42, 0.78, chill)
	if h >= 0.0:
		target_flash = Color(0.14, 0.42, 0.78, 0.40).lerp(Color(0.22, 0.62, 0.98, 0.66), Kit.hit(h, 16.0))
		if broken >= 0.0:
			target_flash = Color(0.22, 0.58, 0.95, maxf(0.72 * Kit.hit(broken, 11.0), 0.22 * (1.0 - smoothstep(0.3, 1.5, broken))))
	target_offset = dir * 0.20 * Kit.out_cubic(Kit.ramp(broken, 0.0, 0.16)) * (1.0 - smoothstep(0.75, 1.25, broken))
	target_sway = 1.0
