extends Control
## Screen 2, the camp between battles in the manner of Path of Radiance: a carved pillar of commands on the left over a
## painted place, then everybody at a glance, the chosen person in full, and their record on the right.

signal go(where: String)

const Ink := preload("res://scenes/ch01_playable_hd2d/kit/ink.gd")
const Tap := preload("res://scenes/ch01_playable_hd2d/kit/tap.gd")
const Safe := preload("res://scenes/ch01_playable_hd2d/kit/safe.gd")
const Cast := preload("res://scenes/ch01_playable_hd2d/kit/cast.gd")
const Bust := preload("res://scenes/ch01_playable_hd2d/kit/bust.gd")
const PLACE: Texture2D = preload("res://scenes/ch01_playable_hd2d/art/camp.res")
const DATA: String = "res://data/"
const COLS: int = 4
const PITCH: float = 113.0
const MENU: Array = [["roster", "部隊編成", "helm"], ["gear", "装備", "bag"], ["skill", "スキル", "star"], ["talk", "支援会話", "talk"], ["chart", "戦況図", "map"], ["battle", "出撃", "flag"]]
const STATS: Array = [["str", "力"], ["mag", "魔力"], ["skl", "技"], ["spd", "速さ"], ["lck", "幸運"], ["def", "守備"], ["res", "魔防"], ["mov", "移動"]]

var party: Dictionary = {}               ## person -> unit of the chapter as the battle will field it (scripts/core)
var sheet: Dictionary = {}               ## data/chapter_screens.json
var chosen: String = "elias"
var mode: String = "roster"
var row: int = -1
var deployed: Array = []
var equipped: Dictionary = {}            ## id -> slot
var menu: Dictionary = {}
var cells: Dictionary = {}
var rows: Array[Tap] = []
var face_prev: Tap
var face_next: Tap
var deploy: Tap
var bust: Bust = Bust.new()
var _back: Control = Control.new()
var _front: Control = Control.new()
var _records: Dictionary = {}
var _weapons: Dictionary = {}
var _trinkets: Dictionary = {}
var _arts: Dictionary = {}
var _titles: Dictionary = {}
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
		var b: Tap = Tap.make(Tap.Look.MENU if m[0] != "battle" else Tap.Look.GOLD, m[1], m[2], 38)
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
	for b: Tap in [face_prev, face_next, deploy]:
		add_child(b)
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
	var y: float = 232.0
	for m: Array in MENU:
		menu[m[0]].place(Rect2(p.position.x + 6.0, y, p.size.x - 12.0, 116.0))
		menu[m[0]].inset = Vector4(0, 6, 0, 6)
		y += 128.0 if m[0] != "chart" else 144.0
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
	_seat_rows()
	_seat_bust()
	_front.queue_redraw()
	_back.queue_redraw()


func _seat_rows() -> void:
	var r: Rect2 = panel()
	for i: int in range(6):
		rows[i].visible = mode != "roster" or i < 2
		match mode:
			"roster":
				if i < 2:
					rows[i].place(Rect2(r.position.x + 14.0, r.position.y + 440.0 + 164.0 * float(i), r.size.x - 28.0, 158.0))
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
	_seat_rows()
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
	var many: bool = Cast.faces(id).size() > 1
	face_prev.visible = many
	face_next.visible = many
	_note_deploy()
	for b: Tap in rows:
		b.queue_redraw()
	_front.queue_redraw()


func turn_face(step: int) -> void:
	var f: Array = Cast.faces(chosen)
	bust.show_person(chosen, f[posmod(f.find(bust.face) + step, f.size())])
	_front.queue_redraw()


func toggle_deploy() -> void:
	pass                                    # chapter 1 is fought by the first six; the others wait for theirs


func _note_deploy() -> void:
	var on: bool = chosen in deployed
	deploy.set_lit(on)
	deploy.symbol = "crown" if chosen == "elias" else ("check" if on else "")
	deploy.set_words("必ず出撃" if chosen == "elias" else ("出撃" if on else "この章は待機"))
	deploy.px = 28
	deploy.enable(on)
	deploy.queue_redraw()


func tap_row(i: int) -> void:
	if mode == "roster":
		press("gear" if i == 0 else "skill")
		return
	row = i if row != i else -1
	var r: Dictionary = record(chosen)
	if mode == "gear" and i < (r["items"] as Array).size() and (r["sample"] or not (party[chosen] as RefCounted).weapon(i).is_empty()):
		equipped[chosen] = i
	for b: Tap in rows:
		b.queue_redraw()


