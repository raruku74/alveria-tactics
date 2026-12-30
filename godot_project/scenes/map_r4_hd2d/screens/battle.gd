extends Control
## The defence of the irrigation village (MAP_R4), with the plates and the feel of ch01_playable_hd2d: the field owns the
## screen, plates appear only when they have something to say. The field scene keeps the rules, the camera and the staging; this one owns every pointer and
## every plate, the order of action along the upper edge, the turn back in time, the supplies, victory and defeat.

const Ink := preload("res://scenes/map_r4_hd2d/kit/ink.gd")
const Sound := preload("res://scenes/map_r4_hd2d/kit/sound.gd")
const AI := preload("res://scripts/core/enemy_ai.gd")
const Tap := preload("res://scenes/map_r4_hd2d/kit/tap.gd")
const Safe := preload("res://scenes/map_r4_hd2d/kit/safe.gd")
const Cast := preload("res://scenes/map_r4_hd2d/kit/cast.gd")
const Feet := preload("res://scenes/map_r4_hd2d/screens/battle_feet.gd")
const Forecast := preload("res://scenes/map_r4_hd2d/screens/battle_forecast.gd")
const Past := preload("res://scenes/map_r4_hd2d/screens/battle_past.gd")
const Options := preload("res://scenes/map_r4_hd2d/kit/options.gd")
const Dossier := preload("res://scenes/map_r4_hd2d/screens/unit_sheet.gd")
const Exchange := preload("res://scenes/map_r4_hd2d/screens/battle_exchange.gd")
const Band := preload("res://scenes/map_r4_hd2d/screens/battle_band.gd")
const Bank := preload("res://scenes/map_r4_hd2d/field/play/bank.gd")
const Battle := preload("res://scripts/core/battle.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Actions := preload("res://scripts/core/battle_actions.gd")
const FIELD: String = "res://scenes/map_r4_hd2d/field/field.tscn"
const Field := preload("res://scenes/map_r4_hd2d/field/field.gd")
const Omens := preload("res://scenes/map_r4_hd2d/screens/battle_omens.gd")
const PARTY: Dictionary = Field.PARTY
const LOOKS_LEFT: Array = ["elias", "bern", "alma", "miriam", "rocco", "sakunosuke", "finn"]          ## which way the official picture is turned
const HEADS: Dictionary = {"elias": Vector2(0.44, 0.20), "celia": Vector2(0.50, 0.19), "bern": Vector2(0.50, 0.20), "lutz": Vector2(0.45, 0.19), "alma": Vector2(0.42, 0.18), "therese": Vector2(0.42, 0.17), "miriam": Vector2(0.41, 0.18), "rocco": Vector2(0.45, 0.16), "sakunosuke": Vector2(0.43, 0.15), "finn": Vector2(0.46, 0.17)}      ## where the face is in the official picture
const NONE: Vector2i = Vector2i(-1, -1)
const DRAG: float = 26.0
const PAUSE: float = 0.7                ## a breath between the last order and the turn that ends by itself

const GOAL: String = "8ターン終了まで2拠点を防衛"

## What the terrains of this map are called; the rules only know their keys.
const TERRAINS: Dictionary = {"sandstone_lane": "砂岩の路地", "flat_roof_house": "平屋根の民家", "cropland": "耕地", "ford": "浅瀬", "irrigation_canal": "灌漑水路", "sluice_channel": "分水水路", "dry_riverbed": "乾いた河床", "footbridge": "小橋", "divider": "分水施設", "downstream_depot": "下流倉庫", "sluice_lever": "分水レバー"}

## Positions the camera crew sets up: [name, {unit: tile}, who acts, whom]
const CASES: Array = [
	["近接攻撃", {"hero": Vector2i(9, 7), "west": Vector2i(8, 6)}, "hero", "west"],
	["間接攻撃", {"wbow": Vector2i(5, 8), "nw": Vector2i(4, 6)}, "wbow", "nw"],
	["仲間を回復", {"hero": Vector2i(7, 7)}, "wheal", "hero"],
]

var scene: Node3D
var slot: String = ""                  ## another place for the suspended battle (checks)
var feet: Feet = Feet.new()
var forecast: Forecast = Forecast.new()
var band: Band = Band.new()
var past: Past = Past.new()             ## lies in the dialog while time is being turned back
var dossier: Dossier = Dossier.new()    ## everything about one fighter
var exchange: Exchange = Exchange.new() ## belongings between two companions, or with the convoy
var detail: Tap                        ## the whole status strip, with a plain key at its end
var danger: Tap
var rewind: Tap
var finish: Tap
var cancel: Tap
var trade: Tap                         ## belongings, with a companion next to the square
var supply: Tap                        ## the convoy, next to the protagonist
var tools: Tap                         ## what the chosen one carries and could use now
var view_key: Tap                      ## from above, as usual, from below
var cut_key: Tap                       ## windows in walls and crowns round whoever stands behind them (H)
var divert: Tap                        ## 分水: walk to the lever and turn the water
var signs: Omens = Omens.new()         ## the words to the marks on the board
var resume_key: Tap                    ## the enemy phase waits after a resume or a turn back in time
var order_key: Tap                     ## the order of action; a tap goes on to the next one who can act
var dialog: String = ""                ## "", rewind, end, trade, supply, item, unit, result
var choice: int = -1
var active: bool = false
var _faces: Dictionary = {}
var _plates: Control = Control.new()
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
var _order_k: float = 1.0              ## the timeline steps aside for a duel or a title at the same place
var _duel: Array = []
var _aim: String = ""
var _banner: Dictionary = {}
var _queue: Array = []                 ## the order of action: [unit, state] with state now, next, wait, done
var _queue_key: String = ""
var _result_t: float = 0.0
var _armed: bool = false               ## an order of ours was the last thing that happened
var _still_t: float = 0.0              ## how long everybody has been done with nothing else going on
var _heard_tile: Vector2i = NONE


## Loads the battlefield. `host` receives the 3D scene.
func dock(host: Node) -> void:
	scene = (load(FIELD) as PackedScene).instantiate()
	if slot != "":
		scene.suspend_path = slot
	scene.turned.connect(_on_turned)
	scene.play_opening = false             # nothing plays while the field is only being built
	host.add_child(scene)
	scene.play_opening = true
	scene.director.banner.connect(func(text: String, family: String, foe: bool) -> void: _banner = {"text": text, "family": family, "foe": foe, "t": 0.0})
	scene.hud.visible = false
	scene.marks.actors = {}                  # its life bars step aside; the numbers that leap out of a hit stay
	feet.scene = scene
	signs.scene = scene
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
	for c: Control in [signs, feet, _plates, forecast, band]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_plates.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plates.name = "Plates"
	_plates.draw.connect(_paint)
	add_child(feet)
	add_child(signs)
	add_child(_plates)
	detail = Tap.make(Tap.Look.BARE)
	detail.name = "Detail"
	detail.voice = "ui_menu_open"
	detail.painter = _paint_detail
	detail.pressed.connect(func() -> void: order("inspect"))
	add_child(detail)
	danger = _key("危険範囲", "danger", "danger")
	rewind = _key("時戻し", "hourglass", "rewind")
	rewind.pips_max = 3
	rewind.pips = 3
	rewind.tone = Ink.ALLY
	finish = _key("終了", "moon", "finish")
	cancel = _key("戻る", "back", "back")
	supply = _key("輸送隊", "bag", "supply")
	trade = _key("交換", "swap", "trade")
	tools = _key("道具", "flask", "item")
	tools.tone = Ink.GOOD
	divert = _key("分水", "lever", "divert")
	divert.tone = Color("5cc4ff")
	divert.voice = "ui_menu_open"
	view_key = _key("通常", "eye", "view")
	cut_key = _key("断面", "window", "cut")
	cut_key.tone = Ink.ALLY
	danger.voice = "ui_danger_toggle"
	rewind.voice = "ui_menu_open"
	finish.voice = "ui_menu_open"
	supply.voice = "ui_menu_open"
	trade.voice = "ui_menu_open"
	tools.voice = "ui_menu_open"
	resume_key = Tap.make(Tap.Look.GOLD, "敵の番を再開", "next", 38)
	resume_key.pressed.connect(func() -> void: order("resume"))
	add_child(resume_key)
	order_key = Tap.make(Tap.Look.BARE)
	order_key.name = "Order"
	order_key.painter = _paint_order
	order_key.pressed.connect(func() -> void: order("next_unit"))
	add_child(order_key)
	add_child(forecast)
	forecast.command.connect(order)
	add_child(band)
	_shield.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shield.name = "Dialog"
	_shield.visible = false
	_shield.draw.connect(_paint_dialog)
	_shield.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_shield)
	past.ui = self
	past.name = "Past"
	past.visible = false
	past.chosen.connect(_moment)
	_shield.add_child(past)
	dossier.ui = self
	dossier.set_anchors_preset(Control.PRESET_FULL_RECT)
	dossier.closed.connect(_close_dialog)
	add_child(dossier)
	exchange.ui = self
	exchange.set_anchors_preset(Control.PRESET_FULL_RECT)
	exchange.closed.connect(func() -> void:
		_close_dialog()
		scene._attend())
	exchange.dealt.connect(_dealt)
	add_child(exchange)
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
	view_key.place(Rect2(s.end.x - w, s.position.y + 132.0, w, 118.0))
	cut_key.place(Rect2(s.end.x - w, s.position.y + 258.0, w, 118.0))
	_seat_orders()
	resume_key.place(Rect2(size.x * 0.5 - 210.0, s.end.y - 132.0, 420.0, 124.0))
	var from: float = corner_width(false) - 20.0
	order_key.place(Rect2(from, s.position.y, size.x - corner_width(true) + 20.0 - from, 116.0))
	order_key.queue_redraw()
	detail.place(strip_rect())
	_sig = ""


