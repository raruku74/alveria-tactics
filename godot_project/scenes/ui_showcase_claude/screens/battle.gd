extends Control
## Screen 1, the battle interface in the manner of a modern Fire Emblem: the field owns the screen, plates appear only
## when they have something to say. It docks onto the contest's chapter 1 without changing it: that scene keeps the
## rules, the camera and the staging, its own HUD is hidden, and this one takes over every pointer and every plate.

signal ready_to_show

const Ink := preload("res://scenes/ui_showcase_claude/kit/ink.gd")
const Tap := preload("res://scenes/ui_showcase_claude/kit/tap.gd")
const Safe := preload("res://scenes/ui_showcase_claude/kit/safe.gd")
const Cast := preload("res://scenes/ui_showcase_claude/kit/cast.gd")
const Feet := preload("res://scenes/ui_showcase_claude/screens/battle_feet.gd")
const Forecast := preload("res://scenes/ui_showcase_claude/screens/battle_forecast.gd")
const Band := preload("res://scenes/ui_showcase_claude/screens/battle_band.gd")
const Bank := preload("res://scenes/ch01_contest_claude/play/bank.gd")
const Battle := preload("res://scripts/core/battle.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Math := preload("res://scripts/core/combat_math.gd")
const Actions := preload("res://scripts/core/battle_actions.gd")
const FIELD: String = "res://scenes/ch01_contest_claude/ch01_contest_claude.tscn"
const PARTY: Dictionary = {"protag_sword": "elias", "ally_lance": "celia", "ally_armor_axe": "bern", "ally_archer": "lutz", "ally_mage": "alma", "ally_cleric": "therese"}
const LOOKS_LEFT: Array = ["elias", "bern", "alma"]          ## which way the official picture is turned
const NONE: Vector2i = Vector2i(-1, -1)
const DRAG: float = 26.0
const KIND: Dictionary = {"attack": "攻撃", "wait": "移動", "heal": "回復", "status": "妨害", "end": "ターン終了", "supply": "輸送隊", "barricade": "破壊", "telegraph": "奥義予告", "ultimate": "奥義"}

## Positions worth looking at: [name, {unit: tile}, who acts, whom, slot, art]
const CASES: Array = [
	["有利でBREAK", {"protag_sword": Vector2i(8, 9)}, "protag_sword", "e_a1_axe"],
	["不利で反撃を受ける", {"ally_lance": Vector2i(8, 9)}, "ally_lance", "e_a1_axe"],
	["敵将の盾を削る", {"protag_sword": Vector2i(8, 3), "ally_lance": Vector2i(6, 3)}, "protag_sword", "ch01_boss"],
	["間接攻撃", {"ally_archer": Vector2i(8, 10)}, "ally_archer", "e_a1_axe"],
	["仲間を回復", {"protag_sword": Vector2i(8, 11)}, "ally_cleric", "protag_sword"],
]

var scene: Node3D
var feet: Feet = Feet.new()
var forecast: Forecast = Forecast.new()
var band: Band = Band.new()
var danger: Tap
var rewind: Tap
var finish: Tap
var cancel: Tap
var dialog: String = ""                ## "", rewind, end, result
var choice: int = -1
var _page: int = 0
var active: bool = false
var case_index: int = -1
var _faces: Dictionary = {}
var _plates: Control = Control.new()
var _sheet: Control = Control.new()     ## dialogs, above everything else here
var _dialog_taps: Array[Tap] = []
var _shield: Control = Control.new()
var _sig: String = ""
var _phase_seen: Dictionary = {}
var _down: Dictionary = {}
var _press: Vector2 = Vector2.ZERO
var _moved: bool = false
var _span: float = 0.0
var _zone: Dictionary = {}
var _zone_key: String = ""
var _post_modes: Dictionary = {}
var _clock: float = 0.0
var _strip_k: float = 0.0
var _strip_unit: Unit
var _duel_k: float = 0.0
var _duel: Array = []
var _aim: String = ""


## Loads the battlefield. `host` receives the 3D scene.
func dock(host: Node) -> void:
	scene = (load(FIELD) as PackedScene).instantiate()
	scene.auto_suspend = false
	scene.play_opening = false
	scene.suspend_path = "user://ui_showcase_claude_unused.bin"
	host.add_child(scene)
	scene.hud.visible = false
	scene.marks.actors = {}                  # its life bars step aside; the numbers that leap out of a hit stay
	feet.scene = scene
	for id: String in scene.actors:
		var a: Node3D = scene.actors[id]
		if PARTY.has(id):
			_faces[id] = {"person": PARTY[id], "looks_left": PARTY[id] in LOOKS_LEFT}
		else:
			var clip: Dictionary = Bank.clips(a.who)["idle"]
			var w: float = float(clip["w"])
			_faces[id] = {"figure": {"sheet": clip["tex"], "cell": Rect2(w * 0.5 - 27.0, 2.0, 54.0, 42.0)}}


func _ready() -> void:
	name = "Battle"
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	for c: Control in [feet, _plates, forecast, band]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_plates.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plates.name = "Plates"
	_plates.draw.connect(_paint)
	add_child(feet)
	add_child(_plates)
	danger = _key("危険範囲", "danger", "danger")
	rewind = _key("時戻し", "hourglass", "rewind")
	rewind.pips_max = 3
	rewind.pips = 3
	rewind.tone = Ink.ALLY
	finish = _key("終了", "moon", "finish")
	cancel = _key("戻る", "back", "back")
	add_child(forecast)
	forecast.command.connect(order)
	add_child(band)
	_shield.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shield.name = "Dialog"
	_shield.visible = false
	_shield.draw.connect(_paint_dialog)
	_shield.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_shield)
	resized.connect(_seat)
	mouse_exited.connect(func() -> void: scene._hover_pos = Vector2(-1, -1))
	_seat()


