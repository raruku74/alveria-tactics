extends "res://scripts/vfx_claude/cast.gd"
## 銀閃穿: one straight line. Moonlight climbs the shaft, the lance goes through - and only then does the world notice.
##   0.00 guard and slide back; the gleam runs from butt to blade
##   0.42 the official attack sheet starts; its hit frame lands exactly on contact
##   contact: a one-pixel line crosses the screen, everything holds still in three inks
##   release: the line opens, rings of air and stone leave through the enemy's back; silver threads come down
const WINDUP: float = 0.42
const HOLD: float = 0.115
const FPS: float = 8.0
## Shaft in the 64 px cell per attack frame: butt, blade (from the official sheet)
const SHAFT: Array[Array] = [[Vector2(16, 47.5), Vector2(51, 19)], [Vector2(7, 42.5), Vector2(49, 25.5)], [Vector2(12.5, 41), Vector2(56.5, 24)]]
const FEET: Vector2 = Vector2(32, 60)
const LUNGE: float = 0.36
var _px: float
var _right: Vector3
var _axis: Vector3
var _tip: Vector3
var _line_mat: ShaderMaterial
var _line: MeshInstance3D
var _rings: Array[MeshInstance3D] = []
var _gleam: MeshInstance3D
var _gleam_mat: ShaderMaterial
var _shaft: MeshInstance3D
var _shaft_mat: ShaderMaterial
var _cross: MeshInstance3D
var _cross_mat: ShaderMaterial
var _ghosts: Array[MeshInstance3D] = []
var _scar: MeshInstance3D
var _scar_mat: ShaderMaterial
var _swarms: Dictionary = {}


func configure() -> void:
	title = "銀閃穿"
	caption = "槍の戦技　　ぎんせんせん"
	tone = Color(0.70, 0.80, 0.98)
	contact = WINDUP + strike_delay
	tail = 1.75
	holds = [Vector2(0.0, HOLD)]
	light = Color(0.80, 0.88, 1.0)
	light_range = 3.6
	_px = get_meta("options").get("px", 0.0159)
	_right = view.x if view.x.dot(dir) >= 0.0 else -view.x


## Sprite cell pixel -> world, in the plane the sprite is drawn in.
func _cell(p: Vector2, foot: Vector3) -> Vector3:
	return foot + (_right * (p.x - FEET.x) + view.y * (FEET.y - p.y)) * _px


