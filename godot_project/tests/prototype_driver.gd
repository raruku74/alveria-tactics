extends RefCounted
## Input injection uses viewport coordinates instead of calling game actions.
## Reused for the deterministic UI replay and opt-in window captures.

const Scene := preload("res://scenes/battle_prototype/battle_prototype.tscn")
const Prototype := preload("res://scenes/battle_prototype/battle_prototype.gd")
const Grid := preload("res://scripts/core/battle_grid.gd")

var tree: SceneTree
var screen: Prototype
var touch: bool = false


func _init(external: bool = false, slot: String = "") -> void:
	tree = Engine.get_main_loop() as SceneTree
	screen = Scene.instantiate()
	screen.auto_suspend = slot != ""
	if screen.auto_suspend:
		screen.suspend_path = slot
	screen.enemy_delay = 0.0
	screen.external_board = external
	tree.root.add_child(screen)


func close() -> void:
	screen.free()


func event_at(pos: Vector2, down: bool, emulate: bool = false) -> void:
	var input_event: InputEvent
	if touch:
		var finger: InputEventScreenTouch = InputEventScreenTouch.new()
		finger.position = pos
		finger.index = 0
		finger.pressed = down
		input_event = finger
	else:
		var mouse: InputEventMouseButton = InputEventMouseButton.new()
		mouse.position = pos
		mouse.global_position = pos
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		input_event = mouse
	input_event.device = InputEvent.DEVICE_ID_EMULATION if emulate else 0
	tree.root.push_input(input_event, true)


func tap(point: Vector2, emulate: bool = false) -> void:
	event_at(point, true, emulate)
	event_at(point, false, emulate)


func cell(pos: Vector2i) -> Vector2:
	return screen.board.get_global_transform_with_canvas() * ((Vector2(pos) + Vector2.ONE * 0.5) * screen.board.CELL)


func pick(pos: Vector2i) -> void:
	tap(cell(pos))


func button(key: String) -> bool:
	if not screen.hud.buttons.has(key) or not screen.hud.buttons[key].enabled:
		return false
	var rect: Rect2 = screen.hud.buttons[key].rect
	tap(screen.hud.get_global_transform_with_canvas() * rect.get_center())
	return true


func preview(step: Dictionary) -> bool:
	pick(screen.game.state.units[step.unit].pos)
	var view: Prototype.Selection = screen.selection
	if view.unit == null or view.unit.id != step.unit:
		return false
	for i: int in 5:
		if view.slot == step.get("slot", view.slot):
			break
		if not button("weapon"):
			return false
	for i: int in 4:
		if view.art == step.get("art", ""):
			break
		if not button("art"):
			return false
	pick(step.to)
	if step.has("target"):
		pick(step.target)
	var plan: Dictionary = view.pending
	return not plan.is_empty() and plan.to == step.to and plan.target == step.get("target", Grid.NONE) \
			and plan.art == step.get("art", "") and plan.slot == step.get("slot", plan.slot)


func finish_turn() -> bool:
	if not button("end") or not button("accept"):
		return false
	for i: int in 30:
		if screen.game.state.phase == "player" or screen.game.state.result != "":
			return true
		await tree.process_frame
	return false
