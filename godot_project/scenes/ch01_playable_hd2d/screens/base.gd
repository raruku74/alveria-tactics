extends Control
## Screen 2, the camp between battles in the manner of Path of Radiance: a carved pillar of commands on the left over a
## painted place, then everybody at a glance, the chosen person in full, and their record on the right.

signal go(where: String)

const Ink := preload("res://scenes/ch01_playable_hd2d/kit/ink.gd")
const Tap := preload("res://scenes/ch01_playable_hd2d/kit/tap.gd")
const Safe := preload("res://scenes/ch01_playable_hd2d/kit/safe.gd")
const Cast := preload("res://scenes/ch01_playable_hd2d/kit/cast.gd")
const Bust := preload("res://scenes/ch01_playable_hd2d/kit/bust.gd")
const Depot := preload("res://scenes/ch01_playable_hd2d/screens/depot.gd")
const Shop := preload("res://scenes/ch01_playable_hd2d/screens/shop.gd")
const Dossier := preload("res://scenes/ch01_playable_hd2d/screens/unit_sheet.gd")
const PLACE: Texture2D = preload("res://scenes/ch01_playable_hd2d/art/camp.res")
const DATA: String = "res://data/"
const COLS: int = 4
const PITCH: float = 113.0
const MENU: Array = [["roster", "部隊編成", "helm"], ["gear", "装備", "sword"], ["skill", "スキル", "star"], ["shop", "商店", "bag"], ["convoy", "輸送隊", "boot"], ["class", "転職", "crown"], ["talk", "支援会話", "talk"], ["chart", "戦況図", "map"], ["battle", "出撃", "flag"]]
const STATS: Array = [["str", "力"], ["mag", "魔力"], ["skl", "技"], ["spd", "速さ"], ["lck", "幸運"], ["def", "守備"], ["res", "魔防"], ["mov", "移動"]]

var link: RefCounted                     ## kit/link.gd: the six as the campaign knows them
var party: Dictionary = {}               ## person -> unit of the chapter (scripts/core), for combat arts
var sheet: Dictionary = {}               ## data/chapter_screens.json
var chosen: String = "elias"
var mode: String = "roster"
var row: int = -1
var deployed: Array = []
var depot: Depot = Depot.new()          ## convoy and classes
var shop: Shop = Shop.new()             ## has the whole width: the wall of faces steps aside
var rates: bool = false                 ## the overview shows how the person grows
var grow: Tap
var menu: Dictionary = {}
var cells: Dictionary = {}
var rows: Array[Tap] = []
var face_prev: Tap
var face_next: Tap
var deploy: Tap
var wield: Tap
var store: Tap
var bust: Bust = Bust.new()
var _back: Control = Control.new()
var _front: Control = Control.new()
var _records: Dictionary = {}
var _weapons: Dictionary = {}
var _trinkets: Dictionary = {}
var _arts: Dictionary = {}
var _titles: Dictionary = {}
var says: String = ""                    ## why a skill cannot be put on
var _slide: float = 1.0
var _clock: float = 0.0


func _ready() -> void:
	name = "Base"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	mouse_filter = Control.MOUSE_FILTER_STOP
	_weapons = _json(DATA + "weapons.json")
	_trinkets = _json(DATA + "accessories.json")
	_arts = _json(DATA + "combat_arts.json")
	_titles = _json(DATA + "battle_rules.json")["family_titles"]
	deployed = (sheet["deployed"] as Array).duplicate()
	for c: Control in [_back, _front]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.name = "Backdrop"
	_front.name = "Record"
	_back.draw.connect(_paint_back)
	_front.draw.connect(_paint_front)
	add_child(_back)
	add_child(bust)
	bust.set_foot(0.86)
	bust.set_rim(Color(1.0, 0.66, 0.38, 0.55), Vector2(-1.0, -0.6))
	add_child(_front)
	for m: Array in MENU:
		var b: Tap = Tap.make(Tap.Look.MENU if m[0] != "battle" else Tap.Look.GOLD, m[1], m[2], 38 if m[0] in ["roster", "chart", "battle"] else 28)
		b.pressed.connect(press.bind(m[0]))
		add_child(b)
		menu[m[0]] = b
	for id: String in Cast.ids:
		var b: Tap = Tap.make(Tap.Look.BARE)
		b.name = "Person_" + id
		b.painter = _paint_cell.bind(id)
		b.pressed.connect(choose.bind(id))
		add_child(b)
		cells[id] = b
	for i: int in range(6):
		var b: Tap = Tap.make(Tap.Look.BARE)
		b.name = "Row_%d" % i
		b.painter = _paint_row.bind(i)
		b.pressed.connect(tap_row.bind(i))
		add_child(b)
		rows.append(b)
	face_prev = Tap.make(Tap.Look.ARROW, "", "prev")
	face_next = Tap.make(Tap.Look.ARROW, "", "next")
	face_prev.pressed.connect(turn_face.bind(-1))
	face_next.pressed.connect(turn_face.bind(1))
	deploy = Tap.make(Tap.Look.PLAIN, "出撃", "check", 30)
	deploy.pressed.connect(toggle_deploy)
	wield = Tap.make(Tap.Look.PLAIN, "装備", "sword", 28)
	wield.pressed.connect(take_up)
	store = Tap.make(Tap.Look.PLAIN, "預ける", "bag", 28)
	store.pressed.connect(put_away)
	grow = Tap.make(Tap.Look.PLAIN, "成長率を見る", "up", 32)
	grow.name = "Rates"
	grow.voice = "ui_cursor_move"
	grow.pressed.connect(func() -> void: show_rates(not rates))
	for b: Tap in [face_prev, face_next, deploy, wield, store, grow]:
		add_child(b)
	depot.base = self
	depot.link = link
	depot.changed.connect(refresh)
	add_child(depot)
	shop.base = self
	shop.link = link
	shop.changed.connect(refresh)
	add_child(shop)
	resized.connect(_seat)
	choose(chosen)
	press("roster")
	_seat()


