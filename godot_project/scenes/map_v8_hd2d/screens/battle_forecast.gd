extends Control
## The forecast: our side blue on the left, the other side red on the right, the exchange in the middle, blow by blow.
## It only shows a model (see model_of) and sends commands; every number comes from the rules engine.

signal command(key: String)

const Ink := preload("res://scenes/map_v8_hd2d/kit/ink.gd")
const Tap := preload("res://scenes/map_v8_hd2d/kit/tap.gd")
const Safe := preload("res://scenes/map_v8_hd2d/kit/safe.gd")
const Bust := preload("res://scenes/map_v8_hd2d/kit/bust.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Battle := preload("res://scripts/core/battle.gd")
const Actions := preload("res://scripts/core/battle_actions.gd")

const TOP: float = 712.0
const HEAD: float = 132.0

var model: Dictionary = {}
var go: Tap
var back: Tap
var older: Tap
var newer: Tap
var _left: Bust = Bust.new()
var _right: Bust = Bust.new()
var _ink: Control = Control.new()
var _k: float = 0.0
var _t: float = 0.0
var _clock: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for b: Bust in [_left, _right]:
		add_child(b)
		b.set_foot(0.80)
	_left.set_rim(Color(1.0, 0.78, 0.50, 0.55), Vector2(1.0, -0.7))
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.name = "Plates"
	_ink.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ink.draw.connect(_paint)
	add_child(_ink)
	go = _key(Tap.make(Tap.Look.GOLD, "攻撃", "battle", 44), "confirm")
	back = _key(Tap.make(Tap.Look.PLAIN, "戻る", "back", 30), "back")
	older = _key(Tap.make(Tap.Look.ARROW, "", "prev"), "weapon_prev")
	newer = _key(Tap.make(Tap.Look.ARROW, "", "next"), "weapon_next")
	resized.connect(_seat)
	visible = false


func _key(b: Tap, key: String) -> Tap:
	add_child(b)
	b.pressed.connect(func() -> void: command.emit(key))
	return b


func side_width() -> float:
	return clampf(size.x * 0.365, 690.0, 800.0)


func _seat() -> void:
	var s: Rect2 = Safe.rect(self)
	var w: float = side_width()
	var mid: Rect2 = Rect2(w + 14.0, TOP + 6.0, size.x - w * 2.0 - 28.0, 116.0)
	back.place(Rect2(mid.position, Vector2(150.0, 116.0)))
	go.place(Rect2(mid.position.x + 160.0, mid.position.y, mid.size.x - 160.0, 116.0))
	older.place(Rect2(s.position.x - 12.0, TOP + 10.0, 112.0, 112.0))
	newer.place(Rect2(w - 128.0, TOP + 10.0, 112.0, 112.0))


func open(m: Dictionary) -> void:
	var fresh: bool = model.is_empty() or model["id"] != m["id"]
	model = m
	if fresh:
		_t = 0.0
	go.set_words(m["verb"])
	go.symbol = m["verb_icon"]
	older.visible = int(m["choices"]) > 1
	newer.visible = older.visible
	_face(_left, m["left"], false)
	_face(_right, m["right"], true)
	_seat()
	_ink.queue_redraw()


func close() -> void:
	model = {}


func _face(b: Bust, who: Dictionary, right: bool) -> void:
	var h: float = 584.0                          # hair stays below the terrain plates
	if who["figure"].is_empty():
		b.region = Rect2(0.0, 0.0, 1.0, 0.72)
		b.size = Vector2(h * 683.0 / (1024.0 * 0.72), h)
		b.flip = right != bool(who["looks_left"])
		if not right and bool(who["looks_left"]):
			b.flip = false                        # the official picture is never mirrored for ourselves
		b.show_person(who["person"], who["face"])
	else:
		var c: Rect2 = who["figure"]["cell"]
		b.flip = right
		b.size = c.size * roundf(h / c.size.y)
		b.show_figure(who["figure"]["sheet"], c)


func _process(delta: float) -> void:
	_clock += delta
	var goal: float = 0.0 if model.is_empty() else 1.0
	_k = move_toward(_k, goal, delta * 5.5)
	visible = _k > 0.0
	if not visible:
		return
	_t += delta
	var e: float = Ink.ease_out(_k)
	modulate.a = e
	var slide: float = (1.0 - e) * 120.0
	_left.position = Vector2(Safe.rect(self).position.x - 70.0 - slide, TOP + 40.0 - _left.size.y)
	_right.position = Vector2(size.x - Safe.rect(self).position.x + 50.0 - _right.size.x + slide, TOP + 40.0 - _right.size.y)
	for b: Tap in [go, back, older, newer]:
		b.mouse_filter = Control.MOUSE_FILTER_STOP if goal > 0.0 else Control.MOUSE_FILTER_IGNORE
	_ink.queue_redraw()


func covers(p: Vector2) -> bool:
	return not model.is_empty() and p.y > TOP


# --- Drawing ------------------------------------------------------------------------------------------------

func _paint() -> void:
	if model.is_empty():
		return
	var w: float = side_width()
	_ink.draw_polygon(PackedVector2Array([Vector2(0, 560), Vector2(size.x, 560), Vector2(size.x, 1080), Vector2(0, 1080)]), PackedColorArray([Color(Ink.NIGHT, 0.0), Color(Ink.NIGHT, 0.0), Color(Ink.NIGHT, 0.72), Color(Ink.NIGHT, 0.72)]))
	_side(model["left"], 0.0, w, false)
	_side(model["right"], size.x - w, w, true)
	_order(Rect2(w + 14.0, TOP + 128.0, size.x - w * 2.0 - 28.0, size.y - TOP - 128.0 - 14.0))


func _side(m: Dictionary, x: float, w: float, right: bool) -> void:
	var c: Control = _ink
	var s: Rect2 = Safe.rect(self)
	var ally: bool = m["ally"]
	var fill: Color = Ink.ALLY_FILL if ally else Ink.FOE_FILL
	var deep: Color = Ink.ALLY_DEEP if ally else Ink.FOE_DEEP
	var line: Color = Ink.ALLY if ally else Ink.FOE
	var head: Rect2 = Rect2(x, TOP, w, HEAD)
	var body: Rect2 = Rect2(x, TOP + HEAD, w, size.y - TOP - HEAD)
	# header
	Ink.blend(c, PackedVector2Array([head.position, Vector2(head.end.x, head.position.y), head.end, Vector2(head.position.x, head.end.y)]), Color(fill, 0.97), Color(deep, 0.97))
	Ink.cloth(c, head, 0.045)
	var inner: float = head.end.x if not right else head.position.x
	Ink.scroll(c, Vector2(inner, head.position.y), 120.0, 1 if not right else 0, Color(Ink.GOLD, 0.55))
	for y: float in [head.position.y, head.end.y]:
		c.draw_rect(Rect2(x, y - 2.5, w, 5.0), Ink.GOLD_LO)
		c.draw_rect(Rect2(x, y - 1.0, w, 2.0), Ink.GOLD_HI)
	var l: float = maxf(x, s.position.x)
	var r: float = minf(x + w, s.end.x)
	Ink.say(c, Ink.serif, Rect2(l + 104.0, TOP + 5.0, r - l - 208.0, 58.0), m["name"], 42, Ink.PALE, 0.5, 6)
	_weapon(m, Rect2(l + 104.0, TOP + 64.0, r - l - 208.0, 62.0))
	# body
	Ink.blend(c, PackedVector2Array([body.position, Vector2(body.end.x, body.position.y), body.end, Vector2(body.position.x, body.end.y)]), Color("121c3a", 0.95), Color(Ink.NIGHT, 0.98))
	Ink.cloth(c, body, 0.022)
	c.draw_rect(Rect2(inner - 1.0, body.position.y, 2.0, body.size.y), Color(Ink.GOLD, 0.7))
	var a: float = l + 20.0
	var b: float = r - 20.0
	# life
	var y1: float = body.position.y + 10.0
	Ink.say(c, Ink.bold, Rect2(a, y1 + 18.0, 48.0, 40.0), "HP", 30, line)
	Ink.say(c, Ink.serif, Rect2(a + 52.0, y1, 92.0, 72.0), str(m["hp"]), 66, Ink.PALE, 0.5, 6)
	var bar: Rect2 = Rect2(a + 160.0, y1 + 32.0, b - a - 160.0 - 140.0, 18.0)
	var after: float = lerpf(float(m["hp"]), float(m["after"]), Ink.ease_out(_t * 2.2))
	Ink.bar(c, bar, float(m["hp"]), float(m["hp_max"]), after, Color("4fb4ff") if ally else Color("ff6b52"), _clock)
	var tip: float = bar.position.x + bar.size.x * clampf(after / float(m["hp_max"]), 0.0, 1.0)
	c.draw_colored_polygon(PackedVector2Array([Vector2(tip - 9.0, bar.position.y - 17.0), Vector2(tip + 9.0, bar.position.y - 17.0), Vector2(tip, bar.position.y - 4.0)]), Ink.PALE)
	var changed: bool = int(m["after"]) != int(m["hp"])
	var tone: Color = Ink.PALE if not changed else (Ink.GOOD if int(m["after"]) > int(m["hp"]) else Ink.WARN)
	Ink.icon(c, "next", Rect2(b - 132.0, y1 + 24.0, 30.0, 30.0), tone)
	if int(m["after"]) <= 0:
		Ink.say(c, Ink.serif, Rect2(b - 100.0, y1, 100.0, 72.0), "撃破", 46, Ink.WARN, 1.0, 6)
	else:
		Ink.say(c, Ink.serif, Rect2(b - 98.0, y1, 98.0, 72.0), str(m["after"]), 60, tone, 0.5, 6)
	# the three numbers that decide
	var y2: float = y1 + 82.0
	Ink.rule(c, Vector2(a, y2 - 2.0), b - a, Color(Ink.GOLD, 0.55), false)
	var third: float = (b - a) / 3.0
	var cells: Array = m["cells"]
	for i: int in range(cells.size()):
		var box: Rect2 = Rect2(a + third * float(i), y2, third, 120.0)
		if i > 0:
			c.draw_rect(Rect2(box.position.x, box.position.y + 14.0, 1.5, 92.0), Color(Ink.GOLD, 0.35))
		var cell: Dictionary = cells[i]
		var dead: bool = cell.get("off", false)
		var risk: bool = m.get("risk", false)          # only if our blow misses: amber, and never part of the arrows or the bars
		if risk:
			c.draw_rect(Rect2(box.position.x + 4.0, y2 + 4.0, third - 8.0, 112.0), Color(Ink.WARN, 0.10))
		Ink.say(c, Ink.bold, Rect2(box.position.x + 8.0, y2 + 6.0, third - 16.0, 36.0), cell["title"], 28, Ink.MUTED if not risk else Ink.WARN, 0.5)
		var v: String = cell["value"]
		var times: int = int(cell.get("times", 1))
		var row: Rect2 = Rect2(box.position.x + 8.0, y2 + 40.0, third - 16.0, 74.0)
		if times > 1 and not dead:
			var wv: float = Ink.wide(Ink.serif, v, 64)
			var wt: float = Ink.wide(Ink.serif, "×%d" % times, 46)
			var x0: float = row.get_center().x - (wv + wt + 6.0) * 0.5
			Ink.say(c, Ink.serif, Rect2(x0, row.position.y, wv + 1.0, row.size.y), v, 64, Ink.PALE if not risk else Ink.WARN, 0.0, 6)
			Ink.say(c, Ink.serif, Rect2(x0 + wv + 6.0, row.position.y + 6.0, wt + 1.0, row.size.y - 6.0), "×%d" % times, 46, Ink.GOLD_HI, 0.0, 6)
		else:
			Ink.say(c, Ink.serif, row, v, 64 if not dead else 40, Color("8b93ac") if dead else (Ink.WARN if risk else Ink.PALE), 0.5, 6)
	_badges(m, l, r, right)


func _weapon(m: Dictionary, box: Rect2) -> void:
	var c: Control = _ink
	var item: String = m["item"]
	var uses: String = m["uses"]
	var wi: float = Ink.wide(Ink.bold, item, 32)
	var wu: float = Ink.wide(Ink.bold, uses, 28)
	var whole: float = 56.0 + wi + (22.0 + wu if uses != "" else 0.0)
	var x: float = box.get_center().x - minf(whole, box.size.x) * 0.5
	var y: float = box.get_center().y
	Ink.medal(c, Vector2(x + 23.0, y), 23.0, Ink.family_icon(m["family"]), Ink.family_tone(m["family"]))
	var room: float = minf(wi, box.size.x - 56.0 - (22.0 + wu if uses != "" else 0.0))
	Ink.say(c, Ink.bold, Rect2(x + 56.0, box.position.y, room + 1.0, box.size.y), item, 32, Ink.PALE)
	if uses != "":
		Ink.say(c, Ink.bold, Rect2(x + 56.0 + room + 22.0, box.position.y, wu + 1.0, box.size.y), uses, 28, Ink.WARN if m["worn"] else Ink.MUTED)


## Badges sit on the header, on the inner side so they never cover a face. They wrap upwards.
func _badges(m: Dictionary, l: float, r: float, right: bool) -> void:
	var y: float = TOP - 58.0
	var x: float = r - 6.0 if not right else l + 6.0
	var run: float = 0.0
	for b: Array in m["badges"]:
		var w: float = Ink.badge_width(b[0], b[1])
		if run + w > (r - l) * 0.62 and run > 0.0:
			run = 0.0
			y -= 54.0
		var fill: Color = {"good": Color("1f6a52"), "bad": Color("8a2f2a"), "break": Color("8d5a12"), "calm": Color("243560")}[b[2]]
		var line: Color = {"good": Ink.GOOD, "bad": Ink.FOE, "break": Ink.GOLD_HI, "calm": Ink.MUTED}[b[2]]
		var glow: float = 1.0
		if b[2] == "break":
			glow = 0.5 + 0.5 * sin(_clock * 4.5)
			_ink.draw_texture_rect(Ink.tex("flare"), Rect2((x - w if not right else x) - 30.0 - (run if not right else -run), y - 44.0, w + 60.0, 134.0), false, Color(1.0, 0.76, 0.32, 0.42 * glow))
		Ink.badge(_ink, Vector2(x - run - w if not right else x + run, y), b[0], b[1], fill, line)
		run += w + 8.0


## Who strikes when: one arrow per blow, first at the top.
func _order(box: Rect2) -> void:
	var c: Control = _ink
	var rows: Array = model["rows"]
	Ink.band(c, box, [[0.0, Color(Ink.NIGHT, 0.80)], [0.5, Color(Ink.NAVY, 0.94)], [1.0, Color(Ink.NIGHT, 0.80)]])
	Ink.rule(c, Vector2(box.position.x, box.end.y), box.size.x, Color(Ink.GOLD, 0.6), false)
	var later: Array = model.get("after", [])
	if not later.is_empty():                     # what stays when the blows are over has its own shelf below them
		var shelf: Rect2 = Rect2(box.position.x, box.end.y - 58.0, box.size.x, 52.0)
		box.size.y -= 62.0
		_after(later, shelf, clampf(_t * 4.0 - float(rows.size()) * 0.75, 0.0, 1.0))
	var h: float = minf(64.0, box.size.y / maxf(1.0, float(rows.size())))
	var y: float = box.position.y + (box.size.y - h * float(rows.size())) * 0.5
	for i: int in range(rows.size()):
		_arrow(rows[i], Rect2(box.position.x, y + h * float(i), box.size.x, h), i + 1, clampf(_t * 4.0 - float(i) * 0.75, 0.0, 1.0))


## Alone an effect has room for a whole sentence, several stand side by side in short.
func _after(list: Array, r: Rect2, k: float) -> void:
	var c: Control = _ink
	if k <= 0.0:
		return
	var gap: float = 8.0
	var w: float = (r.size.x - 16.0 - gap * float(list.size() - 1)) / float(list.size())
	for i: int in range(list.size()):
		var e: Dictionary = list[i]
		var box: Rect2 = Rect2(r.position.x + 8.0 + (w + gap) * float(i), r.position.y, w, r.size.y)
		var line: Color = {"good": Ink.GOOD, "bad": Ink.FOE, "calm": Ink.GOLD_HI}[e["tone"]]
		var fill: Color = {"good": Color("1f6a52"), "bad": Color("8a2f2a"), "calm": Color("5a4413")}[e["tone"]]
		var p: PackedVector2Array = Ink.cut(box, 10.0)
		Ink.blend(c, p, Color(fill, 0.94 * k), Color(fill.darkened(0.45), 0.94 * k))
		Ink.outline(c, p, Color(line, k), 2.0)
		var text: String = e["text"] if list.size() == 1 else e["short"]
		var wide: float = Ink.wide(Ink.bold, text, 28)
		var drawn: float = 38.0 if wide + 50.0 <= w else 0.0      # three side by side have room for their words only
		wide = minf(wide, w - drawn - 8.0)
		var x: float = box.get_center().x - (wide + drawn) * 0.5
		if drawn > 0.0:
			Ink.icon(c, e["icon"], Rect2(x, box.get_center().y - 15.0, 30.0, 30.0), Color(line, k))
		Ink.say(c, Ink.bold, Rect2(x + drawn, box.position.y, wide + 2.0, box.size.y), text, 28, Color(Ink.PALE, k), 0.0, 6)


func _arrow(row: Dictionary, box: Rect2, n: int, k: float) -> void:
	var c: Control = _ink
	if k <= 0.0:
		return
	var e: float = Ink.ease_out(k)
	var ours: bool = row["ours"]
	var y: float = box.get_center().y
	var tone: Color = Ink.ALLY if ours else Ink.FOE
	var strong: Color = Color("3f9dff") if ours else Color("ff5a45")
	if row["kind"] == "heal":
		tone = Ink.GOOD
		strong = Color("4fd486")
	var off: bool = row["kind"] == "sealed" or row["kind"] == "none"
	if off:
		tone = Color("8b93ac")
		strong = Color("5a6178")
	var x0: float = box.position.x + 30.0
	var x1: float = box.end.x - 30.0
	var a: float = x0 if ours else x1
	var d: float = 1.0 if ours else -1.0
	var room: float = 112.0
	var from: float = a + d * 34.0
	var to: float = (x1 - room) if ours else (x0 + room)
	var tip: float = lerpf(from, to, e)
	if off:
		var q: float = from
		while absf(q - from) < absf(tip - from) - 12.0:
			c.draw_line(Vector2(q, y + 12.0), Vector2(q + d * 14.0, y + 12.0), strong, 4.0, true)
			q += d * 24.0
	else:
		c.draw_polygon(PackedVector2Array([Vector2(from, y + 11.0), Vector2(tip - d * 18.0, y + 7.0), Vector2(tip - d * 18.0, y + 17.0), Vector2(from, y + 13.0)]), PackedColorArray([Color(strong, 0.15), strong, strong, Color(strong, 0.15)]))
		var head: PackedVector2Array = PackedVector2Array([Vector2(tip, y + 12.0), Vector2(tip - d * 28.0, y - 1.0), Vector2(tip - d * 20.0, y + 12.0), Vector2(tip - d * 28.0, y + 25.0)])
		c.draw_colored_polygon(head, tone.lightened(0.35))
		Ink.outline(c, head, Color(Ink.NIGHT, 0.8), 1.5)
	Ink.gem(c, Vector2(a, y), 21.0, strong.darkened(0.35), Ink.GOLD if not off else Color("7b8199"))
	Ink.say(c, Ink.bold, Rect2(a - 20.0, y - 18.0, 40.0, 36.0), str(n), 28, Color(Ink.PALE, e), 0.5)
	var label: Rect2 = Rect2(minf(from, to) + 6.0, y - 24.0, absf(to - from) - 34.0, 32.0)
	Ink.say(c, Ink.bold, label, row["label"], 28, Color(Ink.PALE if not off else Color("aab1c6"), e), 0.5, 8)
	var value: Rect2 = Rect2(x1 - room + 8.0, box.position.y, room - 4.0, box.size.y) if ours else Rect2(x0 - 4.0, box.position.y, room - 4.0, box.size.y)
	if off:
		Ink.icon(c, "cross", Rect2(value.get_center() - Vector2(17, 17), Vector2(34, 34)), Color(Ink.WARN if row["kind"] == "sealed" else Color("8b93ac"), e))
	else:
		Ink.say(c, Ink.serif, value, row["value"], 50, Color(Ink.PALE, e), 0.5, 8)


# --- From the engine's plan to the model ----------------------------------------------------------------------

## The blows in the order the engine deals them: ours (twice with a brave weapon), the reply, then whoever follows up.
static func rows_of(plan: Dictionary, volley: int) -> Array:
	var rows: Array = []
	if plan["kind"] == "heal":
		return [{"ours": true, "kind": "heal", "label": "回復", "value": "+%d" % int(plan["amount"])}]
	if plan["kind"] == "status":
		return [{"ours": true, "kind": "hit", "label": "命中", "value": "%d%%" % int(plan["hit"])}]
	if plan["kind"] != "attack":
		return [{"ours": true, "kind": "hit", "label": "破壊", "value": str(int(plan.get("amount", 0)))}]
	var a: Dictionary = plan["attack"]
	var b: Dictionary = plan["counter"]
	var ours: Array = a["strikes"]
	var theirs: Array = b.get("strikes", [])
	var first: int = mini(volley, ours.size())
	for i: int in range(first):
		var tag: String = "攻撃"
		if i == 0 and plan["target_broken"]:
			tag = "攻撃・BREAK"
		elif a["shred"]:
			tag = "攻撃・盾を削る"
		elif i > 0:
			tag = "連撃"
		rows.append({"ours": true, "kind": "hit", "label": tag, "value": str(int(ours[i]))})
	if not theirs.is_empty():
		rows.append({"ours": false, "kind": "hit", "label": "反撃", "value": str(int(theirs[0]))})
	elif int(plan["target_hp"]) > 0 or ours.size() > first:
		var why: String = "反撃できない"
		if plan["can_reply"]:
			why = "反撃を封じる"
		elif plan["target_broken"]:                  # broken for certain by the first blow
			why = "ブレイク中"
		rows.append({"ours": false, "kind": "sealed" if plan["can_reply"] or plan["target_broken"] else "none", "label": why, "value": ""})
	for i: int in range(first, ours.size()):
		rows.append({"ours": true, "kind": "hit", "label": "追撃", "value": str(int(ours[i]))})
	for i: int in range(1, theirs.size()):
		rows.append({"ours": false, "kind": "hit", "label": "敵の追撃", "value": str(int(theirs[i]))})
	return rows


## What the rules will do after the exchange, in their order: [{kind, text, short, icon, tone}]. tone: good or bad for our side.
static func after_of(game: Battle, plan: Dictionary) -> Array:
	var out: Array = []
	for e: Dictionary in plan.get("post_combat", []):
		var hurt: bool = game.state.units[e["target"]].team == "player"
		var whom: String = "味方" if hurt else "敵"
		var tone: String = "bad" if hurt else "good"
		match str(e["kind"]):
			"poison_strike":
				out.append({"kind": e["kind"], "text": "蛇毒　戦闘後に%sHP -%d（固定）" % [whom, int(e["amount"])], "short": "蛇毒 -%d" % int(e["amount"]), "icon": "flask", "tone": tone})
			"seal_def":
				out.append({"kind": e["kind"], "text": "守備封じ　戦闘後に%s守備 -%d" % [whom, int(e["amount"])], "short": "%s守備 -%d" % [whom, int(e["amount"])], "icon": "broken", "tone": tone})
			"lunge":
				out.append({"kind": e["kind"], "text": "切り込み　戦闘後に位置を入替", "short": "位置入替", "icon": "swap", "tone": "calm"})
	return out


static func model_of(game: Battle, plan: Dictionary, faces: Dictionary, choices: int) -> Dictionary:
	var u: Unit = game.state.units[plan["unit"]]
	var v: Unit = game.state.units[plan["other"]]
	var art: Dictionary = game.data.arts.get(str(plan["art"]), {})
	var item: Dictionary = u.weapon(int(plan["slot"]))
	var volley: int = 2 if item.get("double_initiation", false) and art.is_empty() else 1
	var m: Dictionary = {"id": "%s/%s" % [u.id, v.id], "choices": choices, "verb": "攻撃", "verb_icon": "battle", "rows": rows_of(plan, volley), "after": after_of(game, plan)}
	var l: Dictionary = _person(u, faces)
	var r: Dictionary = _person(v, faces)
	_arm(l, u, int(plan["slot"]), art)
	_arm(r, v, v.equipped, {})
	if plan["kind"] == "heal":
		m["verb"] = "回復"
		l["face"] = "smile" if l["person"] == "therese" else "default"
		r["face"] = "default"
		m["verb_icon"] = "staff"
		r["after"] = int(plan["target_hp"])
		l["cells"] = [{"title": "回復量", "value": "+%d" % int(plan["amount"])}, {"title": "魔力", "value": str(u.stat("mag", u.weapon(int(plan["slot"]))))}, {"title": "射程", "value": "%d" % int(u.weapon(int(plan["slot"]))["max"])}]
		r["cells"] = [{"title": "守備", "value": str(v.stat("def", v.weapon()))}, {"title": "魔防", "value": str(v.stat("res", v.weapon()))}, {"title": "速さ", "value": str(v.stat("spd", v.weapon()))}]
		_spend(l, u, int(plan["slot"]), 1, 1)
	elif plan["kind"] == "attack":
		var a: Dictionary = plan["attack"]
		var b: Dictionary = plan["counter"]
		l["after"] = int(plan["hp"])
		r["after"] = int(plan["target_hp"])
		l["cells"] = _cells(a, volley * (2 if a["follow"] else 1))
		_spend(l, u, int(plan["slot"]), (a["strikes"] as Array).size(), int(art.get("cost", 1)))
		if risky(plan):
			r["risk"] = true
			r["cells"] = _cells(b, 2 if b["follow"] and not a["follow"] else 1)
			for cell: Dictionary in r["cells"]:
				cell["title"] = "反撃" + str(cell["title"])
		elif b.is_empty() or (b["strikes"] as Array).is_empty():
			r["cells"] = _cells({}, 0)
		else:
			r["cells"] = _cells(b, 2 if b["follow"] and not a["follow"] else 1)
			_spend(r, v, v.equipped, (b["strikes"] as Array).size(), 1)
		_talk(l["badges"], a)
		if not b.is_empty():
			_talk(r["badges"], b)
		if risky(plan):
			r["badges"].push_front(["外した場合の反撃", "danger", "bad"])
		if plan["target_broken"]:
			r["badges"].push_front(["BREAK", "broken", "break"])
		if v.max_shields > 0:
			if v.shields > 0 and int(plan["target_shields"]) == 0:
				r["badges"].push_front(["SHIELD BREAK", "broken", "break"])
			elif int(plan["target_shields"]) < v.shields:
				r["badges"].push_front(["盾 %d→%d" % [v.shields, int(plan["target_shields"])], "shield", "break"])
			else:
				r["badges"].push_front(["盾 %d" % v.shields, "shield", "calm"])
		elif v.break_immune():
			r["badges"].append(["ブレイク無効", "shield", "calm"])
		if plan["broken"]:
			l["badges"].push_front(["BREAK", "broken", "bad"])
		var done: Array = (plan.get("post_combat", []) as Array).map(func(e: Dictionary) -> String: return "%s/%s" % [e["unit"], e["kind"]])
		for s: Dictionary in v.skill_details():               # and what this one does when the turn is theirs
			if (s["bonus"] as Dictionary).is_empty() and not done.has("%s/%s" % [v.id, s.get("id", "")]):
				r["badges"].append(["敵の攻撃時　%s" % s["name"] if s["condition"] == "initiate" else str(s["name"]), "danger", "calm"])
	else:
		m["verb"] = "妨害"
		m["verb_icon"] = "staff"
		var low: Dictionary = item.get("debuff", {})
		l["cells"] = [{"title": "命中", "value": str(int(plan["hit"]))}, {"title": "魔力", "value": str(u.stat("mag", item))}, {"title": "射程", "value": "%d" % int(item["max"])}]
		r["cells"] = [{"title": "守備", "value": str(v.stat("def", v.weapon()))}, {"title": "魔防", "value": str(v.stat("res", v.weapon()))}, {"title": "速さ", "value": str(v.stat("spd", v.weapon()))}]
		if int(low.get("mov", 0)) >= 50:
			var turns: int = int(item.get("status_turns", 1))
			m["after"] = [{"kind": "status", "text": "移動不可　%dターン動けない" % turns, "short": "移動不可", "icon": "boot", "tone": "good"}]
		_spend(l, u, int(plan["slot"]), 1, 1)
	m["left"] = l
	m["right"] = r
	return m


## Nobody strikes back in the exchange as foretold, but somebody would after a miss.
static func risky(plan: Dictionary) -> bool:
	return plan["kind"] == "attack" and not plan["countered"] and plan["can_reply"] and int(plan["attack"]["hit"]) < 100 and not (plan["counter"] as Dictionary).is_empty()


static func _person(u: Unit, faces: Dictionary) -> Dictionary:
	var d: Dictionary = {"name": u.title, "ally": u.team == "player", "hp": u.hp, "hp_max": int(u.stats.hp), "after": u.hp, "badges": [], "person": "", "face": "serious", "looks_left": false, "figure": {}}
	d.merge(faces.get(u.id, {}), true)
	return d


static func _arm(d: Dictionary, u: Unit, slot: int, art: Dictionary) -> void:
	var item: Dictionary = u.weapon(slot)
	d["family"] = str(item.get("family", ""))
	d["item"] = str(item.get("name", "装備なし")) + ("・" + str(art["name"]) if not art.is_empty() else "")
	d["uses"] = "%d/%d" % [u.durability(slot), int(item["uses"])] if not item.is_empty() else ""
	d["worn"] = false


static func _spend(d: Dictionary, u: Unit, slot: int, blows: int, cost: int) -> void:
	var left: int = maxi(0, u.durability(slot) - blows * cost)
	d["uses"] = "耐久 %d→%d" % [u.durability(slot), left]
	d["worn"] = left <= 5


static func _cells(line: Dictionary, times: int) -> Array:
	if line.is_empty() or times <= 0:
		return [{"title": "ダメージ", "value": "—", "off": true}, {"title": "命中", "value": "—", "off": true}, {"title": "必殺", "value": "—", "off": true}]
	return [{"title": "ダメージ", "value": str(int(line["damage"])), "times": times}, {"title": "命中", "value": str(int(line["hit"]))}, {"title": "必殺", "value": str(int(line["crit"]))}]


static func _talk(out: Array, line: Dictionary) -> void:
	if int(line["advantage"]) > 0:
		out.append(["有利", "up", "good"])
	elif int(line["advantage"]) < 0:
		out.append(["不利", "down", "bad"])
	if line["effective"]:
		out.append(["特効", "star", "good"])
	if line["follow"] and not (line["strikes"] as Array).is_empty():
		out.append(["追撃", "battle", "calm"])
	if float(line["height"]) >= 1.0:
		out.append(["高所", "flag", "good"])
	elif int(line["height_hit"]) < 0:
		out.append(["低所", "flag", "bad"])
