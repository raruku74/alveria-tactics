extends RefCounted
## Local space is still world aligned. Only the thickness of the painted edge is
## view-facing. The weapon axis and ballistic path retain all three dimensions.
const Fx := preload("res://scripts/vfx/geometry.gd")
const Cue := preload("res://scripts/vfx/vfx_cue.gd")
const SPAN: float = 1.16
const STEPS: int = 48

var start: Vector3
var goal: Vector3
var axis: Vector3
var up: Vector3
var tip: Vector3
var fraction: float
var hand: Vector3
var _motif: StringName
var _plane: Basis
var _arc: float
var _lift: float
var _flight: float
var _edge: MeshInstance3D
var _mat: ShaderMaterial
var _trail: Trail3D


func _init(parent: Node3D, source: Vector3, target: Vector3, plane: Basis, cue: Cue, flight: float) -> void:
	start = source
	hand = source
	goal = target
	_plane = plane
	_flight = flight
	_motif = cue.motif
	axis = start.direction_to(goal)
	if axis.is_zero_approx():
		axis = plane.x
	up = normal(axis)
	_lift = clampf(1.0 + (goal.y - start.y) * 0.54, 0.37, 1.0)
	var width: float = 0.065
	match _motif:
		&"sword": width = 0.117
		&"lance": width = 0.085
		&"axe": width = 0.278
		&"fist": width = 0.10
		&"bow":
			width = 0.037
			_arc = 0.13 + minf(0.52, source.distance_to(target) * 0.103)
		&"javelin": _arc = 0.21
		&"shuriken": _arc = 0.085
		&"hatchet":
			_arc = 0.42
			width = 0.092
	_build(parent, cue, width)


func normal(along: Vector3) -> Vector3:
	var n: Vector3 = _plane.z.cross(along).normalized()
	if n.is_zero_approx():
		return _plane.y
	return -n if n.dot(_plane.y) < 0.0 else n


## u=1 is always the chest, even when the blade follows through after the hold.
func point(u: float) -> Vector3:
	var p: Vector3 = hand.lerp(goal, u)
	match _motif:
		&"sword":
			p += up * (0.77 * (1.0 - u) + 0.12 * sin(u * PI)) * _lift
			p += axis * (0.09 * sin(u * PI) - 0.25 * (1.0 - u))
		&"axe":
			p = hand.lerp(goal, sin(u * PI * 0.50))
			p += (Vector3.UP * 0.70 + up * 0.30) * (0.83 * (1.0 - u) + 0.59 * sin(u * PI)) * _lift
		&"fist":
			p -= up * (0.18 * sin(PI * u))
		_:
			p.y += 4.0 * _arc * u * (1.0 - u)
	return p


func tangent(u: float) -> Vector3:
	return point(u - 0.002).direction_to(point(u + 0.002))


func _build(parent: Node3D, cue: Cue, width: float) -> void:
	var spine: PackedVector3Array = []
	var radii: PackedVector3Array = []
	for i: int in range(STEPS + 1):
		var u: float = SPAN * float(i) / STEPS
		spine.append(point(u) + _plane.z * 0.15)
		var n: Vector3 = _plane.z.cross(tangent(u)).normalized()
		radii.append(n * width)
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	Fx.strip(surface, spine, radii)
	_mat = Fx.material(preload("res://scripts/vfx/edge.gdshader"), 11, {
		"hue": cue.accent, "wide": _motif == &"axe", "trails": _flight > 0.0, "span": SPAN,
	})
	_edge = Fx.mesh(parent, surface.commit(), _mat)
	_trail = Trail3D.new()
	_trail.emitting = false
	_trail.material_mode = LineBase3D.MATERIAL_MODE_CUSTOM
	_trail.material = Fx.material(preload("res://scripts/vfx/stroke.gdshader"), 12)
	_trail.limit_mode = Trail3D.LIMIT_MODE_MAX_LENGTH
	_trail.max_length = 0.57
	_trail.min_section_length = 0.014
	_trail.width = width * 0.33
	var taper: Curve = Curve.new()
	taper.add_point(Vector2.ZERO)
	taper.add_point(Vector2(0.37, 1.0))
	taper.add_point(Vector2(1.0, 0.0))
	_trail.width_curve = taper
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.layers = 2
	parent.add_child(_trail)
	reset()


func reset() -> void:
	hand = start
	_trail.emitting = false
	_trail.clear()
	_trail.position = point(0.0) + _plane.z * 0.17


func sample(hit: float, low: bool, hand_delta: Vector3) -> void:
	hand = start + hand_delta if _flight == 0.0 else start
	var duration: float = _flight if _flight > 0.0 else (0.15 if _motif == &"axe" else 0.108)
	var u: float = clampf(1.0 + hit / duration, 0.0, 1.0)
	fraction = u if _flight > 0.0 else pow(u, 1.32)
	if _flight == 0.0:
		fraction += (SPAN - 1.0) * smoothstep(0.0, 0.069, hit)
	tip = point(fraction)
	var end: float = 0.21 if _motif == &"axe" else 0.15
	_edge.visible = fraction > 0.004 and hit < end
	if _edge.visible:
		var heel: float = maxf(0.0, fraction - (0.72 if _flight > 0.0 else 1.04))
		_mat.set_shader_parameter("hand_delta", hand - start)
		_mat.set_shader_parameter("head", fraction / SPAN)
		_mat.set_shader_parameter("heel", lerpf(heel, fraction, smoothstep(0.0, end, hit)) / SPAN)
		_mat.set_shader_parameter("fade", 1.0 - smoothstep(0.015, end, hit))
	var moving: bool = not low and _edge.visible and hit <= 0.0
	_trail.position = tip + _plane.z * 0.17
	if _trail.emitting and not moving:
		_trail.clear()
	_trail.emitting = moving
	_trail.visible = moving