static func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


# --- Places -------------------------------------------------------------------------------------------------

func pillar() -> Rect2:
	return Rect2(Safe.rect(self).position.x, 0.0, 292.0, size.y)


func grid_at() -> Vector2:
	return Vector2(pillar().end.x + 26.0, 138.0)


func panel() -> Rect2:
	var s: Rect2 = Safe.rect(self)
	return Rect2(s.end.x - 572.0, 134.0, 572.0, s.end.y - 134.0)


func stage() -> Rect2:
	var x: float = grid_at().x + PITCH * COLS + 8.0
	return Rect2(x, 120.0, panel().position.x - 8.0 - x, size.y - 120.0)


func _seat() -> void:
	var p: Rect2 = pillar()
	var y: float = 278.0
	var side: int = 0
	for m: Array in MENU:
		var b: Tap = menu[m[0]]
		if m[0] in ["roster", "chart", "battle"]:
			b.place(Rect2(p.position.x + 6.0, y, p.size.x - 12.0, 116.0))
			b.inset = Vector4(0, 6, 0, 6)
			y += 126.0
		else:                                    # the rest stand in pairs
			b.place(Rect2(p.position.x + 2.0 + 146.0 * float(side), y, 142.0, 122.0))
			b.inset = Vector4(0, 4, 0, 4)
			side = 1 - side
			y += 129.0 if side == 0 else 0.0
	var g: Vector2 = grid_at()
	for i: int in range(Cast.ids.size()):
		cells[Cast.ids[i]].place(Rect2(g + Vector2(i % COLS, floorf(float(i) / COLS)) * PITCH, Vector2(112, 112)))
	var s: Rect2 = stage()
	var mid: float = s.get_center().x
	face_prev.place(Rect2(mid - 218.0, size.y - 140.0, 112.0, 112.0))
	face_next.place(Rect2(mid + 106.0, size.y - 140.0, 112.0, 112.0))
	var r: Rect2 = panel()
	deploy.place(Rect2(r.end.x - 250.0, r.position.y + 78.0, 236.0, 112.0))
	deploy.inset = Vector4(0, 16, 0, 16)
	wield.place(Rect2(r.end.x - 250.0, r.position.y + 80.0, 116.0, 114.0))
	store.place(Rect2(r.end.x - 130.0, r.position.y + 80.0, 116.0, 114.0))
	var from: float = grid_at().x + PITCH * COLS + 22.0
	depot.position = Vector2(from, r.position.y)
	depot.size = Vector2(r.end.x - from, r.size.y)
	shop.position = Vector2(pillar().end.x + 24.0, 0.0)
	shop.size = Vector2(r.end.x - shop.position.x, size.y)
	grow.place(Rect2(r.position.x + 14.0, r.end.y - 124.0, r.size.x - 28.0, 114.0))
	_seat_rows()
	_seat_bust()
	_front.queue_redraw()
	_back.queue_redraw()


func _seat_rows() -> void:
	var r: Rect2 = panel()
	for i: int in range(6):
		rows[i].visible = not at_depot() and (mode != "roster" or i < 2 and not rates)
		match mode:
			"roster":
				if i < 2:
					rows[i].place(Rect2(r.position.x + 14.0, r.position.y + 432.0 + 156.0 * float(i), r.size.x - 28.0, 150.0))
			"gear":
				rows[i].place(Rect2(r.position.x + 14.0, r.position.y + 198.0 + 118.0 * float(i), r.size.x - 28.0, 114.0))
			"skill":
				rows[i].place(Rect2(r.position.x + 14.0, r.position.y + 198.0 + 118.0 * float(i), r.size.x - 28.0, 114.0))
		rows[i].queue_redraw()


func _seat_bust() -> void:
	var s: Rect2 = stage()
	var h: float = 930.0
	bust.size = Vector2(h * 683.0 / 1024.0, h)
	bust.position = Vector2(s.get_center().x - bust.size.x * 0.5 + (1.0 - Ink.ease_out(_slide)) * 46.0, size.y - h + 6.0)
	bust.modulate.a = Ink.ease_out(_slide)


# --- Orders -------------------------------------------------------------------------------------------------

func open() -> void:
	visible = true
	set_process(true)
	refresh()
	_slide = 0.0


func close() -> void:
	visible = false
	set_process(false)