func key(e: InputEventKey) -> bool:
	var i: int = Cast.ids.find(chosen)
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
			toggle_deploy()
			return true
		KEY_Q, KEY_E:
			var tabs: Array = ["roster", "gear", "skill"]
			press(tabs[posmod(tabs.find(mode) + (1 if e.keycode == KEY_E else -1), 3)])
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
	var r: Dictionary = {"sample": true, "job": "兵種未登録", "stats": {}, "items": [], "accessory": "", "skills": [], "arts": [], "ranks": {}}
	if (sheet["heroes"] as Dictionary).has(id):
		var h: Dictionary = sheet["heroes"][id]
		var unit: RefCounted = party[id]
		r["sample"] = false
		r["stats"] = unit.stats
		for item: Dictionary in unit.inventory:
			r["items"].append(item["id"])
		r["arts"] = unit.arts
		for f: String in unit.job.families:
			var rank: String = _rank(unit, f)
			if rank != "":
				r["ranks"][f] = rank
		r["accessory"] = unit.accessory_id
		r["skills"] = h["skills"]
	elif (sheet["people"] as Dictionary).has(id):
		var p: Dictionary = sheet["people"][id]
		r["job"] = p["job"]
		r["stats"] = p["stats"]
		r["items"] = p["kit"]
		r["accessory"] = p["accessory"]
		r["skills"] = p["skills"]
		for w: String in p["kit"]:
			r["ranks"][_weapons[w]["family"]] = _weapons[w]["rank"]
	r["job"] = Cast.people[id].get("class_ja", r["job"])
	_records[id] = r
	return r


static func _rank(unit: RefCounted, family: String) -> String:
	var best: String = ""
	var steps: Dictionary = unit.data.rules.rank_thresholds
	for k: String in steps:
		if unit.proficiency.has(family) and float(unit.proficiency[family]) >= float(steps[k]) and (best == "" or float(steps[k]) > float(steps[best])):
			best = k
	return best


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
	Ink.say(c, Ink.bold, Rect2(p.position.x + 20.0, 164.0, p.size.x - 40.0, 40.0), "出撃 %d / %d" % [deployed.size(), int(sheet["deploy_max"])], 30, Ink.ALLY, 0.5)
	Ink.rule(c, Vector2(p.position.x + 26.0, 216.0), p.size.x - 52.0, Ink.GOLD)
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
	var on: bool = id in deployed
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
			if x > r.position.x + 290.0:
				break
			Ink.icon(c, Ink.family_icon(f), Rect2(x, r.position.y + 138.0, 34.0, 34.0), Ink.family_tone(f))
			Ink.say(c, Ink.bold, Rect2(x + 40.0, r.position.y + 134.0, 40.0, 42.0), who["ranks"][f], 32, Ink.PALE)
			x += 88.0
	if mode == "roster":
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
	Ink.bar(c, Rect2(x + 170.0, y + 26.0, w - 176.0, 14.0), float(st["hp"]), float(st["hp"]), -1.0, Color("4fb4ff"), 0.0)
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
	var y2: float = r.position.y + 772.0
	Ink.rule(c, Vector2(x, y2), w, Color(Ink.GOLD, 0.6))
	Ink.say(c, Ink.bold, Rect2(x, y2 + 14.0, 90.0, 46.0), "戦技", 28, Ink.MUTED)
	var names: PackedStringArray = PackedStringArray()
	for a: String in who["arts"]:
		names.append("%s（耐久 %d）" % [_arts[a]["name"], int(_arts[a]["cost"])])
	Ink.say(c, Ink.serif, Rect2(x + 92.0, y2 + 14.0, w - 92.0, 46.0), "　".join(names) if not names.is_empty() else "なし", 32, Ink.PALE if not names.is_empty() else Ink.MUTED)


func _slot_box(b: Tap, r: Rect2, on: bool) -> void:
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
	_slot_box(b, r, false)
	Ink.say(b, Ink.bold, Rect2(r.position.x + 16.0, r.position.y + 8.0, 300.0, 40.0), "装備　5＋1" if i == 0 else "スキル　5", 28, Ink.MUTED)
	Ink.icon(b, "next", Rect2(r.end.x - 42.0, r.position.y + 12.0, 26.0, 26.0), Ink.GOLD)
	var n: int = 6 if i == 0 else 5
	var step: float = (r.size.x - 24.0) / float(n)
	for k: int in range(n):
		var p: Vector2 = Vector2(r.position.x + 12.0 + step * (float(k) + 0.5), r.position.y + 100.0)
		if i == 0 and k == 5:
			b.draw_rect(Rect2(p.x - step * 0.5, p.y - 34.0, 1.5, 68.0), Color(Ink.GOLD, 0.5))
			if who["accessory"] != "":
				Ink.medal(b, p, 36.0, _trinket_icon(who["accessory"]), Color("ffe0a0"))
				continue
		if i == 0 and k < (who["items"] as Array).size():
			var d: Dictionary = _weapons[who["items"][k]]
			Ink.medal(b, p, 36.0, Ink.family_icon(d["family"]), Ink.family_tone(d["family"]), 1.0, Ink.GOLD_HI if k == equipped.get(chosen, 0) else Ink.GOLD_LO)
			if k == equipped.get(chosen, 0):
				Ink.gem(b, p + Vector2(26.0, -26.0), 11.0, Ink.ALLY_FILL, Ink.GOLD_HI, 1.5)
		elif i == 1 and k < (who["skills"] as Array).size():
			Ink.gem(b, p, 40.0, [Color("7a5a1e"), Color("2c5fa8"), Color("2b3e74")][mini(k, 2)], Ink.GOLD_HI if k < 2 else Ink.GOLD, 2.0)
			Ink.icon(b, ["crown", "helm", "star"][mini(k, 2)], Rect2(p - Vector2(19, 19), Vector2(38, 38)), Ink.PALE)
		else:
			b.draw_arc(p, 32.0, 0.0, TAU, 48, Color(Ink.GOLD_LO, 0.8), 2.0, true)


