extends Control
## The working table of the camp: convoy and change of class. It lies over the picture of the chosen person. Everywhere
## the same two steps: a tap chooses, the golden key at the foot does it. (The shop has a screen of its own: shop.gd)

signal changed

const Ink := preload("res://scenes/ch01_playable_hd2d/kit/ink.gd")
const Tap := preload("res://scenes/ch01_playable_hd2d/kit/tap.gd")
const Cast := preload("res://scenes/ch01_playable_hd2d/kit/cast.gd")
const Sound := preload("res://scenes/ch01_playable_hd2d/kit/sound.gd")
const Promotion := preload("res://scripts/campaign/campaign_promotion.gd")
const LINES: int = 6
const PITCH: float = 114.0
const HEAD: float = 116.0
const TITLES: Dictionary = {"convoy": "輸送隊", "class": "転職"}
const STATS: Array = [["hp", "HP"], ["str", "力"], ["mag", "魔力"], ["skl", "技"], ["spd", "速さ"], ["lck", "幸運"], ["def", "守備"], ["res", "魔防"]]

var base: Control                        ## screens/base.gd: who is chosen
var link: RefCounted
var mode: String = "convoy"
var page: int = 0
var pick: int = -1                       ## chosen line of `lines`
var lines: Array = []                    ## what can be tapped: see _lines()
var word: String = ""                    ## answer to the last order
var good: bool = true
var cells: Array[Tap] = []
var prev: Tap
var next: Tap
var act: Tap
var _sure: bool = false


func _ready() -> void:
	name = "Depot"
	mouse_filter = Control.MOUSE_FILTER_STOP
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


func person() -> RefCounted:
	return link.person(base.chosen)


func pages() -> int:
	return maxi(1, ceili(float(_leafed()) / float(_per_page())))


func leaf(step: int) -> void:
	page = posmod(page + step, pages())
	forget()
	refresh()


func _per_page() -> int:
	return LINES


func _leafed() -> int:
	return link.camp.inventory.convoy.size() if mode == "convoy" else lines.size()


## Which line stands in a cell, or -1.
func line_of(cell: int) -> int:
	var n: int = -1
	match mode:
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
	if mode == "convoy":
		return link.belongings(base.chosen, "bag") + link.belongings(base.chosen, "convoy")
	var out: Array = []
	var p: RefCounted = person()
	if p != null and p.available():
		for id: String in _roads(p):
			out.append({"where": "class", "index": out.size(), "id": id})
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
	if mode == "convoy":
		if person() == null:
			return {"label": "", "icon": "", "ready": false}
		var b: Dictionary = link.boost(base.chosen, l["id"]) if not l.is_empty() else {}
		if not b.is_empty():
			return {"label": "使う", "icon": "up", "ready": b["no"] == ""}
		return {"label": "預ける" if l.get("where", "") == "bag" else "受け取る", "icon": "bag", "ready": not l.is_empty() and (l["where"] == "bag" or link.handy(l["id"]) or not link.catalog.items.has(l["id"]))}
	if lines.is_empty():
		return {"label": "", "icon": "", "ready": false}
	var can: bool = not l.is_empty() and link.demands(base.chosen, l["id"]).all(func(d: Dictionary) -> bool: return d["good"]) and Promotion.eligible(person(), l["id"])
	return {"label": "決定しますか？" if _sure else "転職する", "icon": "crown", "ready": can}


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
	if l["where"] == "class":
		if not _sure:
			_sure = true
			Sound.se("ui_confirm")
			refresh()
			return
		no = link.promote(who, l["id"])
		yes = "%sは%sになりました" % [Cast.short_name(who), thing]
		sound = "se_level_up"
	elif not link.boost(who, l["id"]).is_empty():
		var b: Dictionary = link.boost(who, l["id"])
		no = link.use_boost(who, l["where"], l["index"])
		yes = "%sの%sが %d → %d になりました" % [Cast.short_name(who), link.STAT_WORDS[b["stat"]], b.get("now", 0), b.get("then", 0)]
		sound = "se_stat_up"
	else:
		no = link.give(who, l["index"]) if l["where"] == "bag" else link.take(who, l["index"])
		yes = ("%sを輸送隊に預けました" if l["where"] == "bag" else "%sを受け取りました") % thing
		sound = "ui_confirm" if l["where"] == "bag" else "ui_item_get"
	Sound.se(sound if no == "" else "ui_cancel")
	var keep: int = pick if no != "" else -1
	forget()
	word = yes if no == "" else no
	good = no == ""
	pick = keep
	refresh()
	changed.emit()


func _name(id: String) -> String:
	if mode == "class":
		return link.catalog.classes[id]["name"]
	return link.definition(id)["name"]


# --- Places -------------------------------------------------------------------------------------------------

func half() -> float:
	return (size.x - 24.0 - 12.0) * 0.5


func right() -> Rect2:                       ## the page beside the list
	return Rect2(12.0 + half() + 12.0, HEAD, half(), PITCH * LINES - 6.0)