func press(what: String) -> void:
	if what in ["talk", "chart", "battle"]:
		go.emit("march" if what == "battle" else what)
		return
	mode = what
	row = -1
	for k: String in menu:
		menu[k].set_lit(k == mode)
	depot.visible = mode in ["convoy", "class"]
	shop.visible = mode == "shop"
	bust.visible = not at_depot()
	for c: Tap in cells.values():
		c.visible = mode != "shop"
	if shop.visible:
		shop.open()
	elif at_depot():
		depot.show_mode(mode)
	_note_keys()
	_seat_rows()
	_front.queue_redraw()


func at_depot() -> bool:
	return mode in ["shop", "convoy", "class"]


func show_rates(on: bool) -> void:
	rates = on
	_note_keys()
	_seat_rows()
	_front.queue_redraw()


## Something has changed hands, or a battle has left its marks.
func refresh() -> void:
	_records.clear()
	_note_keys()
	depot.refresh()
	shop.refresh()
	for b: Tap in rows + cells.values():
		b.queue_redraw()
	_front.queue_redraw()


func choose(id: String) -> void:
	var fresh: bool = bust.id != id
	chosen = id
	row = -1
	for k: String in cells:
		cells[k].set_lit(k == id)
		cells[k].queue_redraw()
	bust.show_person(id, "default")
	Cast.prefetch(id)
	if fresh:
		_slide = 0.0
	_note_keys()
	depot.page = 0
	depot.forget()
	depot.refresh()
	if shop.visible:
		shop.aim(id)
	for b: Tap in rows:
		b.queue_redraw()
	_front.queue_redraw()


func turn_face(step: int) -> void:
	var f: Array = Cast.faces(chosen)
	bust.show_person(chosen, f[posmod(f.find(bust.face) + step, f.size())])
	_front.queue_redraw()


func toggle_deploy() -> void:
	pass                                    # chapter 1 is fought by the first six; the others wait for theirs


func _note_keys() -> void:
	var many: bool = Cast.faces(chosen).size() > 1 and not at_depot()
	face_prev.visible = many
	face_next.visible = many
	var p: RefCounted = link.person(chosen)
	var hands: bool = mode == "gear" and p != null and p.available()
	wield.visible = hands
	store.visible = hands
	deploy.visible = not hands and not at_depot()
	grow.visible = mode == "roster" and p != null
	grow.set_words("能力に戻る" if rates else "成長率を見る")
	grow.symbol = "back" if rates else "up"
	if hands:
		wield.enable(row >= 0 and row < p.bag.size() and row != link.in_hand(chosen) and link.usable(chosen, p.bag[row]["id"]))
		store.enable(row >= 0 and (row < p.bag.size() or row == 5 and not p.accessory.is_empty()))
	var on: bool = ready_for_battle(chosen)
	deploy.set_lit(on)
	deploy.symbol = "crown" if chosen == "elias" else ("check" if on else "")
	deploy.set_words("必ず出撃" if chosen == "elias" else ("出撃" if on else ("戦死" if chosen in deployed else "この章は待機")))
	deploy.px = 28
	deploy.enable(on)
	deploy.queue_redraw()


func tap_row(i: int) -> void:
	if mode == "roster":
		press("gear" if i == 0 else "skill")
		return
	var p: RefCounted = link.person(chosen)
	if mode == "gear" and p != null and (i == 5 and p.accessory.is_empty() or i < 5 and i >= p.bag.size()):
		press("convoy")                          # an empty place is filled from the convoy
		return
	if mode == "skill" and p != null and i in [2, 3, 4]:
		says = link.turn_skill(chosen, i - 2)
		_records.clear()
	row = i if row != i else -1
	_note_keys()
	_front.queue_redraw()
	for b: Tap in rows:
		b.queue_redraw()


func ready_for_battle(id: String) -> bool:
	return id in deployed and link.person(id) != null and link.person(id).available()


func take_up() -> void:
	if link.hold(chosen, row) == "":
		row = 0
	refresh()


func put_away() -> void:
	link.give(chosen, -1 if row == 5 else row)
	row = -1
	refresh()


func key(e: InputEventKey) -> bool:
	var i: int = Cast.ids.find(chosen)
	if mode == "shop" and shop.key(e):
		return true
	match e.keycode:
		KEY_LEFT: i -= 1
		KEY_RIGHT: i += 1
		KEY_UP: i -= COLS
		KEY_DOWN: i += COLS
		KEY_Z:
			turn_face(-1)
			return true
		KEY_X:
			turn_face(1)
			return true
		KEY_ENTER, KEY_SPACE:
			if at_depot():
				depot.do_it()
			elif mode == "gear" and not wield.disabled:
				take_up()
			return true
		KEY_Q, KEY_E:
			var tabs: Array = ["roster", "gear", "skill", "shop", "convoy", "class"]
			press(tabs[posmod(tabs.find(mode) + (1 if e.keycode == KEY_E else -1), tabs.size())])
			return true
		KEY_ESCAPE, KEY_BACKSPACE:
			press("roster")
			return true
		_:
			return false
	choose(Cast.ids[posmod(i, Cast.ids.size())])
	return true


# --- People -------------------------------------------------------------------------------------------------

