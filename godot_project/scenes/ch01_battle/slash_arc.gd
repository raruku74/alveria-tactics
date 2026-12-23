extends Trail3D

## Swings a Trail3D around `center` in the camera plane: from behind the shoulder, over the head, down in front.

var center: Vector3
var plane: Basis
var to_left: bool = false
var radius: float = 0.8
var seconds: float = 0.1
var _t: float = 0.0


func _ready() -> void:
	_place(0.0)


func _process(delta: float) -> void:
	if not emitting:
		return
	# Sub-steps keep the crescent round even when a frame is long.
	var goal: float = minf(1.0, _t + delta / seconds)
	_t = goal
	_place(1.0 - pow(1.0 - _t, 1.8))
	if _t >= 1.0:
		emitting = false


func _place(k: float) -> void:
	var a: float = lerpf(deg_to_rad(148.0), deg_to_rad(-42.0), k)
	var side: float = -1.0 if to_left else 1.0
	var radial: Vector3 = (plane.x * cos(a) * side * 1.12 + plane.y * sin(a) * 0.86).normalized()
	var at: Vector3 = center + (plane.x * cos(a) * side * 1.12 + plane.y * sin(a) * 0.86) * radius
	global_transform = Transform3D(Basis(radial, plane.z, radial.cross(plane.z)).orthonormalized(), at)
