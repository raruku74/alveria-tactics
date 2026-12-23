extends "res://scripts/vfx/sequence.gd"
## A single choreography for all eight weapons. The stance contributes only the pose,
## hand position and ground / air accents. Every weapon uses the same 3D path interface.
const Mount := preload("res://scripts/vfx/mount_profile.gd")
const Path := preload("res://scripts/vfx/weapon_path.gd")
const Ink := preload("res://scripts/vfx/stroke_mesh.gd")
const Arms := preload("res://scripts/vfx/armament.gd")
const Filings := preload("res://scripts/vfx/filings.gd")
const CHEST: Vector3 = Vector3(0, 0.41, 0)

var approach: Mount
var path: Path
var _ink: Ink
var _spray: Filings
var _echo: Filings
var _phase: float
var _grip_at_hit: Vector3


func build() -> void:
	_phase = rng.randf_range(0, TAU)
	var flight: float = minf(cue.flight, contact * 0.60)
	approach = Mount.new(mount_type, origin, contact, flight, cue.tail, _phase)
	_grip_at_hit = approach.offset(0.0)
	recoil_scale = approach.recoil
	path = Path.new(self, approach.emission(), CHEST, plane, cue, flight)
	_ink = Ink.new(self, plane)
	var force: float = 0.79 if cue.motif in [&"axe", &"hatchet"] else 0.64
	_spray = Filings.new(self, cue, rng, CHEST, path.axis, force, cue.tail * 0.88)
	if cue.motif == &"fist":
		_echo = Filings.new(self, cue, rng, CHEST + path.up * 0.15, path.axis, 0.86, 0.28)


func retire() -> void:
	path.reset()


func sample(_time: float, hit: float) -> void:
	caster_offset = approach.offset(hit)
	if _echo != null:
		caster_offset += approach.forward * 0.115 * window(hit - cue.echoes[0], -0.061, 0.0, 0.020, 0.13)
	var release: float = hit + approach.flight
	var brace: float = window(release, -0.16, -0.075, -0.044, 0.014)
	var flash: float = impulse(hit, 18.0)
	caster_flash = brace * 0.087
	path.sample(hit, low, caster_offset - _grip_at_hit)
	_spray.sample(hit, low)
	_ink.begin()
	approach.paint(_ink, hit, low)
	if brace > 0.0:
		var hand: Vector3 = origin + caster_offset + Vector3.UP * approach.height
		hand += approach.forward * 0.27 + plane.z * 0.18
		_ink.star(hand, right * 0.23 * brace, plane.y * 0.13 * brace, Ink.PAPER)
	if approach.flight > 0.0:
		_flight(hit, release)
	else:
		match cue.motif:
			&"sword": _slash(hit)
			&"lance": _thrust(hit)
			&"axe": _cleave(hit)
			&"fist":
				var echo: float = hit - cue.echoes[0]
				_punch(hit, -1.0)
				_punch(echo, 1.0)
				_echo.sample(echo, low)
				flash += 0.91 * impulse(echo, 19.0)
	if hit >= 0.0 and hit < 0.10 and _echo == null and cue.motif != &"shuriken":
		var p: Vector3 = CHEST + plane.z * 0.24
		var size: float = 0.81 * (1.0 - smoothstep(0.0, 0.10, hit))
		var a: Vector3 = path.axis * size
		var b: Vector3 = path.up * size
		_ink.star(p, a * 0.38, b * 0.28, cue.accent)
		_ink.star(p, (a + b) * 0.19, (b - a) * 0.19, Ink.PAPER)
	_ink.end()
	light_position = path.tip.lerp(CHEST, smoothstep(-0.06, 0.0, hit)) + plane.z * 0.12
	light_envelope = 0.12 * brace + 0.13 * window(hit, -0.13, -0.05, 0.01, 0.19) + flash * 0.81


