extends Node3D
## The battle camera: fixed bearing, a natural lens (36 degrees), free panning and zoom.
## ppm = screen pixels per metre in the middle of a picture of 1080 lines, so phone and PC show the same piece of ground.

signal moved

const YAW: float = -30.0             ## fixed: tools/build.py leaves out the faces that cannot be seen from this bearing
const FOV: float = 36.0
const PPM: Vector2 = Vector2(30.0, 300.0)
const LIMITS: Rect2 = Rect2(-1.0, -1.0, 22.0, 28.0)
const UP_PITCH: float = 9.0          ## pitch of the view that looks up at the gate

var camera: Camera3D = Camera3D.new()
var at: Vector3 = Vector3(10.0, 1.0, 13.0)
var ppm: float = 128.0
var up: float = 0.0                  ## 0 = battle view, 1 = looking up from the bank
var smoothing: float = 8.0
var lines: int = 1080
var _goal_at: Vector3 = at
var _goal_ppm: float = ppm
var _goal_up: float = 0.0


func _ready() -> void:
	camera.fov = FOV
	camera.far = 420.0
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


## Steeper from afar, so that the whole board can be read; flatter near by.
func pitch() -> float:
	return lerpf(clampf(remap(log(ppm), log(38.0), log(230.0), 36.0, 30.0), 29.0, 37.0), UP_PITCH, up)


func look(ground: Vector3, new_ppm: float, instant: bool = false, tilt_up: float = 0.0) -> void:
	_goal_ppm = clampf(new_ppm, PPM.x, PPM.y)
	_goal_at = _hold(ground)
	_goal_up = tilt_up
	if instant:
		at = _goal_at
		ppm = _goal_ppm
		up = _goal_up
		refresh()


func goal_ppm() -> float:
	return _goal_ppm


func goal_at() -> Vector3:
	return _goal_at


func goal_up() -> float:
	return _goal_up


func _hold(p: Vector3) -> Vector3:
	var q: Vector2 = Vector2(p.x, p.z).clamp(LIMITS.position, LIMITS.end)
	return Vector3(q.x, p.y, q.y)


## Pixels of the window per metre.
func density() -> float:
	return ppm * float(lines) / 1080.0


## Zoom that keeps the ground under the fingers (offset = window pixels from the middle).
func zoom_by(factor: float, offset: Vector2 = Vector2.ZERO) -> void:
	var old: float = _goal_ppm
	_goal_ppm = clampf(_goal_ppm * factor, PPM.x, PPM.y)
	var k: float = (1.0 / old - 1.0 / _goal_ppm) * 1080.0 / float(lines)
	var g: Vector2 = Vector2(_goal_at.x, _goal_at.z) + right() * offset.x * k + back() * offset.y * k / sin(deg_to_rad(maxf(pitch(), 20.0)))
	_goal_at = _hold(Vector3(g.x, _goal_at.y, g.y))


## Moves the ground with the finger; delta in window pixels.
func pan_by(delta: Vector2, instant: bool = true) -> void:
	var g: Vector2 = Vector2(_goal_at.x, _goal_at.z) - (right() * delta.x + back() * delta.y / sin(deg_to_rad(maxf(pitch(), 20.0)))) / density()
	_goal_at = _hold(Vector3(g.x, _goal_at.y, g.y))
	if instant:
		at = _goal_at
		refresh()


func distance() -> float:
	return 1080.0 / (2.0 * tan(deg_to_rad(FOV) * 0.5) * ppm)


func settled() -> bool:
	return at.distance_squared_to(_goal_at) < 1e-7 and absf(ppm - _goal_ppm) < 0.01 and absf(up - _goal_up) < 0.0005


func _process(delta: float) -> void:
	if settled():
		return
	var k: float = 1.0 - exp(-smoothing * delta)
	at = at.lerp(_goal_at, k)
	ppm = exp(lerpf(log(ppm), log(_goal_ppm), k))
	up = lerpf(up, _goal_up, k)
	if absf(ppm - _goal_ppm) < 0.05:
		ppm = _goal_ppm
	if absf(up - _goal_up) < 0.001:
		up = _goal_up
	if at.distance_squared_to(_goal_at) < 1e-6:
		at = _goal_at
	refresh()


func refresh() -> void:
	var tilt: float = deg_to_rad(pitch())
	var d: float = distance()
	camera.near = clampf(d * 0.12, 0.4, 4.0)
	camera.position = at + Vector3(back().x * cos(tilt), sin(tilt), back().y * cos(tilt)) * d
	camera.rotation = Vector3(-tilt, deg_to_rad(YAW), 0.0)
	moved.emit()
