extends Control
## Belongings change hands in the middle of a battle: with a companion next to the square one is about to stand on, or
## with the convoy at the side of the protagonist. Two taps do it: a thing, then the thing or the empty place on the
## other side. The first deed settles the walk (the rules lock it); closing without a deed leaves everything as it was.

signal closed
signal dealt                             ## the rules have carried out a deed

const Ink := preload("res://scenes/map_v8_hd2d/kit/ink.gd")
const Tap := preload("res://scenes/map_v8_hd2d/kit/tap.gd")
const Safe := preload("res://scenes/map_v8_hd2d/kit/safe.gd")
const Roll := preload("res://scenes/map_v8_hd2d/kit/roll.gd")
const Link := preload("res://scenes/map_v8_hd2d/kit/words.gd")
const Sound := preload("res://scenes/map_v8_hd2d/kit/sound.gd")
const Battle := preload("res://scripts/core/battle.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const ROW: float = 114.0
const TOP: float = 112.0
const EDGE: float = 28.0
const GAP: float = 16.0
const EMPTY: int = -1

var ui: Control                          ## screens/battle.gd
var mode: String = ""                    ## "trade" or "supply"
var unit: Unit
var to: Vector2i
var ally: Unit                           ## the companion on the right
var partners: Array[String] = []
var kind: String = "all"
var lines: Array[int] = []               ## places in the convoy that the filter lets through
var pick: Dictionary = {}                ## {side: "own" or "other", row, index}; index EMPTY or Battle.ACCESSORY
var word: String = ""                    ## answer to the last order
var more: String = ""                    ## what else happened with it: a chest on the square
var good: bool = true
var own: Array[Tap] = []
var other: Array[Tap] = []
var tabs: Array[Tap] = []
var kinds: Dictionary = {}
var roll: Roll = Roll.new()
var close_key: Tap
var wield: Tap
var act: Tap
var _outside: bool = false


func _ready() -> void:
	name = "Exchange"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i: int in range(6):
		own.append(_cell("Own_%d" % i, _paint_own.bind(i), func() -> void: tap("own", i)))
	for i: int in range(5):
		other.append(_cell("Other_%d" % i, _paint_other.bind(i), func() -> void: tap("other", i)))
	for i: int in range(4):
		var b: Tap = _cell("Partner_%d" % i, _paint_tab.bind(i), func() -> void: face(i))
		b.look = Tap.Look.PLAIN
		b.voice = "ui_cursor_move"
		tabs.append(b)
	for k: Array in Link.KINDS:
		var b: Tap = Tap.make(Tap.Look.TAB, k[1], "", 34)
		b.name = "Kind_" + k[0]
		b.inset = Vector4(1, 12, 1, 12)
		b.pressed.connect(sort_by.bind(k[0]))
		add_child(b)
		kinds[k[0]] = b
	roll.name = "Convoy"
	roll.snap = ROW
	roll.painter = _paint_convoy
	roll.tapped.connect(func(y: float) -> void: tap("other", int(y / ROW)))
	add_child(roll)
	close_key = Tap.closer()
	close_key.pressed.connect(func() -> void: closed.emit())
	wield = Tap.make(Tap.Look.PLAIN, "装備する", "sword", 34)
	wield.name = "Wield"
	wield.voice = "-"
	wield.pressed.connect(equip)
	act = Tap.make(Tap.Look.GOLD, "受け取る", "bag", 36)
	act.name = "Act"
	act.voice = "-"
	act.pressed.connect(do_it)
	for b: Tap in [close_key, wield, act]:
		add_child(b)
	resized.connect(_seat)


func _cell(name_: String, painter: Callable, press: Callable) -> Tap:
	var b: Tap = Tap.make(Tap.Look.BARE)
	b.name = name_
	b.voice = "-"
	b.painter = painter
	b.pressed.connect(press)
	add_child(b)
	return b


# --- Coming and going -------------------------------------------------------------------------------------------

func open(what: String, who: Unit, place: Vector2i) -> void:
	mode = what
	unit = who
	to = place
	kind = "all"
	_forget()
	partners = game().trade_partners(unit.id, to)
	ally = game().state.units[partners[0]] if mode == "trade" else null
	visible = true
	_seat()
	refresh()
	roll.show_length(roll.length, true)


func put_away() -> void:
	visible = false
	_forget()


func _forget() -> void:
	pick = {}
	word = ""
	more = ""
	good = true


func game() -> Battle:
	return ui.scene.game


func most() -> int:
	return int(game().data.rules.max_items)


## Turns to another companion next to the same square.
func face(i: int) -> void:
	if i < partners.size() and ally.id != partners[i]:
		ally = game().state.units[partners[i]]
		_forget()
		refresh()


func sort_by(what: String) -> void:
	kind = what
	_forget()
	refresh()
	roll.show_length(roll.length, true)


func refresh() -> void:
	if not visible:
		return
	var trade: bool = mode == "trade"
	lines = []
	if not trade:
		var wanted: Array = Link.KINDS.filter(func(k: Array) -> bool: return k[0] == kind)[0][2]
		for i: int in range(game().state.convoy.size()):
			var family: String = game().data.weapons.get(game().state.convoy[i]["id"], {}).get("family", "")
			if kind == "all" or (family == "" if kind == "other" else family in wanted):
				lines.append(i)
	own[5].visible = not trade
	for b: Tap in other:
		b.visible = trade
	for i: int in range(tabs.size()):
		tabs[i].visible = trade and partners.size() > 1 and i < partners.size()
		tabs[i].set_lit(i < partners.size() and ally != null and ally.id == partners[i])
	for k: String in kinds:
		kinds[k].visible = not trade
		kinds[k].set_lit(k == kind)
	roll.visible = not trade
	roll.show_length(ROW * float(lines.size()))
	act.visible = not trade
	if not trade:
		var o: Dictionary = _order()
		act.set_words(o["label"])
		act.enable(o["ready"])
	wield.enable(can_wield())
	for b: Tap in own + other + tabs:
		b.queue_redraw()
	queue_redraw()


# --- What lies where --------------------------------------------------------------------------------------------

## The place behind a row: an index of the rules, EMPTY, or Battle.ACCESSORY.
func place_of(side: String, row: int) -> int:
	if side == "own" and row == 5:
		return Battle.ACCESSORY
	if side == "other" and mode == "supply":
		return lines[row] if row < lines.size() else EMPTY
	var bag: Array = unit.inventory if side == "own" else ally.inventory
	return row if row < bag.size() else EMPTY


## {} for an empty place.
func thing(side: String, index: int) -> Dictionary:
	if index == Battle.ACCESSORY:
		return {"id": unit.accessory_id, "accessory": true} if unit.accessory_id != "" else {}
	if index == EMPTY:
		return {}
	if side == "own":
		return unit.inventory[index]
	return ally.inventory[index] if mode == "trade" else game().state.convoy[index]


func picked() -> Dictionary:
	return thing(pick["side"], pick["index"]) if not pick.is_empty() else {}


func definition(id: String) -> Dictionary:
	var d: Battle.Data = game().data
	return d.weapons.get(id, d.items.get(id, d.accessories.get(id, {})))


func can_wield() -> bool:
	if pick.is_empty() or pick["side"] != "own" or pick["index"] < 0:
		return false
	return not unit.weapon(pick["index"]).is_empty() and pick["index"] != ui.hand(unit)


## What the golden key would do for the convoy: the two numbers of supply_from().
func _order() -> Dictionary:
	var item: Dictionary = picked()
	if item.is_empty():
		return {"label": "受け取る", "ready": false, "give": EMPTY, "take": EMPTY}
	if pick["side"] == "own":
		return {"label": "外して預ける" if pick["index"] == Battle.ACCESSORY else "預ける", "ready": true, "give": pick["index"], "take": EMPTY}
	var worn: bool = item.get("accessory", false)
	return {"label": "着ける" if worn else "受け取る", "ready": worn or unit.inventory.size() < most(), "give": EMPTY, "take": pick["index"]}


# --- Two taps ---------------------------------------------------------------------------------------------------

func tap(side: String, row: int) -> void:
	if side == "other" and mode == "supply" and row >= lines.size():
		return
	var index: int = place_of(side, row)
	var second: bool = not pick.is_empty() and pick["side"] != side and _fits(side, index)
	if second:
		var mine: int = index if side == "own" else pick["index"]
		var theirs: int = index if side == "other" else pick["index"]
		if mode == "trade":
			_trade(mine, theirs)
		else:
			_supply(mine, theirs)
		return
	var again: bool = not pick.is_empty() and pick["side"] == side and pick["row"] == row
	_forget()
	if not again:
		pick = {"side": side, "row": row, "index": index}
	Sound.se("ui_cancel" if again else "ui_cursor_move")
	refresh()


## Could this place and the chosen one change with each other? An accessory only goes where accessories go.
func _fits(side: String, index: int) -> bool:
	if mode == "trade":
		return true
	var mine: int = index if side == "own" else pick["index"]
	var theirs: Dictionary = thing("other", index if side == "other" else pick["index"])
	return (mine == Battle.ACCESSORY) == bool(theirs.get("accessory", false))


func _trade(mine: int, theirs: int) -> void:
	var a: String = _name(thing("own", mine))
	var b: String = _name(thing("other", theirs))
	if a == "" and b == "":
		_answer(false, "どちらも空き枠です", "")
		return
	var says: String = "%sと%sを交換しました" % [a, b]
	if b == "":
		says = "%sを%sに渡しました" % [a, ally.title]
	elif a == "":
		says = "%sを%sから受け取りました" % [b, ally.title]
	_answer(game().trade(unit.id, to, ally.id, mine, theirs), says, "ui_item_get" if b != "" else "ui_confirm")


func _supply(mine: int, theirs: int) -> void:
	var a: String = _name(thing("own", mine))
	var b: String = _name(thing("other", theirs))
	if mine == Battle.ACCESSORY and a == "":     # nothing is worn: the rules want to hear of the convoy's side only
		mine = EMPTY
	var says: String = "%sを預け、%sを受け取りました" % [a, b]
	if b == "":
		says = "%sを輸送隊に預けました" % a
	elif a == "":
		says = "%sを受け取りました" % b
	var kept: Array = game().state.convoy.duplicate()
	_answer(game().supply_from(unit.id, to, mine, theirs), says, "ui_item_get" if b != "" else "ui_confirm")
	if good and game().state.convoy.size() > kept.size() and lines.has(kept.size()):
		var row: float = float(lines.find(kept.size())) * ROW      # what was put away can be seen
		roll.reveal(row, row + ROW)


func equip() -> void:
	if can_wield():
		if not unit.move_locked:                 # nothing has changed hands yet: only tried on, going back still takes the walk back
			var index: int = pick["index"]
			closed.emit()
			ui.put_on(index)
			return
		var item: String = _name(picked())
		_answer(game().equip_from(unit.id, to, pick["index"]), item + "を装備しました", "ui_confirm")


func do_it() -> void:
	var o: Dictionary = _order()
	if mode != "supply" or not o["ready"]:
		return
	var give: int = o["give"]
	if o["take"] != EMPTY and picked().get("accessory", false):
		give = Battle.ACCESSORY                  # said with its name when an old one goes back
	_supply(give, o["take"])


func _answer(done: bool, says: String, sound: String) -> void:
	_forget()
	good = done
	word = says if done or sound == "" else "ここではできません"
	Sound.se(sound if done else "ui_error")
	if done:
		to = unit.pos
		for e: Dictionary in game().state.events:
			if e["kind"] == "chest":
				more = "宝箱から%sを手に入れました%s" % [definition(e["item"]).get("name", ""), "（輸送隊へ）" if e["convoy"] else ""]
				Sound.se("map_chest_open")
		dealt.emit()
	refresh()


func _name(item: Dictionary) -> String:
	return definition(item["id"]).get("name", "") if not item.is_empty() else ""


# --- Pointers and keys ------------------------------------------------------------------------------------------

func key(e: InputEventKey) -> bool:
	match e.keycode:
		KEY_ESCAPE, KEY_BACKSPACE:
			Sound.se("ui_cancel")
			closed.emit()
		KEY_ENTER, KEY_SPACE, KEY_KP_ENTER:
			do_it()
		KEY_E:
			equip()
		KEY_TAB:
			if mode == "trade" and partners.size() > 1:
				Sound.se("ui_cursor_move")
				face((partners.find(ally.id) + 1) % partners.size())
		KEY_Z, KEY_X:
			if mode == "supply":
				var names: Array = kinds.keys()
				Sound.se("ui_cursor_move")
				sort_by(names[posmod(names.find(kind) + (1 if e.keycode == KEY_X else -1), names.size())])
	return true


## A tap beside the sheet puts it away.
func _gui_input(e: InputEvent) -> void:
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		Sound.se("ui_cancel")
		closed.emit()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT or e is InputEventScreenTouch and e.index == 0:
		var beside: bool = not box().has_point(e.position)
		if e.pressed:
			_outside = beside
		elif _outside and beside and not e.canceled:
			_outside = false
			Sound.se("ui_cancel")
			closed.emit()
	accept_event()


# --- Places -----------------------------------------------------------------------------------------------------

## Clear of the settings key in the corner, in the middle of the screen.
func box() -> Rect2:
	var free: float = Safe.rect(self).end.x - Safe.GEAR - 10.0
	var w: float = minf(1880.0, (free - size.x * 0.5) * 2.0)
	var h: float = 960.0 if mode == "trade" else 954.0
	return Rect2(((size - Vector2(w, h)) * 0.5).round(), Vector2(w, h))


func half() -> float:
	return (box().size.x - EDGE * 2.0 - GAP) * 0.5


## Upper left corner of the rows of a side.
func column(side: String) -> Vector2:
	var r: Rect2 = box()
	return Vector2(r.position.x + EDGE + (half() + GAP if side == "other" else 0.0), r.position.y + (246.0 if mode == "trade" else 132.0))


func _seat() -> void:
	if size.x < 100.0 or mode == "":
		return
	var r: Rect2 = box()
	for i: int in range(6):
		own[i].place(Rect2(column("own") + Vector2(0.0, ROW * float(i)), Vector2(half(), 112.0)))
	for i: int in range(5):
		other[i].place(Rect2(column("other") + Vector2(0.0, ROW * float(i)), Vector2(half(), 112.0)))
	close_key.place(Tap.corner(r))
	var right: float = close_key.position.x - 12.0            # tabs and kinds end here
	var n: int = maxi(1, partners.size())
	var wide: float = minf(268.0, (right - r.position.x - 460.0) / float(n))
	for i: int in range(4):
		tabs[i].place(Rect2(right - wide * float(n - mini(i, n - 1)), r.position.y + 14.0, wide - 6.0, TOP))
	var x: float = right - 112.0 * float(kinds.size())
	for k: String in kinds:
		kinds[k].place(Rect2(x, r.position.y + 12.0, 112.0, TOP))
		x += 112.0
	roll.position = column("other")
	roll.size = Vector2(half(), ROW * 6.0)
	var y: float = r.end.y - 14.0 - TOP
	act.place(Rect2(r.end.x - EDGE - 310.0, y, 310.0, TOP))
	wield.place(Rect2((act.position.x if mode == "supply" else r.end.x - EDGE + 10.0) - 260.0, y, 250.0, TOP))
	queue_redraw()


# --- Drawing ----------------------------------------------------------------------------------------------------

func _draw() -> void:
	if mode == "" or unit == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(Ink.NIGHT, 0.62))
	var r: Rect2 = box()
	Ink.plate(self, r, 1.0, 22.0, Ink.NAVY2, Ink.NIGHT, Ink.GOLD, 0.97)
	var x: float = r.position.x + EDGE
	var state: String = "移動は確定済みです" if unit.move_locked else ("交換すると移動が確定します" if mode == "trade" else "出し入れで移動確定")
	var tone: Color = Ink.GOLD_HI if unit.move_locked else Ink.MUTED
	if mode == "trade":
		Ink.say(self, Ink.serif, Rect2(x, r.position.y + 14.0, 420.0, 62.0), "持ち物交換", 46, Ink.GOLD_HI, 0.0, 6)
		Ink.say(self, Ink.bold, Rect2(x, r.position.y + 78.0, 420.0, 42.0), state, 28, tone)
		_who(unit, column("own"))
		_who(ally, column("other"))
	else:
		var face_: Rect2 = Rect2(x + 4.0, r.position.y + 18.0, 100.0, 100.0)
		ui.face_tile(self, face_, unit.id, 1.0)
		var room: float = kinds["all"].position.x - face_.end.x - 36.0
		Ink.say(self, Ink.serif, Rect2(face_.end.x + 18.0, r.position.y + 14.0, room, 60.0), "%s　輸送隊" % unit.title, 42, Ink.GOLD_HI, 0.0, 6)
		Ink.say(self, Ink.bold, Rect2(face_.end.x + 18.0, r.position.y + 76.0, room, 42.0), "所持 %d/%d　%s" % [unit.inventory.size(), most(), state], 28, tone)
		if lines.is_empty():
			var none: String = "輸送隊は空です" if game().state.convoy.is_empty() else "この種類の品はありません"
			Ink.say(self, Ink.serif, Rect2(column("other") + Vector2(0.0, ROW * 2.0), Vector2(half(), ROW)), none, 34, Ink.MUTED, 0.5)
	_foot(r)