func _flight(hit: float, release: float) -> void:
	if release < 0.0 or hit > 0.127:
		return
	var u: float = path.fraction
	var spin: float = 0.0
	var p: Vector3 = path.tip + plane.z * 0.195
	var tangent: Vector3 = path.tangent(u)
	var normal: Vector3 = path.normal(tangent)
	var scale_by: float = (0.34 + 0.66 * smoothstep(0.0, 0.26, u)) * (1.0 - smoothstep(0.044, 0.127, hit))
	if cue.motif == &"shuriken":
		spin = 2.5 * TAU * (1.0 - u) + 0.42 - hit * 12.0
	elif cue.motif == &"hatchet":
		spin = TAU * 1.76 * (1.0 - u) - 0.39 - maxf(hit, 0.0) * 8.0
	var x: Vector3 = (tangent * cos(spin) + normal * sin(spin)) * scale_by
	var y: Vector3 = (normal * cos(spin) - tangent * sin(spin)) * scale_by
	# Foreshorten only the shaft on a short throw. Keep its point and flight clock exact.
	if cue.motif in [&"javelin", &"bow"]:
		var available: float = (path.tip - path.start).slide(Vector3.UP).length() + 0.06
		var length: float = 1.17 if cue.motif == &"javelin" else 0.68
		x *= clampf(available / length, 0.34, 1.0)
	if u < 0.83:
		var start: Vector3 = path.start + plane.z * 0.10
		var k: float = 1.0 - smoothstep(0.21, 0.83, u)
		_ink.arc(start, path.up * (0.15 + u * 0.26), path.axis * 0.068, -1.49, 4.86,
			0.032 * k, Color(cue.accent, k))
	if hit < 0.0 and not low:
		for side: float in [-1.0, 1.0]:
			var start: Vector3 = path.point(maxf(0.0, u - 0.44)) + plane.z * 0.12
			_ink.flick(start + normal * side * 0.07, p, normal * side * 0.042, 0.019, cue.accent)
	match cue.motif:
		&"bow":
			Arms.arrow(_ink, p, x, y, cue.accent)
		&"javelin":
			Arms.javelin(_ink, p, x, y, cue.accent, u)
		&"shuriken":
			for s: float in [-1.0, 1.0]:
				_ink.arc(p, x * s * 0.25, y * s * 0.25, 0.17, 2.40, 0.03, cue.accent)
			Arms.shuriken(_ink, p, x, y, cue.accent)
			if hit >= 0.0:
				var k: float = 1.0 - smoothstep(0.03, 0.12, hit)
				for s: float in [-1.0, 1.0]:
					var cut: Vector3 = (right + plane.y * s) * (0.38 + hit * 1.23)
					_ink.flick(p - cut, p + cut, Vector3.ZERO, 0.083 * k, cue.accent)
					_ink.flick(p - cut * 0.9, p + cut, Vector3.ZERO, 0.027 * k, Ink.PAPER)
		&"hatchet":
			for s: float in [-1.0, 1.0]:
				_ink.arc(p, x * s * 0.48, y * s * 0.48, 0.63, 2.62, 0.051, cue.accent)
				if not low:
					_ink.arc(p, x * s * 0.54, y * s * 0.54, 0.85, 1.93, 0.018, Ink.GOLD)
			Arms.axe(_ink, p, x, y, cue.accent)


func _slash(hit: float) -> void:
	if path.fraction <= 0.0 or hit >= 0.135:
		return
	var fade: float = 1.0 - smoothstep(0.012, 0.135, hit)
	var p: Vector3 = path.tip + plane.z * 0.19
	if hit < 0.0:
		var hand: Vector3 = path.hand + right * 0.13 + plane.z * 0.14
		var strength: float = 1.0 - smoothstep(-0.048, 0, hit)
		_ink.flick(hand, p, path.up * 0.034, strength * 0.070, cue.accent)
		_ink.flick(hand, p, path.up * 0.034, strength * 0.026, Ink.PAPER)
	else:
		var cut: Vector3 = path.tangent(1.0)
		_ink.kite(p, cut * (0.61 + hit), path.up * fade * 0.051, cue.accent)
		_ink.kite(p, cut * 0.48, path.up * fade * 0.025, Ink.PAPER)
	# Open inner arc with a dark channel between the two edges.
	var prev: Vector3 = path.point(0.0) + plane.z * 0.16
	for i: int in range(1, 19):
		var t: float = i / 18.0
		var q: Vector3 = path.point(t * path.fraction) + plane.z * 0.16
		q -= (path.up * 0.203 * sin(PI * t) + path.axis * 0.035) * path.fraction
		_ink.line(prev, q, 0.028 * fade * sin(PI * t) * path.fraction, cue.accent)
		prev = q


func _thrust(hit: float) -> void:
	if path.fraction <= 0 or hit >= 0.16:
		return
	var fade: float = 1.0 - smoothstep(0.024, 0.16, hit)
	var x: Vector3 = path.tangent(path.fraction)
	var y: Vector3 = path.normal(x)
	var reach: float = clampf(path.hand.distance_to(path.tip) * 1.6, 0.02, 1.0)
	var p: Vector3 = path.tip + plane.z * 0.18
	var tip: Vector3 = p + x * 0.075 * reach
	var base: Vector3 = p - x * 0.46 * reach
	fade *= reach
	for side: float in [-1.0, 1.0]:
		var blade: Vector3 = base + side * y * 0.119 * fade
		_ink.tri(tip, blade, base + x * 0.103, cue.accent if side > 0 else Color("389fac"))
		_ink.line(blade, tip, 0.018 * fade, Ink.PAPER)
		var a: Vector3 = path.hand + plane.z * 0.13
		_ink.flick(a + y * 0.17 * side, tip, -y * 0.042 * side, 0.023 * fade, cue.accent)
	_ink.kite(p - x * 0.18 * reach, x * 0.33 * reach, y * 0.04 * fade, Ink.PAPER)
	var center: Vector3 = p - x * 0.54 * reach
	_ink.arc(center, x * 0.116 + y * 0.055, y * 0.273 * reach, hit * 21.0, 5.95, fade * 0.033, cue.accent)
	if hit >= 0.0:
		_ink.flick(p, p + x * (0.61 + 1.55 * hit), Vector3.ZERO, 0.047 * fade, Ink.PAPER)