## What the screen shows about a person. The first six come from the battle data, the rest are samples and say so.
func record(id: String) -> Dictionary:
	if _records.has(id):
		return _records[id]
	var r: Dictionary = {"sample": true, "job": "兵種未登録", "stats": {}, "items": [], "accessory": "", "skills": [], "arts": [], "ranks": {}, "level": 0, "exp": 0, "way": ""}
	if (sheet["heroes"] as Dictionary).has(id):
		var p: RefCounted = link.person(id)
		r["sample"] = false
		r["stats"] = p.stats()
		r["items"] = p.bag
		r["arts"] = party[id].arts
		for f: String in p.job()["families"]:
			var rank: String = Depot.Promotion.rank(p, f)
			if rank != "":
				r["ranks"][f] = rank
		r["accessory"] = p.accessory.get("id", "")
		r["level"] = p.level
		r["exp"] = p.exp
		r["powers"] = link.skill_rows(p)
		r["skills"] = (r["powers"] as Array).map(func(s: Dictionary) -> String: return s["name"])
		var last: Dictionary = link.catalog.skills[p.job()["mastery_skill"]]
		r["way"] = "習得 %d/%d" % [int(p.mastery.get(p.job_id, 0)), int(last["mastery_count"])]
		r["job"] = job_name(id)
		_records[id] = r
		return r
	elif (sheet["people"] as Dictionary).has(id):
		var p: Dictionary = sheet["people"][id]
		r["job"] = p["job"]
		r["stats"] = p["stats"]
		for w: String in p["kit"]:
			r["items"].append({"id": w, "uses": int(_weapons[w]["uses"])})
		r["accessory"] = p["accessory"]
		r["skills"] = p["skills"]
		for w: String in p["kit"]:
			r["ranks"][_weapons[w]["family"]] = _weapons[w]["rank"]
	r["job"] = Cast.people[id].get("class_ja", r["job"])
	_records[id] = r
	return r


## The portrait sheet's own word as long as a person is what they were when they joined.
func job_name(id: String) -> String:
	var p: RefCounted = link.person(id)
	var word: String = p.job()["name"]
	return Cast.people[id].get("class_ja", word) if p.job_id == party[id].spawn.class_id else word


func _process(delta: float) -> void:
	_clock += delta
	if _slide < 1.0:
		_slide = minf(1.0, _slide + delta * 4.0)
		_seat_bust()
	_back.queue_redraw()


func pictures_arrived() -> void:
	for b: Tap in cells.values():
		b.queue_redraw()


# --- Drawing ------------------------------------------------------------------------------------------------

static func cover(c: CanvasItem, t: Texture2D, into: Vector2, drift: Vector2, zoom: float = 1.04) -> void:
	var s: float = maxf(into.x / t.get_width(), into.y / t.get_height()) * zoom
	var full: Vector2 = t.get_size() * s
	c.draw_texture_rect(t, Rect2((into - full) * 0.5 + (full - into) * 0.5 * drift, full), false)


func _paint_back() -> void:
	var c: Control = _back
	cover(c, PLACE, size, Vector2(sin(_clock * 0.10), cos(_clock * 0.08)) * 0.9)
	c.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.035, 0.10, 0.34))
	Ink.band(c, Rect2(Vector2.ZERO, size), [[0.0, Color(Ink.NIGHT, 0.80)], [0.42, Color(Ink.NIGHT, 0.42)], [0.62, Color(Ink.NIGHT, 0.06)], [1.0, Color(Ink.NIGHT, 0.62)]])
	# the pillar
	var p: Rect2 = pillar().grow_individual(16.0, 0.0, 16.0, 0.0)
	Ink.band(c, p, [[0.0, Color("0a1024", 0.97)], [0.5, Color("1b2a54", 0.97)], [1.0, Color("0a1024", 0.97)]])
	Ink.cloth(c, p, 0.035)
	for x: float in [p.position.x, p.end.x]:
		c.draw_rect(Rect2(x - 5.0, 0.0, 10.0, size.y), Ink.GOLD_LO)
		c.draw_rect(Rect2(x - 1.5, 0.0, 3.0, size.y), Ink.GOLD_HI)
	for i: int in range(2):
		Ink.scroll(c, Vector2(p.position.x + 12.0 if i == 0 else p.end.x - 12.0, 12.0), 132.0, i, Color(Ink.GOLD, 0.62))
	var m: float = p.get_center().x
	Ink.gem(c, Vector2(m, 58.0), 26.0, Color("3b66b4"), Ink.GOLD_HI, 2.5)
	Ink.say(c, Ink.serif, Rect2(p.position.x + 20.0, 92.0, p.size.x - 40.0, 70.0), "拠 点", 54, Ink.GOLD_HI, 0.5, 8)
	Ink.say(c, Ink.bold, Rect2(p.position.x + 20.0, 164.0, p.size.x - 40.0, 40.0), "出撃 %d / %d" % [deployed.filter(ready_for_battle).size(), int(sheet["deploy_max"])], 30, Ink.ALLY, 0.5)
	Ink.say(c, Ink.serif, Rect2(p.position.x + 20.0, 200.0, p.size.x - 40.0, 44.0), Ink.money(link.camp.shop.gold) + " G", 34, Ink.GOLD_HI, 0.5)
	Ink.rule(c, Vector2(p.position.x + 26.0, 254.0), p.size.x - 52.0, Ink.GOLD)
	if mode == "shop":
		c.draw_rect(Rect2(p.end.x, 0.0, size.x - p.end.x, size.y), Color(Ink.NIGHT, 0.45))
		return
	# the wall behind the faces
	var g: Rect2 = Rect2(grid_at() - Vector2(10, 10), Vector2(PITCH * COLS + 19.0, PITCH * ceilf(float(Cast.ids.size()) / COLS) + 19.0))
	c.draw_rect(g, Color(Ink.NIGHT, 0.66))
	Ink.outline(c, Ink.cut(g, 10.0), Color(Ink.GOLD, 0.55), 1.5)