## What the chosen one can do here stands above the lasting keys, clear of the strip, side by side from the right.
func _seat_orders() -> void:
	var s: Rect2 = Safe.rect(self)
	var x: float = s.end.x - 136.0
	for b: Tap in [cancel, divert, tools, supply, trade]:
		b.place(Rect2(x, s.end.y - 272.0, 136.0, 124.0))
		if b.visible or b == cancel:
			x -= 146.0


## The plates in the upper corners; the right one leaves room for the settings key.
func corner_width(right: bool) -> float:
	return 430.0 + Safe.rect(self).position.x + (Safe.GEAR if right else 0.0)


func strip_rect() -> Rect2:
	var s: Rect2 = Safe.rect(self)
	return Rect2(s.position.x, s.end.y - 142.0, danger.position.x - 18.0 - s.position.x, 142.0)


# --- Coming and going ---------------------------------------------------------------------------------------

func open() -> void:
	active = true
	visible = true
	_wake(true)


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


## Is there a battle in the slot that wants to be finished?
func resumable() -> bool:
	return scene.game.state.result == "" and (not scene.game.history.is_empty() or scene.game.state.turn > 1)


## Camera crew: puts people where the picture needs them. Never touches the player's slot.
func show_case(i: int) -> void:
	var c: Array = CASES[i]
	scene.play_opening = false
	_restart()
	for id: String in c[1]:
		var u: Unit = scene.game.state.units[id]
		u.pos = c[1][id]
	if i == 2:
		scene.game.state.units["hero"].hp = 11
	for id: String in scene.actors:
		if scene.game.state.units.has(id):
			scene.actors[id].sync(scene.game.state.units[id].snapshot(), scene.ground, str(scene.game.state.units[id].weapon().get("family", "")))
	scene.stage.eye.look(scene.ground.stand(scene.game.state.units[c[2]].pos), 40.0, true)
	scene._refresh()
	pick(scene.game.state.units[c[2]].pos)
	pick(scene.game.state.units[c[3]].pos)


func _restart() -> void:
	_close_dialog()
	_disarm()
	scene._start(false)
	scene.hud._phase = {}
	_phase_seen = {}
	band.t = 99.0
	_zone_key = ""
	_sig = ""


## The battle from its first turn.
func begin() -> void:
	_restart()
	scene.director.cancel(scene.game.state.snapshot())
	_tune()
	if not scene.opening:
		band.play(true, scene.game.state.turn)


## The slot is emptied: nothing waits any more.
func forget() -> void:
	scene.play_opening = false
	_restart()
	scene.play_opening = true


## Back into the battle that was left: exactly as it stood, with a word about it.
func carry_on() -> void:
	_close_dialog()
	scene.hud._phase = {}
	_phase_seen = {}
	_tune()
	var past_: Array = scene.game.history
	if not past_.is_empty() and past_[-1]["unit"] != "":      # left between a deal and the order after it
		var who: Unit = scene.game.state.units[past_[-1]["unit"]]
		if who.move_locked and scene.game.state.ready(who):
			_stand(who)
			scene._attend()
	band.play(scene.game.state.phase == "player", scene.game.state.turn)


## The captains of the last wave bring their own music; a turn back before they come brings the first one back.
func boss_met() -> bool:
	return scene.CAPTAINS.keys().any(func(id: String) -> bool: return scene.game.state.units.has(id))


func _tune() -> void:
	if active and scene.game.state.result == "":
		Sound.bgm("bgm_boss" if boss_met() else "bgm_battle_tense")


# --- Orders -------------------------------------------------------------------------------------------------

func terrain_name(key_: String) -> String:
	return TERRAINS.get(key_, scene.game.data.rules.terrain_titles.get(key_, key_))


func busy() -> bool:
	return scene.director.busy() or scene.opening or band.running() or (scene.game.state.phase != "player" and not scene.hud.paused)


func pick(t: Vector2i) -> void:
	if dialog == "":
		scene.pick_tile(t)


func order(key: String) -> void:
	if scene == null or not active:
		return
	var sel: RefCounted = scene.selection
	if key in ["dialog_close", "stay"]:
		_close_dialog()
		return
	if dialog != "":
		_dialog_order(key)
		return
	if busy() or scene.game.state.result != "":
		return
	if scene.hud.paused and not key in ["rewind", "resume", "danger", "view", "cut"]:
		return
	scene.hud.notice = ""
	match key:
		"view":
			scene.next_view()
		"cut":
			scene.toggle_cuts()
		"resume":
			scene.hud.paused = false
			scene._timer = scene.enemy_delay
			band.play(false, scene.game.state.turn)
		"supply":
			if can_supply():
				_open_exchange("supply")
			return
		"trade":
			if can_trade():
				_open_exchange("trade")
			return
		"divert":
			if scene.can_divert():
				_open_dialog("divert")
			return
		"item":
			if not usable().is_empty():
				_open_dialog("item")
			return
		"inspect":
			var who: Unit = inspected()
			if who != null:
				_close_dialog()
				dialog = "unit"
				dossier.show_unit(who)
			return
		"confirm":
			if not sel.pending.is_empty():
				sel.confirm()
		"back":
			sel.back()
		"danger":
			sel.toggle_danger()
		"rewind":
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


## Whom the sheet would show: the opponent of a forecast, else whoever the strip speaks of.
func inspected() -> Unit:
	var plan: Dictionary = scene.selection.pending
	return scene.game.state.units[plan["other"]] if plan.has("other") else _strip_unit


