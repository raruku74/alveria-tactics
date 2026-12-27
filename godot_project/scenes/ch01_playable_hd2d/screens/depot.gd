extends Control
## The working table of the camp: shop, convoy, change of class and the way of growing. It lies over the picture of the
## chosen person. Everywhere the same two steps: a tap chooses, the golden key at the foot does it.

signal changed

const Ink := preload("res://scenes/ch01_playable_hd2d/kit/ink.gd")
const Tap := preload("res://scenes/ch01_playable_hd2d/kit/tap.gd")
const Cast := preload("res://scenes/ch01_playable_hd2d/kit/cast.gd")
const Sound := preload("res://scenes/ch01_playable_hd2d/kit/sound.gd")
const Promotion := preload("res://scripts/campaign/campaign_promotion.gd")
const LINES: int = 6
const PITCH: float = 114.0
const HEAD: float = 116.0
const TABS: Array = [["buy", "購入"], ["sell", "売却"], ["mend", "修理"]]
const TITLES: Dictionary = {"convoy": "輸送隊", "class": "転職", "growth": "成長方式"}
const STATS: Array = [["hp", "HP"], ["str", "力"], ["mag", "魔力"], ["skl", "技"], ["spd", "速さ"], ["lck", "幸運"], ["def", "守備"], ["res", "魔防"]]

var base: Control                        ## screens/base.gd: who is chosen
var link: RefCounted
var mode: String = "shop"
var tab: String = "buy"
var page: int = 0
var pick: int = -1                       ## chosen line of `lines`
var lines: Array = []                    ## what can be tapped: see _lines()
var word: String = ""                    ## answer to the last order
var good: bool = true
var tabs: Dictionary = {}
var cells: Array[Tap] = []
var prev: Tap
var next: Tap
var act: Tap
var _sure: bool = false


func _ready() -> void:
	name = "Depot"
	mouse_filter = Control.MOUSE_FILTER_STOP
	for t: Array in TABS:
		var b: Tap = Tap.make(Tap.Look.TAB, t[1], "", 36)
		b.pressed.connect(turn_to.bind(t[0]))
		add_child(b)
		tabs[t[0]] = b
	for i: int in range(LINES * 2):
		var b: Tap = Tap.make(Tap.Look.BARE)
		b.name = "Cell_%d" % i
		b.painter = _paint_cell.bind(i)
		b.pressed.connect(tap.bind(i))
		add_child(b)
		cells.append(b)
	prev = Tap.make(Tap.Look.ARROW, "", "prev")
	next = Tap.make(Tap.Look.ARROW, "", "next")
	prev.pressed.connect(leaf.bind(-1))
	next.pressed.connect(leaf.bind(1))
	act = Tap.make(Tap.Look.GOLD, "", "", 36)
	act.name = "Act"
	act.voice = "-"
	act.pressed.connect(do_it)
	for b: Tap in [prev, next, act]:
		add_child(b)
	resized.connect(_seat)


func show_mode(what: String) -> void:
	mode = what
	page = 0
	forget()
	refresh()


## The word at the foot belongs to the last order only.
func forget() -> void:
	pick = -1
	word = ""
	_sure = false


func turn_to(what: String) -> void:
	tab = what
	page = 0
	forget()
	refresh()


func person() -> RefCounted:
	return link.person(base.chosen)


func pages() -> int:
	return maxi(1, ceili(float(_leafed()) / float(_per_page())))


func leaf(step: int) -> void:
	page = posmod(page + step, pages())
	forget()
	refresh()


func _per_page() -> int:
	return LINES if mode in ["convoy", "class"] else LINES * 2


func _leafed() -> int:
	match mode:
		"convoy": return link.camp.inventory.convoy.size()
		"growth": return 0
	return lines.size()


