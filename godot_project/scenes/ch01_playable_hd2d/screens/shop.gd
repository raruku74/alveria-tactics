extends Control
## The shop of the camp in the manner of a modern Fire Emblem. Above: buy, sell, mend, the money, and for whom. Left: one
## column of goods that rolls under the finger. Right: the chosen thing in full, what it would change for the person it
## is meant for, where it will lie, and the golden key.

signal changed

const Ink := preload("res://scenes/ch01_playable_hd2d/kit/ink.gd")
const Tap := preload("res://scenes/ch01_playable_hd2d/kit/tap.gd")
const Safe := preload("res://scenes/ch01_playable_hd2d/kit/safe.gd")
const Cast := preload("res://scenes/ch01_playable_hd2d/kit/cast.gd")
const Roll := preload("res://scenes/ch01_playable_hd2d/kit/roll.gd")
const Sound := preload("res://scenes/ch01_playable_hd2d/kit/sound.gd")
const Link := preload("res://scenes/ch01_playable_hd2d/kit/link.gd")
const TABS: Array = [["buy", "購入"], ["sell", "売却"], ["mend", "修理"]]
const KINDS: Array = [["all", "全て", []], ["sword", "剣", ["sword"]], ["lance", "槍", ["lance"]], ["axe", "斧", ["axe"]], ["bow", "弓", ["bow", "crossbow"]], ["magic", "魔", ["fire", "wind", "thunder", "ice", "light", "dark"]], ["staff", "杖", ["staff"]], ["other", "他", []]]
const ROW: float = 114.0
const TOP: float = 16.0
const GAP: float = 6.0

var base: Control                        ## screens/base.gd: who is chosen
var link: RefCounted
var tab: String = "buy"
var kind: String = "all"
var to: String = "elias"                 ## a person, or Link.CONVOY
var lines: Array = []                    ## [{where, index, id, uses, item}]
var pick: int = -1
var word: String = ""                    ## answer to the last order
var good: bool = true
var tabs: Dictionary = {}
var kinds: Dictionary = {}
var faces: Dictionary = {}               ## person or CONVOY -> Tap
var roll: Roll = Roll.new()
var act: Tap
var _clock: float = 0.0


func _ready() -> void:
	name = "Shop"
	mouse_filter = Control.MOUSE_FILTER_STOP
	for t: Array in TABS:
		var b: Tap = Tap.make(Tap.Look.TAB, t[1], "", 38)
		b.name = "Tab_" + t[0]
		b.pressed.connect(turn_to.bind(t[0]))
		add_child(b)
		tabs[t[0]] = b
	for k: Array in KINDS:
		var b: Tap = Tap.make(Tap.Look.TAB, k[1], "", 34)
		b.name = "Kind_" + k[0]
		b.pressed.connect(sort_by.bind(k[0]))
		add_child(b)
		kinds[k[0]] = b
	for id: String in base.deployed + [Link.CONVOY]:
		var b: Tap = Tap.make(Tap.Look.BARE)
		b.name = "To_" + id
		if id == Link.CONVOY:
			b.painter = _paint_wagon
			b.pressed.connect(aim.bind(id))
		else:
			b.painter = base._paint_cell.bind(id)
			b.pressed.connect(func() -> void: base.choose(id))     # the camp goes on with the same person
		add_child(b)
		faces[id] = b
	roll.name = "Goods"
	roll.snap = ROW
	roll.painter = _paint_goods
	roll.tapped.connect(func(y: float) -> void:
		Sound.se("ui_cursor_move")
		choose(int(y / ROW)))
	add_child(roll)
	act = Tap.make(Tap.Look.GOLD, "購入する", "check", 40)
	act.name = "Act"
	act.voice = "-"
	act.pressed.connect(do_it)
	add_child(act)
	resized.connect(_seat)


## The person the camp has chosen comes first; somebody who does not march yet shops for the convoy.
func open() -> void:
	tab = "buy"
	kind = "all"
	pick = 0
	word = ""
	aim(base.chosen if faces.has(base.chosen) else Link.CONVOY)
	roll.show_length(roll.length, true)


func aim(who: String) -> void:
	if not faces.has(who):
		who = Link.CONVOY
	if who != to:
		word = ""
	to = who
	refresh()