func _trinket_icon(id: String) -> String:
	return "ring" if id.ends_with("ring") else "shield"


func _trinket_words(d: Dictionary) -> String:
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
	var on: bool = i < items.size() and i == int(equipped.get(chosen, 0))
	_slot_box(b, r, on)
	var p: Vector2 = Vector2(r.position.x + 54.0, r.get_center().y)
	var x: float = r.position.x + 104.0
	var w: float = r.end.x - 14.0 - x
	if i == 5:
		var d: Dictionary = _trinkets.get(who["accessory"], {})
		if d.is_empty():
			_empty(b, p, x, r, "装身具の枠")
			return
		Ink.medal(b, p, 38.0, _trinket_icon(who["accessory"]), Color("ffe0a0"))
		Ink.say(b, Ink.serif, Rect2(x, r.position.y + 10.0, w - 120.0, 48.0), d["name"], 36, Ink.PALE)
		Ink.say(b, Ink.bold, Rect2(r.end.x - 130.0, r.position.y + 10.0, 112.0, 48.0), "装身具", 28, Ink.GOLD, 1.0)
		Ink.say(b, Ink.bold, Rect2(x, r.position.y + 60.0, w, 42.0), _trinket_words(d), 28, Ink.MUTED)
		return
	if i >= items.size():
		_empty(b, p, x, r, "空き")
		return
	var d: Dictionary = _weapons[items[i]]
	Ink.medal(b, p, 38.0, Ink.family_icon(d["family"]), Ink.family_tone(d["family"]), 1.0, Ink.GOLD_HI if on else Ink.GOLD)
	Ink.say(b, Ink.serif, Rect2(x, r.position.y + 10.0, w - 176.0, 48.0), d["name"], 36, Ink.PALE)
	if on:
		Ink.badge(b, Vector2(r.end.x - 196.0, r.position.y + 13.0), "装備", "", Ink.ALLY_FILL, Ink.ALLY, 1.0, 42.0)
	Ink.say(b, Ink.bold, Rect2(r.end.x - 98.0, r.position.y + 10.0, 80.0, 48.0), str(int(d["uses"])), 34, Ink.GOLD_HI, 1.0)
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
	_slot_box(b, r, row == i)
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
		_empty(b, p, x, r, kind + "　空き")
		return
	Ink.gem(b, p, 42.0, [Color("7a5a1e"), Color("2c5fa8"), Color("2b3e74")][mini(i, 2)], Ink.GOLD_HI, 2.0)
	Ink.icon(b, ["crown", "helm", "star"][mini(i, 2)], Rect2(p - Vector2(20, 20), Vector2(40, 40)), Ink.PALE)
	Ink.say(b, Ink.serif, Rect2(x, r.position.y + 10.0, w - 110.0, 48.0), who["skills"][i], 36, Ink.PALE)
	Ink.say(b, Ink.bold, Rect2(r.end.x - 118.0, r.position.y + 10.0, 100.0, 48.0), kind, 28, Ink.GOLD, 1.0)
	Ink.say(b, Ink.bold, Rect2(x, r.position.y + 60.0, w, 42.0), ["この人だけの力。外せない", "いまの兵種でいる間だけ働く", "兵種を極めて得た力を付け替える"][mini(i, 2)], 28, Ink.MUTED)


func _empty(b: Tap, p: Vector2, x: float, r: Rect2, words: String) -> void:
	b.draw_arc(p, 34.0, 0.0, TAU, 48, Color(Ink.GOLD_LO, 0.8), 2.0, true)
	Ink.say(b, Ink.serif, Rect2(x, r.position.y, r.end.x - 18.0 - x, r.size.y), words, 32, Color(Ink.MUTED, 0.75))