func _cleave(hit: float) -> void:
	if path.fraction > 0.0 and hit < 0.12:
		var fade: float = 1.0 - smoothstep(0.026, 0.12, hit)
		var p: Vector3 = path.tip + plane.z * 0.18
		var hand: Vector3 = path.hand + right * 0.062 - Vector3.UP * 0.105 + plane.z * 0.18
		var haft: Vector3 = hand.direction_to(p)
		var blade: Vector3 = haft.cross(plane.z).normalized() * signf(right.dot(plane.x))
		var reach: float = minf(1.0, hand.distance_to(p) / 0.75) * fade
		var pivot: Vector3 = p - haft * 0.35 * reach
		Arms.axe(_ink, pivot, blade * reach, haft * reach, cue.accent, pivot.lerp(hand, fade))
	if hit < 0.0 or hit >= 0.34:
		return
	var u: float = hit / 0.34
	var foot: Vector3 = Vector3.UP * 0.048
	for i: int in (5 if low else 9):
		var angle: float = i * 2.4 + _phase
		var dir: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		var out: Vector3 = dir * (0.33 + 0.37 * sin(angle * 13.0) + u * 0.88)
		var spread: float = 1.0 - smoothstep(0.22, 1, u)
		_ink.flick(foot, foot + out, dir.cross(Vector3.UP) * 0.104, 0.065 * spread, cue.accent)
		var chip: Vector3 = foot + out + Vector3.UP * maxf(0.0, (u + 0.11) * (0.76 + cos(angle) * 1.02 - u * 2.22))
		_ink.kite(chip, plane.x * 0.058 * spread, plane.y * 0.088 * spread, Color("854038"))
		_ink.kite(chip + plane.y * 0.032, plane.x * 0.047 * spread, plane.y * 0.041 * spread, Ink.GOLD)


func _punch(hit: float, side: float) -> void:
	if hit < -0.055 or hit > 0.132:
		return
	var x: Vector3 = path.axis
	var y: Vector3 = path.up
	var p: Vector3 = CHEST + plane.z * 0.18 + y * side * 0.113
	var start: Vector3 = path.hand - Vector3.UP * 0.082 + plane.z * 0.18
	var fade: float = 1.0 - smoothstep(0.018, 0.132, hit)
	var u: float = smoothstep(-0.055, 0.0, hit)
	var fist: Vector3 = start.lerp(p - x * 0.185, u)
	_ink.flick(start, fist, -y * (0.07 if side > 0.0 else 0.038), 0.090 * fade, cue.accent)
	# Bent wrist and three separated knuckle plates. Leave the centre of the burst open.
	var a: Vector3 = x * u * fade
	var b: Vector3 = y * u * fade
	_ink.kite(fist - a * 0.04, a * 0.17, b * 0.139, Color("9d3f28"))
	for i: int in 3:
		var q: Vector3 = fist + b * (i - 1) * 0.059 - a * absf(i - 1) * 0.023
		_ink.quad(q - a * 0.11, q + b * 0.027, q + a * 0.064 + b * 0.014, q + a * 0.054 - b * 0.025, Ink.GOLD)
		_ink.line(q + a * 0.043 + b * 0.016, q + a * 0.039 - b * 0.014, 0.024 * fade, Ink.PAPER)
	if hit < 0.0:
		return
	var r: float = (0.24 if side < 0 else 0.33) + hit * 1.66
	for i: int in 9:
		var angle: float = i * TAU / 9.0 + 0.42 * side
		var ray: Vector3 = (x * cos(angle) + y * sin(angle)) * r
		var n: Vector3 = plane.z.cross(ray).normalized() * fade * 0.71
		var tip: Vector3 = p + ray * (1.0 + 0.58 * absf(sin(angle * 6.0)))
		if cos(angle) > -0.74:
			var root: Vector3 = p + ray * 0.40
			_ink.tri(root + n * 0.098, tip, root - n * 0.073, Color("ff6b22"))
			_ink.tri(root + n * 0.049, tip.lerp(p, 0.20), root - n * 0.048, cue.accent)
	_ink.arc(p, x * r, y * r, side * 0.63, 5.72, 0.057 * fade, Ink.PAPER, 9)
	_ink.star(p, x * fade * 0.13, y * fade * 0.21, Ink.PAPER)