func _seat() -> void:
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
	x += Ink.say(self, Ink.serif, Rect2(x, 8.0, 240.0, 100.0), TITLES[mode], 48, Ink.GOLD_HI, 0.0, 6) + 28.0
	var end: float = size.x - 316.0
	if mode == "convoy":
		Ink.say(self, Ink.bold, Rect2(x, 14.0, end - x, 38.0), "軍資金", 28, Ink.MUTED)
		Ink.say(self, Ink.serif, Rect2(x, 52.0, end - x, 52.0), Ink.money(link.camp.shop.gold) + " G", 42, Ink.GOLD_HI, 0.0, 6)
	elif mode == "class" and person() != null:
		var p: RefCounted = person()
		Ink.say(self, Ink.serif, Rect2(x, 8.0, end - x, 100.0), "%s　%s Lv%d" % [Cast.short_name(base.chosen), base.job_name(base.chosen), p.level], 36, Ink.PALE)
	if prev.visible:
		Ink.say(self, Ink.serif, Rect2(prev.position.x + 114.0, 2.0, 72.0, 112.0), "%d/%d" % [page + 1, pages()], 34, Ink.PALE, 0.5)
	Ink.rule(self, Vector2(16.0, HEAD - 2.0), size.x - 32.0, Color(Ink.GOLD, 0.5), false)
	if mode == "convoy":
		_paint_convoy()
	else:
		_paint_class()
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


func _paint_foot() -> void:
	var y: float = size.y - 114.0
	var w: float = (act.position.x if act.visible else size.x) - 48.0
	Ink.rule(self, Vector2(16.0, y - 4.0), size.x - 32.0, Color(Ink.GOLD, 0.5), false)
	var l: Dictionary = lines[pick] if pick >= 0 else {}
	if word != "":
		Ink.say(self, Ink.serif, Rect2(28.0, y, w, 112.0), word, 34, Ink.GOOD if good else Ink.WARN)
		return
	if l.is_empty():
		var hint: String = {"convoy": "左が所持品、右が輸送隊です", "class": "行き先の兵種を選んでください"}[mode]
		Ink.say(self, Ink.bold, Rect2(28.0, y, w, 112.0), hint, 30, Ink.MUTED)
		return
	var b: Dictionary = link.boost(base.chosen, l["id"]) if mode == "convoy" else {}
	if b.has("now"):                             # what it would do for the chosen one, before it is gone
		var stat: String = link.STAT_WORDS[b["stat"]]
		var head: String = "%s　%s" % [_name(l["id"]), Cast.short_name(base.chosen)]
		Ink.say(self, Ink.bold, Rect2(28.0, y + 6.0, w, 42.0), head, 30, Ink.MUTED)
		if b["no"] != "":
			Ink.say(self, Ink.serif, Rect2(28.0, y + 48.0, w, 58.0), "%s %d　%s" % [stat, b["now"], b["no"]], 38, Ink.WARN, 0.0, 6)
		else:
			var n: float = Ink.say(self, Ink.serif, Rect2(28.0, y + 48.0, w * 0.55, 58.0), "%s %d → %d" % [stat, b["now"], b["then"]], 44, Ink.GOOD, 0.0, 6)
			Ink.say(self, Ink.bold, Rect2(28.0 + n + 24.0, y + 52.0, w - n - 24.0, 54.0), "上限まであと %d" % b["room"], 30, Ink.PALE)
		return
	var two: Array = _about(l)
	Ink.say(self, Ink.serif, Rect2(28.0, y + 8.0, w, 50.0), two[0], 36, Ink.PALE)
	Ink.say(self, Ink.bold, Rect2(28.0, y + 60.0, w, 42.0), two[1], 28, Ink.MUTED)


func _about(l: Dictionary) -> Array:
	if mode == "class":
		var c: Dictionary = link.catalog.classes[l["id"]]
		return [c["name"], "使える武器　" + "・".join((c["families"] as Array).map(func(f: String) -> String: return link.word(f)))]
	var d: Dictionary = link.definition(l["id"])
	var title: String = d["name"]
	if link.catalog.weapons.has(l["id"]) and person() != null:
		title += "　%sは%s" % [Cast.short_name(base.chosen), "使えます" if link.usable(base.chosen, l["id"]) else "使えません"]
	if link.catalog.items.has(l["id"]):
		return [title, link.tool_words(l["id"]) + ("（戦闘中に使う）" if link.handy(l["id"]) else "（輸送隊で保管）")]
	return [title, describe(d)]


func describe(d: Dictionary) -> String:
	if d.has("might"):
		return "%s%s　威力%d 命中%d 必殺%d 重さ%d 射程%s" % [link.word(d["family"]), d["rank"], int(d["might"]), int(d["hit"]), int(d["crit"]), int(d["weight"]), link.reach(d)]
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
		_:
			var d: Dictionary = link.definition(l["id"])
			var weapon: bool = d.has("might")
			base.thing_medal(b, p, 38.0, l["id"])
			var gone: bool = weapon and l["uses"] == 0
			low = "壊れている" if gone else ("耐久 %d/%d" % [l["uses"], int(d["uses"])] if weapon else ("装身具" if link.catalog.accessories.has(l["id"]) else ("残り %d/%d 回" % [l["uses"], int(d["uses"])] if link.handy(l["id"]) else link.tool_words(l["id"]))))
			if l["where"] == "bag" and l["index"] >= 0 and l["index"] == link.in_hand(base.chosen):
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