func _paint_cell(b: Tap, r: Rect2, _a: float, id: String) -> void:
	var box: Rect2 = r.grow(-3.0)
	var p: PackedVector2Array = Ink.cut(box, 12.0)
	var tone: Color = Cast.tint(id)
	Ink.blend(b, p, tone.lightened(0.22), tone.darkened(0.55))
	var t: Texture2D = Cast.thumbs.get(id)
	if t != null:
		var uv: PackedVector2Array = PackedVector2Array()
		var span: Vector2 = Vector2(0.46, 0.46 * float(t.get_width()) / float(t.get_height()))
		var at: Vector2 = _head(id) - span * Vector2(0.5, 0.48)
		at.y = maxf(at.y, 0.0)
		for v: Vector2 in p:
			uv.append(at + (v - box.position) / box.size * span)
		b.draw_polygon(p, PackedColorArray([Color.WHITE]), uv, t)
	var on: bool = ready_for_battle(id)
	if not on:
		b.draw_colored_polygon(p, Color(Ink.NIGHT, 0.36))
	var line: Color = Ink.GOLD_HI if b.lit else (Ink.GOLD if on else Color("5d6786"))
	Ink.outline(b, p, Color(Ink.NIGHT), 5.0)
	Ink.outline(b, p, line, 4.0 if b.lit else 2.0)
	if on:
		Ink.gem(b, box.position + Vector2(17.0, 17.0), 13.0, Ink.ALLY_FILL, Ink.GOLD_HI, 1.5)
	if b.lit:
		Ink.outline(b, Ink.cut(box.grow(-6.0), 9.0), Color(Ink.GOLD_HI, 0.55), 1.5)


## Where the face is in each picture, as a share of it; measured from the opaque outline once.
static var _heads: Dictionary = {}
static func _head(id: String) -> Vector2:
	if _heads.has(id):
		return _heads[id]
	var by_hand: Dictionary = {"elias": Vector2(0.44, 0.20), "bern": Vector2(0.50, 0.20), "oswin": Vector2(0.50, 0.17), "cassian": Vector2(0.50, 0.17), "satsuki": Vector2(0.48, 0.19), "saran": Vector2(0.48, 0.18), "vittorio": Vector2(0.42, 0.17), "rosalinde": Vector2(0.48, 0.17), "silas": Vector2(0.36, 0.13), "arnaud": Vector2(0.38, 0.15), "ganzorig": Vector2(0.42, 0.15), "einar": Vector2(0.40, 0.16), "farid": Vector2(0.42, 0.16), "milka": Vector2(0.47, 0.20), "namira": Vector2(0.52, 0.19), "octavia": Vector2(0.38, 0.17), "miriam": Vector2(0.44, 0.17), "rocco": Vector2(0.44, 0.15), "sakunosuke": Vector2(0.43, 0.13), "viola": Vector2(0.46, 0.16), "laila": Vector2(0.45, 0.17), "else": Vector2(0.42, 0.17), "marta": Vector2(0.45, 0.16), "irena": Vector2(0.42, 0.15), "leonhard": Vector2(0.44, 0.15), "chikage": Vector2(0.45, 0.17), "lieselotte": Vector2(0.44, 0.16), "finn": Vector2(0.44, 0.14), "therese": Vector2(0.42, 0.17), "alma": Vector2(0.42, 0.18), "lutz": Vector2(0.45, 0.19), "celia": Vector2(0.50, 0.19)}
	_heads[id] = by_hand.get(id, Vector2(0.45, 0.17))
	return _heads[id]