func build() -> void:
	var foot: Vector3 = from + dir * LUNGE
	_tip = _cell(SHAFT[2][1], foot)
	_axis = (_tip - _cell(SHAFT[2][0], foot)).normalized()
	var front: Vector3 = view.z * 0.42
	var needle: Shader = preload("res://scripts/vfx_claude/needle.gdshader")
	_line_mat = Kit.material(needle, 13, {"noise_tex": Kit.NOISE, "axis": _axis, "start": _tip - _axis * 0.34 + front, "reach": 6.4, "knot": 0.115, "px": _px})
	_line = Kit.swarm_free(self, Kit.ribbon(64), _line_mat)
	_shaft_mat = Kit.material(needle, 12, {"noise_tex": Kit.NOISE, "px": _px, "hair": 1.05, "knot": 0.5})
	_shaft = Kit.swarm_free(self, Kit.ribbon(12), _shaft_mat)
	_gleam_mat = Kit.material(preload("res://scripts/vfx_claude/star.gdshader"), 14, {"cells": 63.0})
	_gleam = Kit.card(self, Vector2.ONE * 63.0 * _px, _gleam_mat, Transform3D(view, _tip))
	_cross_mat = Kit.material(preload("res://scripts/vfx_claude/star.gdshader"), 15, {"cells": 151.0, "heart": 0.075})
	_cross = Kit.card(self, Vector2.ONE * 151.0 * _px, _cross_mat, Transform3D(view, _tip + _axis * 0.04 + front * 1.1))

	# Rings around the axis. Their normal leans a little to the viewer, or a side view would show only lines.
	var normal: Vector3 = (_axis + view.z * 0.62).normalized()
	var facing: Basis = Basis(normal.cross(Vector3.UP).normalized(), Vector3.UP, normal).orthonormalized()
	facing = Basis(facing.x, normal.cross(facing.x).normalized(), normal)
	for i: int in 4:
		var mat: ShaderMaterial = Kit.material(preload("res://scripts/vfx_claude/pressure_ring.gdshader"), 10, {"noise_tex": Kit.NOISE, "seed": i * 0.27})
		_rings.append(Kit.mesh(self, Kit.ring(), mat, Transform3D(facing, _tip + _axis * [0.10, 0.62, 1.22, 1.95][i])))

	var sheet: Dictionary = get_meta("options").get("sheet", {})
	if not sheet.is_empty():
		for i: int in 4:
			var mat: ShaderMaterial = Kit.material(preload("res://scripts/vfx_claude/ghost.gdshader"), 2, {
				"albedo_tex": sheet.tex, "sheet_cells": Vector2(sheet.cells, 1), "feet_px": 64.0 - FEET.y, "metres_per_px": 1.02 / 64.0,
				"flip_h": view.x.dot(dir) < 0.0, "frame": 1 if i < 3 else 2,
			})
			var ghost: MeshInstance3D = Kit.card(self, Vector2.ONE, mat, Transform3D(Basis.IDENTITY, from + dir * lerpf(-0.30, LUNGE - 0.26, i / 3.0) - Vector3.BACK * 0.12))
			ghost.extra_cull_margin = 2.0
			_ghosts.append(ghost)

	_scar_mat = Kit.material(preload("res://scripts/vfx_claude/scar.gdshader"), 1, {"noise_tex": Kit.NOISE, "metres": Vector2(3.1, 0.6)})
	var lie: Basis = Basis(dir, dir.cross(Vector3.DOWN), Vector3.UP)
	_scar = Kit.card(self, Vector2(3.1, 0.6), _scar_mat, Transform3D(lie, to + dir * 1.25 + Vector3.UP * 0.02))

	var side: Vector3 = dir.cross(Vector3.UP)
	var wound: Vector3 = to + Vector3.UP * 0.62 + view.z * 0.25
	var silver: Array[Transform3D] = []
	for i: int in 120:
		var spread: float = pow(rng.randf(), 1.7) * 0.62
		var a: float = rng.randf() * TAU
		var v: Vector3 = (_axis + (_right.cross(_axis) * cos(a) + view.y * sin(a)) * spread).normalized() * rng.randf_range(3.0, 15.0)
		silver.append(Kit.fleck(v, 0.036, rng.randf_range(0.0, 0.05), rng.randf_range(0.16, 0.50), rng.randf(), 4.2, 3.0, wound + _axis * rng.randf_range(0.0, 0.35)))
	var steel: Array[Transform3D] = []
	for i: int in 34:
		var a: float = rng.randf_range(-1.25, 1.25)
		var v: Vector3 = (-_axis * cos(a) + view.y * (sin(a) + 0.45) + view.z * rng.randf_range(-0.4, 0.6)).normalized() * rng.randf_range(1.5, 5.4)
		steel.append(Kit.fleck(v, 0.028, 0.0, rng.randf_range(0.25, 0.62), rng.randf(), 2.0, 9.0, _tip - view.z * 0.12))   # behind her: sparks frame the face, never cover it
	var rubble: Array[Transform3D] = []
	for i: int in 44:
		var d: float = rng.randf_range(-0.1, 2.3)
		var s: float = signf(rng.randf() - 0.5)
		rubble.append(Kit.fleck(dir * rng.randf_range(0.6, 3.4) + side * s * rng.randf_range(0.2, 1.3) + Vector3.UP * rng.randf_range(1.0, 3.6),
			rng.randf_range(0.030, 0.085), 0.012 + d * 0.028, rng.randf_range(0.7, 1.3), rng.randf(), 0.8, 9.8, to + dir * d + side * s * 0.05 + Vector3.UP * 0.03))
	var wake: Array[Transform3D] = []
	for i: int in 66:
		var d: float = pow(rng.randf(), 1.2) * 2.7
		var s: float = -1.0 if i % 2 == 0 else 1.0
		wake.append(Kit.fleck(dir * rng.randf_range(1.2, 3.8) + side * s * rng.randf_range(0.7, 2.5) + Vector3.UP * rng.randf_range(0.1, 0.8),
			rng.randf_range(0.08, 0.20) * (1.15 - d * 0.22), 0.008 + d * 0.030, rng.randf_range(0.32, 0.72), rng.randf(), 3.8, -0.15,
			to + dir * (d - 0.25) + side * s * 0.10 + Vector3.UP * 0.05))
	var drag: Array[Transform3D] = []
	for i: int in 34:
		var early: bool = i < 18
		drag.append(Kit.fleck(-dir * rng.randf_range(0.2, 1.5) + side * rng.randf_range(-0.4, 0.4) + Vector3.UP * rng.randf_range(0.1, 0.5),
			rng.randf_range(0.030, 0.075), (0.14 + rng.randf() * 0.14 if early else contact - 0.09 + rng.randf() * 0.05) - contact, rng.randf_range(0.25, 0.45), rng.randf(), 4.0, -0.1,
			from + (dir * rng.randf_range(-0.34, 0.22) if early else dir * rng.randf_range(-0.35, 0.05)) + Vector3(0, 0.04, 0.05)))
	var threads: Array[Transform3D] = []
	for i: int in 96:
		var d: float = rng.randf_range(-0.2, 3.6)
		threads.append(Kit.fleck(_axis * rng.randf_range(0.0, 0.5) + Vector3.UP * rng.randf_range(-0.1, 0.3), 0.016, 0.16 + rng.randf() * 0.42, rng.randf_range(0.7, 1.25), rng.randf(), 1.8, 0.55,
			_tip + _axis * d + view.y * rng.randfn() * 0.10 + front))
	var glint: Shader = preload("res://scripts/vfx_claude/glint.gdshader")
	var puff: Shader = preload("res://scripts/vfx_claude/puff.gdshader")
	var dusk: Dictionary = {"noise_tex": Kit.NOISE, "floor_y": to.y, "lit": Vector3(0.62, 0.66, 0.80), "body": Vector3(0.36, 0.38, 0.55), "shade": Vector3(0.24, 0.25, 0.42)}
	_swarms = {
		"silver": Kit.swarm(self, Kit.quad(), Kit.material(glint, 14, {"floor_y": to.y, "stretch": 0.040, "px": _px,
			"hot": Vector3(1, 1, 1), "cool": Vector3(0.70, 0.80, 0.96), "ember": Vector3(0.30, 0.38, 0.64)}), silver),
		"steel": Kit.swarm(self, Kit.quad(), Kit.material(glint, 14, {"floor_y": to.y, "stretch": 0.032, "px": _px,
			"hot": Vector3(1.0, 0.96, 0.80), "cool": Vector3(1.0, 0.70, 0.30), "ember": Vector3(0.70, 0.24, 0.10)}), steel),
		"rubble": Kit.swarm(self, Kit.splinter(rng), Kit.material(preload("res://scripts/vfx_claude/shard.gdshader"), 0, {"floor_y": to.y,
			"inks": PackedVector3Array([Vector3(0.10, 0.10, 0.19), Vector3(0.18, 0.18, 0.31), Vector3(0.30, 0.31, 0.45), Vector3(0.46, 0.48, 0.62), Vector3(0.72, 0.76, 0.88)])}), rubble),
		"wake": Kit.swarm(self, Kit.quad(), Kit.material(puff, 0, dusk), wake),
		"drag": Kit.swarm(self, Kit.quad(), Kit.material(puff, 0, dusk), drag),
		"threads": Kit.swarm(self, Kit.quad(), Kit.material(glint, 14, {"floor_y": -9.0, "twinkle": 1.0, "wander": 0.05, "px": _px,
			"hot": Vector3(1, 1, 1), "cool": Vector3(0.66, 0.77, 0.96)}), threads),
	}