func turn_to(what: String) -> void:
	tab = what
	kind = "all"
	pick = 0
	word = ""
	refresh()
	roll.show_length(roll.length, true)


func sort_by(what: String) -> void:
	kind = what
	pick = 0
	word = ""
	refresh()
	roll.show_length(roll.length, true)


func choose(n: int) -> void:
	if n < 0 or n >= lines.size():
		return
	pick = n
	word = ""
	roll.reveal(float(n) * ROW, float(n + 1) * ROW)
	refresh()


func person() -> RefCounted:
	return link.person(to) if to != Link.CONVOY else null


## Somebody who can still be given things.
func served() -> bool:
	return person() != null and person().available()


func line() -> Dictionary:
	return lines[pick] if pick >= 0 and pick < lines.size() else {}


func seek(id: String) -> int:
	for i: int in range(lines.size()):
		if lines[i]["id"] == id:
			return i
	return -1


func _lines() -> Array:
	var out: Array = []
	if tab == "buy":
		for id: String in link.plan["wares"]:
			if link.camp.shop.stock.has(id):
				out.append({"where": "ware", "index": -1, "id": id, "uses": int(link.definition(id).get("uses", 0))})
	else:
		out = link.belongings(to, "convoy" if to == Link.CONVOY else "bag")
		if tab == "mend":
			out = out.filter(func(l: Dictionary) -> bool: return link.catalog.repairable(l["id"]))
	if kind == "all":
		return out
	var wanted: Array = KINDS.filter(func(k: Array) -> bool: return k[0] == kind)[0][2]
	return out.filter(func(l: Dictionary) -> bool:
		var family: String = link.definition(l["id"]).get("family", "")
		return family in wanted if kind != "other" else family == "")


func refresh() -> void:
	if link == null or not is_node_ready():
		return
	lines = _lines()
	pick = mini(pick, lines.size() - 1)
	for k: String in tabs:
		tabs[k].set_lit(k == tab)
	for k: String in kinds:
		kinds[k].set_lit(k == kind)
	for k: String in faces:
		faces[k].set_lit(k == to)
		faces[k].queue_redraw()
	roll.show_length(ROW * float(lines.size()))
	act.set_words({"buy": "購入する", "sell": "売却する", "mend": "修理する"}[tab])
	act.enable(not line().is_empty() and hindrance() == "")
	queue_redraw()


# --- Orders ---------------------------------------------------------------------------------------------------

## Why the golden key is asleep, or "".
func hindrance() -> String:
	var l: Dictionary = line()
	if l.is_empty():
		return ""
	match tab:
		"buy":
			return link.refusal(l["id"])
		"sell":
			return "" if link.camp.shop.sell_price(l["item"]) > 0 else "これは売れません"
	if not link.camp.inventory.broken(l["item"]):
		return "壊れていません"
	return "" if link.camp.shop.gold >= link.mend_cost(l["id"]) else "軍資金が足りません"


## Said before the money is spent: this will not reach the person it is meant for.
func warning() -> String:
	if tab != "buy" or line().is_empty() or to == Link.CONVOY:
		return ""
	match link.detour(to, line()["id"]):
		"tool": return "戦闘で使わない品のため輸送隊へ送ります"
		"away": return "%sは戦線を離れているため輸送隊へ送ります" % Cast.short_name(to)
		"trinket": return "%sの装身具枠がいっぱいのため輸送隊へ送ります" % Cast.short_name(to)
		"full": return "%sの所持品がいっぱいのため輸送隊へ送ります" % Cast.short_name(to)
	return ""


func do_it() -> void:
	var l: Dictionary = line()
	if l.is_empty() or act.disabled:
		return
	var thing: String = link.definition(l["id"])["name"]
	var no: String = ""
	var yes: String = ""
	var sound: String = "ui_confirm"
	match tab:
		"buy":
			var done: Dictionary = link.buy_for(to, l["id"])
			no = done["no"]
			yes = "%sを購入し、%s" % [thing, "輸送隊へ送りました" if done["to"] == Link.CONVOY else Cast.short_name(done["to"]) + "に渡しました"]
			sound = "ui_item_get"
		"sell":
			yes = "%sを %s G で売りました" % [thing, Ink.money(link.camp.shop.sell_price(l["item"]))]
			no = link.sell(to, l["where"], l["index"])
			if no == "":
				pick = -1                            # a second press must not sell the next thing
		"mend":
			no = link.mend(to, l["where"], l["index"])
			yes = "%sを修理しました" % thing
	Sound.se(sound if no == "" else "ui_cancel")
	good = no == ""
	word = yes if good else no
	refresh()
	changed.emit()