func _key(label: String, symbol: String, key: String) -> Tap:
	var b: Tap = Tap.make(Tap.Look.PLAIN, label, symbol, 28)
	b.pressed.connect(func() -> void: order(key))
	add_child(b)
	return b


func _seat() -> void:
	var s: Rect2 = Safe.rect(self)
	var w: float = 136.0
	var y: float = s.end.y - 124.0
	for i: int in range(3):
		[danger, rewind, finish][i].place(Rect2(s.end.x - (w + 10.0) * float(3 - i) + 10.0, y, w, 124.0))
	cancel.place(Rect2(s.end.x - w, y - 134.0, w, 124.0))
	_sig = ""


func strip_rect() -> Rect2:
	var s: Rect2 = Safe.rect(self)
	return Rect2(s.position.x, s.end.y - 142.0, danger.position.x - 18.0 - s.position.x, 142.0)


# --- Coming and going ---------------------------------------------------------------------------------------

func open() -> void:
	active = true
	visible = true
	_wake(true)
	if case_index < 0:
		show_case(0)


func close() -> void:
	active = false
	visible = false
	_wake(false)


## A battlefield nobody looks at costs nothing.
func _wake(on: bool) -> void:
	if scene == null:
		return
	scene.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	scene.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	for c: Node in scene.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = on
	for c: Node in scene.post.get_children():
		if c is SubViewport:
			if not _post_modes.has(c):
				_post_modes[c] = c.render_target_update_mode
			c.render_target_update_mode = _post_modes[c] if on else SubViewport.UPDATE_DISABLED


func show_case(i: int) -> void:
	case_index = posmod(i, CASES.size())
	var c: Array = CASES[case_index]
	_restart()
	for id: String in c[1]:
		var u: Unit = scene.game.state.units[id]
		u.pos = c[1][id]
	if case_index == 4:
		scene.game.state.units["protag_sword"].hp = 11
	for id: String in scene.actors:
		scene.actors[id].sync(scene.game.state.units[id].snapshot(), scene.ground, str(scene.game.state.units[id].weapon().get("family", "")))
	scene.stage.eye.look(scene.ground.stand(scene.game.state.units[c[2]].pos), 40.0, true)
	scene._refresh()
	pick(scene.game.state.units[c[2]].pos)
	pick(scene.game.state.units[c[3]].pos)


func _restart() -> void:
	_close_dialog()
	scene._start(false)
	scene.hud._phase = {}
	_phase_seen = {}
	band.t = 99.0
	_zone_key = ""
	_sig = ""


## From the preparations: the chapter from its first turn, with its phase ribbon.
func begin() -> void:
	_restart()
	case_index = maxi(case_index, 0)
	band.play(true, scene.game.state.turn)


# --- Orders -------------------------------------------------------------------------------------------------

func busy() -> bool:
	return scene.director.busy() or band.running() or scene.game.state.phase != "player"


func pick(t: Vector2i) -> void:
	if dialog == "":
		scene.pick_tile(t)


func order(key: String) -> void:
	if scene == null or not active:
		return
	var sel: RefCounted = scene.selection
	if key in ["dialog_close"]:
		_close_dialog()
		return
	if dialog != "":
		_dialog_order(key)
		return
	if busy() or scene.game.state.result != "":
		return
	match key:
		"confirm":
			if not sel.pending.is_empty():
				sel.confirm()
		"back":
			sel.back()
		"danger":
			sel.toggle_danger()
		"rewind":
			_page = 0
			_open_dialog("rewind")
			return
		"finish":
			if sel.pending.get("kind", "") == "wait":
				sel.confirm()
			else:
				_open_dialog("end")
				return
		"weapon_prev", "weapon_next":
			_swap(1 if key == "weapon_next" else -1)
		"next_unit":
			sel.select_next()
			scene._attend()
	if not scene.director.busy():
		scene._refresh()
	_sig = ""


## Weapons and combat arts share one pair of arrows; only what reaches the target from here is offered.
func choices() -> Array:
	var sel: RefCounted = scene.selection
	var out: Array = []
	if sel.unit == null or not sel.pending.has("other"):
		return out
	for o: Dictionary in Actions.options(sel.unit):
		var plan: Dictionary = scene.game.preview(sel.unit.id, sel.pending["to"], sel.pending["target"], o["slot"], o["art"])
		if not plan.is_empty() and plan["kind"] == sel.pending["kind"]:
			out.append(o)
	return out


