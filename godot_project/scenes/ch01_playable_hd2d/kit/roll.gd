extends Control
## A window onto something longer than itself: drag, flick, wheel or the bar at the side move it. What is seen through it
## is drawn by `painter(roll, top)`, where `top` is the height at which the content begins. A tap that did not drag is
## told as the height inside the content.

signal tapped(y: float)

const Ink := preload("res://scenes/ch01_playable_hd2d/kit/ink.gd")
const SLACK: float = 22.0
const SIDE: float = 44.0                 ## the bar's share, wide enough for a thumb that slides along it

var painter: Callable
var length: float = 0.0                  ## of the content
var snap: float = 0.0                    ## at rest a whole row stands at the top; 0 = anywhere
var at: float = 0.0                      ## how far it is rolled
var _goal: float = 0.0
var _finger: int = -2
var _from: Vector2 = Vector2.ZERO
var _moved: bool = false
var _bar: bool = false
var _speed: float = 0.0                  ## units per second, for the flick


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func limit() -> float:
	return maxf(0.0, length - size.y)


## Width that belongs to the content.
func room() -> float:
	return size.x - (SIDE if limit() > 0.5 else 0.0)


func settled() -> bool:
	return _finger == -2 and is_equal_approx(at, _goal)


func show_length(units: float, from_top: bool = false) -> void:
	length = units
	if from_top:
		at = 0.0
		_goal = 0.0
	at = clampf(at, 0.0, limit())
	_goal = _rest(_goal)
	queue_redraw()


## Rolls just far enough to show this part.
func reveal(top: float, bottom: float) -> void:
	if top < _goal:
		_goal = _rest(top)
	elif bottom > _goal + size.y:
		_goal = clampf(bottom - size.y, 0.0, limit())


func _rest(y: float) -> float:
	return clampf(roundf(y / snap) * snap if snap > 0.0 else y, 0.0, limit())


func _gui_input(e: InputEvent) -> void:
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_touch(-1, e.position, e.pressed, e.canceled)
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var step: float = snap if snap > 0.0 else 96.0
			_goal = _rest(_goal + (step if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -step))
	elif e is InputEventScreenTouch:
		_touch(e.index, e.position, e.pressed, e.canceled)
	elif e is InputEventMouseMotion and _finger == -1 or e is InputEventScreenDrag and _finger == e.index:
		if not _moved and e.position.distance_to(_from) > SLACK:
			_moved = true
		if _moved:
			var was: float = at
			at = clampf((e.position.y / size.y) * length - size.y * 0.5 if _bar else at - e.relative.y, 0.0, limit())
			_goal = at
			_speed = 0.0 if _bar else lerpf(_speed, (at - was) / maxf(get_process_delta_time(), 0.004), 0.4)
			queue_redraw()
	accept_event()


func _touch(finger: int, p: Vector2, down: bool, canceled: bool) -> void:
	if down and not canceled:
		if _finger == -2:
			_finger = finger
			_from = p
			_moved = false
			_speed = 0.0
			_goal = at                           # a finger stops what is still rolling
			_bar = p.x > room()
		return
	if finger != _finger:
		return
	_finger = -2
	if not canceled and not _moved:
		if _bar:                                 # beside the knob: there at once
			_goal = p.y / size.y * length - size.y * 0.5
		elif p.y + at < length:
			tapped.emit(p.y + at)
	_goal = _rest(_goal + clampf(_speed * 0.16, -size.y, size.y))
	_speed = 0.0


func _process(delta: float) -> void:
	if _finger != -2:
		_speed = lerpf(_speed, 0.0, 1.0 - exp(-8.0 * delta))      # a finger that rests does not flick
	elif at != _goal:
		at = lerpf(at, _goal, 1.0 - exp(-14.0 * delta))
		if absf(at - _goal) < 0.6:
			at = _goal
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_finger = -2


func _draw() -> void:
	if painter.is_valid():
		painter.call(self, -at)
	if limit() <= 0.5:
		return
	var x: float = size.x - SIDE * 0.5
	draw_rect(Rect2(x - 4.0, 4.0, 8.0, size.y - 8.0), Color(Ink.NIGHT, 0.9))
	var h: float = maxf(70.0, size.y * size.y / length)
	var k: Rect2 = Rect2(x - 8.0, 4.0 + (size.y - 8.0 - h) * at / limit(), 16.0, h)
	Ink.blend(self, Ink.cut(k, 6.0), Ink.GOLD_HI, Ink.GOLD_LO)