func key(e: InputEventKey) -> bool:
	match e.keycode:
		KEY_UP, KEY_DOWN:
			if not lines.is_empty():
				choose(clampi(pick + (1 if e.keycode == KEY_DOWN else -1), 0, lines.size() - 1))
		KEY_LEFT, KEY_RIGHT:
			var all: Array = faces.keys()
			var who: String = all[posmod(all.find(to) + (1 if e.keycode == KEY_RIGHT else -1), all.size())]
			if who == Link.CONVOY:
				aim(who)
			else:
				base.choose(who)
		KEY_Z, KEY_X:
			var names: Array = KINDS.map(func(k: Array) -> String: return k[0])
			sort_by(names[posmod(names.find(kind) + (1 if e.keycode == KEY_X else -1), names.size())])
		KEY_ENTER, KEY_SPACE:
			do_it()
		_:
			return false
	return true


# --- Places ---------------------------------------------------------------------------------------------------

func _split() -> float:                      ## width of the list
	return maxf(904.0, roundf(size.x * 0.56))


func card() -> Rect2:
	var y: float = TOP + (ROW + GAP) * 2.0
	return Rect2(_split() + 14.0, y, size.x - _split() - 14.0, size.y - 24.0 - y)


func _seat() -> void:
	if size.x < 100.0:
		return
	var x: float = 0.0
	for t: Array in TABS:
		tabs[t[0]].place(Rect2(x, TOP, 172.0, ROW))
		tabs[t[0]].inset = Vector4(0, 12, 0, 12)
		x += 176.0
	x = 152.0
	for id: String in faces:
		faces[id].place(Rect2(x, TOP + ROW + GAP, 196.0 if id == Link.CONVOY else 113.0, ROW))
		x += 117.0
	var y: float = card().position.y
	var wide: float = _split() / float(KINDS.size())
	for i: int in range(KINDS.size()):
		kinds[KINDS[i][0]].place(Rect2(wide * float(i), y, wide, 112.0))
		kinds[KINDS[i][0]].inset = Vector4(1, 14, 1, 14)
	roll.position = Vector2(0.0, y + 114.0)
	roll.size = Vector2(_split(), floorf((size.y - 20.0 - roll.position.y) / ROW) * ROW)
	var c: Rect2 = card()
	act.place(Rect2(c.position.x + 16.0, c.end.y - 124.0, c.size.x - 32.0, 114.0))
	refresh()


func _process(delta: float) -> void:
	_clock += delta
	if visible and not line().is_empty() and tab == "buy":
		queue_redraw()                           # the waiting place glows


# --- Drawing --------------------------------------------------------------------------------------------------