func _paint_front() -> void:
	var c: Control = _front
	if at_depot():
		return
	var r: Rect2 = panel()
	var who: Dictionary = record(chosen)
	Ink.plate(c, r, 1.0, 20.0, Ink.NAVY2, Ink.NIGHT, Ink.GOLD, 0.92)
	Ink.say(c, Ink.serif, Rect2(r.position.x + 26.0, r.position.y + 14.0, r.size.x - 52.0, 62.0), Cast.full_name(chosen), 44, Ink.PALE, 0.0, 6)
	Ink.say(c, Ink.serif, Rect2(r.position.x + 26.0, r.position.y + 84.0, 310.0, 48.0), who["job"], 34, Ink.GOLD_HI)
	if who["sample"]:
		Ink.badge(c, Vector2(r.position.x + 24.0, r.position.y + 134.0), "見本データ", "", Color("243560"), Ink.MUTED, 1.0, 44.0)
	else:
		var x: float = r.position.x + 26.0
		for f: String in who["ranks"]:
			Ink.icon(c, Ink.family_icon(f), Rect2(x, r.position.y + 138.0, 34.0, 34.0), Ink.family_tone(f))
			Ink.say(c, Ink.bold, Rect2(x + 40.0, r.position.y + 134.0, 40.0, 42.0), who["ranks"][f], 32, Ink.PALE)
			x += 88.0 if (who["ranks"] as Dictionary).size() < 4 else 72.0
	if mode == "roster" and rates and link.person(chosen) != null:
		Dossier.paint_rates(c, Rect2(r.position.x + 24.0, r.position.y + 202.0, r.size.x - 48.0, r.size.y - 336.0), link.person(chosen), link.camp.growth.mode)
	elif mode == "roster":
		_overview(c, r, who)
	# expression
	if face_prev.visible:
		var m: float = stage().get_center().x
		var y: float = size.y - 122.0
		Ink.plate(c, Rect2(m - 108.0, y, 216.0, 76.0), 1.0, 14.0)
		var f: Array = Cast.faces(chosen)
		Ink.say(c, Ink.serif, Rect2(m - 100.0, y + 2.0, 200.0, 44.0), Cast.face_word(bust.face), 34, Ink.PALE, 0.5)
		for i: int in range(f.size()):
			Ink.gem(c, Vector2(m + (float(i) - float(f.size() - 1) * 0.5) * 26.0, y + 58.0), 7.0, Ink.GOLD_HI if f[i] == bust.face else Color("2b3558"), Ink.GOLD, 1.2)


func _overview(c: Control, r: Rect2, who: Dictionary) -> void:
	var x: float = r.position.x + 24.0
	var y: float = r.position.y + 200.0
	var w: float = r.size.x - 48.0
	var st: Dictionary = who["stats"]
	Ink.say(c, Ink.bold, Rect2(x, y + 6.0, 50.0, 56.0), "HP", 32, Ink.ALLY)
	Ink.say(c, Ink.serif, Rect2(x + 56.0, y, 96.0, 64.0), str(int(st["hp"])), 56, Ink.PALE, 0.5, 6)
	if who["level"] > 0:
		Ink.say(c, Ink.serif, Rect2(x + 164.0, y, 110.0, 64.0), "Lv %d" % who["level"], 38, Ink.GOLD_HI, 0.5, 6)
		Ink.say(c, Ink.bold, Rect2(x + 286.0, y + 4.0, w - 292.0, 34.0), "経験値 %d / 100" % who["exp"], 28, Ink.MUTED, 1.0)
		Ink.bar(c, Rect2(x + 290.0, y + 46.0, w - 296.0, 10.0), float(who["exp"]), 100.0, -1.0, Ink.GOLD, 0.0)
	y += 72.0
	var col: float = w / 4.0
	for i: int in range(STATS.size()):
		var at: Vector2 = Vector2(x + col * float(i % 4), y + 78.0 * floorf(float(i) / 4.0))
		if i % 4 > 0:
			c.draw_rect(Rect2(at.x - 1.0, at.y + 10.0, 1.5, 54.0), Color(Ink.GOLD, 0.3))
		var v: int = int(st[STATS[i][0]])
		Ink.say(c, Ink.bold, Rect2(at.x + 8.0, at.y + 8.0, 60.0, 58.0), STATS[i][1], 28, Ink.MUTED)
		Ink.say(c, Ink.serif, Rect2(at.x + 68.0, at.y + 4.0, col - 76.0, 64.0), str(v), 46, Ink.GOLD_HI if v >= 12 else Ink.PALE, 1.0, 6)
	# arts and weapon in hand
	var y2: float = r.position.y + 744.0
	Ink.rule(c, Vector2(x, y2), w, Color(Ink.GOLD, 0.6))
	Ink.say(c, Ink.bold, Rect2(x, y2 + 6.0, 90.0, 46.0), "戦技", 28, Ink.MUTED)
	var names: PackedStringArray = PackedStringArray()
	for a: String in who["arts"]:
		names.append("%s（耐久 %d）" % [_arts[a]["name"], int(_arts[a]["cost"])])
	Ink.say(c, Ink.serif, Rect2(x + 92.0, y2 + 6.0, w - 92.0, 46.0), "　".join(names) if not names.is_empty() else "なし", 32, Ink.PALE if not names.is_empty() else Ink.MUTED)


func slot_box(b: Tap, r: Rect2, on: bool) -> void:
	var p: PackedVector2Array = Ink.cut(r.grow(-2.0), 12.0)
	Ink.blend(b, p, Color(Color("8a6a2e") if on else Color("22335f"), 0.62), Color(Color("4a3412") if on else Color("101a36"), 0.72))
	Ink.outline(b, p, Ink.GOLD_HI if on else Color(Ink.GOLD_LO, 0.9), 2.0)


func _paint_row(b: Tap, r: Rect2, _a: float, i: int) -> void:
	var who: Dictionary = record(chosen)
	match mode:
		"roster":
			_paint_shelf(b, r, i, who)
		"gear":
			_paint_gear(b, r, i, who)
		"skill":
			_paint_skill(b, r, i, who)


