extends "res://scripts/vfx/sequence.gd"
## A single shield built from adjoining enamel and brass facets. Each shard owns its
## rim, bevel and an independent, seeded 3D spin about its centroid.
const Ink := preload("res://scripts/vfx/stroke_mesh.gd")
const Filings := preload("res://scripts/vfx/filings.gd")
const RIM: Array[Vector2] = [
	Vector2(0, 0.56), Vector2(0.24, 0.49), Vector2(0.50, 0.44), Vector2(0.48, 0.12),
	Vector2(0.43, -0.16), Vector2(0.26, -0.39), Vector2(0, -0.59), Vector2(-0.26, -0.39),
	Vector2(-0.43, -0.16), Vector2(-0.48, 0.12), Vector2(-0.50, 0.44), Vector2(-0.24, 0.49),
]
const NAVY: Color = Color("213169")
const ENAMEL: Color = Color("3e87b3")
const BRASS: Color = Color("e49536")
const CENTER: Vector3 = Vector3(0, 0.57, 0)

var _ink: Ink
var _sparks: Filings
var _velocity: PackedVector3Array
var _spin: PackedVector3Array
var _phase: float


func build() -> void:
	_ink = Ink.new(self, plane)
	_phase = rng.randf_range(0, TAU)
	for i: int in RIM.size():
		var out: Vector3 = (_rim(i) + _rim(i + 1)).normalized()
		_velocity.append(out * rng.randf_range(1.9, 3.6) + plane.z * rng.randf_range(-0.4, 0.86))
		_spin.append(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized())
	_sparks = Filings.new(self, cue, rng, CENTER, Vector3.ZERO, 1.31, 0.64)


func _rim(i: int) -> Vector3:
	var v: Vector2 = RIM[i % RIM.size()]
	return plane.x * v.x + plane.y * v.y


func sample(time: float, hit: float) -> void:
	var reveal: float = smoothstep(0.0, minf(0.16, contact), time)
	var crack: float = smoothstep(-0.095, 0.0, hit)
	var center: Vector3 = CENTER + plane.z * 0.23
	var size: float = reveal * (1.0 + 0.082 * sin(PI * reveal))
	# Shatter instantly, suspend the pieces briefly, then accelerate through the fall.
	var t: float = 0.0
	if hit >= 0.0:
		t = 0.044 + 0.38 * hit + 0.95 * pow(maxf(0.0, hit - 0.15), 1.68)
	_sparks.sample(hit, low)
	light_envelope = 0.16 * reveal * (1.0 - smoothstep(0, 0.35, hit)) + 0.92 * impulse(hit, 9.0)
	light_position = CENTER + plane.z * 0.32
	_ink.begin()
	if t < 0.62 and size > 0.0:
		if hit >= 0:
			_burst(center, t, hit)
		for i: int in RIM.size():
			_piece(i, size, center, t, crack)
		_jewel(center, size, hit)
	_ink.end()


func _piece(i: int, size: float, center: Vector3, t: float, crack: float) -> void:
	var one: Vector3 = _rim(i)
	var two: Vector3 = _rim(i + 1)
	var pivot: Vector3 = (one + two) * 0.40
	var drift: Vector3 = _velocity[i] * t + Vector3.UP * (t * (1.26 - 7.8 * t))
	var roll: Basis = Basis(_spin[i], t * (5.2 + 2.4 * (i % 4)))
	var fade: float = 1.0 - smoothstep(0.24 + i * 0.009, 0.56, t)
	if fade < 0.01:
		return
	var root: Vector3 = center + drift + (pivot - roll * pivot * fade) * size
	var a: Vector3 = roll * one * size * fade
	var b: Vector3 = roll * two * size * fade
	var front: bool = (roll * plane.z).dot(plane.z) > 0.0
	var blue: Color = ENAMEL if i % 2 == 0 else Color("385c9c")
	var metal: Color = Ink.GOLD if front else BRASS
	_ink.tri(root, root + a, root + b, NAVY)
	_ink.tri(root, root + a * 0.81, root + b * 0.81, blue if front else Color("584577"))
	_ink.quad(root + a * 0.84, root + a, root + b, root + b * 0.84, metal)
	_ink.line(root + a, root + b, size * fade * 0.028, Ink.PAPER)
	_ink.line(root + a * 0.83, root + b * 0.83, size * fade * 0.027, BRASS)
	var inset: Vector3 = (a + b) * 0.27
	if not low:
		_ink.tri(root + a * 0.64, root + b * 0.64, root + inset * 0.64, NAVY)
		_ink.kite(root + inset, (a - b) * 0.097, inset * 0.22, Ink.PAPER)
	if crack > 0.0 and t < 0.14:
		var joint: Vector3 = root + a * 0.58 + b * 0.083
		var w: float = size * crack * (0.029 if i % 3 == 0 else 0.014) * (1.0 - smoothstep(0.04, 0.14, t))
		_ink.line(root, joint, w, Ink.PAPER)
		_ink.line(joint, root + a, w, Ink.GOLD)


func _jewel(p: Vector3, size: float, hit: float) -> void:
	var r: float = size * (1.0 - smoothstep(0.01, 0.18, hit))
	var x: Vector3 = plane.x * r
	var y: Vector3 = plane.y * r
	_ink.kite(p, x * 0.228, y * 0.303, NAVY)
	_ink.kite(p, x * 0.197, y * 0.276, Ink.GOLD)
	_ink.kite(p, x * 0.148, y * 0.225, Color("a92136"))
	_ink.tri(p, p + x * 0.14, p + y * 0.21, Color("ff7441"))
	_ink.star(p, x * 0.151, y * 0.186, Ink.PAPER)
	if hit >= 0.0:
		_ink.star(p, x * 0.78, y * 0.80, Ink.PAPER)


func _burst(p: Vector3, t: float, hit: float) -> void:
	var power: float = 1.0 - smoothstep(0, 0.34, hit)
	if power <= 0.0:
		return
	var x: Vector3 = plane.x
	var y: Vector3 = plane.y
	var radius: float = 0.58 + t * 3.85
	for i: int in 3:
		_ink.arc(p, x * radius, y * radius, _phase + i * TAU / 3.0 + hit * 3.0, 1.93,
			0.045 * power, Ink.GOLD)
	for i: int in (8 if low else 17):
		var angle: float = i * 2.4 + _phase
		var dir: Vector3 = x * cos(angle) + y * sin(angle)
		var edge: Vector3 = p + dir * radius
		_ink.flick(edge - dir * 0.24, edge + dir * (0.09 + 0.15 * (i % 4)), Vector3.ZERO,
			0.046 * power, Ink.PAPER if i % 2 == 0 else BRASS)