func _draw() -> void:
	if link == null or size.x < 100.0:
		return
	# money and the answer to the last order, beside the tabs
	var gear: float = size.x - Safe.GEAR - 16.0
	var top: Rect2 = Rect2(540.0, TOP + 10.0, gear - 540.0, ROW - 20.0)
	Ink.plate(self, top, 1.0, 12.0, Ink.NAVY2, Ink.NIGHT, Ink.GOLD, 0.90)
	Ink.say(self, Ink.bold, Rect2(top.position.x + 20.0, top.position.y + 4.0, 190.0, 36.0), "軍資金", 28, Ink.MUTED)
	Ink.say(self, Ink.serif, Rect2(top.position.x + 20.0, top.position.y + 38.0, 190.0, 50.0), Ink.money(link.camp.shop.gold) + " G", 42, Ink.GOLD_HI, 0.0, 6)
	draw_rect(Rect2(top.position.x + 222.0, top.position.y + 14.0, 1.5, top.size.y - 28.0), Color(Ink.GOLD, 0.4))
	var text: String = word if word != "" else {"buy": "お届け先を選んで購入します", "sell": "残り耐久に応じて半額で売れます", "mend": "専用武器と神器だけ修理できます"}[tab]
	_fold(Rect2(top.position.x + 242.0, top.position.y + 4.0, top.size.x - 260.0, top.size.y - 8.0), text, 32, Ink.MUTED if word == "" else (Ink.GOOD if good else Ink.WARN))
	# for whom
	var y: float = TOP + ROW + GAP
	var bar: Rect2 = Rect2(0.0, y - 1.0, size.x, ROW + 2.0)
	Ink.plate(self, bar, 1.0, 12.0, Ink.NAVY2, Ink.NIGHT, Ink.GOLD_LO, 0.88)
	Ink.say(self, Ink.serif, Rect2(14.0, y, 134.0, ROW), "お届け先" if tab == "buy" else "持ち主", 32, Ink.GOLD_HI)
	var x: float = faces[Link.CONVOY].position.x + 218.0
	var room: float = size.x - 20.0 - x
	if to == Link.CONVOY:
		Ink.say(self, Ink.serif, Rect2(x, y + 8.0, room, 50.0), "輸送隊", 40, Ink.PALE)
		Ink.say(self, Ink.bold, Rect2(x, y + 60.0, room, 42.0), "%d 品を保管中" % link.camp.inventory.convoy.size(), 28, Ink.MUTED)
	else:
		var p: RefCounted = person()
		Ink.say(self, Ink.serif, Rect2(x, y + 8.0, room, 50.0), "%s　%s" % [Cast.short_name(to), base.job_name(to)], 38, Ink.PALE)
		var state: String = "所持品 %d/%d　装身具 %d/1" % [p.bag.size(), _most(), 0 if p.accessory.is_empty() else 1] if served() else "戦線を離れています"
		Ink.say(self, Ink.bold, Rect2(x, y + 60.0, room, 42.0), state, 28, Ink.WARN if not served() or p.bag.size() >= _most() else Ink.MUTED)
	# the goods
	var list: Rect2 = Rect2(-4.0, roll.position.y - 4.0, _split() + 8.0, roll.size.y + 8.0)
	draw_rect(list, Color(Ink.NIGHT, 0.72))
	Ink.outline(self, Ink.cut(list, 10.0), Color(Ink.GOLD, 0.6), 2.0)
	if lines.is_empty():
		_nothing(Rect2(list.position.x + 30.0, list.position.y, list.size.x - 60.0, 360.0))
	_paint_card()


func _most() -> int:
	return int(link.catalog.rules["max_items"])


func _nothing(r: Rect2) -> void:
	var text: String = "この種類の品はありません"
	if kind == "all":
		text = "売るものがありません" if tab == "sell" else "修理するものはありません\n修理できるのは専用武器と神器だけです"
	_fold(r, text, 34, Ink.MUTED, 0.5)


## A few lines around the middle of a box.
func _fold(r: Rect2, text: String, px: int, tone: Color, h: float = 0.0) -> void:
	var font: Font = Ink.bold
	var rows: PackedStringArray = Ink.fold(font, text, px, r.size.x)
	if rows.size() * (px + 8) > r.size.y:
		px = Ink.FINE
		rows = Ink.fold(font, text, px, r.size.x)
	var step: float = float(px) + 8.0
	for i: int in range(rows.size()):
		Ink.say(self, font, Rect2(r.position.x, r.get_center().y + (float(i) - float(rows.size()) * 0.5) * step, r.size.x, step), rows[i], px, tone, h)


func _paint_wagon(b: Tap, r: Rect2, _a: float) -> void:
	base.slot_box(b, r.grow(-2.0), b.lit)
	Ink.icon(b, "bag", Rect2(r.position.x + 18.0, r.get_center().y - 24.0, 48.0, 48.0), Ink.GOLD_HI if b.lit else Ink.PALE)
	Ink.say(b, Ink.serif, Rect2(r.position.x + 74.0, r.position.y, r.size.x - 84.0, r.size.y), "輸送隊", 34, Ink.GOLD_HI if b.lit else Ink.PALE)


func _medal(c: CanvasItem, at: Vector2, r: float, id: String, line_: Color = Ink.GOLD) -> void:
	base.thing_medal(c, at, r, id, line_)


## May the person use it? Accessories and tools suit everybody; the convoy asks nothing.
func _suits(id: String) -> bool:
	return to == Link.CONVOY or not link.catalog.weapons.has(id) or link.usable(to, id)


func _paint_goods(c: Roll, top: float) -> void:
	for i: int in range(lines.size()):
		var r: Rect2 = Rect2(4.0, top + ROW * float(i), c.room() - 8.0, ROW)
		if r.end.y > 1.0 and r.position.y < c.size.y - 1.0:
			_paint_line(c, r, i)