## Which line stands in a cell, or -1.
func line_of(cell: int) -> int:
	var n: int = -1
	match mode:
		"shop":
			n = page * LINES * 2 + cell
		"convoy":                                # the bag on the left does not leaf
			n = _find("bag", cell) if cell % 2 == 0 else _find("convoy", page * LINES + (cell - 1) / 2)
		_:
			n = page * LINES + cell / 2 if cell % 2 == 0 else -1
	return n if n >= 0 and n < lines.size() else -1


func _find(where: String, at: int) -> int:
	var index: int = (at / 2 if at < LINES * 2 - 2 else -1) if where == "bag" else at
	for i: int in range(lines.size()):
		if lines[i]["where"] == where and lines[i]["index"] == index:
			return i
	return -1


## The cell where a line can be tapped, after leafing to it. For tests and pictures.
func cell_of(line: int) -> int:
	for p: int in range(pages()):
		for i: int in range(cells.size()):
			page = p
			if line_of(i) == line:
				refresh()
				return i
	page = 0
	return -1


func seek(where: String, id: String) -> int:
	for i: int in range(lines.size()):
		if lines[i]["where"] == where and lines[i]["id"] == id:
			return i
	return -1


# --- What lies on the table ---------------------------------------------------------------------------------

func _lines() -> Array:
	var out: Array = []
	var p: RefCounted = person()
	match mode:
		"shop":
			if tab == "buy":
				for own: bool in [true, false]:     # what the chosen person can use comes first
					for id: String in link.plan["wares"]:
						if link.usable(base.chosen, id) == own and link.camp.shop.stock.has(id):
							out.append({"where": "ware", "index": -1, "id": id, "uses": int(link.definition(id).get("uses", 0)), "own": own})
				return out
			out = _belongings(p, "bag") + _belongings(p, "convoy")
			if tab == "mend":
				out = out.filter(func(l: Dictionary) -> bool: return link.catalog.repairable(l["id"]))
		"convoy":
			out = _belongings(p, "bag") + _belongings(p, "convoy")
		"class":
			if p != null and p.available():
				for id: String in _roads(p):
					out.append({"where": "class", "index": out.size(), "id": id})
		"growth":
			out = [{"where": "mode", "index": 0, "id": "random"}, {"where": "mode", "index": 1, "id": "fixed"}]
	return out


func _belongings(p: RefCounted, where: String) -> Array:
	var out: Array = []
	var from: Array = link.camp.inventory.convoy if where == "convoy" else (p.bag if p != null else [])
	for i: int in range(from.size()):
		out.append({"where": where, "index": i, "id": from[i]["id"], "uses": int(from[i]["uses"]), "item": from[i]})
	if where == "bag" and p != null and not p.accessory.is_empty():
		out.append({"where": "bag", "index": -1, "id": p.accessory["id"], "uses": 0, "item": p.accessory})
	return out


## The next classes, and those of the same rank that share a root with the present one.
func _roads(p: RefCounted) -> Array:
	var out: Array = (p.job()["promotes_to"] as Array).duplicate()
	for id: String in p.branches:
		if not id in out:
			out.append(id)
	for root: String in p.job()["promotes_from"]:
		for id: String in link.catalog.classes[root]["promotes_to"]:
			if id != p.job_id and not id in out:
				out.append(id)
	return out


func refresh() -> void:
	if link == null or not is_node_ready():
		return
	lines = _lines()
	page = clampi(page, 0, pages() - 1)
	if pick >= lines.size():
		pick = -1
	for k: String in tabs:
		tabs[k].visible = mode == "shop"
		tabs[k].set_lit(k == tab)
	prev.visible = pages() > 1
	next.visible = pages() > 1
	for i: int in range(cells.size()):
		cells[i].visible = line_of(i) >= 0
		cells[i].queue_redraw()
	var o: Dictionary = _order()
	act.visible = o["label"] != ""
	act.set_words(o["label"])
	act.symbol = o["icon"]
	act.enable(o["ready"])
	act.queue_redraw()
	queue_redraw()