func _swap(step: int) -> void:
	var list: Array = choices()
	var sel: RefCounted = scene.selection
	for i: int in range(list.size()):
		if list[i]["slot"] == sel.slot and list[i]["art"] == sel.art:
			var o: Dictionary = list[posmod(i + step, list.size())]
			var to: Vector2i = sel.pending["to"]
			var target: Vector2i = sel.pending["target"]
			sel.slot = o["slot"]
			sel.art = o["art"]
			sel._update_reach()
			sel.pending = scene.game.preview(sel.unit.id, to, target, sel.slot, sel.art)
			return


# --- Dialogs ------------------------------------------------------------------------------------------------

func _open_dialog(what: String) -> void:
	_close_dialog()
	dialog = what
	choice = -1
	_shield.visible = true
	var box: Rect2 = dialog_box()
	var y: float = box.end.y - 134.0
	match what:
		"rewind":
			var many: int = scene.game.history.size()
			_page = clampi(_page, 0, maxi(0, ceili(float(many) / 4.0) - 1))
			if many > 4:                         # newest four first; the arrows leaf through the rest
				for side: int in range(2):
					var leaf: Tap = _dialog_key(Tap.make(Tap.Look.ARROW, "", ["prev", "next"][side]), ["newer", "older"][side], Rect2(box.position.x + 34.0 if side == 0 else box.end.x - 146.0, box.position.y + 30.0, 112.0, 112.0))
					leaf.enable(_page > 0 if side == 0 else (_page + 1) * 4 < many)
			for i: int in range(mini(4, many - _page * 4)):
				var n: int = many - 1 - i - _page * 4
				var b: Tap = _dialog_key(Tap.make(Tap.Look.PLAIN), "row/%d" % n, Rect2(box.position.x + 40.0, box.position.y + 156.0 + 122.0 * float(i), box.size.x - 80.0, 114.0))
				b.painter = _paint_row.bind(n)
			_dialog_key(Tap.make(Tap.Look.PLAIN, "閉じる", "", 34), "dialog_close", Rect2(box.position.x + 40.0, y, 260.0, 112.0))
			var go: Tap = _dialog_key(Tap.make(Tap.Look.GOLD, "この時点へ戻す", "hourglass", 38), "accept", Rect2(box.position.x + 320.0, y, box.size.x - 360.0, 112.0))
			go.enable(false)
		"end":
			_dialog_key(Tap.make(Tap.Look.PLAIN, "まだ続ける", "", 34), "dialog_close", Rect2(box.position.x + 40.0, y, 300.0, 112.0))
			_dialog_key(Tap.make(Tap.Look.GOLD, "ターンを終える", "moon", 38), "accept", Rect2(box.position.x + 360.0, y, box.size.x - 400.0, 112.0))
		"result":
			_dialog_key(Tap.make(Tap.Look.PLAIN, "時を戻す", "hourglass", 34), "undo", Rect2(box.position.x + 40.0, y, 320.0, 112.0)).enable(scene.game.rewinds > 0 and scene.game.state.result != "victory")
			_dialog_key(Tap.make(Tap.Look.GOLD, "もう一度", "restart", 38), "accept", Rect2(box.position.x + 380.0, y, box.size.x - 420.0, 112.0))
	_shield.queue_redraw()


func _dialog_key(b: Tap, key: String, r: Rect2) -> Tap:
	_shield.add_child(b)
	b.name = "Key_" + key.replace("/", "_")
	b.place(r)
	b.pressed.connect(func() -> void: order(key))
	_dialog_taps.append(b)
	return b


func dialog_box() -> Rect2:
	var s: Vector2 = Vector2(980.0, 800.0) if dialog == "rewind" else Vector2(860.0, 420.0)
	return Rect2((size - s) * 0.5 + Vector2(0.0, 26.0), s)


func _close_dialog() -> void:
	dialog = ""
	_shield.visible = false
	for b: Tap in _dialog_taps:
		b.queue_free()
	_dialog_taps.clear()
	_sig = ""


func _dialog_order(key: String) -> void:
	if key.begins_with("row/"):
		choice = int(key.get_slice("/", 1))
		for b: Tap in _dialog_taps:
			b.set_lit(b.name == "Key_row_%d" % choice)
			if b.name == "Key_accept":
				b.enable(scene.game.rewinds > 0)
	elif key in ["newer", "older"]:
		_page += 1 if key == "older" else -1
		_open_dialog("rewind")
	elif key == "undo":
		_open_dialog("rewind")
	elif key == "accept" or key == "confirm":
		match dialog:
			"rewind":
				if choice >= 0 and scene.game.rewinds > 0:
					var n: int = choice
					_close_dialog()
					if scene.game.rewind(n):
						scene.selection.reset()
						scene.hud.paused = false
						scene._phase = scene.game.state.phase
						scene._phase_turn = scene.game.state.turn
						scene._rewound()
						scene._refresh()
			"end":
				_close_dialog()
				scene.hud.mode = "end"
				scene._accept()
			"result":
				begin()
	elif key == "back":
		_close_dialog()