## Where the chosen one is about to stand; the rules are asked about this square.
func place() -> Vector2i:
	var sel: RefCounted = scene.selection
	return sel.destination if sel.destination != NONE else sel.unit.pos


func can_supply() -> bool:
	var sel: RefCounted = scene.selection
	return sel.actionable() and not sel.pending.has("other") and scene.game.can_supply(sel.unit.id, place())


func can_trade() -> bool:
	var sel: RefCounted = scene.selection
	return sel.actionable() and not sel.pending.has("other") and not scene.game.trade_partners(sel.unit.id, place()).is_empty()


## Something has changed hands: the rules have settled the walk, so every plan made before it is void. The chosen one
## stands on the new square with everything but walking still open.
func _dealt() -> void:
	_stand(scene.selection.unit)
	_sig = ""


func _stand(who: Unit) -> void:
	scene.selection.inspect(who.pos)
	scene.selection.pick(who.pos)                # proposes to wait there
	scene._refresh()


## The plans of every tool that would do something for the chosen one where they are about to stand.
func usable() -> Array:
	var sel: RefCounted = scene.selection
	var out: Array = []
	if not sel.actionable() or sel.pending.has("other"):
		return out
	var to: Vector2i = place()
	for i: int in range(sel.unit.inventory.size()):
		if scene.game.data.items.has(sel.unit.inventory[i].id):
			var plan: Dictionary = scene.game.preview(sel.unit.id, to, to, i)
			if plan.get("kind", "") == "item":
				out.append(plan)
	return out


## Tools in the bag of the chosen one, whether they would help now or not.
func carried() -> Array:
	var u: Unit = scene.selection.unit
	return range(u.inventory.size()).filter(func(i: int) -> bool: return scene.game.data.items.has(u.inventory[i].id)) if u != null else []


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
	if what != "result":                         # victory and defeat want an answer
		_dialog_key(Tap.closer(), "dialog_close", Tap.corner(box))
	match what:
		"rewind":
			past.visible = true
			past.position = box.position + Vector2(36.0, 156.0)
			past.size = Vector2(box.size.x - 72.0, Past.ROW * 6.0)
			past.show_past(scene.game.history)
			var turn_: Tap = _dialog_key(Tap.make(Tap.Look.GOLD, "ここまで戻す", "hourglass", 40), "accept", Rect2(box.get_center().x - 320.0, y, 640.0, 112.0))
			turn_.voice = "-"
			turn_.enable(false)
		"item":
			var bag: Array = carried()
			var plans: Array = usable()
			for i: int in range(bag.size()):
				var row: Tap = _dialog_key(Tap.make(Tap.Look.PLAIN), "row/%d" % bag[i], Rect2(box.position.x + 40.0, box.position.y + 156.0 + 122.0 * float(i), box.size.x - 80.0, 114.0))
				var fit: Array = plans.filter(func(p: Dictionary) -> bool: return p["slot"] == bag[i])
				row.painter = _paint_tool.bind(bag[i], fit[0] if not fit.is_empty() else {})
				row.voice = "ui_cursor_move"
				row.enable(not fit.is_empty())
			var use_: Tap = _dialog_key(Tap.make(Tap.Look.GOLD, "使う", "check", 38), "accept", Rect2(box.get_center().x - 260.0, y, 520.0, 112.0))
			use_.enable(false)
			if plans.size() == 1:                # nothing to choose between
				_dialog_order("row/%d" % plans[0]["slot"])
		"divert":
			_dialog_key(Tap.make(Tap.Look.PLAIN, "やめる", "back", 34), "stay", Rect2(box.position.x + 40.0, y, 300.0, 112.0))
			_dialog_key(Tap.make(Tap.Look.GOLD, "水を切り替える", "lever", 38), "accept", Rect2(box.position.x + 360.0, y, box.size.x - 400.0, 112.0))
		"end":
			_dialog_key(Tap.make(Tap.Look.PLAIN, "まだ続ける", "back", 34), "stay", Rect2(box.position.x + 40.0, y, 300.0, 112.0))
			_dialog_key(Tap.make(Tap.Look.GOLD, "ターンを終える", "moon", 38), "accept", Rect2(box.position.x + 360.0, y, box.size.x - 400.0, 112.0))
		"result":
			var at: Rect2 = Safe.rect(self)
			if scene.game.state.result == "victory":
				_dialog_key(Tap.make(Tap.Look.GOLD, "もう一度挑む", "restart", 36), "retry", Rect2(at.end.x - 520.0, at.end.y - 144.0, 330.0, 120.0))
			else:
				var x: float = size.x * 0.5 - 370.0
				var back_: Tap = _dialog_key(Tap.make(Tap.Look.GOLD, "時を戻す", "hourglass", 38), "undo", Rect2(x, at.end.y - 220.0, 360.0, 124.0))
				back_.set_words("時を戻す", "残り %d 回" % scene.game.rewinds)
				back_.enable(scene.game.rewinds > 0)
				_dialog_key(Tap.make(Tap.Look.PLAIN, "はじめから", "restart", 34), "retry", Rect2(x + 380.0, at.end.y - 220.0, 360.0, 124.0))
	_shield.queue_redraw()


func _open_exchange(what: String) -> void:
	_close_dialog()
	dialog = what
	exchange.open(what, scene.selection.unit, place())


func _dialog_key(b: Tap, key: String, r: Rect2) -> Tap:
	_shield.add_child(b)
	b.name = "Key_" + key.replace("/", "_")
	b.place(r)
	b.pressed.connect(func() -> void: order(key))
	_dialog_taps.append(b)
	return b


func dialog_box() -> Rect2:
	if dialog == "rewind":
		return Rect2((size - Vector2(1320.0, 1000.0)) * 0.5, Vector2(1320.0, 1000.0))
	if dialog == "item":
		var high: float = 306.0 + 122.0 * float(maxi(1, carried().size()))
		return Rect2((size - Vector2(1040.0, high)) * 0.5 + Vector2(0.0, 26.0), Vector2(1040.0, high))
	var s: Vector2 = Vector2(860.0, 420.0) if dialog != "divert" else Vector2(1060.0, 620.0)
	return Rect2((size - s) * 0.5 + Vector2(0.0, 26.0), s)


func _close_dialog() -> void:
	dialog = ""
	past.visible = false
	dossier.hide_unit()
	exchange.put_away()
	_shield.visible = false
	for b: Tap in _dialog_taps:
		b.queue_free()
	_dialog_taps.clear()
	_sig = ""


func _dialog_order(key: String) -> void:
	if key.begins_with("row/") and dialog == "rewind":
		past.choose(int(key.get_slice("/", 1)))
	elif key.begins_with("row/"):
		choice = int(key.get_slice("/", 1))
		for b: Tap in _dialog_taps:
			b.set_lit(b.name == "Key_row_%d" % choice)
			if b.name == "Key_accept":
				b.enable(true)
	elif key == "undo":
		_open_dialog("rewind")
	elif key == "retry":
		_close_dialog()
		begin()
	elif key == "accept" or key == "confirm":
		match dialog:
			"rewind":
				if choice >= 0 and scene.game.rewinds > 0:
					var n: int = choice
					_close_dialog()
					if scene.game.rewind(n):
						scene.selection.reset()
						scene.hud.paused = scene.game.state.phase == "enemy"
						scene.hud.notice = "時を戻しました"
						_result_t = 0.0
						Sound.se("ui_time_rewind")
						_tune()
						scene._phase = scene.game.state.phase
						scene._phase_turn = scene.game.state.turn
						scene._rewound()
						scene._refresh()
			"end":
				_close_dialog()
				_end_turn()
			"divert":
				var who: String = scene.selection.unit.id if scene.selection.unit != null else ""
				_close_dialog()
				if who != "" and scene.game.divert(who):
					scene.selection.reset()
				scene._refresh()
			"item":
				var chosen: Array = usable().filter(func(p: Dictionary) -> bool: return p["slot"] == choice)
				if chosen.is_empty():
					return
				_close_dialog()
				if scene.game.act(chosen[0]["unit"], chosen[0]["to"], chosen[0]["to"], chosen[0]["slot"]):
					scene.selection.reset()
				scene._refresh()
	elif key == "back" and dialog != "result":
		_close_dialog()


