extends Node3D
## The battle camera: fixed angle, panning locked to whole pixels of the 270-line picture, free zoom between three views.
## ppm = world pixels per metre, whatever the number of lines, so one sprite pixel always meets the same piece of ground.

signal moved

const YAW: float = -30.0
const PITCH: float = 36.0
const FOV: float = 26.0
const PPM: Vector2 = Vector2(10.0, 80.0)
const LIMITS: Rect2 = Rect2(0.0, -0.5, 20.0, 26.0)

var camera: Camera3D = Camera3D.new()
var at: Vector3 = Vector3(10.0, 1.0, 13.0)
var ppm: float = 40.0
var smoothing: float = 8.0
var lines: int = 270                 ## height of the world picture in pixels
var remainder: Vector2 = Vector2.ZERO  ## what is left of the scroll below one pixel; the picture adds it back
var _goal_at: Vector3 = at
var _goal_ppm: float = ppm


func _ready() -> void:
	camera.fov = FOV
	camera.near = 2.0
	camera.far = 150.0
	camera.cull_mask = 1 | 2 | 4
	add_child(camera)
	camera.current = true
	refresh()


static func right() -> Vector2:
	var a: float = deg_to_rad(YAW)
	return Vector2(cos(a), -sin(a))


static func back() -> Vector2:
	var a: float = deg_to_rad(YAW)
	return Vector2(sin(a), cos(a))


func look(ground: Vector3, new_ppm: float, instant: bool = false) -> void:
	_goal_ppm = clampf(new_ppm, PPM.x, PPM.y)
	_goal_at = _hold(ground)
	if instant:
		at = _goal_at
		ppm = _goal_ppm
		refresh()


func goal_ppm() -> float:
	return _goal_ppm


func goal_at() -> Vector3:
	return _goal_at


func _hold(p: Vector3) -> Vector3:
	var q: Vector2 = Vector2(p.x, p.z).clamp(LIMITS.position, LIMITS.end)
	return Vector3(q.x, p.y, q.y)


## Zoom that keeps the ground under the fingers (offset = world pixels from the middle of the picture).
func zoom_by(factor: float, offset: Vector2 = Vector2.ZERO) -> void:
	var old: float = _goal_ppm
	_goal_ppm = clampf(_goal_ppm * factor, PPM.x, PPM.y)
	var k: float = 1.0 / old - 1.0 / _goal_ppm
	var g: Vector2 = Vector2(_goal_at.x, _goal_at.z) + right() * offset.x * k + back() * offset.y * k / sin(deg_to_rad(PITCH))
	_goal_at = _hold(Vector3(g.x, _goal_at.y, g.y))


## Moves the ground with the finger; delta in world pixels.
func pan_by(delta: Vector2, instant: bool = true) -> void:
	var g: Vector2 = Vector2(_goal_at.x, _goal_at.z) - (right() * delta.x + back() * delta.y / sin(deg_to_rad(PITCH))) / ppm
	_goal_at = _hold(Vector3(g.x, _goal_at.y, g.y))
	if instant:
		at = _goal_at
		refresh()


func distance() -> float:
	return float(lines) / (2.0 * tan(deg_to_rad(FOV) * 0.5) * ppm)


func settled() -> bool:
	return at.distance_squared_to(_goal_at) < 1e-6 and absf(ppm - _goal_ppm) < 0.01


func _process(delta: float) -> void:
	if settled():
		return
	var k: float = 1.0 - exp(-smoothing * delta)
	at = at.lerp(_goal_at, k)
	ppm = lerpf(ppm, _goal_ppm, k)
	if absf(ppm - _goal_ppm) < 0.05:
		ppm = _goal_ppm
	if at.distance_squared_to(_goal_at) < 1e-5:
		at = _goal_at
	refresh()


func refresh() -> void:
	var tilt: float = deg_to_rad(PITCH)
	var px: float = 1.0 / ppm
	var step_b: float = px / sin(tilt)
	var p: Vector2 = Vector2(at.x, at.z)
	var r: float = p.dot(right())
	var b: float = p.dot(back())
	var rs: float = roundf(r / px) * px
	var bs: float = roundf(b / step_b) * step_b
	remainder = Vector2((r - rs) / px, (b - bs) / step_b)
	p = right() * rs + back() * bs
	camera.position = Vector3(p.x, at.y, p.y) + Vector3(back().x * cos(tilt), sin(tilt), back().y * cos(tilt)) * distance()
	camera.rotation = Vector3(-tilt, deg_to_rad(YAW), 0.0)
	moved.emit()