func _who(u: Unit, at: Vector2) -> void:
	var y: float = at.y - 110.0
	ui.face_tile(self, Rect2(at.x + 4.0, y + 2.0, 100.0, 100.0), u.id, 1.0)
	Ink.say(self, Ink.serif, Rect2(at.x + 122.0, y, 330.0, 56.0), u.title, 42, Ink.PALE, 0.0, 6)
	Ink.say(self, Ink.bold, Rect2(at.x + 122.0, y + 58.0, 330.0, 42.0), "%s　HP %d/%d" % [u.job.name, u.hp, int(u.stats.hp)], 28, Ink.MUTED)
	Ink.say(self, Ink.serif, Rect2(at.x + half() - 220.0, y + 26.0, 204.0, 56.0), "所持 %d/%d" % [u.inventory.size(), most()], 34, Ink.WARN if u.inventory.size() >= most() else Ink.GOLD_HI, 1.0)


func _foot(r: Rect2) -> void:
	var y: float = wield.position.y
	var x: float = r.position.x + EDGE + 8.0
	var w: float = wield.position.x - 18.0 - x
	Ink.rule(self, Vector2(r.position.x + 20.0, y - 6.0), r.size.x - 40.0, Color(Ink.GOLD, 0.5), false)
	var item: Dictionary = picked()
	var one: String = ""
	var two: String = ""
	var tone: Color = Ink.PALE
	if word != "":
		one = word
		two = more
		tone = Ink.GOOD if good else Ink.WARN
	elif not item.is_empty():
		one = _name(item)
		two = about(item)
		var heir: Unit = ally if mode == "trade" and pick["side"] == "own" else unit
		var d: Dictionary = game().data.weapons.get(item["id"], {})
		if not d.is_empty():
			one += "　%sは%s" % [heir.title, "装備できます" if heir.can_equip(d) else "装備できません"]
		if mode == "supply" and pick["side"] == "other" and not _order()["ready"]:
			two = "所持品がいっぱいです。左の品を選ぶと入れ替えます"
			tone = Ink.WARN
	elif not pick.is_empty():
		one = "空き枠"
		two = "ここへ入れる品を反対側から選んでください"
	else:
		one = "品物を選んでください"
		two = "続けて反対側の品か空き枠をタップ" if mode == "trade" else "左が所持品、右が輸送隊です"
		tone = Ink.MUTED
	if two == "":
		Ink.say(self, Ink.serif, Rect2(x, y, w, TOP), one, 36, tone)
		return
	Ink.say(self, Ink.serif, Rect2(x, y + 6.0, w, 52.0), one, 36, tone)
	Ink.say(self, Ink.bold, Rect2(x, y + 62.0, w, 42.0), two, 28, Ink.GOLD_HI if more != "" else Ink.MUTED)