## Icon, name, rank, uses, what is left in the shop, price: one line, always at the same places.
func _paint_line(c: Roll, whole: Rect2, i: int) -> void:
	var l: Dictionary = lines[i]
	var d: Dictionary = link.definition(l["id"])
	var weapon: bool = link.catalog.weapons.has(l["id"])
	var fits: bool = _suits(l["id"])
	var left: int = link.camp.shop.stock[l["id"]] if tab == "buy" else -1
	var r: Rect2 = whole.grow_individual(0.0, -3.0, 0.0, -3.0)
	var p: PackedVector2Array = Ink.cut(r, 12.0)
	var on: bool = i == pick
	Ink.blend(c, p, Color(Color("8a6a2e") if on else Color("22335f"), 0.72), Color(Color("4a3412") if on else Color("101a36"), 0.80))
	Ink.outline(c, p, Ink.GOLD_HI if on else Color(Ink.GOLD_LO, 0.9), 3.0 if on else 2.0)
	var tone: Color = Ink.PALE if fits and left != 0 else Ink.MUTED
	_medal(c, Vector2(r.position.x + 52.0, r.get_center().y), 38.0, l["id"])
	var end: float = r.end.x - 18.0
	var price: float = end - 142.0
	var stock: float = price - 134.0
	var uses: float = stock - 126.0
	var grade: float = uses - 92.0
	var x: float = r.position.x + 104.0
	var note: String = "" if fits else "装備できません"
	var held: bool = l["where"] == "bag" and l["index"] >= 0 and l["index"] == link.in_hand(to)
	if weapon and l["uses"] == 0:
		note = "壊れている"
	elif held:
		note = "装備中"
	var name_box: Rect2 = Rect2(x, r.position.y + (8.0 if note != "" else 0.0), grade - x - 12.0, 52.0 if note != "" else r.size.y)
	Ink.say(c, Ink.serif, name_box, d["name"], 38, tone)
	if note != "":
		Ink.say(c, Ink.bold, Rect2(x, r.position.y + 60.0, grade - x - 12.0, 38.0), note, 28, Ink.ALLY if held else Ink.FOE)
	if weapon:
		Ink.say(c, Ink.bold, Rect2(grade, r.position.y, 84.0, r.size.y), link.word(d["family"]) + d["rank"], 34, Ink.PALE if fits else Ink.FOE)
		Ink.say(c, Ink.bold, Rect2(uses, r.position.y, 118.0, r.size.y), "耐久%d" % l["uses"], 30, Ink.PALE if l["uses"] > 5 else Ink.FOE)
	else:
		var trinket: bool = link.catalog.accessories.has(l["id"])
		Ink.say(c, Ink.bold, Rect2(grade, r.position.y, 90.0 if not trinket else 200.0, r.size.y), "装身具" if trinket else "道具", 30, Ink.MUTED)
		if link.handy(l["id"]):
			Ink.say(c, Ink.bold, Rect2(uses, r.position.y, 118.0, r.size.y), "%d回" % l["uses"], 30, Ink.PALE)
	if tab == "buy":
		Ink.say(c, Ink.bold, Rect2(stock, r.position.y, 126.0, r.size.y), "いつでも" if left < 0 else ("売り切れ" if left == 0 else "残り %d" % left), 30, Ink.MUTED if left < 0 else (Ink.FOE if left == 0 else Ink.WARN))
	Ink.say(c, Ink.serif, Rect2(price, r.position.y, 142.0, r.size.y), _price(l), 36, Ink.GOLD_HI if tab != "buy" or link.camp.shop.gold >= int(d["price"]) else Ink.FOE, 1.0)


func _cost(l: Dictionary) -> int:
	match tab:
		"buy": return int(link.definition(l["id"])["price"])
		"sell": return link.camp.shop.sell_price(l["item"])
	return link.mend_cost(l["id"])


func _price(l: Dictionary) -> String:
	return Ink.money(_cost(l)) + " G" if _cost(l) > 0 else "－"


# --- The chosen thing -----------------------------------------------------------------------------------------