## What the golden key would do now.
func _order() -> Dictionary:
	var l: Dictionary = lines[pick] if pick >= 0 else {}
	match mode:
		"shop":
			return {"label": {"buy": "購入する", "sell": "売却する", "mend": "修理する"}[tab], "icon": "check", "ready": not l.is_empty() and (tab != "sell" or price(l) > 0)}
		"convoy":
			if person() == null:
				return {"label": "", "icon": "", "ready": false}
			return {"label": "預ける" if l.get("where", "") == "bag" else "受け取る", "icon": "bag", "ready": not l.is_empty()}
		"class":
			if lines.is_empty():
				return {"label": "", "icon": "", "ready": false}
			var can: bool = not l.is_empty() and link.demands(base.chosen, l["id"]).all(func(d: Dictionary) -> bool: return d["good"]) and Promotion.eligible(person(), l["id"])
			return {"label": "決定しますか？" if _sure else "転職する", "icon": "crown", "ready": can}
	return {"label": "この方式にする", "icon": "check", "ready": not l.is_empty() and l["id"] != link.camp.growth.mode}


func price(l: Dictionary) -> int:
	return link.camp.shop.sell_price(l["item"])


# --- Orders -------------------------------------------------------------------------------------------------

func tap(cell: int) -> void:
	var n: int = line_of(cell)
	forget()
	pick = n
	refresh()


func do_it() -> void:
	if pick < 0 or act.disabled:
		return
	var l: Dictionary = lines[pick]
	var who: String = base.chosen
	var thing: String = _name(l["id"])
	var no: String = ""
	var yes: String = ""
	var sound: String = "ui_confirm"
	match l["where"]:
		"ware":
			no = link.buy(l["id"])
			yes = "%sを買い、輸送隊に入れました" % thing
			sound = "ui_item_get"
		"class":
			if not _sure:
				_sure = true
				Sound.se("ui_confirm")
				refresh()
				return
			no = link.promote(who, l["id"])
			yes = "%sは%sになりました" % [Cast.short_name(who), thing]
			sound = "se_level_up"
		"mode":
			link.set_mode(l["id"])
			yes = "成長方式を「%s」にしました" % thing
		_:
			if mode == "convoy":
				no = link.give(who, l["index"]) if l["where"] == "bag" else link.take(who, l["index"])
				yes = ("%sを輸送隊に預けました" if l["where"] == "bag" else "%sを受け取りました") % thing
				sound = "ui_confirm" if l["where"] == "bag" else "ui_item_get"
			elif tab == "sell":
				var n: int = price(l)
				no = link.sell(who, l["where"], l["index"])
				yes = "%sを %s G で売りました" % [thing, Ink.money(n)]
			else:
				no = link.mend(who, l["where"], l["index"])
				yes = "%sを修理しました" % thing
	Sound.se(sound if no == "" else "ui_cancel")
	var keep: int = pick if l["where"] in ["ware", "mode"] or no != "" else -1
	forget()
	word = yes if no == "" else no
	good = no == ""
	pick = keep
	refresh()
	changed.emit()


func _name(id: String) -> String:
	if mode == "class":
		return link.catalog.classes[id]["name"]
	if mode == "growth":
		return {"random": "ランダム成長", "fixed": "固定成長"}[id]
	return link.definition(id)["name"]


# --- Places -------------------------------------------------------------------------------------------------

func half() -> float:
	return (size.x - 24.0 - 12.0) * 0.5


func right() -> Rect2:                       ## the page beside the list
	return Rect2(12.0 + half() + 12.0, HEAD, half(), PITCH * LINES - 6.0)


