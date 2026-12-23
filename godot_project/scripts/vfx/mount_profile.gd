extends RefCounted
## Presentation only. Each stance supplies one take-off / contact pose and a reversible
## approach curve. A projectile retains the launch point even after withdrawal.
const Ink := preload("res://scripts/vfx/stroke_mesh.gd")
const TYPES: Array[StringName] = [&"infantry", &"cavalry", &"pegasus", &"wyvern"]
const AIR: Color = Color("b9f4ff")
const WIND: Color = Color("ffe5b3")

var kind: StringName
var height: float = 0.42
var recoil: float = 1.0
var forward: Vector3
var flight: float
var _source: Vector3
var _contact: float
var _tail: float
var _advance: float
var _peak: float
var _dive: float
var _phase: float


func _init(id: StringName, source: Vector3, contact: float, release: float, tail: float, phase: float) -> void:
	kind = id
	_source = source
	_contact = contact
	_tail = tail
	flight = release
	_phase = phase
	var ground: Vector3 = -source.slide(Vector3.UP)
	forward = ground.normalized() if ground.length_squared() > 0.000001 else Vector3.RIGHT
	var uphill: float = maxf(0.0, -source.y)
	var travel: float = 0.32
	match kind:
		&"cavalry":
			height = 0.59
			recoil = 1.33
			travel = 0.81
		&"pegasus":
			height = 0.45
			travel = 0.64
			_peak = 1.17 + uphill * 0.64
			_dive = 0.55 + uphill * 0.96
		&"wyvern":
			height = 0.55
			recoil = 1.48
			travel = 0.84
			_peak = 1.36 + uphill * 0.66
			_dive = 0.71 + uphill * 0.97
	# Never cross the target, including a one-tile uphill thrust. Throwers leave runway.
	var limit: float = maxf(0.0, ground.length() - (0.82 if release > 0.0 else 0.74))
	if source.y > 0.0 and _peak == 0.0:
		limit = minf(limit, 0.37)
	_advance = minf(travel * (0.56 if release > 0.0 else 1.0), limit)


func offset(hit: float) -> Vector3:
	# Finish the charge at release. A thrown weapon keeps its original trajectory even
	# when its wielder has already started to pull up.
	var u: float = clampf((_contact + hit) / maxf(0.001, _contact - flight), 0.0, 1.0)
	var pull: float = smoothstep(0.045 - flight * 0.28, _tail * 0.96, hit)
	var back: float = 0.0
	var drive: float
	var lift: float = 0.0
	match kind:
		&"cavalry":
			back = 0.23 * sin(PI * smoothstep(0.0, 0.81, u))
			drive = smoothstep(0.22, 1.0, u * u)
			lift = 0.036 * sin(u * PI)
		&"pegasus", &"wyvern":
			var heavy: bool = kind == &"wyvern"
			var hover: float = smoothstep(0.0, 0.40 if heavy else 0.34, u)
			back = (0.32 if heavy else 0.21) * hover
			drive = smoothstep(0.60 if heavy else 0.44, 1.0, pow(u, 1.28 if heavy else 1.0))
			lift = lerpf(_peak * hover, _dive, drive)
			# The knight banks away before returning to the actor's board anchor.
			lift += (0.22 if heavy else 0.49) * sin(PI * pull)
			back *= 1.0 - drive
		_:
			back = 0.072 * sin(PI * smoothstep(0.0, 0.94, u))
			drive = smoothstep(0.43, 1.0, u)
			lift = 0.03 * sin(PI * drive)
	return (forward * (_advance * drive - back) + Vector3.UP * lift) * (1.0 - pull)


func emission() -> Vector3:
	return _source + offset(-flight) + Vector3.UP * height + forward * 0.105