func _paint_card() -> void:
	var r: Rect2 = card()
	Ink.plate(self, r, 1.0, 18.0, Ink.NAVY2, Ink.NIGHT, Ink.GOLD, 0.95)
	var l: Dictionary = line()
	var x: float = r.position.x + 20.0
	var w: float = r.size.x - 40.0
	if l.is_empty():
		_fold(Rect2(x, r.position.y, w, 380.0), "品を選んでください", 34, Ink.MUTED, 0.5)
		return
	var d: Dictionary = link.definition(l["id"])
	var weapon: bool = link.catalog.weapons.has(l["id"])
	var y: float = r.position.y + 12.0
	_medal(self, Vector2(x + 34.0, y + 34.0), 33.0, l["id"])
	Ink.say(self, Ink.serif, Rect2(x + 80.0, y, w - 210.0, 68.0), d["name"], 44, Ink.PALE, 0.0, 6)
	Ink.say(self, Ink.bold, Rect2(x + w - 124.0, y, 124.0, 68.0), link.word(d["family"]) + " " + d["rank"] if weapon else ("装身具" if link.catalog.accessories.has(l["id"]) else "道具"), 34, (Ink.GOLD_HI if _suits(l["id"]) else Ink.FOE), 1.0)
	y += 74.0
	if weapon:
		var spec: Array = [["威力", str(int(d["might"]))], ["命中", str(int(d["hit"]))], ["必殺", str(int(d["crit"]))], ["重さ", str(int(d["weight"]))], ["射程", link.reach(d)], ["耐久", "%d/%d" % [l["uses"], int(d["uses"])] if tab != "buy" else str(int(d["uses"]))]]
		for i: int in range(6):
			var at: Vector2 = Vector2(x + w / 3.0 * float(i % 3), y + 46.0 * floorf(float(i) / 3.0))
			Ink.say(self, Ink.bold, Rect2(at.x, at.y, 60.0, 44.0), spec[i][0], 28, Ink.MUTED)
			Ink.say(self, Ink.serif, Rect2(at.x + 66.0, at.y, w / 3.0 - 72.0, 44.0), spec[i][1], 38, Ink.PALE)
		y += 94.0
	elif link.catalog.items.has(l["id"]):
		Ink.say(self, Ink.bold, Rect2(x, y, w * 0.5, 44.0), "使える回数", 28, Ink.MUTED)
		Ink.say(self, Ink.serif, Rect2(x + 160.0, y, w - 160.0, 44.0), "%d / %d" % [l["uses"], int(d.get("uses", 0))] if tab != "buy" else str(int(d.get("uses", 0))), 38, Ink.PALE)
		y += 48.0
		Ink.say(self, Ink.bold, Rect2(x, y, w * 0.5, 44.0), "使う場面", 28, Ink.MUTED)
		Ink.say(self, Ink.serif, Rect2(x + 160.0, y, w - 160.0, 44.0), "戦闘中（使うと行動終了）" if link.handy(l["id"]) else "輸送隊で保管", 32, Ink.PALE)
		y += 46.0
	var traits: PackedStringArray = link.traits_of(d)
	if not weapon and d.has("weight"):
		traits.append("重さ%d" % int(d["weight"]))
	Ink.say(self, Ink.bold, Rect2(x, y, w, 40.0), "・".join(traits) if not traits.is_empty() else "特別な効果なし", 30, Ink.WARN if not traits.is_empty() else Ink.MUTED)
	y += 46.0
	Ink.rule(self, Vector2(x, y), w, Color(Ink.GOLD, 0.5), false)
	y = _paint_change(Rect2(x, y + 6.0, w, 152.0), l, d) if tab != "mend" else y + 6.0
	Ink.rule(self, Vector2(x, y), w, Color(Ink.GOLD, 0.5), false)
	_paint_bag(Rect2(x, y + 8.0, w, 86.0), l)
	y = act.position.y
	# what it costs, directly above what will happen
	var cost: int = _cost(l)
	var then: int = link.camp.shop.gold + (cost if tab == "sell" else -cost)
	Ink.say(self, Ink.bold, Rect2(x, y - 136.0, 100.0, 48.0), "軍資金", 28, Ink.MUTED)
	Ink.say(self, Ink.serif, Rect2(x + 104.0, y - 136.0, w - 104.0, 48.0), "%s → %s G" % [Ink.money(link.camp.shop.gold), Ink.money(then)] if then >= 0 else "%s G　%s G 不足" % [Ink.money(link.camp.shop.gold), Ink.money(-then)], 36, Ink.FOE if then < 0 else (Ink.GOOD if tab == "sell" else Ink.GOLD_HI), 1.0)
	var no: String = hindrance()
	var says: String = no if no != "" else warning()
	var box: Rect2 = Rect2(x - 4.0, y - 86.0, w + 8.0, 80.0)
	if says != "":
		var p: PackedVector2Array = Ink.cut(box, 10.0)
		draw_colored_polygon(p, Color("6b4517") if no == "" else Ink.FOE_DEEP)
		Ink.outline(self, p, Ink.WARN if no == "" else Ink.FOE, 3.0)
		_fold(box.grow_individual(-14.0, -2.0, -14.0, -2.0), says, 30, Color("fff0b8") if no == "" else Ink.PALE, 0.5)
	else:
		var plain: String = {"buy": "輸送隊へ直接入ります" if to == Link.CONVOY else "%sが直接受け取ります" % Cast.short_name(to), "sell": "売った品は戻りません", "mend": "耐久が最大まで戻ります"}[tab]
		_fold(box, plain, 30, Ink.ALLY, 0.5)