func sample(t: float, h: float) -> void:
	# --- body: slide back, wait, one step in. The sheet runs at its own 8 fps up to the hit frame.
	var back: float = -0.30 * Kit.out_cubic(Kit.ramp(t, 0.10, 0.32))
	var dash: float = Kit.in_cubic(Kit.ramp(t, contact - 0.095, contact))
	var home: float = smoothstep(0.62, 1.05, h)
	caster_offset = dir * lerpf(lerpf(back, LUNGE, dash) + 0.05 * Kit.out_cubic(Kit.ramp(h, 0.0, 0.25)), 0.0, home)
	caster_clip = &"attack"
	var frame: int = clampi(floori((t - WINDUP) * FPS + 0.0001), 0, 2)
	if h > 0.46:
		frame = 3
	if t < 0.08 or h > 0.74:
		caster_clip = &"idle"
	caster_nudge = Vector2(-1, 0) if caster_clip == &"attack" and t > 0.32 and h < -0.10 and int(t * 60.0) % 4 < 2 else Vector2.ZERO
	set_meta("frame", frame)
	caster_flash = Color(0.80, 0.88, 1.0, 0.03 * Kit.ramp(t, 0.12, 0.40) * (1.0 - smoothstep(0.0, 0.3, h)))
	var foot: Vector3 = from + caster_offset

	# --- moonlight climbing the shaft
	var climb: float = Kit.ramp(t, 0.13, 0.36)
	var pose: Array = SHAFT[mini(frame, 2)]
	var butt: Vector3 = _cell(pose[0], foot) + view.z * 0.2
	var blade: Vector3 = _cell(pose[1], foot) + view.z * 0.2
	_shaft.visible = climb > 0.0 and h < 0.0 and caster_clip == &"attack"
	if _shaft.visible:
		_shaft_mat.set_shader_parameter("start", butt)
		_shaft_mat.set_shader_parameter("axis", (blade - butt).normalized())
		_shaft_mat.set_shader_parameter("reach", butt.distance_to(blade))
		_shaft_mat.set_shader_parameter("head", climb)
		_shaft_mat.set_shader_parameter("tail", clampf(climb - 0.45, 0.0, 0.8) if climb < 1.0 else 0.80)
	var ping: float = Kit.ramp(t, 0.35, 0.56)
	_gleam.visible = ping > 0.0 and ping < 1.0
	_gleam.position = blade + view.z * 0.1
	var flare: float = sin(PI * pow(ping, 0.55))
	_gleam_mat.set_shader_parameter("arms", Vector2(0.95, 0.70) * flare)
	_gleam_mat.set_shader_parameter("heart", 0.13 * flare)
	_gleam_mat.set_shader_parameter("tilt", 0.0)

	for i: int in _ghosts.size():
		var born: float = contact - 0.075 + i * 0.022
		var fade: float = Kit.ramp(t, born, born + 0.20 + 0.03 * i)
		_ghosts[i].visible = t >= born and fade < 1.0 and (not low or i % 2 == 0)
		(_ghosts[i].material_override as ShaderMaterial).set_shader_parameter("fade", 0.22 + fade * 0.80)

	# --- the line
	var open: float = Kit.ramp(h, 0.0, 0.035)
	var close: float = Kit.out_cubic(Kit.ramp(h, 0.05, 0.30))
	_line.visible = h >= 0.0 and h < 1.25
	_line_mat.set_shader_parameter("width", 0.32 * open * (1.0 - close))
	_line_mat.set_shader_parameter("hair", 2.1 if h <= 0.0 else 1.2)
	_line_mat.set_shader_parameter("tail", 0.10 * Kit.ramp(h, 0.15, 0.6))
	_line_mat.set_shader_parameter("fray", Kit.ramp(h, 0.24, 1.25))
	_line_mat.set_shader_parameter("seconds", h)
	var star: float = Kit.hit(h, 14.0)
	_cross.visible = h >= 0.0 and star > 0.10
	_cross_mat.set_shader_parameter("arms", Vector2(0.34, 0.98) * (0.35 + 0.65 * star) if h <= 0.0 else Vector2(0.55, 0.80) * star)
	_cross_mat.set_shader_parameter("heart", 0.085 * star)
	_cross_mat.set_shader_parameter("tilt", 0.0)
	for i: int in 4:
		var k: float = Kit.ramp(h, 0.012 + 0.034 * i, 0.30 + 0.06 * i)
		var ring: MeshInstance3D = _rings[i]
		ring.visible = k > 0.0 and k < 1.0 and (not low or i < 3)
		var mat: ShaderMaterial = ring.material_override
		mat.set_shader_parameter("k", k)
		mat.set_shader_parameter("radius", [0.52, 0.74, 0.60, 0.42][i] * (0.25 + 0.75 * Kit.out_cubic(k * 1.25)))
		mat.set_shader_parameter("band", 0.34 * (1.0 - k) + 0.05)
	_scar.visible = h > 0.0 and h < 1.7
	_scar_mat.set_shader_parameter("grow", Kit.out_cubic(Kit.ramp(h, 0.0, 0.11)))
	_scar_mat.set_shader_parameter("glow", 1.0 - Kit.ramp(h, 0.05, 1.0))
	_scar_mat.set_shader_parameter("fade", Kit.ramp(h, 1.05, 1.7))
	for key: String in _swarms:
		var cloud: MultiMeshInstance3D = _swarms[key]
		cloud.visible = h > (-9.0 if key == "drag" else -0.001) and (h < 1.5 or key == "threads")
		Kit.portion(cloud, 0.45 if low else 1.0)
		(cloud.material_override as ShaderMaterial).set_shader_parameter("clock", h)

	# --- what the scene is asked to do
	dim = 0.86 * smoothstep(0.02, 0.36, t) * (1.0 - 0.45 * smoothstep(0.0, 0.08, h)) * (1.0 - smoothstep(0.35, 1.25, h))
	lamps = 1.0 - 0.45 * smoothstep(0.05, 0.40, t) * (1.0 - smoothstep(0.5, 1.4, h))
	mono = 1.0 if h == 0.0 else 0.0
	light_at = blade + Vector3(0, 0, 0.35) if h < 0.0 else _tip + _axis * minf(0.5, h * 6.0) + Vector3(0, 0, 0.45)
	light_power = 0.9 * flare if h < 0.0 else 0.35 * (1.0 - smoothstep(0.2, 1.2, h)) + 4.8 * Kit.hit(h, 11.0)
	glow_from = Vector4.ZERO
	shake = _shake_axis() * cos(h * 122.0) * 3.0 * Kit.hit(h, 12.0) if h > 0.0 else Vector2.ZERO
	framing.x = -0.10 * smoothstep(0.05, 0.40, t) + 0.34 * dash - 0.24 * smoothstep(0.5, 1.4, h)
	framing.y = 0.0
	shock_age = h if h > 0.025 and h < 0.45 else -1.0
	shock_power = 0.8
	target_flash = Color(0.72, 0.82, 1.0, 0.94 * Kit.hit(h, 20.0))
	target_offset = dir * 0.36 * Kit.out_cubic(Kit.ramp(h, 0.0, 0.18)) * (1.0 - smoothstep(0.60, 1.10, h)) \
		+ Vector3.UP * 0.07 * sin(PI * Kit.ramp(h, 0.0, 0.20))
	target_sway = 1.0


func _shake_axis() -> Vector2:
	return Vector2(_axis.dot(view.x), -_axis.dot(view.y)).normalized()