func about(item: Dictionary) -> String:
	var d: Dictionary = definition(item["id"])
	if d.get("kind", "") == "heal":
		return "%s%s 回復%d 重さ%d 射程%s" % [Link.word(d["family"]), d["rank"], int(d["might"]), int(d["weight"]), Link.reach(d)]
	if d.get("kind", "") in ["utility", "status", "tactical"]:
		return "%s%s 重さ%d 射程%s" % [Link.word(d["family"]), d["rank"], int(d["weight"]), Link.reach(d)]
	if d.has("might"):
		return "%s%s 威力%d 命中%d 必殺%d 重さ%d 射程%s" % [Link.word(d["family"]), d["rank"], int(d["might"]), int(d["hit"]), int(d["crit"]), int(d["weight"]), Link.reach(d)]
	return d.get("description", "・".join(Link.traits_of(d)))


func _paint_tab(b: Tap, r: Rect2, a: float, i: int) -> void:
	if i >= partners.size():
		return
	var u: Unit = game().state.units[partners[i]]
	ui.face_tile(b, Rect2(r.position + Vector2(10.0, 14.0), Vector2(84.0, 84.0)), u.id, a)
	Ink.say(b, Ink.serif, Rect2(r.position.x + 104.0, r.position.y, r.size.x - 116.0, r.size.y), u.title, 36, Color(Ink.GOLD_HI if b.lit else Ink.PALE, a), 0.0, 6)