func paint(ink: Ink, hit: float, low: bool) -> void:
	var rel: float = hit + flight
	var foot: Vector3 = _source + offset(hit)
	var p: Vector3 = foot + ink.view.z * 0.10
	var ground: Vector3 = Vector3(p.x, _source.y + 0.026, p.z)
	var run: Vector3 = forward
	var up: Vector3 = Vector3.UP
	var u: float = clampf(rel / 0.29, 0.0, 1.0)
	var power: float = smoothstep(-0.13, -0.01, rel) * (1.0 - smoothstep(0.05, 0.26, rel))
	match kind:
		&"infantry":
			_dust(ink, _source - run * 0.056, rel + 0.068, 0.50, low, false)
		&"cavalry":
			_dust(ink, _source - run * 0.21, rel + 0.117, 0.96, low, false)
			_dust(ink, _source + run * _advance * 0.64, rel + 0.054, 0.84, low, false)
			if power > 0.01:
				for i: int in (2 if low else 4):
					var a: Vector3 = p + up * (0.077 + 0.111 * i) - run * (0.042 + 0.12 * (i % 2))
					var stretch: float = (1.18 + 0.24 * (i % 3)) * power
					var length: Vector3 = run * stretch
					ink.flick(a - length + up * 0.085, a + run * 0.16, -up * 0.023,
						0.035 if i != 0 else 0.066, Color(WIND, power * 0.90))
					if not low:
						ink.flick(a - length * 0.7, a - length * 0.24 - up * 0.018, -up * 0.012,
							0.034, Color(Ink.GOLD, power * 0.48))
				ink.arc(ground, run * 0.64, run.cross(up) * 0.34, -1.64, 3.08, 0.029, Color(WIND, power))
		&"pegasus", &"wyvern":
			var heavy: bool = kind == &"wyvern"
			var tint: Color = WIND if heavy else AIR
			var flank: Vector3 = run.cross(up)
			var apex: Vector3 = _source - run * 0.20 + up * (_peak + 0.38)
			var fall: float = smoothstep(-0.115, 0.018, rel)
			if power > 0.01:
				for i: int in (2 if low else 3):
					var a: Vector3 = apex - run * (0.38 + 0.08 * i) + up * (0.16 - 0.293 * i)
					var b: Vector3 = p + up * (0.34 - 0.11 * i) - run * (0.08 * i)
					var bend: Vector3 = -up * (0.087 + 0.028 * i)
					ink.flick(a, b, bend, (0.083 if heavy else 0.038) * power,
						Color(tint, power * (0.94 - i * 0.17)))
					if heavy and not low:
						ink.flick(a + up * 0.062, b + up * 0.064, bend, 0.026 * power, Color(Ink.GOLD, power))
			if heavy:
				var charge: float = smoothstep(-0.25, -0.16, rel) * (1.0 - fall)
				if charge > 0.0:
					ink.arc(p, run * 0.54, flank * 0.46, -0.6, 5.36, 0.035 * charge, Color(WIND, charge))
				if rel >= 0.0 and u < 1.0:
					var high_ground: bool = _source.y > 0.0
					var radius: float = (0.41 + 0.22 * u) if high_ground else 0.73 + 0.97 * (1.0 - pow(1.0 - u, 3.0))
					# Pressure propagates from the launch tile, never the height of a distant victim.
					var center: Vector3 = _source + (run * _advance if is_zero_approx(_source.y) else Vector3.ZERO)
					center += up * 0.045
					for j: int in (1 if low else 2):
						var r: float = radius * (1.0 - j * 0.27)
						for side: int in 2:
							ink.arc(center + up * 0.075 * j, run * r, flank * r * 0.84, PI * side + u, 2.94,
								(0.081 - j * 0.045) * (1.0 - u), Color(tint, 0.93 - u * 0.8))
					_dust(ink, center, rel + 0.046, 0.52 if high_ground else 1.10, low, true)
			else:
				var breeze: float = smoothstep(-0.21, -0.09, rel) * (1.0 - smoothstep(0.10, 0.33, rel))
				if breeze > 0.0:
					var r: float = 0.58 + u * 0.32
					for side: int in 2:
						ink.arc(p + up * (0.15 + u * 0.21), run * r + up * 0.14, flank * r * 0.72,
							PI * side + rel * 13.0, 2.83, 0.030, Color(AIR, breeze))
				_feathers(ink, rel, low)


func _feathers(ink: Ink, rel: float, low: bool) -> void:
	var lift: Vector3 = ink.view.y
	for i: int in (3 if low else 6):
		var t: float = (rel + 0.15 - 0.023 * i) / 0.46
		if t <= 0 or t >= 1:
			continue
		var phase: float = i * 2.45 + _phase
		var alpha: float = smoothstep(0, 0.17, t) * (1.0 - smoothstep(0.57, 1.0, t))
		var p: Vector3 = _source + Vector3.UP * (_peak + 0.14 + sin(phase) * 0.40 - t * t * 0.65)
		p += forward * (0.38 * cos(phase) - t * (0.66 + 0.39 * sin(phase))) + ink.view.z * 0.14
		var x: Vector3 = (ink.view.x * cos(phase + 3.9 * t) + lift * sin(phase + 3.9 * t)) * (0.125 + 0.022 * (i % 3))
		var y: Vector3 = ink.view.z.cross(x) * 0.32
		ink.quad(p - x * 0.74, p + y - x * 0.32, p + x + y * 0.52, p + x * 0.36, Color(Color.WHITE, alpha))
		ink.tri(p - x * 0.70, p + x + y * 0.52, p - y * 0.83, Color(AIR, alpha))
		ink.tri(p - x, p, p - x * 0.64 - y * 0.84, Color(AIR, alpha))
		ink.line(p - x * 1.40 - y * 0.43, p + x * 0.38, 0.014, Color(Color.WHITE, alpha))


func _dust(ink: Ink, origin: Vector3, age: float, size: float, low: bool, radial: bool) -> void:
	var t: float = age / 0.30
	if t < 0 or t > 1:
		return
	var alpha: float = smoothstep(0, 0.12, t) * (1.0 - smoothstep(0.30, 1.0, t))
	var count: int = 14 if radial else 8
	for i: int in (count / 2 if low else count):
		var a: float = i * 2.4 + _phase
		var dir: Vector3 = Vector3(cos(a), 0, sin(a)) if radial else -forward + forward.cross(Vector3.UP) * sin(a) * 0.42
		var scatter: float = sin(i * 15.17 + _phase)
		var p: Vector3 = origin + dir * size * (0.07 + t * (0.92 + scatter * 0.62))
		p.y += 0.033 + size * (0.124 + sin(a) * 0.086) * sin(t * PI)
		var w: Vector3 = ink.view.x * size * (0.082 + t * 0.16) * (1.0 + 0.43 * scatter)
		var h: Vector3 = ink.view.y * w.length() * (0.59 + 0.18 * cos(a))
		var shade: Color = Color(Color("b38473"), alpha * 0.55)
		ink.quad(p - w, p - w * 0.36 + h, p + w * 0.64 + h * 0.57, p + w, shade)
		ink.quad(p - w, p + w, p + w * 0.71 - h * 0.70, p - w * 0.73 - h * 0.56, shade)
		ink.tri(p - w, p - w * 0.36 + h, p + w * 0.68 + h * 0.57, Color(Color("ffe3ab"), alpha * 0.67))
		if not low:
			ink.kite(p + h * (1.74 + cos(a) * 1.27), w * 0.12, h * 0.18, Color(WIND, alpha))
