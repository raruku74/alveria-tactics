extends Control
## The scroll of everything that has happened, newest first. A tap only chooses a moment; going there is another key's
## business. Drag, wheel or the bar at the side move the list; at rest a whole row always stands at the top.

signal chosen(index: int)

const Ink := preload("res://scenes/ch01_playable_hd2d/kit/ink.gd")
const Sound := preload("res://scenes/ch01_playable_hd2d/kit/sound.gd")
const ROW: float = 114.0                 ## 48 dp on the phone
const SLACK: float = 22.0
const SIDE: float = 44.0

var ui: Control                          ## screens/battle.gd: names, faces, words
var past: Array = []                     ## the battle's history
var pick: int = -1
var at: float = 0.0                      ## how far the list is rolled, in units
var _goal: float = 0.0
var _finger: int = -2
var _from: Vector2 = Vector2.ZERO
var _moved: bool = false
var _bar: bool = false


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func show_past(history: Array) -> void:
	past = history
	pick = -1
	at = 0.0
	_goal = 0.0
	queue_redraw()


func rows() -> int:
	return int(size.y / ROW)


func limit() -> float:
	return maxf(0.0, float(past.size() - rows()) * ROW)


func settled() -> bool:
	return _finger == -2 and is_equal_approx(at, _goal)


func box(index: int) -> Rect2:
	return Rect2(0.0, float(past.size() - 1 - index) * ROW - at, size.x - SIDE, ROW)


func roll_to(index: int) -> void:
	_goal = clampf(float(past.size() - 1 - index - 2) * ROW, 0.0, limit())


func choose(index: int) -> void:
	if index < 0 or index >= past.size():
		return
	pick = index
	queue_redraw()
	chosen.emit(index)


func _gui_input(e: InputEvent) -> void:
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_touch(-1, e.position, e.pressed, e.canceled)
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_goal = clampf(roundf(_goal / ROW) * ROW + (ROW if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -ROW), 0.0, limit())
	elif e is InputEventScreenTouch:
		_touch(e.index, e.position, e.pressed, e.canceled)
	elif e is InputEventMouseMotion and _finger == -1 or e is InputEventScreenDrag and _finger == e.index:
		if not _moved and e.position.distance_to(_from) > SLACK:
			_moved = true
		if _moved:
			at = clampf((e.position.y / size.y) * (limit() + size.y) - size.y * 0.5 if _bar else at - e.relative.y, 0.0, limit())
			_goal = at
			queue_redraw()
	accept_event()


func _touch(finger: int, p: Vector2, down: bool, canceled: bool) -> void:
	if down and not canceled:
		if _finger == -2:
			_finger = finger
			_from = p
			_moved = false
			_bar = p.x > size.x - SIDE and limit() > 0.0
		return
	if finger != _finger:
		return
	_finger = -2
	if not _moved and not canceled and p.x < size.x - SIDE:
		var n: int = past.size() - 1 - int((p.y + at) / ROW)
		if n >= 0 and n < past.size():
			Sound.se("ui_cursor_move")
			choose(n)
	_goal = clampf(roundf(at / ROW) * ROW, 0.0, limit())


func _process(delta: float) -> void:
	if _finger == -2 and at != _goal:
		at = lerpf(at, _goal, 1.0 - exp(-18.0 * delta))
		if absf(at - _goal) < 0.6:
			at = _goal
		queue_redraw()


func _draw() -> void:
	for i: int in range(past.size()):
		var r: Rect2 = box(i)
		if r.end.y > 1.0 and r.position.y < size.y - 1.0:
			_row(i, r.grow_individual(-4.0, -4.0, -6.0, -4.0))
	if limit() > 0.0:
		var x: float = size.x - SIDE * 0.5
		draw_rect(Rect2(x - 4.0, 4.0, 8.0, size.y - 8.0), Color(Ink.NIGHT, 0.9))
		var h: float = maxf(70.0, size.y * size.y / (limit() + size.y))
		var k: Rect2 = Rect2(x - 7.0, 4.0 + (size.y - 8.0 - h) * at / limit(), 14.0, h)
		Ink.blend(self, Ink.cut(k, 6.0), Ink.GOLD_HI, Ink.GOLD_LO)


## The chosen order and everything after it will not have happened: those rows go pale, the chosen one is gold.
func _row(i: int, r: Rect2) -> void:
	var h: Dictionary = past[i]
	var ours: bool = h["phase"] == "player"
	var on: bool = i == pick
	var gone: bool = pick >= 0 and i > pick
	var a: float = 0.42 if gone else 1.0
	var p: PackedVector2Array = Ink.cut(r, 12.0)
	var fill: Color = Color("8a6a2e") if on else (Color("1d3a72") if ours else Color("5a1c28"))
	Ink.blend(self, p, Color(fill, 0.92 * a), Color(fill.darkened(0.5), 0.92 * a))
	Ink.outline(self, p, Color(Ink.GOLD_HI if on else Ink.GOLD_LO, a), 4.0 if on else 2.0)
	draw_rect(Rect2(r.position.x + 2.0, r.position.y + 12.0, 8.0, r.size.y - 24.0), Color(Ink.ALLY if ours else Ink.FOE, a))
	Ink.say(self, Ink.serif, Rect2(r.position.x + 20.0, r.position.y, 86.0, r.size.y), "T%d" % h["turn"], 44, Color(Ink.GOLD_HI, a), 0.5, 6)
	var face: Rect2 = Rect2(r.position.x + 116.0, r.position.y + 9.0, r.size.y - 18.0, r.size.y - 18.0)
	if h["unit"] == "":
		Ink.medal(self, face.get_center(), 40.0, "moon", Ink.FOE if ours else Ink.ALLY, a)
	else:
		ui.face_tile(self, face, h["unit"], a)
	Ink.say(self, Ink.serif, Rect2(face.end.x + 22.0, r.position.y, r.end.x - face.end.x - 40.0, r.size.y), ui.told(h), 40, Color(Ink.PALE, a), 0.0, 6)