func _paint_own(b: Tap, r: Rect2, a: float, row: int) -> void:
	if unit != null:
		_row(b, r, a, "own", row, unit)


func _paint_other(b: Tap, r: Rect2, a: float, row: int) -> void:
	if ally != null:
		_row(b, r, a, "other", row, ally)


func _paint_convoy(c: Roll, top: float) -> void:
	if mode != "supply" or unit == null:
		return
	for i: int in range(lines.size()):
		var r: Rect2 = Rect2(0.0, top + ROW * float(i), c.room(), 112.0)
		if r.end.y > 1.0 and r.position.y < c.size.y - 1.0:
			_row(c, r, 1.0, "other", i, unit)


## One place: what lies there, or that it is free and what would come here. `owner_`: who would have to use it.
func _row(c: CanvasItem, r: Rect2, a: float, side: String, row: int, owner_: Unit) -> void:
	var index: int = place_of(side, row)
	var item: Dictionary = thing(side, index)
	var on: bool = not pick.is_empty() and pick["side"] == side and pick["row"] == row
	var p: PackedVector2Array = Ink.cut(r.grow(-2.0), 12.0)
	Ink.blend(c, p, Color(Color("8a6a2e") if on else Color("22335f"), 0.80 * a), Color(Color("4a3412") if on else Color("101a36"), 0.86 * a))
	Ink.outline(c, p, Color(Ink.GOLD_HI if on else Ink.GOLD_LO, a), 4.0 if on else 2.0)
	var at: Vector2 = Vector2(r.position.x + 58.0, r.get_center().y)
	var x: float = r.position.x + 110.0
	var end: float = r.end.x - 20.0
	if item.is_empty():
		var goes: Dictionary = picked()
		var here: bool = not goes.is_empty() and pick["side"] != side and _fits(side, index)
		var first: bool = index == Battle.ACCESSORY or row == (unit if side == "own" else ally).inventory.size()
		var text: String = "装身具の枠" if index == Battle.ACCESSORY else "空き"
		if here and first:
			text = "ここへ渡す" if side == "other" else ("ここに着ける" if index == Battle.ACCESSORY else "ここへ受け取る")
		c.draw_arc(at, 34.0, 0.0, TAU, 48, Color(Ink.GOLD_HI if here else Ink.GOLD_LO, a), 3.0 if here else 2.0, true)
		Ink.say(c, Ink.serif, Rect2(x, r.position.y, end - x, r.size.y), text, 34, Color(Ink.GOLD_HI if here and first else Ink.MUTED, a))
		return
	var d: Dictionary = definition(item["id"])
	var weapon: bool = d.has("might")
	var able: bool = not weapon or owner_.can_equip(d)
	var low: String = "・".join(Link.traits_of(d))
	if weapon:
		Ink.medal(c, at, 38.0, Ink.family_icon(d["family"]), Ink.family_tone(d["family"]), a)
		low = "耐久 %d/%d" % [int(item["uses"]), int(d["uses"])] if int(item["uses"]) > 0 else "壊れている"
	elif game().data.items.has(item["id"]):
		Ink.medal(c, at, 38.0, Ink.tool_icon(item["id"]), Ink.tool_tone(item["id"]), a)
		low = "残り %d/%d 回" % [int(item["uses"]), int(d["uses"])]
	else:
		Ink.medal(c, at, 38.0, "ring" if str(item["id"]).ends_with("ring") else "shield", Color("ffe0a0"), a)
	var held: bool = mode == "trade" and index == ui.hand(owner_) or side == "own" and index == ui.hand(unit)
	var tail: String = "装備中" if held else ("着用中" if index == Battle.ACCESSORY else ("" if able else "装備不可"))
	var says: String = {"physical": "威力", "magic": "威力", "heal": "回復"}.get(d.get("kind", ""), "")
	var side_: String = "%s %d" % [says, int(d["might"])] if says != "" else ("装身具" if item.get("accessory", false) and side == "other" else "")
	Ink.say(c, Ink.serif, Rect2(x, r.position.y + 10.0, end - x - 170.0, 48.0), d.get("name", ""), 36, Color(Ink.PALE if able else Ink.MUTED, a))
	Ink.say(c, Ink.serif, Rect2(end - 160.0, r.position.y + 10.0, 160.0, 48.0), side_, 32, Color(Ink.GOLD_HI, a), 1.0)
	Ink.say(c, Ink.bold, Rect2(x, r.position.y + 60.0, end - x - 150.0, 42.0), low, 28, Color(Ink.MUTED if low != "壊れている" else Ink.WARN, a))
	Ink.say(c, Ink.bold, Rect2(end - 140.0, r.position.y + 60.0, 140.0, 42.0), tail, 28, Color(Ink.ALLY if held or index == Battle.ACCESSORY else Ink.MUTED, a), 1.0)
