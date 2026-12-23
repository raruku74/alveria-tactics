class_name DioramaCameraRig
extends Node3D

## Fixed-angle battle camera: pan + zoom only, never rotates.
##
## Anti-shimmer: while panning, the real camera only ever moves in whole world pixels (measured at the
## focus plane). The sub-pixel remainder goes to HD2DPostProcessor.scroll_px, which slides the finished
## low-res image at full resolution. The world is re-rasterised on the same grid every time, so stone
## joints and ladder rungs do not crawl, and the motion still looks smooth.

signal view_changed

## name -> [focus x, focus z, pixels per metre at 270 lines]
const VIEWS: Dictionary = {
	"overview": [7.55, 6.05, 27.0],
	"battle": [7.4, 8.2, 44.0],
	"bridge": [6.0, 8.5, 56.0],
	"fortress": [7.7, 0.85, 45.0],
}
const FOCUS_HEIGHT: float = 1.0
const PPM_RANGE: Vector2 = Vector2(27.0, 66.0)

@export var yaw_deg: float = -30.0
@export var pitch_deg: float = 34.0
@export var fov_deg: float = 26.0
@export var pan_limits: Rect2 = Rect2(2.0, 1.0, 11.0, 10.0)
@export var smoothing: float = 11.0
@export var pixel_snap: bool = true
## Shifts the picture by whole world pixels (at 270 lines) so the focus sits in the middle of the free
## area when a panel covers part of the screen. `shake` is added on top by combat effects.
@export var frame_offset: Vector2i = Vector2i.ZERO
var shake: Vector2i = Vector2i.ZERO

var camera: Camera3D = Camera3D.new()
var focus: Vector2 = Vector2(7.5, 6.0)
var ppm: float = 44.0

var _target_focus: Vector2 = Vector2(7.5, 6.0)
var _target_ppm: float = 44.0
var _post: HD2DPostProcessor
var _viewport: SubViewport


func setup(post: HD2DPostProcessor, viewport: SubViewport) -> void:
	_post = post
	_viewport = viewport
	camera.name = "BattleCamera"
	camera.fov = fov_deg
	camera.near = 1.0
	camera.far = 80.0
	add_child(camera)
	camera.current = true
	_apply()


func go_to(view: String, instant: bool = false) -> void:
	var v: Array = VIEWS[view]
	set_target(Vector2(v[0], v[1]), v[2], instant)


func set_target(new_focus: Vector2, new_ppm: float, instant: bool = false) -> void:
	_target_focus = new_focus.clamp(pan_limits.position, pan_limits.end)
	_target_ppm = clampf(new_ppm, PPM_RANGE.x, PPM_RANGE.y)
	if instant:
		focus = _target_focus
		ppm = _target_ppm
		_apply()


func zoom_by(factor: float) -> void:
	set_target(_target_focus, _target_ppm * factor)


## Drag the ground: `delta` is in root-canvas pixels.
func pan_by_screen(delta: Vector2) -> void:
	var lines: float = get_viewport().get_visible_rect().size.y if _post == null else _post.get_viewport().get_visible_rect().size.y
	var metres: float = 270.0 / lines / ppm
	var move: Vector2 = _right() * (-delta.x * metres) + _back() * (-delta.y * metres / sin(deg_to_rad(pitch_deg)))
	set_target(_target_focus + move, _target_ppm)
	focus = _target_focus  # the ground sticks to the finger


func pan_by_axis(axis: Vector2, delta: float) -> void:
	set_target(_target_focus + (_right() * axis.x + _back() * axis.y) * delta * 6.0, _target_ppm)


func distance() -> float:
	return 270.0 / (2.0 * tan(deg_to_rad(fov_deg) * 0.5) * ppm)


## Screen-right and screen-down directions on the ground, as (x, z).
func _right() -> Vector2:
	var a: float = deg_to_rad(yaw_deg)
	return Vector2(cos(a), -sin(a))


func _back() -> Vector2:
	var a: float = deg_to_rad(yaw_deg)
	return Vector2(sin(a), cos(a))


func _process(delta: float) -> void:
	var k: float = 1.0 - exp(-smoothing * delta)
	if focus.distance_squared_to(_target_focus) > 1e-7 or absf(ppm - _target_ppm) > 1e-3:
		focus = focus.lerp(_target_focus, k)
		ppm = lerpf(ppm, _target_ppm, k)
		if absf(ppm - _target_ppm) < 0.02:
			ppm = _target_ppm
		_apply()


func _apply() -> void:
	var used: Vector2 = focus
	var remainder: Vector2 = Vector2.ZERO
	if pixel_snap and _viewport != null and _post != null and _post.is_pixel_grid():
		var px: float = 270.0 / (ppm * float(_viewport.size.y))  # metres per world pixel at the focus plane
		var step_b: float = px / sin(deg_to_rad(pitch_deg))
		var r: float = focus.dot(_right())
		var b: float = focus.dot(_back())
		var rs: float = roundf(r / px) * px
		var bs: float = roundf(b / step_b) * step_b
		used = _right() * rs + _back() * bs
		remainder = Vector2((r - rs) / px, (b - bs) / step_b)
	var pitch: float = deg_to_rad(pitch_deg)
	var back: Vector2 = _back()
	var d: float = distance()
	var metres: float = 1.0 / ppm
	var shift: Vector2i = frame_offset + shake
	used += _right() * (float(shift.x) * metres) + _back() * (float(shift.y) * metres / sin(deg_to_rad(pitch_deg)))
	var target: Vector3 = Vector3(used.x, FOCUS_HEIGHT, used.y)
	camera.position = target + Vector3(back.x * cos(pitch), sin(pitch), back.y * cos(pitch)) * d
	camera.rotation = Vector3(-pitch, deg_to_rad(yaw_deg), 0.0)
	if _post != null:
		_post.scroll_px = remainder
	view_changed.emit()


func refresh() -> void:
	_apply()
