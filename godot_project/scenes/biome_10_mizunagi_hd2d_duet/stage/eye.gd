extends Node3D
## The battle camera: fixed heading, free panning and zoom between three views. ppm = pixels per metre at the point it looks at, on
## a picture of 1080 lines. Zooming moves the camera, never the size of anything: one metre stays one metre in every view.
## The closer it comes the lower it looks, so that far away one reads the board and close up one stands on the beach.

signal moved

const YAW: float = -30.0
const FOV: float = 36.0
const PPM: Vector2 = Vector2(44.0, 230.0)
## pixels per metre -> degrees below the horizon
const TILT: Array[Vector2] = [Vector2(44.0, 35.0), Vector2(54.0, 34.0), Vector2(84.0, 31.0), Vector2(216.0, 24.0), Vector2(230.0, 23.5)]
const LIMITS: Rect2 = Rect2(0.0, 0.0, 28.0, 16.5)

var camera: Camera3D = Camera3D.new()
var at: Vector3 = Vector3(10.0, 1.0, 13.0)
var ppm: float = 81.0
var smoothing: float = 8.0
var aspect: float = 16.0 / 9.0
var _goal_at: Vector3 = at
var _goal_ppm: float = ppm


func _ready() -> void:
	camera.fov = FOV
	camera.far = 170.0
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


static func tilt(p: float) -> float:
	for i: int in range(1, TILT.size()):
		if p <= TILT[i].x:
			var a: Vector2 = TILT[i - 1]
			return deg_to_rad(lerpf(a.y, TILT[i].y, clampf(log(maxf(p, a.x) / a.x) / log(TILT[i].x / a.x), 0.0, 1.0)))
	return deg_to_rad(TILT[-1].y)


static func reach(p: float) -> float:
	return 540.0 / (tan(deg_to_rad(FOV) * 0.5) * p)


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


## Where a spot of the screen (from the middle, in halves of the height, y down) meets the ground at the height the camera looks at.
func ground(spot: Vector2, from_at: Vector3, from_ppm: float) -> Vector3:
	var a: float = tilt(from_ppm)
	var t: float = tan(deg_to_rad(FOV) * 0.5)
	var b3: Vector3 = Vector3(back().x * cos(a), sin(a), back().y * cos(a))
	var r3: Vector3 = Vector3(right().x, 0.0, right().y)
	var u3: Vector3 = b3.cross(r3)
	var dir: Vector3 = (-b3 + r3 * spot.x * t - u3 * spot.y * t).normalized()
	dir.y = minf(dir.y, -0.05)
	return from_at + b3 * reach(from_ppm) + dir * (b3.y * reach(from_ppm) / -dir.y)


## Zoom that keeps the ground under the fingers.
func zoom_by(factor: float, spot: Vector2 = Vector2.ZERO) -> void:
	var held: Vector3 = ground(spot, _goal_at, _goal_ppm)
	_goal_ppm = clampf(_goal_ppm * factor, PPM.x, PPM.y)
	var now: Vector3 = ground(spot, _goal_at, _goal_ppm)
	_goal_at = _hold(_goal_at + Vector3(held.x - now.x, 0.0, held.z - now.z))


## Moves the ground with the finger from one spot of the screen to another.
func drag(from: Vector2, to: Vector2) -> void:
	var d: Vector3 = ground(from, at, ppm) - ground(to, at, ppm)
	_goal_at = _hold(at + Vector3(d.x, 0.0, d.z))
	at = _goal_at
	refresh()


## Glides sideways and forwards, in metres of the screen.
func push(metres: Vector2) -> void:
	var g: Vector2 = right() * metres.x + back() * metres.y
	_goal_at = _hold(_goal_at + Vector3(g.x, 0.0, g.y))


func settled() -> bool:
	return at.distance_squared_to(_goal_at) < 1e-6 and absf(ppm - _goal_ppm) < 0.01


func _process(delta: float) -> void:
	if settled():
		return
	var k: float = 1.0 - exp(-smoothing * delta)
	at = at.lerp(_goal_at, k)
	ppm = exp(lerpf(log(ppm), log(_goal_ppm), k))
	if absf(ppm - _goal_ppm) < 0.05:
		ppm = _goal_ppm
	if at.distance_squared_to(_goal_at) < 1e-6:
		at = _goal_at
	refresh()


func refresh() -> void:
	var a: float = tilt(ppm)
	var d: float = reach(ppm)
	camera.near = maxf(0.6, d * 0.18)
	camera.position = at + Vector3(back().x * cos(a), sin(a), back().y * cos(a)) * d
	camera.rotation = Vector3(-a, deg_to_rad(YAW), 0.0)
	moved.emit()