## A tap in the scroll names a moment; only the golden key below goes there.
func _moment(n: int) -> void:
	choice = n
	for b: Tap in _dialog_taps:
		if b.name == "Key_accept":
			b.enable(scene.game.rewinds > 0)
	_shield.queue_redraw()


## One line of the scroll, as somebody would tell it.
func told(h: Dictionary) -> String:
	if h["unit"] == "":
		return "敵軍ターン開始前" if h["phase"] == "player" else "自軍ターン開始前"
	var other: String = scene.game.state.units[h["other"]].title if h["other"] != "" else ""
	var deed: String = ""
	match h["kind"]:
		"attack": deed = other + "へ攻撃"
		"heal": deed = other + "を回復"
		"status": deed = other + "を妨害"
		"wait", "move": deed = "待機"
		"item": deed = str(scene.game.data.items.get(h.get("item", ""), {}).get("name", "道具")) + "を使用"
		"supply": deed = "輸送隊を使用"
		"trade": deed = "装備を持ち替え" if h["other"] == h["unit"] else other + "と交換"
		"repair": deed = "武器を修理"
		"divert": deed = "分水レバーを操作"
		_: deed = "行動"
	return "%s：%s" % [scene.game.state.units[h["unit"]].title, deed]


# --- The turn that ends by itself -----------------------------------------------------------------------------

func _on_turned(events: Array) -> void:
	_still_t = 0.0
	_armed = not events.is_empty() and scene.game.state.phase == "player" and not scene.game.history.is_empty() and scene.game.history[-1]["phase"] == "player"


func _disarm() -> void:
	_armed = false
	_still_t = 0.0


func all_done() -> bool:
	return scene.game.state.phase == "player" and scene.game.state.result == "" and scene.game.state.remaining() == 0


## Only right after an order of ours, never after a turn back or a resume, never while something is open, chosen or held.
func _watch_end(delta: float) -> void:
	if not Options.auto_end or not _armed or not all_done() or dialog != "" or busy() or scene.hud.paused or scene.selection.unit != null or not _down.is_empty():
		_still_t = 0.0
		return
	_still_t += minf(delta, 0.1)
	if _still_t >= PAUSE:
		_end_turn()


func _end_turn() -> void:
	_disarm()
	scene.hud.mode = "end"
	scene._accept()
	_sig = ""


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


## The strip of a figure that is only pointed at never takes a tap away from the board.
func covered(p: Vector2) -> bool:
	return order_key.get_rect().has_point(p) and order_key.visible or forecast.covers(p) or (_strip_unit != null and scene.selection.unit != null and strip_rect().has_point(p))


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
		if scene.game.state.result == "" and not band.running() and not scene.hud.paused:
			var sel: RefCounted = scene.selection
			var was: Array = [sel.unit, sel.destination, sel.pending.get("target", NONE), scene.game.history.size()]
			var free: bool = not busy()
			scene._on_tap(pos)
			_sig = ""
			if free and scene.game.history.size() == was[3]:
				if sel.hint != "":
					Sound.se("ui_error")
				elif sel.unit == null and was[0] != null:
					Sound.se("ui_cancel")
				elif sel.unit != null and [sel.unit, sel.destination, sel.pending.get("target", NONE)] != was.slice(0, 3):
					Sound.se("ui_confirm")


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
	if dossier.visible:
		return dossier.key(e)
	if exchange.visible:
		return exchange.key(e)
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
		KEY_I:
			if dialog == "":
				order("inspect")
		KEY_X:                                   # with a forecast open it changes the weapon
			if dialog == "":
				order("inspect" if forecast.model.is_empty() else "weapon_next")
		KEY_C:
			order("danger")
		KEY_R:
			order("rewind")
		KEY_T:
			order("finish")
		KEY_U:
			order("item")
		KEY_G:
			order("trade")
		KEY_V:
			order("supply")
		KEY_F:
			order("view")
		KEY_H:
			order("cut")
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
	signs.veil = scene.marks.veil if scene.game.state.result == "" else 1.0
	signs.visible = dialog == "" or dialog == "divert"
	_watch_end(delta)
	_watch_phase()
	if not _banner.is_empty():
		_banner["t"] += minf(delta / maxf(Engine.time_scale, 0.03), 0.05)
		if float(_banner["t"]) > 1.9:
			_banner = {}
	if scene.hud.hover_tile != _heard_tile:
		_heard_tile = scene.hud.hover_tile
		if _heard_tile != NONE and not busy() and dialog == "":
			Sound.se("ui_cursor_move")
	var sel: RefCounted = scene.selection
	var plan: Dictionary = sel.pending
	var sig: String = "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [sel.unit.id if sel.unit != null else "", plan.get("kind", ""), plan.get("to", ""), plan.get("target", ""), sel.slot, sel.art, scene.hud.hover_tile, scene.game.history.size(), scene.game.rewinds, sel.show_danger, busy(), scene.game.state.turn, dialog, scene.hud.paused, Cast.thumbs.size(), detail.is_hovered()]
	if sig != _sig:
		_sig = sig
		_refresh()
	var strip: bool = _strip_unit != null and forecast.model.is_empty() and not busy()
	var shown: float = move_toward(_strip_k, 1.0 if strip else 0.0, delta * 7.0)
	if shown != _strip_k:
		_strip_k = shown
		detail.queue_redraw()
	var duel: bool = scene.hud._duel_on and scene.hud.duel_b != null
	if duel:
		_duel = [scene.hud.duel_a, scene.hud.duel_b]
	_duel_k = move_toward(_duel_k, 1.0 if duel else 0.0, delta * 6.0)
	var aside: float = move_toward(_order_k, 0.0 if duel or not _banner.is_empty() else 1.0, delta * 9.0)
	if aside != _order_k:
		_order_k = aside
		order_key.queue_redraw()
	_plates.queue_redraw()
	if _shield.visible:
		_shield.queue_redraw()
	if scene.game.state.result != "" and not scene.director.busy():
		if dialog == "":
			if _result_t <= 0.0:
				Sound.bgm("bgm_victory" if scene.game.state.result == "victory" else "bgm_gameover", 0.3)
			_open_dialog("result")
		_result_t += minf(delta, 0.05)
		if dialog == "result":
			for b: Tap in _dialog_taps:
				b.modulate.a = smoothstep(0.9, 1.5, _result_t)
	else:
		_result_t = 0.0