## A whole shelf at once: six belongings or five skills. A tap opens the full list.
func _paint_shelf(b: Tap, r: Rect2, i: int, who: Dictionary) -> void:
	slot_box(b, r, false)
	Ink.say(b, Ink.bold, Rect2(r.position.x + 16.0, r.position.y + 8.0, 300.0, 40.0), "装備　5＋1" if i == 0 else "スキル　5", 28, Ink.MUTED)
	Ink.icon(b, "next", Rect2(r.end.x - 42.0, r.position.y + 12.0, 26.0, 26.0), Ink.GOLD)
	var n: int = 6 if i == 0 else 5
	var step: float = (r.size.x - 24.0) / float(n)
	for k: int in range(n):
		var p: Vector2 = Vector2(r.position.x + 12.0 + step * (float(k) + 0.5), r.position.y + 94.0)
		if i == 0 and k == 5:
			b.draw_rect(Rect2(p.x - step * 0.5, p.y - 34.0, 1.5, 68.0), Color(Ink.GOLD, 0.5))
			if who["accessory"] != "":
				Ink.medal(b, p, 36.0, trinket_icon(who["accessory"]), Color("ffe0a0"))
				continue
		if i == 0 and k < (who["items"] as Array).size():
			var d: Dictionary = link.definition(who["items"][k]["id"])
			var held: bool = k == in_hand()
			thing_medal(b, p, 36.0, who["items"][k]["id"], Ink.GOLD_HI if held else Ink.GOLD_LO)
			if held:
				Ink.gem(b, p + Vector2(26.0, -26.0), 11.0, Ink.ALLY_FILL, Ink.GOLD_HI, 1.5)
		elif i == 1 and k < (who["skills"] as Array).size():
			Ink.gem(b, p, 40.0, [Color("7a5a1e"), Color("2c5fa8"), Color("2b3e74")][mini(k, 2)], Ink.GOLD_HI if k < 2 else Ink.GOLD, 2.0)
			Ink.icon(b, ["crown", "helm", "star"][mini(k, 2)], Rect2(p - Vector2(19, 19), Vector2(38, 38)), Ink.PALE)
		else:
			b.draw_arc(p, 32.0, 0.0, TAU, 48, Color(Ink.GOLD_LO, 0.8), 2.0, true)


func in_hand() -> int:
	return link.in_hand(chosen) if link.person(chosen) != null else 0


## The medal of anything that can be owned.
func thing_medal(c: CanvasItem, at: Vector2, r: float, id: String, line: Color = Ink.GOLD) -> void:
	var d: Dictionary = link.definition(id)
	if d.has("family"):
		Ink.medal(c, at, r, Ink.family_icon(d["family"]), Ink.family_tone(d["family"]), 1.0, line)
	elif link.catalog.accessories.has(id):
		Ink.medal(c, at, r, trinket_icon(id), Color("ffe0a0"), 1.0, line)
	else:
		Ink.medal(c, at, r, Ink.tool_icon(id), Ink.tool_tone(id), 1.0, line)


func trinket_icon(id: String) -> String:
	return "ring" if id.ends_with("ring") else "shield"


func trinket_words(d: Dictionary) -> String:
	var out: PackedStringArray = PackedStringArray()
	for k: String in d.get("bonus", {}):
		for s: Array in STATS:
			if s[0] == k:
				out.append("%s %+d" % [s[1], int(d["bonus"][k])])
	if d.has("regen"):
		out.append("毎ターン HP %+d" % int(d["regen"]))
	if d.has("miracle"):
		out.append("致命傷を一度だけ耐える")
	if d.has("guard"):
		out.append("%s特効を防ぐ" % {"armor": "重装", "flier": "飛行", "cavalry": "騎馬"}[d["guard"]])
	return "　".join(out)