func _seat() -> void:
	var x: float = 12.0
	for t: Array in TABS:
		tabs[t[0]].place(Rect2(x, 2.0, 156.0, 112.0))
		tabs[t[0]].inset = Vector4(0, 14, 0, 14)
		x += 160.0
	next.place(Rect2(size.x - 116.0, 2.0, 112.0, 112.0))
	prev.place(Rect2(size.x - 304.0, 2.0, 112.0, 112.0))
	for i: int in range(cells.size()):
		cells[i].place(Rect2(12.0 + (half() + 12.0) * float(i % 2), HEAD + PITCH * float(i / 2), half(), 112.0))
	act.place(Rect2(size.x - 316.0, size.y - 114.0, 304.0, 112.0))
	act.inset = Vector4(0, 6, 0, 6)
	queue_redraw()


# --- Drawing ------------------------------------------------------------------------------------------------

func _draw() -> void:
	if link == null:
		return
	Ink.plate(self, Rect2(Vector2.ZERO, size), 1.0, 20.0, Ink.NAVY2, Ink.NIGHT, Ink.GOLD, 0.95)
	var x: float = 28.0
	if mode == "shop":
		x = 508.0
	else:
		x += Ink.say(self, Ink.serif, Rect2(x, 8.0, 240.0, 100.0), TITLES[mode], 48, Ink.GOLD_HI, 0.0, 6) + 28.0
	var end: float = size.x - 316.0
	if mode in ["shop", "convoy"]:
		Ink.say(self, Ink.bold, Rect2(x, 14.0, end - x, 38.0), "軍資金", 28, Ink.MUTED)
		Ink.say(self, Ink.serif, Rect2(x, 52.0, end - x, 52.0), Ink.money(link.camp.shop.gold) + " G", 42, Ink.GOLD_HI, 0.0, 6)
	elif mode == "class" and person() != null:
		var p: RefCounted = person()
		Ink.say(self, Ink.serif, Rect2(x, 8.0, end - x, 100.0), "%s　%s Lv%d" % [Cast.short_name(base.chosen), base.job_name(base.chosen), p.level], 36, Ink.PALE)
	elif mode == "growth":
		Ink.say(self, Ink.bold, Rect2(x, 8.0, size.x - 28.0 - x, 100.0), "レベルが上がるときの決まり方を選びます", 30, Ink.MUTED)
	if prev.visible:
		Ink.say(self, Ink.serif, Rect2(prev.position.x + 114.0, 2.0, 72.0, 112.0), "%d/%d" % [page + 1, pages()], 34, Ink.PALE, 0.5)
	Ink.rule(self, Vector2(16.0, HEAD - 2.0), size.x - 32.0, Color(Ink.GOLD, 0.5), false)
	match mode:
		"convoy": _paint_convoy()
		"class": _paint_class()
		"growth": _paint_growth()
		_:
			if lines.is_empty():
				_note(Rect2(40.0, HEAD, size.x - 80.0, PITCH * 3.0), "売るものがありません" if tab == "sell" else "修理するものはありません\n修理できるのは専用武器と神器だけです")
	_paint_foot()


func _note(r: Rect2, text: String) -> void:
	var rows: PackedStringArray = Ink.fold(Ink.serif, text, 34, r.size.x)
	for i: int in range(rows.size()):
		Ink.say(self, Ink.serif, Rect2(r.position.x, r.get_center().y + (float(i) - float(rows.size()) * 0.5) * 52.0, r.size.x, 50.0), rows[i], 34, Ink.MUTED, 0.5)


func _paint_convoy() -> void:
	if person() == null:
		_note(Rect2(20.0, HEAD, half() - 16.0, PITCH * 4.0), "この人はまだ\n加わっていません")
	else:
		for i: int in range(LINES):
			if _find("bag", i * 2) < 0:
				var r: Rect2 = Rect2(12.0, HEAD + PITCH * float(i), half(), 112.0)
				draw_arc(Vector2(r.position.x + 54.0, r.get_center().y), 34.0, 0.0, TAU, 48, Color(Ink.GOLD_LO, 0.8), 2.0, true)
				Ink.say(self, Ink.serif, Rect2(r.position.x + 104.0, r.position.y, 300.0, r.size.y), "装身具の枠" if i == LINES - 1 else "空き", 32, Color(Ink.MUTED, 0.75))
	if link.camp.inventory.convoy.is_empty():
		_note(right(), "輸送隊は空です")
	draw_rect(Rect2(right().position.x - 7.0, HEAD + 6.0, 1.5, PITCH * LINES - 18.0), Color(Ink.GOLD, 0.4))