func _watch_phase() -> void:
	var p: Dictionary = scene.hud._phase
	if p.is_empty() or is_same(p, _phase_seen):
		return
	_phase_seen = p
	_tune()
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
	for b: Tap in [danger, rewind, finish, view_key, cut_key]:
		b.visible = not fight and not quiet and (not scene.hud.paused or b != finish)
	view_key.set_words(scene.view_name())
	view_key.queue_redraw()
	cut_key.set_lit(scene.stage.cuts.auto)
	cut_key.queue_redraw()
	resume_key.visible = scene.hud.paused and not quiet
	supply.visible = not fight and not quiet and can_supply()
	trade.visible = not fight and not quiet and can_trade()
	divert.visible = not fight and not quiet and scene.can_divert()
	tools.visible = not fight and not quiet and not usable().is_empty()
	_seat_orders()
	_line_up()
	_tune()
	order_key.visible = not scene.opening and scene.game.state.result == ""
	order_key.queue_redraw()
	cancel.visible = not fight and not quiet and sel.unit != null
	danger.set_lit(sel.show_danger)
	rewind.pips = scene.game.rewinds
	rewind.enable(not scene.game.history.is_empty() and scene.game.rewinds > 0)
	finish.look = Tap.Look.GOLD if waiting or all_done() else Tap.Look.PLAIN
	finish.set_words("待機" if waiting else "終了")
	finish.symbol = "check" if waiting else "moon"
	rewind.queue_redraw()
	finish.queue_redraw()
	# who stands under the pointer, or whoever is chosen
	var tile: Vector2i = scene.hud.hover_tile
	var under: Unit = scene.game.state.unit_at(tile) if tile != NONE else null
	var kept: Unit = _strip_unit if detail.visible and detail.is_hovered() and _strip_unit != null and _strip_unit.alive() else null
	var below: bool = strip_rect().has_point(scene._hover_pos)                               # a figure down there would vanish under its own strip
	_strip_unit = sel.unit if sel.unit != null else (under if under != null and not below else kept)      # the pointer may go from a figure to its strip
	detail.visible = _strip_unit != null and not fight and not quiet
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


## Who acts when: the rest of this phase, then the other side, then our next turn. While the enemy moves, the rules
## engine names the one who goes next; before that nobody can know, so they stand in the order of the roster.
func _line_up() -> void:
	var st: RefCounted = scene.game.state
	var stamp: String = "%d/%s/%d/%d" % [st.turn, st.phase, scene.game.history.size(), scene.game.rewinds]
	if stamp == _queue_key:
		return
	_queue_key = stamp
	_queue = []
	var ours: Array = st.living("player")
	var foes: Array = st.living("enemy")
	if st.phase == "player":
		for u: Unit in ours:
			if st.ready(u):
				_queue.append([u, "now"])
		for u: Unit in foes:
			_queue.append([u, "wait"])
		for u: Unit in ours:
			if not st.ready(u):
				_queue.append([u, "done"])
		return
	var next: String = "" if st.result != "" else str(AI.choose(st).get("unit", ""))
	for u: Unit in foes:
		if u.id == next:
			_queue.append([u, "now"])
	for u: Unit in foes:
		if u.id != next and st.ready(u) and u.active:
			_queue.append([u, "wait"])
	for u: Unit in ours:
		_queue.append([u, "wait"])
	for u: Unit in foes:
		if u.id != next and not (st.ready(u) and u.active):
			_queue.append([u, "done"])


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
	if scene == null or scene.game == null or (scene.game.state.result != "" and not scene.director.busy()):
		return
	var c: Control = _plates
	var s: Rect2 = Safe.rect(self)
	var sel: RefCounted = scene.selection
	var fight: bool = not forecast.model.is_empty()
	if not scene.opening and (not scene.director.busy() or _duel_k <= 0.0):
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
	var word: String = scene.hud.notice if scene.hud.notice != "" else sel.hint
	if word == "" and sel.actionable() and sel.unit.move_locked:
		word = "移動は確定済み　この場から行動できます"
	if _still_t > 0.0:
		word = "全員行動済み　敵の番へ進みます"
	if word != "" and not fight and not busy():
		var wide: float = Ink.wide(Ink.bold, word, 32) + 160.0
		Ink.band(c, Rect2(size.x * 0.5 - wide * 0.5, s.position.y + 134.0, wide, 58.0), [[0.0, Color(Ink.NIGHT, 0.0)], [0.2, Color(Ink.NIGHT, 0.86)], [0.8, Color(Ink.NIGHT, 0.86)], [1.0, Color(Ink.NIGHT, 0.0)]])
		Ink.say(c, Ink.bold, Rect2(size.x * 0.5 - wide * 0.5, s.position.y + 134.0, wide, 58.0), word, 32, Ink.PALE, 0.5, 6)
	if not _banner.is_empty():
		_paint_banner(c, s)
	if scene.opening:
		_paint_opening(c)


## Terrain in the upper corners: name over effects, fading into the field.
func _ground(c: Control, s: Rect2, t: Vector2i, right: bool) -> void:
	var tile: Dictionary = scene.game.state.grid.tile(t)
	var name_: String = terrain_name(tile.terrain)
	var w: float = corner_width(right)
	var r: Rect2 = Rect2(0.0 if not right else size.x - w, s.position.y, w, 118.0)
	var on: Color = Color(Ink.NIGHT, 0.90)
	var no: Color = Color(Ink.NIGHT, 0.0)
	Ink.band(c, r, [[0.0, on], [0.62, on], [1.0, no]] if not right else [[0.0, no], [0.38, on], [1.0, on]])
	var gold: Color = Ink.GOLD
	Ink.band(c, Rect2(r.position.x, r.position.y + 62.0, w, 2.5), [[0.0, gold], [0.6, gold], [1.0, Color(gold, 0.0)]] if not right else [[0.0, Color(gold, 0.0)], [0.4, gold], [1.0, gold]])
	var x: float = s.position.x + 8.0 if not right else r.position.x + 40.0
	var room: float = w - s.position.x - 48.0 - (Safe.GEAR if right else 0.0)
	Ink.say(c, Ink.serif, Rect2(x, r.position.y + 4.0, room, 56.0), name_, 40, Ink.PALE, 0.0 if not right else 1.0, 6)
	var bits: Array = []
	if int(tile.avoid_bonus) != 0:
		bits.append(["回避 %+d" % int(tile.avoid_bonus), Ink.ALLY if int(tile.avoid_bonus) > 0 else Ink.FOE])
	if int(tile.def_bonus) != 0:
		bits.append(["守備 %+d" % int(tile.def_bonus), Ink.ALLY if int(tile.def_bonus) > 0 else Ink.FOE])
	if int(tile.move_cost) > 1:
		bits.append(["移動 %d" % int(tile.move_cost), Ink.FOE])
	if int(tile.move_cost) > 90:
		bits = [["徒歩・騎馬は進入不可", Ink.FOE]]
	if tile.terrain in ["divider", "downstream_depot"]:
		bits.append(["防衛拠点", Ink.GOLD_HI])
	elif tile.terrain == "sluice_lever":
		bits.append(["操作済み" if scene.game.state.diverted else "ここで分水", Color("5cc4ff")])
	if bits.is_empty():
		bits.append(["平地", Ink.MUTED])
	var whole: float = -18.0
	for b: Array in bits:
		whole += Ink.wide(Ink.bold, b[0], 28) + 18.0
	var q: float = x if not right else x + room - whole
	for b: Array in bits:
		var wb: float = Ink.wide(Ink.bold, b[0], 28)
		Ink.say(c, Ink.bold, Rect2(q, r.position.y + 70.0, wb + 1.0, 42.0), b[0], 28, b[1], 0.0, 6)
		q += wb + 18.0


## How many turns still have to be held, the present one included.
func turns_left() -> int:
	return maxi(0, scene.game.state.hold_turns - scene.game.state.turn + 1)


## Turn and goal, upper right.
func _chapter(c: Control, s: Rect2) -> void:
	var w: float = corner_width(true)
	var r: Rect2 = Rect2(size.x - w, s.position.y, w, 118.0)
	var ours: bool = scene.game.state.phase == "player"
	var tone: Color = Ink.ALLY if ours else Ink.FOE
	Ink.band(c, r, [[0.0, Color(Ink.NIGHT, 0.0)], [0.38, Color(Ink.NIGHT, 0.90)], [1.0, Color(Ink.NIGHT, 0.90)]])
	Ink.band(c, Rect2(r.position.x, r.position.y + 62.0, w, 2.5), [[0.0, Color(tone, 0.0)], [0.4, tone], [1.0, tone]])
	var x: float = r.position.x + 40.0
	var room: float = s.end.x - x - 8.0 - Safe.GEAR
	Ink.say(c, Ink.serif, Rect2(x, r.position.y + 4.0, room, 56.0), "第%dターン　残り%dターン" % [scene.game.state.turn, turns_left()], 36, Ink.PALE, 1.0, 6)
	Ink.say(c, Ink.bold, Rect2(x, r.position.y + 70.0, room, 42.0), "2拠点を防衛　敵 %d" % scene.game.state.living("enemy").size(), 28, Ink.GOLD_HI, 1.0, 6)