func _paint_gear(b: Tap, r: Rect2, i: int, who: Dictionary) -> void:
	var items: Array = who["items"]
	var on: bool = i < items.size() and i == in_hand()
	slot_box(b, r, row == i)
	var p: Vector2 = Vector2(r.position.x + 54.0, r.get_center().y)
	var x: float = r.position.x + 104.0
	var w: float = r.end.x - 14.0 - x
	if i == 5:
		var d: Dictionary = _trinkets.get(who["accessory"], link.catalog.accessories.get(who["accessory"], {}))
		if d.is_empty():
			_empty(b, p, x, r, "装身具の枠")
			return
		Ink.medal(b, p, 38.0, trinket_icon(who["accessory"]), Color("ffe0a0"))
		Ink.say(b, Ink.serif, Rect2(x, r.position.y + 10.0, w - 120.0, 48.0), d["name"], 36, Ink.PALE)
		Ink.say(b, Ink.bold, Rect2(r.end.x - 130.0, r.position.y + 10.0, 112.0, 48.0), "装身具", 28, Ink.GOLD, 1.0)
		Ink.say(b, Ink.bold, Rect2(x, r.position.y + 60.0, w, 42.0), trinket_words(d), 28, Ink.MUTED)
		return
	if i >= items.size():
		_empty(b, p, x, r, "空き")
		return
	var d: Dictionary = link.definition(items[i]["id"])
	if not d.has("family"):
		thing_medal(b, p, 38.0, items[i]["id"])
		Ink.say(b, Ink.serif, Rect2(x, r.position.y + 10.0, w - 176.0, 48.0), d["name"], 36, Ink.PALE)
		Ink.say(b, Ink.bold, Rect2(r.end.x - 178.0, r.position.y + 10.0, 160.0, 48.0), "残り %d" % int(items[i]["uses"]), 30, Ink.GOLD_HI, 1.0)
		Ink.say(b, Ink.bold, Rect2(x, r.position.y + 60.0, w, 42.0), link.tool_words(items[i]["id"]), 28, Ink.MUTED)
		return
	Ink.medal(b, p, 38.0, Ink.family_icon(d["family"]), Ink.family_tone(d["family"]), 1.0, Ink.GOLD_HI if on else Ink.GOLD)
	Ink.say(b, Ink.serif, Rect2(x, r.position.y + 10.0, w - 176.0, 48.0), d["name"], 36, Ink.PALE)
	if on:
		Ink.badge(b, Vector2(r.end.x - 196.0, r.position.y + 13.0), "装備", "", Ink.ALLY_FILL, Ink.ALLY, 1.0, 42.0)
	Ink.say(b, Ink.bold, Rect2(r.end.x - 98.0, r.position.y + 10.0, 80.0, 48.0), str(int(items[i]["uses"])), 34, Ink.GOLD_HI if int(items[i]["uses"]) > 5 else Ink.FOE, 1.0)
	var reach: String = str(int(d["min"])) if int(d["min"]) == int(d["max"]) else "%d–%d" % [int(d["min"]), int(d["max"])]
	var parts: Array = [["威力", str(int(d["might"]))], ["命中", str(int(d["hit"]))], ["重さ", str(int(d["weight"]))], ["射程", reach]]
	var used: float = 0.0
	for q: Array in parts:
		used += Ink.wide(Ink.bold, q[0], 28) + Ink.wide(Ink.bold, q[1], 28) + 5.0
	var gap: float = minf(26.0, (w - used) / 3.0)
	var at: float = x
	for q: Array in parts:                      # dim label, bright number, evenly spread
		at += Ink.say(b, Ink.bold, Rect2(at, r.position.y + 60.0, 70.0, 42.0), q[0], 28, Ink.MUTED) + 5.0
		at += Ink.say(b, Ink.bold, Rect2(at, r.position.y + 60.0, 70.0, 42.0), q[1], 28, Ink.PALE) + gap


func _paint_skill(b: Tap, r: Rect2, i: int, who: Dictionary) -> void:
	slot_box(b, r, row == i)
	var p: Vector2 = Vector2(r.position.x + 54.0, r.get_center().y)
	var x: float = r.position.x + 104.0
	var w: float = r.end.x - 14.0 - x
	if i == 5:
		Ink.medal(b, p, 38.0, "battle", Color("ffcf8f"))
		var names: PackedStringArray = PackedStringArray()
		for a: String in who["arts"]:
			names.append(_arts[a]["name"])
		Ink.say(b, Ink.serif, Rect2(x, r.position.y + 10.0, w - 110.0, 48.0), "、".join(names) if not names.is_empty() else "戦技なし", 36, Ink.PALE if not names.is_empty() else Ink.MUTED)
		Ink.say(b, Ink.bold, Rect2(r.end.x - 118.0, r.position.y + 10.0, 100.0, 48.0), "戦技", 28, Ink.GOLD, 1.0)
		Ink.say(b, Ink.bold, Rect2(x, r.position.y + 60.0, w, 42.0), "武器の熟練で覚え、3つまで装備", 28, Ink.MUTED)
		return
	var kind: String = ["固有", "兵種", "自由枠", "自由枠", "自由枠"][i]
	if i >= (who["skills"] as Array).size():
		_empty(b, p, x, r, says if row == i and says != "" else kind + "　空き")
		return
	Ink.gem(b, p, 42.0, [Color("7a5a1e"), Color("2c5fa8"), Color("2b3e74")][mini(i, 2)], Ink.GOLD_HI, 2.0)
	Ink.icon(b, ["crown", "helm", "star"][mini(i, 2)], Rect2(p - Vector2(20, 20), Vector2(40, 40)), Ink.PALE)
	var side: String = kind if i != 1 or who["way"] == "" else kind + "　" + who["way"]
	var wide: float = Ink.wide(Ink.bold, side, 28) + 8.0
	Ink.say(b, Ink.serif, Rect2(x, r.position.y + 10.0, w - wide - 8.0, 48.0), who["skills"][i], 36, Ink.PALE)
	Ink.say(b, Ink.bold, Rect2(r.end.x - 18.0 - wide, r.position.y + 10.0, wide, 48.0), side, 28, Ink.GOLD, 1.0)
	if who.has("powers"):
		var one: Dictionary = who["powers"][i]
		Ink.say(b, Ink.bold, Rect2(x, r.position.y + 60.0, w, 42.0), one["words"] if one["works"] else "この効果は戦闘では未対応です", 28, Ink.PALE if one["works"] else Ink.WARN)
		return
	Ink.say(b, Ink.bold, Rect2(x, r.position.y + 60.0, w, 42.0), "仲間に加わると効果を確かめられます", 28, Ink.MUTED)


func _empty(b: Tap, p: Vector2, x: float, r: Rect2, words: String) -> void:
	b.draw_arc(p, 34.0, 0.0, TAU, 48, Color(Ink.GOLD_LO, 0.8), 2.0, true)
	Ink.say(b, Ink.serif, Rect2(x, r.position.y, r.end.x - 18.0 - x, r.size.y), words, 32, Color(Ink.MUTED, 0.75))