## What changes for the person with the thing in hand, or who could use it at all. Returns where the next part begins.
func _paint_change(r: Rect2, l: Dictionary, d: Dictionary) -> float:
	var x: float = r.position.x
	var w: float = r.size.x
	var weapon: bool = d.has("family")
	var trinket: bool = link.catalog.accessories.has(l["id"])
	if tab == "buy" and served() and (weapon and _suits(l["id"]) or trinket):
		var heal: bool = d.get("kind", "") == "heal"
		Ink.say(self, Ink.bold, Rect2(x, r.position.y, w, 38.0), "%sが%sと" % [Cast.short_name(to), "装備する" if weapon else "着ける"], 28, Ink.GOLD)
		Ink.say(self, Ink.bold, Rect2(x + w * 0.5, r.position.y, w * 0.5, 38.0), "現在 → 装備後", 28, Ink.MUTED, 1.0)
		var two: Array = compare(l["id"])
		var rows: Array = [["回復" if heal else "攻撃", "attack"], ["命中", "hit"], ["必殺", "crit"], ["攻速", "speed"]] if weapon else [["守備", "def"], ["魔防", "res"], ["回避", "avoid"], ["攻速", "speed"]]
		for i: int in range(4):
			var at: Rect2 = Rect2(x + (w * 0.5 + 8.0) * float(i % 2), r.position.y + 42.0 + 52.0 * floorf(float(i) / 2.0), w * 0.5 - 8.0, 50.0)
			_shift(at, rows[i][0], two[0].get(rows[i][1]), two[1].get(rows[i][1]))
		return r.end.y
	var who: Array = (base.deployed as Array).filter(func(id: String) -> bool: return link.usable(id, l["id"]))
	var names: String = "、".join(who.map(func(id: String) -> String: return Cast.short_name(id)))
	var title: String = "装備できる仲間"
	if trinket:
		names = "だれでも着けられます"
	elif not weapon:
		title = "使える仲間" if link.handy(l["id"]) else "使い道"
		names = "だれでも使えます。所持品に入れて出撃します" if link.handy(l["id"]) else d.get("description", "")
	elif to != Link.CONVOY and not _suits(l["id"]):
		title = "%sは装備できません" % Cast.short_name(to)
		names = "装備できる仲間：" + (names if names != "" else "いまはいません")
	elif names == "":
		names = "いまはいません"
	Ink.say(self, Ink.bold, Rect2(x, r.position.y, w, 38.0), title, 28, Ink.FOE if weapon and not _suits(l["id"]) else Ink.GOLD)
	_fold(Rect2(x, r.position.y + 42.0, w, 100.0), names, 32, Ink.PALE)
	return r.end.y


## [now, then] for the person the thing is meant for.
func compare(id: String) -> Array:
	var p: RefCounted = person()
	var n: int = link.in_hand(to)
	var item: Dictionary = p.bag[n] if n >= 0 else {}
	var worn: String = p.accessory.get("id", "")
	var now: Dictionary = link.figures(to, item, worn)
	if link.catalog.accessories.has(id):
		return [now, link.figures(to, item, id)]
	return [now, link.figures(to, {"id": id, "uses": int(link.definition(id)["uses"])}, worn)]