## Portraits of ours, drawn figures of theirs, small stones between the parts of the queue.
func _paint_order(b: Tap, r: Rect2, _a: float) -> void:
	if scene == null or _queue.is_empty() or _order_k <= 0.0:
		return
	var a: float = _order_k
	var n: float = float(_queue.size())
	var parts: int = 0
	for i: int in range(1, _queue.size()):
		parts += 1 if _breaks(i) else 0
	var step: float = minf(66.0, (r.size.x - 30.0 * float(parts) - 30.0) / n)
	var whole: float = step * n + 30.0 * float(parts)
	var x: float = r.get_center().x - whole * 0.5
	var y: float = r.position.y + 6.0
	Ink.band(b, Rect2(x - 60.0, y - 6.0, whole + 120.0, step + 34.0), [[0.0, Color(Ink.NIGHT, 0.0)], [0.10, Color(Ink.NIGHT, 0.72 * a)], [0.90, Color(Ink.NIGHT, 0.72 * a)], [1.0, Color(Ink.NIGHT, 0.0)]])
	for i: int in range(_queue.size()):
		if i > 0 and _breaks(i):
			Ink.gem(b, Vector2(x + 12.0, y + step * 0.5), 8.0, Color(Ink.GOLD, a), Color(Ink.GOLD_HI, a), 1.5)
			x += 30.0
		var u: Unit = _queue[i][0]
		var state: String = _queue[i][1]
		var own: bool = u.team == "player"
		var chosen: bool = scene.selection.unit == u
		var box: Rect2 = Rect2(x + 2.0, y + (6.0 if chosen else 0.0), step - 4.0, step - 4.0)
		var p: PackedVector2Array = Ink.cut(box, 9.0)
		face_tile(b, box, u.id, a, false)
		if state == "done":
			b.draw_colored_polygon(p, Color(Ink.NIGHT, 0.62 * a))
		var line: Color = Ink.GOLD_HI if chosen or state == "now" else (Ink.GOLD_LO if state == "done" else Ink.GOLD)
		Ink.outline(b, p, Color(line, a), 3.5 if chosen else 2.0)
		var life: float = clampf(float(u.hp) / float(u.stats.hp), 0.0, 1.0)
		b.draw_rect(Rect2(box.position.x, box.end.y + 4.0, box.size.x, 5.0), Color(Ink.NIGHT, a))
		b.draw_rect(Rect2(box.position.x, box.end.y + 4.0, box.size.x * life, 5.0), Color(Color("4fb4ff") if own else Color("ff6b52"), a))
		if scene.CAPTAINS.has(u.id):
			Ink.icon(b, "crown", Rect2(box.position + Vector2(-2.0, -3.0), Vector2(22, 22)), Color(Ink.GOLD_HI, a))
		x += step


## A square with somebody's face: the portrait of ours, the drawn figure of theirs.
func face_tile(b: CanvasItem, box: Rect2, id: String, a: float, line: bool = true) -> void:
	var own: bool = PARTY.has(id)
	var p: PackedVector2Array = Ink.cut(box, 9.0)
	var fill: Color = Ink.ALLY_FILL if own else Ink.FOE_FILL
	Ink.blend(b, p, Color(fill.lightened(0.10), a), Color(fill.darkened(0.55), a))
	if own:
		_portrait(b, p, box, PARTY[id], a)
	else:
		var clip: Dictionary = Bank.clips(scene.actors[id].who)["idle"]
		b.draw_texture_rect_region(clip["tex"], box.grow(-3.0), Rect2(float(clip["w"]) * 0.5 - 14.0, 5.0, 28.0, 28.0), Color(1, 1, 1, a))
	if line:
		Ink.outline(b, p, Color(Ink.GOLD, a), 2.0)


func _breaks(i: int) -> bool:
	var one: Array = _queue[i - 1]
	var two: Array = _queue[i]
	return (one[0] as Unit).team != (two[0] as Unit).team or (one[1] == "done") != (two[1] == "done")


func _portrait(b: CanvasItem, p: PackedVector2Array, box: Rect2, person: String, a: float) -> void:
	var t: Texture2D = Cast.thumbs.get(person)
	if t == null:
		return
	var span: Vector2 = Vector2(0.40, 0.40 * float(t.get_width()) / float(t.get_height()))
	var at: Vector2 = (HEADS[person] as Vector2) - span * Vector2(0.5, 0.48)
	at.y = maxf(at.y, 0.0)
	var uv: PackedVector2Array = PackedVector2Array()
	for v: Vector2 in p:
		uv.append(at + (v - box.position) / box.size * span)
	b.draw_polygon(p, PackedColorArray([Color(1, 1, 1, a)]), uv, t)


## The name of an art, a spell or a find, over the field while it happens.
func _paint_banner(c: Control, s: Rect2) -> void:
	var t: float = _banner["t"]
	var k: float = Ink.ease_out(t / 0.22) * (1.0 - smoothstep(1.55, 1.9, t))
	var foe: bool = _banner["foe"]
	var tone: Color = Ink.FOE_FILL if foe else Ink.ALLY_FILL
	var w: float = maxf(560.0, Ink.wide(Ink.serif, _banner["text"], 48) + 260.0) * (0.7 + 0.3 * k)
	var r: Rect2 = Rect2(size.x * 0.5 - w * 0.5, s.position.y + 26.0, w, 84.0)
	Ink.band(c, r, [[0.0, Color(tone, 0.0)], [0.22, Color(tone.darkened(0.35), 0.94 * k)], [0.78, Color(tone.darkened(0.35), 0.94 * k)], [1.0, Color(tone, 0.0)]])
	for y: float in [r.position.y, r.end.y]:
		Ink.band(c, Rect2(r.position.x, y - 1.5, w, 3.0), [[0.0, Color(Ink.GOLD, 0.0)], [0.3, Color(Ink.GOLD_HI, k)], [0.7, Color(Ink.GOLD_HI, k)], [1.0, Color(Ink.GOLD, 0.0)]])
	var x: float = 0.0
	if _banner["family"] != "":
		x = 34.0
		Ink.medal(c, Vector2(size.x * 0.5 - Ink.wide(Ink.serif, _banner["text"], 48) * 0.5 - 18.0, r.get_center().y), 30.0, Ink.family_icon(_banner["family"]), Ink.family_tone(_banner["family"]), k)
	Ink.say(c, Ink.serif, Rect2(r.position.x + x, r.position.y, w, r.size.y), _banner["text"], 48, Color(Ink.PALE, k), 0.5, 8)


