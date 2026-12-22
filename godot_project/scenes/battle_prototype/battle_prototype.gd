extends Control
## For a diorama host set external_board, connect its logical tile-picked
## signal to pick_tile(x, y), and consume overlays_changed + battle_changed.
## All coordinates are map cells, never viewport pixels or world transforms.

signal tile_selected(x: int, y: int)
signal unit_moved(unit_id: String, x: int, y: int)
signal overlays_changed(layers: Dictionary)
signal battle_changed(snapshot: Dictionary, events: Array)

const Battle := preload("res://scripts/core/battle.gd")
const Grid := preload("res://scripts/core/battle_grid.gd")
const Suspend := preload("res://scripts/core/battle_suspend.gd")
const Board := preload("res://scenes/battle_prototype/tactical_board.gd")
const Hud := preload("res://scenes/battle_prototype/battle_hud.gd")
const Selection := preload("res://scenes/battle_prototype/battle_selection.gd")

@export var external_board: bool = false
@export var auto_suspend: bool = true
@export_range(0.0, 2.0, 0.05) var enemy_delay: float = 0.65

var game: Battle
var selection: Selection
var suspend_path: String = Suspend.SLOT
var board: Board = Board.new()
var hud: Hud = Hud.new()
var _timer: float = 0.0
var _dirty: bool = true
var _save_error: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.name = "TacticalBoard"
	hud.name = "BattleHUD"
	add_child(board)
	add_child(hud)
	board.tile_pressed.connect(pick_tile)
	board.back_requested.connect(_back)
	hud.command.connect(handle_command)
	hud.back_requested.connect(_back)
	resized.connect(_layout)
	_start(true)


func _start(try_resume: bool) -> void:
	game = Battle.new()
	if game.data.error != "":
		push_error(game.data.error)
		set_process(false)
		return
	var resumed: bool = try_resume and auto_suspend and Suspend.resume(game, suspend_path)
	game.changed.connect(_on_changed)
	selection = Selection.new(game)
	hud.open("")
	hud.paused = resumed and game.state.phase == "enemy" and game.state.result == ""
	hud.notice = "中断した戦闘を再開しました" if resumed else ""
	_timer = enemy_delay
	_dirty = true
	_layout()
	if not try_resume:
		_store()
	battle_changed.emit(game.state.snapshot(), [])
	_refresh()


func _layout() -> void:
	if game == null or game.state == null:
		return
	var safe: Rect2 = Rect2(Vector2.ZERO, size)
	if OS.has_feature("android"):
		var area: Rect2 = Rect2(DisplayServer.get_display_safe_area())
		var window_size: Vector2 = Vector2(get_window().size)
		if area.has_area() and window_size.x > 0 and window_size.y > 0:
			safe = Rect2(area.position * size / window_size, area.size * size / window_size)
	var board_width: float = game.state.grid.size.x * Board.CELL
	var board_height: float = game.state.grid.size.y * Board.CELL
	var gap: float = 32
	var width: float = board_width + gap + Hud.PANEL.x
	var height: float = maxf(board_height, Hud.PANEL.y)
	var scale_factor: float = minf((safe.size.x - 48) / width, (safe.size.y - 40) / height)
	scale_factor = maxf(0.1, scale_factor)
	var origin: Vector2 = safe.get_center() - Vector2(width, height) * scale_factor / 2.0
	board.position = (origin + Vector2(0, (height - board_height) * 0.5 * scale_factor)).round()
	hud.position = (origin + Vector2((board_width + gap) * scale_factor, 0)).round()
	if external_board:
		hud.position.x = safe.end.x - (Hud.PANEL.x * scale_factor + 24)
	board.scale = Vector2.ONE * scale_factor
	hud.scale = Vector2.ONE * scale_factor
	board.visible = not external_board
	queue_redraw()


func _draw() -> void:
	if not external_board:
		draw_rect(Rect2(Vector2.ZERO, size), Color("0c1120"))


func _store() -> void:
	if auto_suspend:
		_save_error = Suspend.save(game, suspend_path) != OK


func _on_changed(events: Array) -> void:
	_dirty = true
	_store()
	hud.notice = ""
	board.last_unit = ""
	for event: Dictionary in events:
		if event.kind in ["move", "canto"]:
			board.last_unit = event.unit
			unit_moved.emit(event.unit, event.to.x, event.to.y)
	battle_changed.emit(game.state.snapshot(), events.duplicate(true))


func _refresh() -> void:
	if _dirty:
		selection.refresh_danger()
	var layers: Dictionary = selection.overlays()
	if not external_board:
		board.update_view(game.state, layers, _dirty)
	if _save_error:
		hud.notice = "中断データを書き込めませんでした"
	hud.refresh(selection)
	overlays_changed.emit(layers.duplicate(true))
	_dirty = false


func _process(delta: float) -> void:
	if game.state.phase != "enemy" or game.state.result != "" or hud.paused or hud.mode != "":
		return
	_timer -= delta
	if _timer <= 0:
		_timer = enemy_delay
		game.enemy_step()
		_refresh()


func pick_tile(x: int, y: int) -> void:
	var pos: Vector2i = Vector2i(x, y)
	if hud.mode != "" or game.state.phase != "player" or game.state.result != "" or not game.state.grid.cells.has(pos):
		return
	hud.notice = ""
	tile_selected.emit(x, y)
	selection.pick(pos)
	_refresh()


func _back() -> void:
	if hud.mode != "":
		hud.open("")
	else:
		selection.back()
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		var key: String = "accept" if hud.mode != "" else "confirm"
		if hud.buttons.has(key) and hud.buttons[key].enabled:
			handle_command(key)
			get_viewport().set_input_as_handled()


func handle_command(key: String) -> void:
	if not hud.buttons.has(key) or not hud.buttons[key].enabled:
		return
	hud.notice = ""
	match key:
		"back":
			_back()
			return
		"clear":
			selection.reset()
		"weapon":
			selection.cycle_slot()
		"art":
			selection.cycle_art()
		"next":
			selection.select_next()
		"confirm":
			selection.confirm()
		"danger":
			selection.toggle_danger()
		"guide", "retry", "end", "rewind", "supply":
			hud.open(key)
		"finish":
			hud.open("end")
		"undo_defeat":
			hud.open("rewind")
			hud.choice = game.history.size() - 1
		"accept":
			_accept()
		"older", "newer":
			hud.page += 1 if key == "older" else -1
			hud.choice = -1
		"resume":
			hud.paused = false
			_timer = enemy_delay
		_:
			if key.begins_with("unit/"):
				selection.inspect(game.state.units[key.get_slice("/", 1)].pos)
			elif key.begins_with("row/"):
				hud.choice = int(key.get_slice("/", 1))
	_refresh()


func _accept() -> void:
	match hud.mode:
		"end":
			selection.reset()
			game.end_turn()
			_timer = enemy_delay
		"rewind":
			if game.rewind(hud.choice):
				selection.reset()
				hud.paused = game.state.phase == "enemy"
				hud.notice = "時を戻しました"
		"retry":
			_start(false)
		"supply":
			if game.supply(selection.unit.id, -1, hud.choice):
				selection.reset()
			else:
				hud.notice = "所持品に空きがありません"
	hud.open("")
