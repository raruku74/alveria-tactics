extends Node3D
## The camera: a fixed battle angle, and free framings for the opening, the staging of
## blows and the finale. A framing is {at: Vector3, ppm, yaw, pitch}; ppm = pixels per metre
## on a picture of 270 lines (x4 at 1080), so a framing means the same at every resolution.

signal view_changed

const YAW: float = -30.0
const PITCH: float = 36.0
const VIEWS: Array = [["通常", 36.0], ["見上げ", 21.0], ["俯瞰", 60.0]]
const FOV: float = 26.0
const PPM: Vector2 = Vector2(18.0, 66.0)
const MIDDLE: Vector2 = Vector2(10.6, 7.6)                 ## the wider the picture, the closer it stays to the middle of the board:
const REACH: Array[Vector2] = [Vector2(1.6, 1.0), Vector2(8.6, 6.2)]     ## how far it may move, at the widest and at the closest zoom

var camera: Camera3D = Camera3D.new()
var at: Vector3 = Vector3(10.5, 0.4, 8.0)
var ppm: float = 40.0
var yaw: float = YAW
var pitch: float = PITCH
var frame_offset: Vector2 = Vector2.ZERO  ## world pixels the focus sits away from the middle (free area beside panels)
var shake: Vector2 = Vector2.ZERO
var smoothing: float = 9.0
var view: int = 0
var tilt: float = PITCH                   ## the angle the player has chosen; every battle framing uses it

var _goal: Dictionary = {"at": at, "ppm": ppm, "yaw": yaw, "pitch": pitch}
var _offset: Vector2 = Vector2.ZERO
var _post: HD2DPostProcessor
var _viewport: SubViewport


func setup(post: HD2DPostProcessor, viewport: SubViewport) -> void:
	_post = post
	_viewport = viewport
	camera.fov = FOV
	camera.near = 0.8
	camera.far = 330.0
	add_child(camera)
	camera.current = true
	refresh()


## Battle framing over a ground point.
func look(ground: Vector3, new_ppm: float = -1.0, instant: bool = false) -> void:
	var p: Vector2 = kept(Vector2(ground.x, ground.z), clampf(new_ppm if new_ppm > 0.0 else float(_goal["ppm"]), PPM.x, PPM.y))
	frame({"at": Vector3(p.x, 0.4 if new_ppm < 0.0 else ground.y, p.y), "ppm": clampf(new_ppm if new_ppm > 0.0 else float(_goal["ppm"]), PPM.x, PPM.y), "yaw": YAW, "pitch": tilt}, instant)


func set_view(i: int, instant: bool = false) -> void:
	view = i
	tilt = VIEWS[i][1]
	frame({"yaw": YAW, "pitch": tilt}, instant)


func frame(goal: Dictionary, instant: bool = false) -> void:
	_goal.merge(goal, true)
	if instant:
		at = _goal["at"]
		ppm = _goal["ppm"]
		yaw = _goal["yaw"]
		pitch = _goal["pitch"]
		_offset = frame_offset
		refresh()


func goal() -> Dictionary:
	return _goal.duplicate()


func zoom_by(factor: float) -> void:
	_goal["ppm"] = clampf(float(_goal["ppm"]) * factor, PPM.x, PPM.y)
	var g: Vector3 = _goal["at"]
	var p: Vector2 = kept(Vector2(g.x, g.z), _goal["ppm"])
	_goal["at"] = Vector3(p.x, g.y, p.y)


## The nearest place the camera may look at: it never strays from the village into empty country.
static func kept(p: Vector2, zoom: float) -> Vector2:
	var r: Vector2 = REACH[0].lerp(REACH[1], clampf(inverse_lerp(PPM.x, 46.0, zoom), 0.0, 1.0))
	return p.clamp(MIDDLE - r, MIDDLE + r)


func pan_by_screen(delta: Vector2, lines: float) -> void:
	var metres: float = 270.0 / lines / ppm
	var g: Vector3 = _goal["at"]
	var move: Vector2 = _right() * (-delta.x * metres) + _back() * (-delta.y * metres / sin(deg_to_rad(pitch)))
	var p: Vector2 = kept(Vector2(g.x, g.z) + move, float(_goal["ppm"]))
	_goal["at"] = Vector3(p.x, g.y, p.y)
	at = _goal["at"]
	refresh()


func pan_by_axis(axis: Vector2, delta: float) -> void:
	var g: Vector3 = _goal["at"]
	var p: Vector2 = kept(Vector2(g.x, g.z) + (_right() * axis.x + _back() * axis.y) * delta * 7.0, float(_goal["ppm"]))
	_goal["at"] = Vector3(p.x, g.y, p.y)


func distance() -> float:
	return 270.0 / (2.0 * tan(deg_to_rad(FOV) * 0.5) * ppm)


func settled() -> bool:
	return at.distance_squared_to(_goal["at"]) < 0.0004 and absf(ppm - float(_goal["ppm"])) < 0.2 and absf(yaw - float(_goal["yaw"])) < 0.1


func _right() -> Vector2:
	var a: float = deg_to_rad(yaw)
	return Vector2(cos(a), -sin(a))


func _back() -> Vector2:
	var a: float = deg_to_rad(yaw)
	return Vector2(sin(a), cos(a))


func _process(delta: float) -> void:
	var k: float = 1.0 - exp(-smoothing * delta)
	if at.distance_squared_to(_goal["at"]) > 1e-7 or absf(ppm - float(_goal["ppm"])) > 1e-3 or absf(yaw - float(_goal["yaw"])) > 1e-3 or absf(pitch - float(_goal["pitch"])) > 1e-3 or _offset.distance_squared_to(frame_offset) > 1e-3:
		at = at.lerp(_goal["at"], k)
		ppm = lerpf(ppm, _goal["ppm"], k)
		yaw = lerpf(yaw, _goal["yaw"], k)
		pitch = lerpf(pitch, _goal["pitch"], k)
		_offset = _offset.lerp(frame_offset, k)
		if absf(ppm - float(_goal["ppm"])) < 0.02:
			ppm = _goal["ppm"]
		if absf(yaw - float(_goal["yaw"])) < 0.01:
			yaw = _goal["yaw"]
		if absf(pitch - float(_goal["pitch"])) < 0.01:
			pitch = _goal["pitch"]
		refresh()


func refresh() -> void:
	var tilt: float = deg_to_rad(pitch)
	var s: float = maxf(sin(tilt), 0.12)
	var metres: float = 1.0 / ppm
	var o: Vector2 = _offset
	var p: Vector2 = Vector2(at.x, at.z)
	var lift: float = at.y
	if pitch > 20.0:
		p += _right() * (o.x * metres) + _back() * (o.y * metres / s)
	else:
		lift -= o.y * metres
	p += _right() * (shake.x * metres) + (_back() * (shake.y * metres / s) if pitch > 20.0 else Vector2.ZERO)
	var back: Vector2 = _back()
	camera.position = Vector3(p.x, lift, p.y) + Vector3(back.x * cos(tilt), sin(tilt), back.y * cos(tilt)) * distance()
	camera.rotation = Vector3(-tilt, deg_to_rad(yaw), 0.0)
	view_changed.emit()