## The flight along the channel: two dark bars and what has to be done.
func _paint_opening(c: Control) -> void:
	var h: float = 104.0
	c.draw_rect(Rect2(0.0, 0.0, size.x, h), Ink.NIGHT)
	c.draw_rect(Rect2(0.0, size.y - h, size.x, h), Ink.NIGHT)
	for y: float in [h, size.y - h]:
		c.draw_rect(Rect2(0.0, y - 1.0, size.x, 2.0), Color(Ink.GOLD, 0.6))
	var t: float = float((scene.hud._title as Dictionary).get("t", 0.0))
	var k: float = smoothstep(0.6, 1.4, t) * (1.0 - smoothstep(4.2, 4.8, t))
	var y: float = size.y * 0.56
	Ink.band(c, Rect2(0.0, y - 20.0, size.x, 210.0), [[0.0, Color(Ink.NIGHT, 0.0)], [0.3, Color(Ink.NIGHT, 0.72 * k)], [0.7, Color(Ink.NIGHT, 0.72 * k)], [1.0, Color(Ink.NIGHT, 0.0)]])
	Ink.say(c, Ink.roman, Rect2(0.0, y - 6.0, size.x, 50.0), "TACTICAL MAP  R4", 38, Color(Ink.GOLD_HI, k), 0.5, 6)
	Ink.say(c, Ink.serif, Rect2(0.0, y + 40.0, size.x, 80.0), "水路の集落", 64, Color(Ink.PALE, k), 0.5, 10)
	Ink.say(c, Ink.bold, Rect2(0.0, y + 124.0, size.x, 50.0), "勝利条件　" + GOAL, 32, Color(Ink.GOLD_HI, k), 0.5, 6)


## The key at the end of the strip; the finger may press anywhere on the strip.
func _paint_detail(b: Tap, r: Rect2, _a: float) -> void:
	var k: float = Ink.ease_out(_strip_k)
	if k <= 0.0:
		return
	var box: Rect2 = Rect2(r.end.x - 164.0, r.position.y + 14.0 + (1.0 - k) * 60.0, 150.0, r.size.y - 28.0)
	Ink.plate(b, box, k, 12.0, Color("3d63ae"), Color("16264f"), Ink.GOLD_HI)
	Ink.icon(b, "helm", Rect2(box.get_center().x - 23.0, box.position.y + 12.0, 46.0, 46.0), Color(Ink.PALE, k))
	Ink.say(b, Ink.bold, Rect2(box.position.x + 6.0, box.end.y - 48.0, box.size.x - 12.0, 40.0), "詳細", 30, Color(Ink.PALE, k), 0.5)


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
	var f: Dictionary = Dossier.figures(scene.game.state, u)
	var ground: Dictionary = scene.game.state.grid.tile(u.pos)
	var heal: bool = f["kind"] == "heal"
	var rows: Array = [
		[["回復" if heal else "攻撃", f.get("attack", "－")], ["命中", "－" if heal else f.get("hit", "－")], ["守備", u.stat("def", item, f["near"]) + int(ground.def_bonus)]],
		[["攻速", f["speed"]], ["回避", f["avoid"]], ["魔防", u.stat("res", item, f["near"])]],
	]
	var inner: float = r.end.x - 176.0         # the rest is the key to the full sheet
	var room: float = inner - 8.0 - sx
	var col: float = minf(180.0, (room - 4.0) / 3.0)
	for j: int in range(2):
		for i: int in range(3):
			var at: Vector2 = Vector2(sx + col * float(i), y + 12.0 + 60.0 * float(j))
			Ink.say(c, Ink.bold, Rect2(at.x, at.y, 62.0, 54.0), rows[j][i][0], 28, Color(Ink.MUTED, k))
			Ink.say(c, Ink.serif, Rect2(at.x + 64.0, at.y, col - 74.0, 54.0), str(rows[j][i][1]), 42, Color(Ink.PALE, k), 0.0, 6)
	# belongings, when there is room
	var bx: float = sx + col * 3.0 + 10.0
	if inner - bx > 190.0:
		c.draw_rect(Rect2(bx - 8.0, y + 20.0, 1.5, 102.0), Color(Ink.GOLD, 0.4 * k))
		for i: int in range(5):
			var p: Vector2 = Vector2(bx + 34.0 + float(i) * 58.0, y + 44.0)
			if p.x + 26.0 > inner - 6.0:
				break
			if i < u.inventory.size():
				var d: Dictionary = scene.game.data.weapons.get(u.inventory[i].id, {})
				if d.is_empty():
					Ink.medal(c, p, 25.0, Ink.tool_icon(u.inventory[i].id), Ink.tool_tone(u.inventory[i].id), k, Ink.GOLD_LO)
				else:
					Ink.medal(c, p, 25.0, Ink.family_icon(d.family), Ink.family_tone(d.family), k, Ink.GOLD_HI if i == u.equipped else Ink.GOLD_LO)
			else:
				c.draw_arc(p, 23.0, 0.0, TAU, 40, Color(Ink.GOLD_LO, 0.6 * k), 1.5, true)
		var note: String = ""
		if u.max_shields > 0:
			note = "盾 %d/%d" % [u.shields, u.max_shields]
		elif u.broken > 0:
			note = "ブレイク中"
		elif not Dossier.ails(u).is_empty():
			note = "・".join(Dossier.ails(u))
		elif not own:
			note = scene.game.data.rules.ai_titles.get(u.ai, "")
		elif u.acted:
			note = "行動済み"
		Ink.say(c, Ink.bold, Rect2(bx + 8.0, y + 82.0, inner - bx - 16.0, 42.0), note, 28, Color(Ink.GOLD_HI, k))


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
	if dialog == "result":
		if scene.game.state.result == "victory":
			_paint_victory(c)
		else:
			_paint_defeat(c)
		return
	c.draw_rect(Rect2(Vector2.ZERO, size), Color(Ink.NIGHT, 0.62))
	var r: Rect2 = dialog_box()
	Ink.plate(c, r, 1.0, 22.0, Ink.NAVY2, Ink.NIGHT, Ink.GOLD, 0.97)
	var right: float = Tap.corner(r).position.x - 24.0         # words end before the cross
	var title: Rect2 = Rect2(r.position.x + 130.0, r.position.y + 22.0, r.size.x - 260.0, 66.0)
	var line: Rect2 = Rect2(r.position.x + 150.0, r.position.y + 100.0, r.size.x - 300.0, 44.0)
	match dialog:
		"rewind":
			Ink.say(c, Ink.serif, Rect2(r.position.x + 44.0, r.position.y + 18.0, 560.0, 74.0), "時戻し履歴", 52, Ink.GOLD_HI, 0.0, 6)
			var most: int = int(scene.game.data.map.objectives.rewind_uses)
			Ink.say(c, Ink.serif, Rect2(right - 300.0, r.position.y + 18.0, 300.0, 74.0), "残り %d/%d 回" % [scene.game.rewinds, most], 46, Ink.PALE if scene.game.rewinds > 0 else Ink.FOE, 1.0, 6)
			for i: int in range(most):
				Ink.gem(c, Vector2(right - 336.0 - 44.0 * float(most - 1 - i), r.position.y + 55.0), 17.0, Ink.ALLY if i < scene.game.rewinds else Color("28304a"), Ink.GOLD, 2.0)
			var ask: String = "戻したい場面を選んでください（上ほど新しい行動です）"
			if scene.game.rewinds <= 0:
				ask = "この戦いの時戻しは使い切りました"
			elif scene.game.history.is_empty():
				ask = "まだ行動していません"
			elif choice >= 0:
				var h: Dictionary = scene.game.history[choice]
				ask = "T%d　%s%s へ戻ります" % [h["turn"], told(h), "" if h["unit"] == "" else "　の直前"]
			Ink.say(c, Ink.bold, Rect2(r.position.x + 44.0, r.position.y + 98.0, right - r.position.x - 44.0, 48.0), ask, 32, Ink.GOLD_HI if choice >= 0 else Ink.MUTED)
		"end":
			var idle: int = scene.game.state.living("player").filter(func(u: Unit) -> bool: return scene.game.state.ready(u)).size()
			Ink.say(c, Ink.serif, title, "ターン終了", 48, Ink.GOLD_HI, 0.5, 6)
			Ink.say(c, Ink.bold, Rect2(line.position + Vector2(0, 38), line.size + Vector2(0, 20)), "まだ動ける仲間が %d 人います" % idle if idle > 0 else "全員が行動を終えました", 34, Ink.PALE, 0.5)
		"divert":
			Ink.say(c, Ink.serif, title, "分水レバー", 48, Ink.GOLD_HI, 0.5, 6)
			Ink.say(c, Ink.bold, line, "%sが (6,7) のレバーを動かし、行動を終えます" % scene.selection.unit.title if scene.selection.unit != null else "", 30, Ink.MUTED, 0.5)
			for i: int in range(2):
				var y: float = r.position.y + 172.0 + 104.0 * float(i)
				var box: Rect2 = Rect2(r.position.x + 60.0, y, r.size.x - 120.0, 92.0)
				var tone: Color = Color("5cc4ff") if i == 0 else Color("ffc266")
				Ink.plate(c, box, 1.0, 10.0, Color("0a3158") if i == 0 else Color("4a2f10"), Ink.NIGHT, tone)
				signs._drop_on(c, Vector2(box.position.x + 52.0, box.get_center().y - 4.0), 24.0, i == 0, tone)
				Ink.say(c, Ink.serif, Rect2(box.position.x + 104.0, y, 170.0, 92.0), "冠水" if i == 0 else "排水", 44, tone, 0.0, 6)
				Ink.say(c, Ink.bold, Rect2(box.position.x + 270.0, y + 6.0, box.size.x - 290.0, 42.0), "北の乾いた河床 2マス" if i == 0 else "南の分水水路 2マス", 32, Ink.PALE)
				Ink.say(c, Ink.bold, Rect2(box.position.x + 270.0, y + 46.0, box.size.x - 290.0, 40.0), "深い水路になる（人がいるマスは浅瀬）" if i == 0 else "乾いた河床になり、歩いて渡れる", 28, Ink.MUTED)
			Ink.say(c, Ink.bold, Rect2(r.position.x, r.position.y + 392.0, r.size.x, 50.0), "切り替わるのは次の自軍ターン開始時　元には戻せません", 30, Ink.WARN, 0.5)
		"item":
			Ink.say(c, Ink.serif, title, "道具", 48, Ink.GOLD_HI, 0.5, 6)
			Ink.say(c, Ink.bold, line, "使うと、%sの行動は終わります" % scene.selection.unit.title if scene.selection.unit != null else "", 30, Ink.MUTED, 0.5)