func _paint_class() -> void:
	if person() == null or lines.is_empty():
		_note(Rect2(40.0, HEAD, size.x - 80.0, PITCH * 4.0), "この人はまだ加わっていません" if person() == null else "進める兵種がありません")
		return
	var r: Rect2 = right()
	if pick < 0:
		_note(r, "行き先を選ぶと\n条件と能力の変化を見られます")
		return
	var id: String = lines[pick]["id"]
	var p: RefCounted = person()
	var x: float = r.position.x + 14.0
	var w: float = r.size.x - 28.0
	var y: float = r.position.y + 8.0
	Ink.say(self, Ink.bold, Rect2(x, y, w, 40.0), "条件", 28, Ink.GOLD)
	y += 42.0
	for d: Dictionary in link.demands(base.chosen, id):
		var tone: Color = Ink.GOOD if d["good"] else Ink.FOE
		Ink.icon(self, "check" if d["good"] else "cross", Rect2(x, y + 8.0, 28.0, 28.0), tone)
		Ink.say(self, Ink.bold, Rect2(x + 38.0, y, 96.0, 44.0), d["what"], 28, Ink.MUTED)
		Ink.say(self, Ink.bold, Rect2(x + 140.0, y, w - 140.0, 44.0), d["need"], 30, Ink.PALE)
		Ink.say(self, Ink.bold, Rect2(x + 140.0, y + 42.0, w - 140.0, 40.0), "いま　" + d["have"], 28, tone)
		y += 90.0
	Ink.rule(self, Vector2(x, y + 4.0), w, Color(Ink.GOLD, 0.5))
	Ink.say(self, Ink.bold, Rect2(x, y + 12.0, w, 40.0), "能力の変化", 28, Ink.GOLD)
	y += 56.0
	var now: Dictionary = p.stats()
	var then: Dictionary = _after(p, id)
	for i: int in range(STATS.size()):
		var k: String = STATS[i][0]
		var at: Vector2 = Vector2(x + w * 0.5 * float(i % 2), y + 62.0 * float(i / 2))
		var up: int = int(then[k]) - int(now[k])
		Ink.say(self, Ink.bold, Rect2(at.x, at.y, 62.0, 56.0), STATS[i][1], 28, Ink.MUTED)
		Ink.say(self, Ink.serif, Rect2(at.x + 66.0, at.y, w * 0.5 - 76.0, 56.0), "%d → %d" % [now[k], then[k]], 34, Ink.GOOD if up > 0 else (Ink.FOE if up < 0 else Ink.PALE))


## The numbers in another class: tried out on a copy, by the engine's own rules.
func _after(p: RefCounted, id: String) -> Dictionary:
	var twin: RefCounted = (p.get_script() as GDScript).new(p.catalog)
	twin.restore(p.snapshot())
	twin.job_id = id
	if int(twin.job()["tier"]) > twin.highest_tier:
		for f: String in twin.job()["families"]:
			if not twin.proficiency.has(f):
				twin.proficiency[f] = 0
		Promotion._apply_floor(twin)
	return twin.stats()


