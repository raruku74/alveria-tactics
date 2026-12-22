extends Control
## Accept one physical pointer and ignore Godot's synthetic copy. Committing on
## release allows a drag off the original tile or button to cancel a touch.

signal tapped(pos: Vector2)
signal back_requested

var pressed_at: Vector2 = Vector2.ZERO
var pointer: int = -1
var hovered: Vector2 = Vector2(-1, -1)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(_clear_hover)


func _clear_hover() -> void:
	hovered = Vector2(-1, -1)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseMotion:
		hovered = event.position
		queue_redraw()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			back_requested.emit()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_pointer(0, event.pressed, event.position, event.canceled)
	elif event is InputEventScreenTouch and event.index == 0:
		_pointer(1, event.pressed, event.position, event.canceled)
	elif event is InputEventScreenDrag and pointer == 1 and event.position.distance_to(pressed_at) > 36.0:
		pointer = -1
		queue_redraw()


func _pointer(id: int, down: bool, pos: Vector2, canceled: bool) -> void:
	if down and not canceled:
		pressed_at = pos
		pointer = id
	elif pointer == id:
		pointer = -1
		if not canceled and pos.distance_to(pressed_at) <= 36.0 and Rect2(Vector2.ZERO, size).has_point(pos):
			tapped.emit(pos)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		pointer = -1
		queue_redraw()