func _shift(r: Rect2, what: String, was: Variant, then: Variant) -> void:
	Ink.say(self, Ink.bold, Rect2(r.position.x, r.position.y, 60.0, r.size.y), what, 28, Ink.MUTED)
	var change: int = int(then) - int(was) if was != null and then != null else 0
	var tone: Color = Ink.GOOD if change > 0 else (Ink.FOE if change < 0 else Ink.PALE)
	Ink.say(self, Ink.serif, Rect2(r.position.x + 62.0, r.position.y, r.size.x - 98.0, r.size.y), "%s → %s" % ["－" if was == null else str(was), "－" if then == null else str(then)], 36, tone, 1.0)
	if change != 0:
		Ink.say(self, Ink.bold, Rect2(r.end.x - 32.0, r.position.y, 32.0, r.size.y), "↑" if change > 0 else "↓", 32, tone, 0.5)


## Five places and one more; the one that is about to be filled glows, the one that is sold or mended is ringed.
func _paint_bag(r: Rect2, l: Dictionary) -> void:
	var y: float = r.get_center().y
	if to == Link.CONVOY or not served():
		Ink.icon(self, "bag", Rect2(r.position.x + 4.0, y - 24.0, 48.0, 48.0), Ink.GOLD)
		var n: int = link.camp.inventory.convoy.size()
		Ink.say(self, Ink.bold, Rect2(r.position.x + 68.0, r.position.y, r.size.x - 68.0, r.size.y), "輸送隊　%d 品%s" % [n, {"buy": " → %d 品" % (n + 1), "sell": " → %d 品" % (n - 1), "mend": ""}[tab]], 32, Ink.PALE)
		return
	var p: RefCounted = person()
	var step: float = minf(96.0, r.size.x / 6.2)
	var glow: float = 0.55 + 0.45 * sin(_clock * 4.0)
	var goes: bool = tab == "buy" and link.detour(to, l["id"]) == ""
	var trinket: bool = link.catalog.accessories.has(l["id"])
	for i: int in range(6):
		var at: Vector2 = Vector2(r.position.x + step * (float(i) + 0.5) + (step * 0.2 if i == 5 else 0.0), y)
		var thing: Dictionary = p.accessory if i == 5 else (p.bag[i] if i < p.bag.size() else {})
		var here: bool = goes and (i == 5 if trinket else i == p.bag.size())
		if i == 5:
			draw_rect(Rect2(at.x - step * 0.5 - 6.0, y - 34.0, 1.5, 68.0), Color(Ink.GOLD, 0.5))
		if not thing.is_empty():
			_medal(self, at, 34.0, thing["id"])
			if tab != "buy" and (l["index"] == i or l["index"] == -1 and i == 5):
				draw_arc(at, 39.0, 0.0, TAU, 48, Ink.WARN, 4.0, true)
			elif i == link.in_hand(to):
				Ink.gem(self, at + Vector2(24.0, -24.0), 10.0, Ink.ALLY_FILL, Ink.GOLD_HI, 1.5)
		elif here:
			draw_circle(at, 34.0, Color(Ink.GOOD, 0.22 * glow), true, -1.0, true)
			draw_arc(at, 33.0, 0.0, TAU, 48, Color(Ink.GOOD, glow), 4.0, true)
			Ink.icon(self, "down", Rect2(at - Vector2(17, 17), Vector2(34, 34)), Color(Ink.GOOD, glow))
		else:
			draw_arc(at, 31.0, 0.0, TAU, 48, Color(Ink.GOLD_LO, 0.9), 2.0, true)
	var n: int = p.bag.size()
	var word_: String = "所持品 %d/%d" % [n, _most()]
	if goes and not trinket:
		word_ += " → %d/%d" % [n + 1, _most()]
	Ink.say(self, Ink.bold, Rect2(r.position.x, r.end.y + 2.0, r.size.x * 0.52, 40.0), word_, 28, Ink.MUTED)
	Ink.say(self, Ink.bold, Rect2(r.end.x - r.size.x * 0.46, r.end.y + 2.0, r.size.x * 0.46, 40.0), "装身具 %d/1%s" % [0 if p.accessory.is_empty() else 1, " → 1/1" if goes and trinket else ""], 28, Ink.MUTED, 1.0)