func _paint_growth() -> void:
	var r: Rect2 = right()
	var p: RefCounted = person()
	if p == null:
		_note(r, "この人はまだ\n加わっていません")
		return
	var x: float = r.position.x + 14.0
	var w: float = r.size.x - 28.0
	Ink.say(self, Ink.serif, Rect2(x, r.position.y + 8.0, w, 56.0), Cast.short_name(base.chosen) + "の成長率", 38, Ink.PALE)
	Ink.say(self, Ink.bold, Rect2(x, r.position.y + 62.0, w, 40.0), "人の素質 ＋ いまの兵種", 28, Ink.MUTED)
	for i: int in range(STATS.size()):
		var y: float = r.position.y + 112.0 + 68.0 * float(i)
		var n: int = p.rate(STATS[i][0])
		Ink.say(self, Ink.bold, Rect2(x, y, 74.0, 60.0), STATS[i][1], 30, Ink.MUTED)
		Ink.bar(self, Rect2(x + 84.0, y + 23.0, w - 210.0, 14.0), float(n), 100.0, -1.0, Ink.GOLD, 0.0)
		Ink.say(self, Ink.serif, Rect2(x + w - 112.0, y, 112.0, 60.0), "%d%%" % n, 36, Ink.GOLD_HI, 1.0)


func _paint_foot() -> void:
	var y: float = size.y - 114.0
	var w: float = (act.position.x if act.visible else size.x) - 48.0
	Ink.rule(self, Vector2(16.0, y - 4.0), size.x - 32.0, Color(Ink.GOLD, 0.5), false)
	var l: Dictionary = lines[pick] if pick >= 0 else {}
	if word != "":
		Ink.say(self, Ink.serif, Rect2(28.0, y, w, 112.0), word, 34, Ink.GOOD if good else Ink.WARN)
		return
	if l.is_empty():
		var hint: String = {"shop": {"buy": "買った品は輸送隊に入ります", "sell": "%sの所持品と輸送隊から売れます" % Cast.short_name(base.chosen), "mend": "壊れた専用武器と神器を直します"}[tab], "convoy": "左が所持品、右が輸送隊です", "class": "行き先の兵種を選んでください", "growth": "いつでも切り替えられます"}[mode]
		Ink.say(self, Ink.bold, Rect2(28.0, y, w, 112.0), hint, 30, Ink.MUTED)
		return
	var two: Array = _about(l)
	Ink.say(self, Ink.serif, Rect2(28.0, y + 8.0, w, 50.0), two[0], 36, Ink.PALE)
	Ink.say(self, Ink.bold, Rect2(28.0, y + 60.0, w, 42.0), two[1], 28, Ink.MUTED)


func _about(l: Dictionary) -> Array:
	match mode:
		"class":
			var c: Dictionary = link.catalog.classes[l["id"]]
			return [c["name"], "使える武器　" + "・".join((c["families"] as Array).map(func(f: String) -> String: return link.word(f)))]
		"growth":
			return [_name(l["id"]), "成長率を確率として判定" if l["id"] == "random" else "成長率を積み立てて必ず上がる"]
	var d: Dictionary = link.definition(l["id"])
	var title: String = d["name"]
	if tab == "sell" and mode == "shop":
		title += "　→　%s G" % Ink.money(price(l)) if price(l) > 0 else "　は売れません"
	elif tab == "mend" and mode == "shop":
		title += "　修理費 %s G" % Ink.money(link.mend_cost(l["id"]))
	elif link.catalog.weapons.has(l["id"]) and person() != null:
		title += "　%sは%s" % [Cast.short_name(base.chosen), "使えます" if link.usable(base.chosen, l["id"]) else "使えません"]
	return [title, describe(d)]


func describe(d: Dictionary) -> String:
	if d.has("might"):
		var reach: String = str(int(d["min"])) if int(d["min"]) == int(d["max"]) else "%d–%d" % [int(d["min"]), int(d["max"])]
		return "%s%s　威力%d 命中%d 必殺%d 重さ%d 射程%s" % [link.word(d["family"]), d["rank"], int(d["might"]), int(d["hit"]), int(d["crit"]), int(d["weight"]), reach]
	return d["description"] if d.has("description") else base.trinket_words(d)