## The picture stays free: only the right side falls into the dusk, the word stands upright as in the cut-in.
func _paint_victory(c: Control) -> void:
	var t: float = _result_t
	var a: float = smoothstep(0.1, 0.8, t)
	var s: Rect2 = Safe.rect(self)
	var m: float = s.end.x - 355.0
	Ink.band(c, Rect2(m - 620.0, 0.0, size.x - m + 620.0, size.y), [[0.0, Color(Ink.NIGHT, 0.0)], [0.38, Color(Ink.NIGHT, 0.80 * a)], [1.0, Color(Ink.NIGHT, 0.92 * a)]])
	Ink.say(c, Ink.roman, Rect2(m - 320.0, 84.0, 640.0, 70.0), "VICTORY", 58, Color(Ink.GOLD, a), 0.5, 8)
	for i: int in range(2):
		var k: float = smoothstep(0.35 + 0.22 * float(i), 0.80 + 0.22 * float(i), t)
		Ink.say(c, Ink.serif, Rect2(m - 160.0, 150.0 + 196.0 * float(i) - 18.0 * (1.0 - k), 320.0, 210.0), "勝利"[i], 184, Color(1.0, 0.93, 0.72, k), 0.5, 14)
	var b: float = smoothstep(1.0, 1.6, t)
	Ink.rule(c, Vector2(m - 230.0 * b, 584.0), 460.0 * b, Color(Ink.GOLD, b))
	var st: RefCounted = scene.game.state
	var rows: Array = [["決着", "第 %d ターン" % st.turn], ["生還", "%d / %d 人" % [st.living("player").size(), PARTY.size()]], ["時戻し", "残り %d 回" % scene.game.rewinds]]
	for i: int in range(3):
		var y: float = 612.0 + 66.0 * float(i)
		Ink.say(c, Ink.serif, Rect2(m - 230.0, y, 180.0, 60.0), rows[i][0], 38, Color(Ink.GOLD, b), 0.0, 6)
		Ink.say(c, Ink.serif, Rect2(m - 60.0, y, 290.0, 60.0), rows[i][1], 42, Color(Ink.PALE, b), 1.0, 6)


func defeat_word() -> String:
	return "%sを奪われた" % scene.director.place_name(scene.game.state.captured) if scene.game.state.captured != "" else "主人公が倒れた"


func _paint_defeat(c: Control) -> void:
	var a: float = smoothstep(0.1, 1.0, _result_t)
	c.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.06, 0.74 * a))
	Ink.say(c, Ink.roman, Rect2(0.0, size.y * 0.22, size.x, 60.0), "DEFEAT", 48, Color(Ink.FOE, 0.9 * a), 0.5, 8)
	Ink.say(c, Ink.serif, Rect2(0.0, size.y * 0.28, size.x, 210.0), "敗　北", 160, Color(1.0, 0.72, 0.66, a), 0.5, 16)
	Ink.say(c, Ink.serif, Rect2(0.0, size.y * 0.50, size.x, 60.0), defeat_word(), 42, Color(Ink.PALE, a), 0.5, 8)


## A tool of the chosen one: what it is, how often it still works, and what it would do now.
func _paint_tool(b: Tap, r: Rect2, a: float, slot_: int, plan: Dictionary) -> void:
	var u: Unit = scene.selection.unit
	if u == null or slot_ >= u.inventory.size():
		return
	var id: String = u.inventory[slot_].id
	var item: Dictionary = scene.game.data.items.get(id, {})
	Ink.medal(b, r.position + Vector2(56.0, r.size.y * 0.5), 38.0, Ink.tool_icon(id), Ink.tool_tone(id), a)
	Ink.say(b, Ink.serif, Rect2(r.position.x + 112.0, r.position.y + 10.0, 260.0, 50.0), item.get("name", ""), 40, Color(Ink.PALE, a))
	Ink.say(b, Ink.bold, Rect2(r.position.x + 380.0, r.position.y + 10.0, 160.0, 50.0), "残り %d 回" % int(u.inventory[slot_].uses), 30, Color(Ink.GOLD_HI, a))
	Ink.say(b, Ink.bold, Rect2(r.position.x + 112.0, r.position.y + 62.0, 430.0, 40.0), item.get("description", ""), 28, Color(Ink.MUTED, a))
	var says: String = _effect(u, item, plan)
	Ink.say(b, Ink.serif, Rect2(r.position.x + 552.0, r.position.y, r.size.x - 576.0, r.size.y), says, 44 if not plan.is_empty() else 32, Color(Ink.GOOD if not plan.is_empty() else Ink.MUTED, a), 1.0, 6)


func _effect(u: Unit, item: Dictionary, plan: Dictionary) -> String:
	var use: Dictionary = item.get("battle", {})
	if plan.has("target_hp"):
		return "HP %d → %d" % [u.hp, int(plan["target_hp"])]
	if plan.has("cure"):
		return "毒 → 回復"
	if plan.has("buff"):
		var now: int = int(u.stats["res"]) + int(u.buffs.get("res", 0))
		return "魔防 %d → %d" % [now, int(u.stats["res"]) + int(plan["buff"])]
	if use.has("heal"):
		return "HPは満タンです"
	if use.has("cure"):
		return "毒を受けていません"
	return "効果が続いています" if use.has("buff") else "戦闘では使えません"