# --- Pointers -----------------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION or scene == null:
		return
	if event is InputEventMouseMotion:
		if _down.has(-1):
			_move(-1, event.position, event.relative)
		scene._hover_pos = event.position if not covered(event.position) else Vector2(-1, -1)
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_touch(-1, event.position, event.pressed, event.canceled)
			MOUSE_BUTTON_RIGHT:
				if event.pressed:
					order("back")
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed and scene._free():
					scene.stage.eye.smoothing = 12.0
					scene.stage.eye.zoom_by(1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12)
	elif event is InputEventScreenTouch:
		scene._hover_pos = Vector2(-1, -1)
		_touch(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag:
		_move(event.index, event.position, event.relative)
	accept_event()


func covered(p: Vector2) -> bool:
	return forecast.covers(p) or (_strip_unit != null and strip_rect().has_point(p))


func _touch(id: int, pos: Vector2, down: bool, canceled: bool) -> void:
	if down and not canceled:
		_down[id] = pos
		if _down.size() == 1:
			_press = pos
			_moved = false
		else:
			_moved = true
			_span = _spread()
		return
	if not _down.has(id):
		return
	_down.erase(id)
	if _down.is_empty() and not canceled and not _moved and not covered(pos):
		if scene.game.state.result == "" and not band.running():
			scene._on_tap(pos)
			_sig = ""


func _move(id: int, pos: Vector2, relative: Vector2) -> void:
	if not _down.has(id):
		return
	_down[id] = pos
	if _down.size() >= 2:
		var s: float = _spread()
		if _span > 1.0 and s > 1.0 and scene._free():
			scene.stage.eye.smoothing = 12.0
			scene.stage.eye.zoom_by(s / _span)
		_span = s
	elif _moved:
		scene._on_drag(relative)
	elif pos.distance_to(_press) > DRAG:
		_moved = true
		scene._on_drag(pos - _press)


func _spread() -> float:
	var p: Array = _down.values()
	return (p[0] as Vector2).distance_to(p[1])


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_down.clear()


func key(e: InputEventKey) -> bool:
	match e.keycode:
		KEY_ENTER, KEY_SPACE, KEY_KP_ENTER:
			if scene.director.busy():
				scene.director.pace = 3.0
			else:
				order("accept" if dialog != "" else "confirm")
		KEY_ESCAPE, KEY_BACKSPACE:
			order("back")
		KEY_TAB:
			order("next_unit")
		KEY_Z:
			order("weapon_prev")
		KEY_X:
			order("weapon_next")
		KEY_C:
			order("danger")
		KEY_R:
			order("rewind")
		KEY_T:
			order("finish")
		_:
			return false
	return true


# --- Every frame --------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not active or scene == null or scene.game == null:
		return
	_clock += delta
	modulate.a = scene.hud.modulate.a          # a cut-in owns the whole picture
	feet.veil = scene.marks.veil
	_watch_phase()
	var sel: RefCounted = scene.selection
	var plan: Dictionary = sel.pending
	var sig: String = "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [sel.unit.id if sel.unit != null else "", plan.get("kind", ""), plan.get("to", ""), plan.get("target", ""), sel.slot, sel.art, scene.hud.hover_tile, scene.game.history.size(), scene.game.rewinds, sel.show_danger, busy(), scene.game.state.turn, dialog]
	if sig != _sig:
		_sig = sig
		_refresh()
	var strip: bool = _strip_unit != null and forecast.model.is_empty() and not busy()
	_strip_k = move_toward(_strip_k, 1.0 if strip else 0.0, delta * 7.0)
	var duel: bool = scene.hud._duel_on and scene.hud.duel_b != null
	if duel:
		_duel = [scene.hud.duel_a, scene.hud.duel_b]
	_duel_k = move_toward(_duel_k, 1.0 if duel else 0.0, delta * 6.0)
	_plates.queue_redraw()
	if _shield.visible:
		_shield.queue_redraw()
	if scene.game.state.result != "" and dialog == "" and not scene.director.busy():
		_open_dialog("result")


func _watch_phase() -> void:
	var p: Dictionary = scene.hud._phase
	if p.is_empty() or is_same(p, _phase_seen):
		return
	_phase_seen = p
	band.play(p["player"], p["turn"])


func _refresh() -> void:
	var sel: RefCounted = scene.selection
	var plan: Dictionary = sel.pending
	var quiet: bool = busy() or scene.game.state.result != ""
	var fight: bool = not quiet and plan.has("other")
	if fight:
		forecast.open(Forecast.model_of(scene.game, plan, _faces, choices().size()))
		var aim: String = forecast.model["id"] + str(plan["to"])
		if aim != _aim:
			_aim = aim
			_centre(plan)
	else:
		forecast.close()
		_aim = ""
	var waiting: bool = plan.get("kind", "") == "wait"
	for b: Tap in [danger, rewind, finish]:
		b.visible = not fight and not quiet
	cancel.visible = not fight and not quiet and sel.unit != null
	danger.set_lit(sel.show_danger)
	rewind.pips = scene.game.rewinds
	rewind.enable(not scene.game.history.is_empty() and scene.game.rewinds > 0)
	finish.look = Tap.Look.GOLD if waiting else Tap.Look.PLAIN
	finish.set_words("待機" if waiting else "終了")
	finish.symbol = "check" if waiting else "moon"
	rewind.queue_redraw()
	finish.queue_redraw()
	# who stands under the pointer, or whoever is chosen
	var tile: Vector2i = scene.hud.hover_tile
	var under: Unit = scene.game.state.unit_at(tile) if tile != NONE else null
	_strip_unit = sel.unit if sel.unit != null else under
	feet.chosen = sel.unit.id if sel.unit != null else ""
	feet.noted = {}
	for u: Unit in [sel.unit, under]:
		if u != null:
			feet.noted[u.id] = true
	feet.forecast = {}
	if fight:
		feet.forecast[plan["other"]] = int(plan["target_hp"])
		if plan.has("hp"):
			feet.forecast[plan["unit"]] = int(plan["hp"])
	_threats(sel, tile, quiet or fight)


## Enemies that could strike the square under consideration in their next phase.
func _threats(sel: RefCounted, tile: Vector2i, off: bool) -> void:
	feet.threats = []
	if off or not sel.actionable():
		return
	var at: Vector2i = sel.destination
	if at == NONE:
		at = tile if sel.moves.has(tile) else sel.unit.pos
	var stamp: String = "%d/%d/%d" % [scene.game.history.size(), scene.game.state.turn, scene.game.rewinds]
	if stamp != _zone_key:
		_zone_key = stamp
		_zone = scene.game.danger_zone()
	feet.threats = _zone.get(at, [])
	feet.threat_tile = at


## Brings both fighters into the gap between the two portraits.
func _centre(plan: Dictionary) -> void:
	var eye: Node3D = scene.stage.eye
	var before: Vector3 = eye.at
	eye.at = eye._goal["at"]                                # measure from where the view is heading
	eye.refresh()
	var one: Vector2 = scene.marks.spot(scene.ground.center(plan["to"]))
	var two: Vector2 = scene.marks.spot(scene.ground.center(plan["target"]))
	var over: Vector2 = (one + two) * 0.5 - Vector2(size.x * 0.5, size.y * 0.47)
	var now: Vector2 = scene.marks.spot(scene.ground.center(scene.selection.unit.pos))       # before the walk to `to`
	over.y = maxf(over.y, maxf(now.y, maxf(one.y, two.y)) - size.y * 0.56)      # everybody's feet stay above the panels
	eye.smoothing = 7.0
	eye.pan_by_screen(-over, size.y)
	eye.at = before
	eye.refresh()


# --- Drawing ------------------------------------------------------------------------------------------------

func _paint() -> void:
	if scene == null or scene.game == null:
		return
	var c: Control = _plates
	var s: Rect2 = Safe.rect(self)
	var sel: RefCounted = scene.selection
	var fight: bool = not forecast.model.is_empty()
	if not scene.director.busy() or _duel_k <= 0.0:
		if fight:
			_ground(c, s, sel.pending["to"], false)
			_ground(c, s, sel.pending["target"], true)
		else:
			var t: Vector2i = scene.hud.hover_tile
			if t == NONE and sel.unit != null:
				t = sel.destination if sel.destination != NONE else sel.unit.pos
			if t != NONE and scene.game.state.grid.cells.has(t):
				_ground(c, s, t, false)
			_chapter(c, s)
	if _strip_k > 0.0 and _strip_unit != null:
		_strip(c, _strip_unit, Ink.ease_out(_strip_k))
	if _duel_k > 0.0 and not _duel.is_empty():
		_fighters(c, s, Ink.ease_out(_duel_k))
	if sel.hint != "" and not fight:
		Ink.say(c, Ink.bold, Rect2(size.x * 0.5 - 500.0, size.y - 250.0, 1000.0, 50.0), sel.hint, 32, Ink.PALE, 0.5, 10)


## Terrain in the upper corners: name over effects, fading into the field.
func _ground(c: Control, s: Rect2, t: Vector2i, right: bool) -> void:
	var tile: Dictionary = scene.game.state.grid.tile(t)
	var name_: String = scene.game.data.rules.terrain_titles.get(tile.terrain, tile.terrain)
	var w: float = 430.0 + s.position.x
	var r: Rect2 = Rect2(0.0 if not right else size.x - w, s.position.y, w, 118.0)
	var on: Color = Color(Ink.NIGHT, 0.90)
	var no: Color = Color(Ink.NIGHT, 0.0)
	Ink.band(c, r, [[0.0, on], [0.62, on], [1.0, no]] if not right else [[0.0, no], [0.38, on], [1.0, on]])
	var gold: Color = Ink.GOLD
	Ink.band(c, Rect2(r.position.x, r.position.y + 62.0, w, 2.5), [[0.0, gold], [0.6, gold], [1.0, Color(gold, 0.0)]] if not right else [[0.0, Color(gold, 0.0)], [0.4, gold], [1.0, gold]])
	var x: float = s.position.x + 8.0 if not right else r.position.x + 40.0
	var room: float = w - s.position.x - 48.0
	Ink.say(c, Ink.serif, Rect2(x, r.position.y + 4.0, room, 56.0), name_, 40, Ink.PALE, 0.0 if not right else 1.0, 6)
	var bits: Array = []
	if int(tile.avoid_bonus) != 0:
		bits.append(["回避 %+d" % int(tile.avoid_bonus), Ink.ALLY if int(tile.avoid_bonus) > 0 else Ink.FOE])
	if int(tile.def_bonus) != 0:
		bits.append(["守備 %+d" % int(tile.def_bonus), Ink.ALLY if int(tile.def_bonus) > 0 else Ink.FOE])
	if int(tile.move_cost) > 1:
		bits.append(["移動 %d" % int(tile.move_cost), Ink.FOE])
	bits.append(["高さ %s" % str(snappedf(float(tile.elevation), 0.1)).trim_suffix(".0"), Ink.MUTED])
	var whole: float = -18.0
	for b: Array in bits:
		whole += Ink.wide(Ink.bold, b[0], 28) + 18.0
	var q: float = x if not right else x + room - whole
	for b: Array in bits:
		var wb: float = Ink.wide(Ink.bold, b[0], 28)
		Ink.say(c, Ink.bold, Rect2(q, r.position.y + 70.0, wb + 1.0, 42.0), b[0], 28, b[1], 0.0, 6)
		q += wb + 18.0


## Turn and goal, upper right.
func _chapter(c: Control, s: Rect2) -> void:
	var w: float = 430.0 + s.position.x
	var r: Rect2 = Rect2(size.x - w, s.position.y, w, 118.0)
	var ours: bool = scene.game.state.phase == "player"
	var tone: Color = Ink.ALLY if ours else Ink.FOE
	Ink.band(c, r, [[0.0, Color(Ink.NIGHT, 0.0)], [0.38, Color(Ink.NIGHT, 0.90)], [1.0, Color(Ink.NIGHT, 0.90)]])
	Ink.band(c, Rect2(r.position.x, r.position.y + 62.0, w, 2.5), [[0.0, Color(tone, 0.0)], [0.4, tone], [1.0, tone]])
	var x: float = r.position.x + 40.0
	var room: float = s.end.x - x - 8.0
	Ink.say(c, Ink.serif, Rect2(x, r.position.y + 4.0, room, 56.0), "第%dターン　残敵 %d" % [scene.game.state.turn, scene.game.state.living("enemy").size()], 36, Ink.PALE, 1.0, 6)
	Ink.say(c, Ink.bold, Rect2(x, r.position.y + 70.0, room, 42.0), str(scene.game.data.map.objectives.victory.summary), 28, Ink.GOLD_HI, 1.0, 6)


## The status strip along the lower edge: who, with what, how alive, how strong.
func _strip(c: Control, u: Unit, k: float) -> void:
	var r: Rect2 = strip_rect()
	r.position.y += (1.0 - k) * 60.0
	var own: bool = u.team == "player"
	var tone: Color = Ink.ALLY if own else Ink.FOE
	var fill: Color = Ink.ALLY_FILL if own else Ink.FOE_FILL
	var tag: Rect2 = Rect2(0.0, r.position.y - 66.0, r.position.x + 470.0, 64.0)
	Ink.band(c, tag, [[0.0, Color(fill, 0.96 * k)], [0.60, Color(fill.darkened(0.3), 0.93 * k)], [1.0, Color(fill.darkened(0.4), 0.0)]])
	Ink.band(c, Rect2(tag.position.x, tag.end.y - 2.0, tag.size.x, 2.5), [[0.0, Color(Ink.GOLD_HI, k)], [0.6, Color(Ink.GOLD, k)], [1.0, Color(Ink.GOLD, 0.0)]])
	var clip: Dictionary = Bank.clips(scene.actors[u.id].who)["idle"]
	var wc: float = float(clip["w"])
	c.draw_texture_rect_region(clip["tex"], Rect2(r.position.x, tag.position.y - 22.0, 88.0, 84.0), Rect2(wc * 0.5 - 14.0, 4.0, 29.3, 28.0), Color(1, 1, 1, k))
	Ink.say(c, Ink.serif, Rect2(r.position.x + 98.0, tag.position.y, 250.0, 62.0), u.title, 40, Color(Ink.PALE, k), 0.0, 6)
	Ink.plate(c, r, k, 14.0)
	var x: float = r.position.x + 24.0
	var y: float = r.position.y
	var item: Dictionary = u.weapon()
	# job, movement, weapon
	Ink.say(c, Ink.bold, Rect2(x, y + 14.0, 210.0, 48.0), u.job.name, 32, Color(Ink.PALE, k))
	Ink.icon(c, "boot", Rect2(x + 222.0, y + 22.0, 34.0, 34.0), Color(Ink.MUTED, k))
	Ink.say(c, Ink.bold, Rect2(x + 260.0, y + 14.0, 80.0, 48.0), str(u.movement_points()), 34, Color(Ink.PALE, k))
	if not item.is_empty():
		Ink.medal(c, Vector2(x + 24.0, y + 100.0), 24.0, Ink.family_icon(item.family), Ink.family_tone(item.family), k)
		Ink.say(c, Ink.bold, Rect2(x + 58.0, y + 76.0, 190.0, 48.0), item.name, 32, Color(Ink.PALE, k))
		Ink.say(c, Ink.bold, Rect2(x + 252.0, y + 76.0, 100.0, 48.0), "%d/%d" % [u.durability(), int(item.uses)], 28, Color(Ink.MUTED, k))
	# life
	var hx: float = x + 374.0
	c.draw_rect(Rect2(hx - 14.0, y + 20.0, 1.5, 102.0), Color(Ink.GOLD, 0.4 * k))
	Ink.say(c, Ink.bold, Rect2(hx, y + 40.0, 48.0, 40.0), "HP", 30, Color(tone, k))
	Ink.say(c, Ink.serif, Rect2(hx + 48.0, y + 10.0, 104.0, 86.0), str(u.hp), 78, Color(Ink.PALE, k), 0.5, 6)
	Ink.say(c, Ink.serif, Rect2(hx + 152.0, y + 30.0, 100.0, 62.0), "/ %d" % int(u.stats.hp), 42, Color(Ink.MUTED, k), 0.0, 6)
	Ink.bar(c, Rect2(hx + 4.0, y + 104.0, 236.0, 14.0), float(u.hp), float(u.stats.hp), -1.0, Color("4fb4ff") if own else Color("ff6b52"), _clock, k)
	# strengths
	var sx: float = hx + 276.0
	c.draw_rect(Rect2(sx - 14.0, y + 20.0, 1.5, 102.0), Color(Ink.GOLD, 0.4 * k))
	var magic: bool = item.get("kind", "") in ["magic", "heal"]
	var fast: int = Math.speed(u, item)
	var ground: Dictionary = scene.game.state.grid.tile(u.pos)
	var rows: Array = [
		[["攻撃", u.stat("mag" if magic else "str", item) + int(item.get("might", 0))], ["命中", int(item.get("hit", 0)) + u.stat("skl", item) * 2 + floori(u.stat("lck", item) / 2.0)], ["守備", u.stat("def", item) + int(ground.def_bonus)]],
		[["速さ", fast], ["回避", fast * 2 + u.stat("lck", item) + int(ground.avoid_bonus)], ["魔防", u.stat("res", item)]],
	]
	var room: float = r.end.x - 20.0 - sx
	var col: float = minf(180.0, (room - 4.0) / 3.0)
	for j: int in range(2):
		for i: int in range(3):
			var at: Vector2 = Vector2(sx + col * float(i), y + 12.0 + 60.0 * float(j))
			Ink.say(c, Ink.bold, Rect2(at.x, at.y, 62.0, 54.0), rows[j][i][0], 28, Color(Ink.MUTED, k))
			Ink.say(c, Ink.serif, Rect2(at.x + 64.0, at.y, col - 74.0, 54.0), str(rows[j][i][1]), 42, Color(Ink.PALE, k), 0.0, 6)
	# belongings, when there is room
	var bx: float = sx + col * 3.0 + 10.0
	if r.end.x - bx > 190.0:
		c.draw_rect(Rect2(bx - 8.0, y + 20.0, 1.5, 102.0), Color(Ink.GOLD, 0.4 * k))
		for i: int in range(5):
			var p: Vector2 = Vector2(bx + 34.0 + float(i) * 58.0, y + 44.0)
			if p.x + 26.0 > r.end.x - 12.0:
				break
			if i < u.inventory.size():
				var d: Dictionary = scene.game.data.weapons[u.inventory[i].id]
				Ink.medal(c, p, 25.0, Ink.family_icon(d.family), Ink.family_tone(d.family), k, Ink.GOLD_HI if i == u.equipped else Ink.GOLD_LO)
			else:
				c.draw_arc(p, 23.0, 0.0, TAU, 40, Color(Ink.GOLD_LO, 0.6 * k), 1.5, true)
		var note: String = ""
		if u.max_shields > 0:
			note = "盾 %d/%d" % [u.shields, u.max_shields]
		elif u.broken > 0:
			note = "ブレイク中"
		elif not own:
			note = scene.game.data.rules.ai_titles.get(u.ai, "")
		elif u.acted:
			note = "行動済み"
		Ink.say(c, Ink.bold, Rect2(bx + 8.0, y + 82.0, r.end.x - bx - 24.0, 42.0), note, 28, Color(Ink.GOLD_HI, k))


## While blows are traded: only the two names and lives, in the lower corners.
func _fighters(c: Control, s: Rect2, k: float) -> void:
	var pair: Array = _duel.duplicate()
	if pair[0].team != "player" and pair[1].team == "player":
		pair.reverse()
	for i: int in range(2):
		var a: Node3D = pair[i]
		var own: bool = a.team == "player"
		var w: float = minf(620.0, size.x * 0.34)
		var r: Rect2 = Rect2(s.position.x if i == 0 else s.end.x - w, s.end.y - 130.0 + (1.0 - k) * 50.0, w, 130.0)
		Ink.plate(c, r, k, 14.0, Ink.ALLY_FILL if own else Ink.FOE_FILL, Ink.NIGHT)
		Ink.medal(c, Vector2(r.position.x + 48.0, r.position.y + 46.0), 26.0, Ink.family_icon(a.family), Ink.family_tone(a.family), k)
		Ink.say(c, Ink.serif, Rect2(r.position.x + 88.0, r.position.y + 14.0, w - 260.0, 62.0), a.title, 42, Color(Ink.PALE, k), 0.0, 6)
		Ink.say(c, Ink.serif, Rect2(r.end.x - 170.0, r.position.y + 8.0, 144.0, 74.0), str(roundi(a.shown_hp)), 64, Color(Ink.PALE, k), 1.0, 6)
		Ink.bar(c, Rect2(r.position.x + 26.0, r.position.y + 92.0, w - 52.0, 16.0), a.shown_hp, float(a.max_hp), -1.0, Color("4fb4ff") if own else Color("ff6b52"), _clock, k)


func _paint_dialog() -> void:
	var c: Control = _shield
	c.draw_rect(Rect2(Vector2.ZERO, size), Color(Ink.NIGHT, 0.62))
	var r: Rect2 = dialog_box()
	Ink.plate(c, r, 1.0, 22.0, Ink.NAVY2, Ink.NIGHT, Ink.GOLD, 0.97)
	if dialog != "rewind" or scene.game.history.size() <= 4:
		Ink.scroll(c, r.position + Vector2(14, 14), 118.0, 0, Color(Ink.GOLD, 0.55))
		Ink.scroll(c, Vector2(r.end.x - 14.0, r.position.y + 14.0), 118.0, 1, Color(Ink.GOLD, 0.55))
	var title: Rect2 = Rect2(r.position.x + 130.0, r.position.y + 22.0, r.size.x - 260.0, 66.0)
	var line: Rect2 = Rect2(r.position.x + 150.0, r.position.y + 100.0, r.size.x - 300.0, 44.0)
	match dialog:
		"rewind":
			Ink.say(c, Ink.serif, title, "時を戻す", 48, Ink.GOLD_HI, 0.5, 6)
			Ink.say(c, Ink.bold, line, "戻したい行動を選んでください　残り %d 回" % scene.game.rewinds, 30, Ink.MUTED, 0.5)
		"end":
			var idle: int = scene.game.state.living("player").filter(func(u: Unit) -> bool: return scene.game.state.ready(u)).size()
			Ink.say(c, Ink.serif, title, "ターン終了", 48, Ink.GOLD_HI, 0.5, 6)
			Ink.say(c, Ink.bold, Rect2(line.position + Vector2(0, 38), line.size + Vector2(0, 20)), "まだ動ける仲間が %d 人います" % idle if idle > 0 else "全員が行動を終えました", 34, Ink.PALE, 0.5)
		"result":
			var won: bool = scene.game.state.result == "victory"
			Ink.say(c, Ink.serif, title, "勝利" if won else "敗北", 60, Ink.GOLD_HI if won else Ink.FOE, 0.5, 6)
			Ink.say(c, Ink.bold, Rect2(line.position + Vector2(0, 38), line.size + Vector2(0, 20)), "第%dターン" % scene.game.state.turn, 34, Ink.PALE, 0.5)


func _paint_row(b: Tap, r: Rect2, a: float, n: int) -> void:
	if n >= scene.game.history.size():
		return
	var h: Dictionary = scene.game.history[n]
	var ours: bool = h["phase"] == "player"
	Ink.gem(b, r.position + Vector2(44.0, r.size.y * 0.5), 25.0, Color(Ink.ALLY_FILL if ours else Ink.FOE_FILL, a))
	Ink.say(b, Ink.serif, Rect2(r.position.x + 24.0, r.position.y, 40.0, r.size.y), str(h["turn"]), 32, Color(Ink.PALE, a), 0.5)
	var who: String = scene.game.state.units[h["unit"]].title if h["unit"] != "" else ("自軍" if ours else "敵軍")
	Ink.say(b, Ink.serif, Rect2(r.position.x + 92.0, r.position.y, 250.0, r.size.y), who, 36, Color(Ink.PALE, a))
	Ink.say(b, Ink.bold, Rect2(r.position.x + 352.0, r.position.y, 190.0, r.size.y), KIND.get(h["kind"], h["kind"]), 32, Color(Ink.GOLD_HI, a))
	if h["other"] != "":
		Ink.say(b, Ink.serif, Rect2(r.position.x + 548.0, r.position.y, r.size.x - 570.0, r.size.y), "→ " + scene.game.state.units[h["other"]].title, 34, Color(Ink.PALE, a))