func _paint_cell(b: Tap, r: Rect2, _a: float, cell: int) -> void:
	var n: int = line_of(cell)
	if n < 0:
		return
	var l: Dictionary = lines[n]
	base.slot_box(b, r, n == pick)
	var p: Vector2 = Vector2(r.position.x + 54.0, r.get_center().y)
	var x: float = r.position.x + 104.0
	var w: float = r.end.x - 16.0 - x
	var title: String = _name(l["id"])
	var side: String = ""
	var low: String = ""
	var tail: String = ""
	var tone: Color = Ink.PALE
	var end: Color = Ink.GOLD_HI
	match l["where"]:
		"class":
			var c: Dictionary = link.catalog.classes[l["id"]]
			Ink.medal(b, p, 38.0, Ink.family_icon(c["families"][0]), Ink.family_tone(c["families"][0]))
			side = c["tier_name"]
			low = "必要 Lv%d" % c["level_requirement"]
			tail = "条件達成" if Promotion.eligible(person(), l["id"]) else "条件未達"
			end = Ink.GOOD if tail == "条件達成" else Ink.FOE
		"mode":
			var on: bool = link.camp.growth.mode == l["id"]
			Ink.medal(b, p, 38.0, "star" if l["id"] == "random" else "crown", Color("ffe0a0"))
			low = "上がる能力は毎回ちがう" if l["id"] == "random" else "同じ育て方なら同じ結果"
			side = "使用中" if on else ""
		_:
			var d: Dictionary = link.definition(l["id"])
			var weapon: bool = d.has("might")
			Ink.medal(b, p, 38.0, Ink.family_icon(d["family"]) if weapon else (base.trinket_icon(l["id"]) if link.catalog.accessories.has(l["id"]) else "bag"), Ink.family_tone(d["family"]) if weapon else Color("ffe0a0"))
			var gone: bool = weapon and l["uses"] == 0
			low = "壊れている" if gone else ("耐久 %d/%d" % [l["uses"], int(d["uses"])] if weapon else ("装身具" if link.catalog.accessories.has(l["id"]) else "道具"))
			if mode == "shop":
				if tab == "buy":
					var left: int = link.camp.shop.stock[l["id"]]
					side = Ink.money(int(d["price"])) + " G"
					tail = "いつでも" if left < 0 else ("売り切れ" if left == 0 else "残り %d" % left)
					end = Ink.MUTED if left < 0 else (Ink.FOE if left == 0 else Ink.WARN)
					if weapon and not l["own"] or left == 0:
						tone = Ink.MUTED
				else:
					side = (Ink.money(price(l)) + " G" if price(l) > 0 else "－") if tab == "sell" else Ink.money(link.mend_cost(l["id"])) + " G"
					tail = Cast.short_name(base.chosen) if l["where"] == "bag" else "輸送隊"
					end = Ink.ALLY if l["where"] == "bag" else Ink.MUTED
			elif l["where"] == "bag" and l["index"] >= 0 and l["index"] == link.in_hand(base.chosen):
				tail = "装備中"
				end = Ink.ALLY
			elif weapon and person() != null and not link.usable(base.chosen, l["id"]):
				tone = Ink.MUTED
	var a: float = Ink.wide(Ink.serif, side, 34) + 14.0 if side != "" else 0.0
	Ink.say(b, Ink.serif, Rect2(x, r.position.y + 10.0, w - a, 48.0), title, 36, tone)
	Ink.say(b, Ink.serif, Rect2(r.end.x - 16.0 - a, r.position.y + 10.0, a, 48.0), side, 34, Ink.GOLD_HI, 1.0)
	var t: float = Ink.wide(Ink.bold, tail, 28) + 10.0 if tail != "" else 0.0
	Ink.say(b, Ink.bold, Rect2(x, r.position.y + 60.0, w - t, 42.0), low, 28, Ink.MUTED)
	Ink.say(b, Ink.bold, Rect2(r.end.x - 16.0 - t, r.position.y + 60.0, t, 42.0), tail, 28, end, 1.0)
