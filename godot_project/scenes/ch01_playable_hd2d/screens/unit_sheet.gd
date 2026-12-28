extends Control
## Everything about one fighter, friend or foe, on one sheet in the manner of a modern Fire Emblem: who and where on the
## left, strengths in the middle, belongings, arts and skills on the right. It opens from the status strip of the battle,
## leafs through everybody on the field and only reads; nothing here changes the battle.

signal closed

const Ink := preload("res://scenes/ch01_playable_hd2d/kit/ink.gd")
const Tap := preload("res://scenes/ch01_playable_hd2d/kit/tap.gd")
const Safe := preload("res://scenes/ch01_playable_hd2d/kit/safe.gd")
const Bust := preload("res://scenes/ch01_playable_hd2d/kit/bust.gd")
const Roll := preload("res://scenes/ch01_playable_hd2d/kit/roll.gd")
const Link := preload("res://scenes/ch01_playable_hd2d/kit/link.gd")
const Sound := preload("res://scenes/ch01_playable_hd2d/kit/sound.gd")
const Math := preload("res://scripts/core/combat_math.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const STATS: Array = [["hp", "HP", 60.0], ["str", "力", 40.0], ["mag", "魔力", 40.0], ["skl", "技", 40.0], ["spd", "速さ", 40.0], ["lck", "幸運", 40.0], ["def", "守備", 40.0], ["res", "魔防", 40.0], ["mov", "移動", 10.0]]
const PATTERNS: Dictionary = {"front_3_tiles": "前方3マス"}
const HEAD: float = 132.0
const LINE: float = 40.0

var ui: Control                          ## screens/battle.gd
var unit: Unit
var rates: bool = false                  ## the page of growth instead of strengths and belongings
var prev: Tap
var next: Tap
var close_key: Tap
var tabs: Dictionary = {}
var roll: Roll = Roll.new()
var _bust: Bust = Bust.new()
var _things: Array = []                  ## the right column: [{kind, h, ...}]
var _outside: bool = false


func _ready() -> void:
	name = "UnitSheet"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bust.set_foot(0.97)
	add_child(_bust)
	roll.name = "Belongings"
	roll.painter = _paint_things
	add_child(roll)
	for t: Array in [["now", "ステータス"], ["rates", "成長率"]]:
		var b: Tap = Tap.make(Tap.Look.TAB, t[1], "", 34)
		b.name = "Tab_" + t[0]
		b.pressed.connect(turn_to.bind(t[0] == "rates"))
		add_child(b)
		tabs[t[0]] = b
	prev = Tap.make(Tap.Look.PLAIN, "前", "prev", 30)
	next = Tap.make(Tap.Look.PLAIN, "次", "next", 30)
	close_key = Tap.closer()
	prev.voice = "ui_cursor_move"
	next.voice = "ui_cursor_move"
	prev.pressed.connect(leaf.bind(-1))
	next.pressed.connect(leaf.bind(1))
	close_key.pressed.connect(func() -> void: closed.emit())
	for b: Tap in [prev, next, close_key]:
		add_child(b)
	resized.connect(_seat)


# --- Whom -----------------------------------------------------------------------------------------------------

func show_unit(u: Unit) -> void:
	visible = true
	unit = u
	if not own():
		rates = false
	var figure: Dictionary = ui._faces[u.id]
	if figure.has("person"):
		_bust.show_person(figure["person"], "default")
	else:
		_bust.show_figure(figure["figure"]["sheet"], figure["figure"]["cell"])
	tabs["now"].visible = own()
	tabs["rates"].visible = own()
	_seat()


func hide_unit() -> void:
	visible = false
	rates = false


func own() -> bool:
	return unit != null and unit.team == "player"


## Friends first, then foes, everybody who still stands.
func crowd() -> Array:
	return ui.scene.game.state.living("player") + ui.scene.game.state.living("enemy")


func leaf(step: int) -> void:
	var all: Array = crowd()
	show_unit(all[posmod(all.find(unit) + step, all.size())])


func turn_to(growth: bool) -> void:
	rates = growth and own()
	_seat()


func person() -> RefCounted:
	return ui.link.war.units[ui.PARTY[unit.id]] if own() else null


func level() -> int:
	var foes: Dictionary = ui.link.plan["foe_level"]
	return person().level if own() else int(foes.get(unit.id, foes["default"]))


func key(e: InputEventKey) -> bool:
	match e.keycode:
		KEY_ESCAPE, KEY_BACKSPACE, KEY_I, KEY_X:
			Sound.se("ui_cancel")
			closed.emit()
		KEY_LEFT, KEY_Q:
			leaf(-1)
		KEY_RIGHT, KEY_E:
			leaf(1)
		KEY_TAB:
			turn_to(not rates)
		KEY_UP, KEY_DOWN:
			var top: float = roll.at + (96.0 if e.keycode == KEY_DOWN else -96.0)
			roll.reveal(top, top + roll.size.y)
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


# --- Numbers --------------------------------------------------------------------------------------------------

## Fighting numbers of somebody where they stand, by the rules of the engine, before any opponent is known.
static func figures(state: RefCounted, u: Unit) -> Dictionary:
	var item: Dictionary = u.weapon()
	var near: bool = not u.skills.is_empty() and state.adjacent_ally(u, u.pos)
	var ground: Dictionary = state.grid.tile(u.pos)
	var speed: int = Math.speed(u, item, near)
	var out: Dictionary = {"kind": item.get("kind", ""), "speed": speed, "near": near,
		"avoid": speed * 2 + u.stat("lck", item, near) + int(ground.avoid_bonus) + u.stat("avoid", item, near)}      # what needs a phase or an opponent is told by the skills themselves
	if not item.is_empty():
		out["attack"] = u.stat("mag" if item.kind in ["magic", "heal"] else "str", item, near) + int(item.might) + u.stat("might", item, near)
		out["hit"] = int(item.hit) + u.stat("skl", item, near) * 2 + floori(u.stat("lck", item, near) / 2.0) + u.stat("hit", item, near)
		out["crit"] = 0 if item.get("no_crit", false) else int(item.crit) + floori(u.stat("skl", item, near) / 2.0) + u.stat("crit", item, near)
		out["reach"] = Link.reach(item)
	return out


func rank(family: String) -> String:
	var best: String = "－"
	var steps: Dictionary = unit.data.rules.rank_thresholds
	for r: String in ["E", "D", "C", "B", "A", "S"]:
		if float(unit.proficiency.get(family, -1.0)) >= float(steps[r]):
			best = r
	return best


static func signed(n: int) -> String:
	return "±0" if n == 0 else "%+d" % n


## The right column, line by line.
func _gather() -> void:
	_things = [{"kind": "head", "h": 46.0, "title": "所持品", "note": "%d / %d" % [unit.inventory.size(), int(unit.data.rules.max_items)]}]
	for i: int in range(unit.inventory.size()):
		var id: String = unit.inventory[i].id
		if not unit.data.weapons.has(id):
			var tool: Dictionary = unit.data.items[id]
			_things.append({"kind": "tool", "h": 90.0, "id": id, "def": tool, "uses": int(unit.inventory[i].uses), "more": tool.get("description", "")})
			continue
		var d: Dictionary = unit.data.weapons[id]
		var more: String = "・".join(Link.traits_of(d))
		_things.append({"kind": "item", "h": 90.0 if more == "" else 126.0, "def": d, "uses": int(unit.inventory[i].uses), "held": i == unit.equipped, "able": not unit.weapon(i).is_empty(), "more": more})
	var worn: Dictionary = unit.accessory()
	if not worn.is_empty():
		_things.append({"kind": "worn", "h": 90.0, "name": worn.name, "icon": "ring" if unit.accessory_id.ends_with("ring") else "shield", "more": "・".join(Link.traits_of(worn))})
	elif unit.inventory.is_empty():
		_things.append({"kind": "none", "h": 50.0, "title": "なし"})
	var list: Array = unit.arts.duplicate()
	if not unit.ultimate.is_empty():
		list.append(unit.ultimate.art_id)
	_things.append({"kind": "head", "h": 54.0, "title": "戦技", "note": ""})
	for id: String in list:
		_things.append(_art(id))
	if list.is_empty():
		_things.append({"kind": "none", "h": 50.0, "title": "なし"})
	var known: Array = _skills()
	_things.append({"kind": "head", "h": 54.0, "title": "スキル", "note": ""})
	_things.append_array(known)
	if known.is_empty():
		_things.append({"kind": "none", "h": 50.0, "title": "なし"})
	roll.show_length(_things.reduce(func(sum: float, t: Dictionary) -> float: return sum + float(t["h"]), 0.0), true)


func _art(id: String) -> Dictionary:
	var a: Dictionary = unit.data.arts[id]
	var able: bool = range(unit.inventory.size()).any(func(i: int) -> bool: return unit.can_use_art(id, i))
	var more: PackedStringArray = PackedStringArray()
	if a.has("extra_range"):
		more.append("射程+%d" % int(a.extra_range))
	if a.get("ultimate", false):
		more.append("%dターン前に構え、%sを攻撃" % [int(unit.ultimate.telegraph_turns), PATTERNS.get(unit.ultimate.target_pattern, "範囲")])
	elif not a.get("follow", false):
		more.append("追撃なし")
	if unit.art_uses.has(id):
		more.append("残り%d回" % int(unit.art_uses[id]))
	if not able:
		more.append("いまは使えない")
	return {"kind": "art", "h": 126.0, "def": a, "able": able, "more": "・".join(more)}


func _skills() -> Array:
	var out: Array = []
	if own():
		for s: Dictionary in ui.link.skill_rows(person()):
			out.append({"kind": "skill", "h": 90.0, "name": s["name"], "tag": s["tag"], "icon": s["icon"], "more": s["words"] + ("" if s["works"] else "（戦闘では未対応）")})
	else:
		for id: String in unit.skills:
			var s: Dictionary = unit.data.skills[id]
			out.append({"kind": "skill", "h": 90.0, "name": s.name, "tag": "能力", "icon": "star", "more": Link.skill_words(s)})
	if not own() and unit.break_immune():
		out.append({"kind": "skill", "h": 90.0, "name": "重装の壁", "tag": "兵種", "icon": "helm", "more": "ブレイク無効"})
	return out


# --- Places ---------------------------------------------------------------------------------------------------

## The settings key keeps its corner, and there is always some field left to tap beside the sheet.
func box() -> Rect2:
	var s: Rect2 = Safe.rect(self)
	return Rect2(s.position.x, 36.0, s.size.x - Safe.GEAR - 14.0, size.y - 72.0)


func columns() -> Array[Rect2]:
	var b: Rect2 = box()
	var w: float = b.size.x - 48.0
	var y: float = b.position.y + HEAD
	var h: float = b.end.y - 18.0 - y
	var one: float = roundf(w * 0.262)
	var two: float = roundf(w * 0.290)
	var x: float = b.position.x + 24.0
	return [Rect2(x, y, one, h), Rect2(x + one + 28.0, y, two, h), Rect2(x + one + two + 56.0, y, w - one - two - 56.0, h)]


func _photo() -> Rect2:
	var a: Rect2 = columns()[0]
	return Rect2(a.position, Vector2(a.size.x, 336.0))


func _seat() -> void:
	if unit == null or size.x < 100.0:
		return
	var b: Rect2 = box()
	var y: float = b.position.y + 10.0
	close_key.place(Tap.corner(b))
	next.place(Rect2(close_key.position.x - 180.0, y, 156.0, 114.0))      # a wider gap: leafing must not close
	prev.place(Rect2(next.position.x - 164.0, y, 156.0, 114.0))
	tabs["now"].place(Rect2(b.position.x + 370.0, y, 226.0, 114.0))
	tabs["rates"].place(Rect2(b.position.x + 600.0, y, 190.0, 114.0))
	for t: Tap in tabs.values():
		t.inset = Vector4(0, 14, 0, 14)
	tabs["now"].set_lit(not rates)
	tabs["rates"].set_lit(rates)
	var p: Rect2 = _photo().grow(-4.0)
	if _bust.sheet == null:                       # head and shoulders of the official picture
		_bust.region = Rect2(0.0, 0.0, 1.0, minf(1.0, p.size.y / p.size.x * 683.0 / 1024.0))
		_bust.position = p.position
		_bust.size = p.size
	else:                                         # whole texels only
		var k: float = floorf(minf(p.size.x / _bust.cell.size.x, p.size.y / _bust.cell.size.y))
		_bust.size = _bust.cell.size * k
		_bust.position = (p.get_center() - _bust.size * 0.5).round()
	_bust._top.queue_redraw()
	roll.position = columns()[2].position
	roll.size = columns()[2].size
	roll.visible = not rates
	_gather()
	queue_redraw()


# --- Drawing --------------------------------------------------------------------------------------------------

func _draw() -> void:
	if unit == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(Ink.NIGHT, 0.60))
	var b: Rect2 = box()
	Ink.plate(self, b, 1.0, 22.0, Ink.NAVY2, Ink.NIGHT, Ink.GOLD, 0.98)
	Ink.say(self, Ink.serif, Rect2(b.position.x + 30.0, b.position.y + 10.0, 326.0, 114.0), "ユニット詳細", 46, Ink.GOLD_HI, 0.0, 6)
	var side: Array = ui.scene.game.state.living(unit.team)
	Ink.say(self, Ink.bold, Rect2(prev.position.x - 190.0, b.position.y + 10.0, 174.0, 114.0), "%s %d / %d" % ["自軍" if own() else "敵軍", side.find(unit) + 1, side.size()], 30, Ink.ALLY if own() else Ink.FOE, 1.0)
	Ink.rule(self, Vector2(b.position.x + 20.0, b.position.y + HEAD - 5.0), b.size.x - 40.0, Color(Ink.GOLD, 0.5), false)
	var c: Array[Rect2] = columns()
	_identity(c[0])
	draw_rect(Rect2(c[1].position.x - 15.0, c[1].position.y + 6.0, 1.5, c[1].size.y - 12.0), Color(Ink.GOLD, 0.35))
	if rates:
		paint_rates(self, Rect2(c[1].position, Vector2(c[2].end.x - c[1].position.x, c[1].size.y)), person(), ui.link.war.growth.mode)
		return
	draw_rect(Rect2(c[2].position.x - 15.0, c[2].position.y + 6.0, 1.5, c[2].size.y - 12.0), Color(Ink.GOLD, 0.35))
	_strengths(c[1])


## Who, how alive, on what ground, and what a commander has up the sleeve.
func _identity(r: Rect2) -> void:
	var p: Rect2 = _photo()
	var tone: Color = Ink.ALLY_FILL if own() else Ink.FOE_FILL
	var shape: PackedVector2Array = Ink.cut(p, 14.0)
	Ink.blend(self, shape, tone.lightened(0.05), tone.darkened(0.62))
	Ink.cloth(self, p.grow(-6.0), 0.05)
	Ink.outline(self, shape, Ink.ALLY if own() else Ink.FOE, 4.0)
	Ink.outline(self, Ink.cut(p.grow(-7.0), 10.0), Color(Ink.GOLD, 0.6), 1.5)
	var x: float = r.position.x
	var y: float = p.end.y + 6.0
	var w: float = r.size.x
	var boss: bool = unit.id == ui.scene.game.state.boss_id
	if boss:
		Ink.icon(self, "crown", Rect2(x, y + 8.0, 42.0, 42.0), Ink.GOLD_HI)
	Ink.say(self, Ink.serif, Rect2(x + (52.0 if boss else 0.0), y, w - 120.0 - (52.0 if boss else 0.0), 58.0), unit.title, 44, Ink.PALE, 0.0, 6)
	Ink.say(self, Ink.serif, Rect2(x + w - 116.0, y, 116.0, 58.0), "Lv %d" % level(), 38, Ink.GOLD_HI, 1.0, 6)
	y += 58.0
	Ink.say(self, Ink.serif, Rect2(x, y, w * 0.46, 44.0), unit.job.name, 32, Ink.GOLD_HI)
	if own():
		Ink.say(self, Ink.bold, Rect2(x + w * 0.46, y, w * 0.54, 44.0), "経験値 %d / 100" % person().exp, 28, Ink.MUTED, 1.0)
		Ink.bar(self, Rect2(x + 3.0, y + 47.0, w - 6.0, 7.0), float(person().exp), 100.0, -1.0, Ink.GOLD, 0.0)
	else:
		Ink.say(self, Ink.bold, Rect2(x + w * 0.46, y, w * 0.54, 44.0), unit.data.rules.ai_titles.get(unit.ai, ""), 28, Ink.MUTED, 1.0)
	y += 60.0
	Ink.say(self, Ink.bold, Rect2(x, y, 60.0, 66.0), "HP", 34, Ink.ALLY if own() else Ink.FOE)
	Ink.say(self, Ink.serif, Rect2(x + 60.0, y, 110.0, 66.0), str(unit.hp), 62, Ink.PALE, 0.5, 6)
	Ink.say(self, Ink.serif, Rect2(x + 174.0, y + 8.0, 110.0, 58.0), "/ %d" % int(unit.stats.hp), 38, Ink.MUTED)
	Ink.bar(self, Rect2(x + 3.0, y + 70.0, w - 6.0, 13.0), float(unit.hp), float(unit.stats.hp), -1.0, Color("4fb4ff") if own() else Color("ff6b52"), 0.0)
	y += 96.0
	var ground: Dictionary = ui.scene.game.state.grid.tile(unit.pos)
	y = _fact(x, y, w, "地形", ui.scene.game.data.rules.terrain_titles.get(ground.terrain, ground.terrain), Ink.PALE)
	y = _fact(x, y, w, "補正", "回避 %s　守備 %s" % [signed(int(ground.avoid_bonus)), signed(int(ground.def_bonus))], Ink.GOOD if int(ground.avoid_bonus) > 0 or int(ground.def_bonus) > 0 else (Ink.FOE if int(ground.avoid_bonus) < 0 else Ink.PALE))
	if unit.max_shields > 0:
		Ink.say(self, Ink.bold, Rect2(x, y, 96.0, LINE), "盾", 28, Ink.MUTED)
		for i: int in range(unit.max_shields):
			Ink.gem(self, Vector2(x + 116.0 + 36.0 * float(i), y + LINE * 0.5), 14.0, Ink.WARN if i < unit.shields else Color("28304a"), Ink.GOLD, 2.0)
		Ink.say(self, Ink.bold, Rect2(x + 110.0 + 36.0 * float(unit.max_shields), y, 110.0, LINE), "%d / %d" % [unit.shields, unit.max_shields], 30, Ink.PALE if unit.shields > 0 else Ink.GOOD)
		y += LINE
		if not ails(unit).is_empty():
			y = _fact(x, y, w, "状態", _condition(), Ink.PALE if unit.statuses.is_empty() else Ink.FOE)
		y = _fact(x, y, w, "弱点", "・".join((unit.spawn.get("shield_weaknesses", []) as Array).map(func(f: String) -> String: return unit.data.rules.family_titles.get(f, f))), Ink.PALE)
	else:
		var marks: PackedStringArray = PackedStringArray()
		for t: String in Link.TRAITS:
			if unit.has_trait(t):
				marks.append(Link.TRAITS[t])
		y = _fact(x, y, w, "特性", "・".join(marks) if not marks.is_empty() else "歩兵", Ink.PALE)
		var lines: PackedStringArray = Ink.fold(Ink.bold, _condition(), Ink.FINE, w - 100.0)
		for i: int in range(lines.size()):
			y = _fact(x, y, w, "状態" if i == 0 else "", lines[i], Ink.PALE if unit.statuses.is_empty() else Ink.FOE)
	if not unit.ultimate.is_empty():
		y = _fact(x, y, w, "予告技", unit.data.arts[unit.ultimate.art_id].name, Ink.WARN)
		var word: String = "まだ構えていない"
		if not unit.stance.is_empty():
			word = "第%dターンの敵の番に発動" % int(unit.stance.due)
		elif unit.shield_broken():
			word = "盾が砕けて出せない"
		_fact(x, y, w, "構え", word, Ink.PALE if unit.stance.is_empty() else Ink.FOE)


func _fact(x: float, y: float, w: float, what: String, text: String, tone: Color) -> float:
	Ink.say(self, Ink.bold, Rect2(x, y, 96.0, LINE), what, 28, Ink.MUTED)
	Ink.say(self, Ink.bold, Rect2(x + 100.0, y, w - 100.0, LINE), text, 30, tone)
	return y + LINE


## Poison, sleep, silence with the turns that are left, and what holy water still gives.
static func ails(u: Unit) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for s: String in u.statuses:
		out.append("%s 残%d" % [Link.STATUS_WORDS.get(s, s), int(u.statuses[s])])
	for k: String in u.buffs:
		out.append("%s%+d" % [Link.STAT_WORDS.get(k, k), int(u.buffs[k])])
	return out


func _condition() -> String:
	var out: PackedStringArray = ails(unit)
	if unit.broken > 0:
		out.append("ブレイク中")
	var low: Dictionary = unit.debuffs.duplicate()
	for k: String in unit.timed:
		low[k] = int(low.get(k, 0)) + int(unit.timed[k].amount)
	if not low.is_empty():
		out.append(Link.bonus_words(low, -1))
	if own() and out.is_empty():
		out.append("行動済み" if unit.acted else "行動できる")
	elif out.is_empty():
		out.append("通常")
	return "・".join(out)


func _strengths(r: Rect2) -> void:
	var x: float = r.position.x
	var y: float = r.position.y
	var w: float = r.size.x
	var item: Dictionary = unit.weapon()
	var f: Dictionary = figures(ui.scene.game.state, unit)
	_head(self, Rect2(x, y, w, 44.0), "能力", "")
	y += 48.0
	for s: Array in STATS:
		var base: int = int(unit.stats[s[0]])
		var now: int = base if s[0] == "hp" else unit.stat(s[0], item, f["near"])
		var tone: Color = Ink.GOOD if now > base else (Ink.FOE if now < base else Ink.PALE)
		Ink.say(self, Ink.bold, Rect2(x, y, 76.0, 50.0), s[1], 30, Ink.MUTED)
		Ink.say(self, Ink.serif, Rect2(x + 78.0, y, 66.0, 50.0), str(now), 42, tone, 1.0, 4)
		if now != base:
			Ink.say(self, Ink.bold, Rect2(x + 150.0, y, 50.0, 50.0), "%+d" % (now - base), 28, tone)
		Ink.bar(self, Rect2(x + 206.0, y + 19.0, w - 212.0, 13.0), float(now), s[2], -1.0, Ink.GOLD if now == base else tone, 0.0)
		y += 51.0
	y += 8.0
	_head(self, Rect2(x, y, w, 44.0), "戦闘", "いまの装備と地形")
	y += 48.0
	var heal: bool = f["kind"] == "heal"
	var cells: Array = [["回復" if heal else "攻撃", str(f["attack"]) if f.has("attack") else "－"], ["命中", str(f["hit"]) if f.has("hit") and not heal else "－"], ["必殺", str(f["crit"]) if f.has("crit") and not heal else "－"], ["攻速", str(f["speed"])], ["回避", str(f["avoid"])], ["射程", f.get("reach", "－")]]
	for i: int in range(6):
		var at: Vector2 = Vector2(x + w / 3.0 * float(i % 3), y + 54.0 * floorf(float(i) / 3.0))
		Ink.say(self, Ink.bold, Rect2(at.x, at.y, 60.0, 52.0), cells[i][0], 28, Ink.MUTED)
		Ink.say(self, Ink.serif, Rect2(at.x + 62.0, at.y, w / 3.0 - 70.0, 52.0), cells[i][1], 40, Ink.PALE, 0.0, 4)
	y += 116.0
	_head(self, Rect2(x, y, w, 44.0), "武器熟練度", "")
	y += 50.0
	var known: Array = (unit.job.families as Array).filter(func(k: String) -> bool: return unit.proficiency.has(k))
	var step: float = minf(150.0, w / maxf(1.0, float(known.size())))
	for i: int in range(known.size()):
		var at: float = x + step * float(i)
		Ink.icon(self, Ink.family_icon(known[i]), Rect2(at, y + 6.0, 34.0, 34.0), Ink.family_tone(known[i]))
		Ink.say(self, Ink.bold, Rect2(at + 40.0, y, step - 44.0, 46.0), Link.word(known[i]) + rank(known[i]), 32, Ink.PALE)


static func _head(c: CanvasItem, r: Rect2, title: String, note: String) -> void:
	var w: float = Ink.say(c, Ink.serif, Rect2(r.position.x, r.position.y, r.size.x, 40.0), title, 32, Ink.GOLD_HI)
	if note != "":
		Ink.say(c, Ink.bold, Rect2(r.position.x + w + 18.0, r.position.y, r.size.x - w - 20.0, 40.0), note, 28, Ink.MUTED, 1.0)
	Ink.band(c, Rect2(r.position.x, r.position.y + 41.0, r.size.x, 2.0), [[0.0, Color(Ink.GOLD, 0.8)], [1.0, Color(Ink.GOLD, 0.0)]])


func _paint_things(c: Roll, top: float) -> void:
	var y: float = top
	var w: float = c.room()
	for t: Dictionary in _things:
		var r: Rect2 = Rect2(2.0, y, w - 6.0, float(t["h"]))
		y += r.size.y
		if r.end.y < 1.0 or r.position.y > c.size.y - 1.0:
			continue
		if t["kind"] == "head":
			_head(c, Rect2(r.position.x, r.end.y - 46.0, r.size.x, 44.0), t["title"], t["note"])
		elif t["kind"] == "none":
			Ink.say(c, Ink.bold, Rect2(r.position.x + 14.0, r.position.y, 200.0, r.size.y), t["title"], 30, Ink.MUTED)
		else:
			_paint_thing(c, r.grow_individual(0.0, -3.0, 0.0, -3.0), t)


func _paint_thing(c: Roll, r: Rect2, t: Dictionary) -> void:
	var held: bool = t.get("held", false)
	var p: PackedVector2Array = Ink.cut(r, 12.0)
	Ink.blend(c, p, Color(Color("8a6a2e") if held else Color("22335f"), 0.62), Color(Color("4a3412") if held else Color("101a36"), 0.72))
	Ink.outline(c, p, Ink.GOLD_HI if held else Color(Ink.GOLD_LO, 0.9), 2.0)
	var m: Vector2 = Vector2(r.position.x + 44.0, r.get_center().y)
	var x: float = r.position.x + 88.0
	var end: float = r.end.x - 14.0
	var y: float = r.position.y + 4.0
	var tone: Color = Ink.PALE if t.get("able", true) else Ink.MUTED
	match t["kind"]:
		"item":
			var d: Dictionary = t["def"]
			Ink.medal(c, m, 32.0, Ink.family_icon(d.family), Ink.family_tone(d.family), 1.0, Ink.GOLD_HI if held else Ink.GOLD)
			var right: float = end - 112.0
			Ink.say(c, Ink.bold, Rect2(right, y, 112.0, 42.0), "%d/%d" % [t["uses"], int(d.uses)], 30, Ink.GOLD_HI if t["uses"] > 5 else Ink.FOE, 1.0)
			if held:
				right -= 106.0
				Ink.badge(c, Vector2(right, y + 2.0), "装備", "", Ink.ALLY_FILL, Ink.ALLY, 1.0, 38.0)
			Ink.say(c, Ink.serif, Rect2(x, y, right - x - 10.0, 42.0), d.name, 34, tone)
			numbers(c, Rect2(x, y + 41.0, end - x, 38.0), [["威力", str(int(d.might))], ["命中", str(int(d.hit))], ["必殺", str(int(d.crit))], ["重さ", str(int(d.weight))], ["射程", Link.reach(d)]])
			if t["more"] != "":
				Ink.say(c, Ink.bold, Rect2(x, y + 77.0, end - x, 38.0), t["more"], 28, Ink.WARN)
		"tool":
			Ink.medal(c, m, 32.0, Ink.tool_icon(t["id"]), Ink.tool_tone(t["id"]))
			Ink.say(c, Ink.bold, Rect2(end - 150.0, y, 150.0, 42.0), "残り %d/%d" % [t["uses"], int(t["def"].uses)], 30, Ink.GOLD_HI, 1.0)
			Ink.say(c, Ink.serif, Rect2(x, y, end - x - 160.0, 42.0), t["def"].name, 34, Ink.PALE)
			Ink.say(c, Ink.bold, Rect2(x, y + 41.0, end - x, 38.0), t["more"], 28, Ink.MUTED)
		"art":
			var a: Dictionary = t["def"]
			Ink.medal(c, m, 32.0, Ink.family_icon(a.family), Ink.family_tone(a.family), 1.0, Ink.WARN if a.get("ultimate", false) else Ink.GOLD)
			Ink.say(c, Ink.bold, Rect2(end - 150.0, y, 150.0, 42.0), "消費耐久 %d" % int(a.cost), 28, Ink.GOLD_HI, 1.0)
			Ink.say(c, Ink.serif, Rect2(x, y, end - x - 160.0, 42.0), a.name, 34, tone)
			numbers(c, Rect2(x, y + 41.0, end - x, 38.0), [["威力", signed(int(a.might))], ["命中", signed(int(a.hit))], ["必殺", signed(int(a.crit))]])
			Ink.say(c, Ink.bold, Rect2(x, y + 77.0, end - x, 38.0), t["more"], 28, Ink.WARN if a.get("ultimate", false) else Ink.MUTED)
		"worn":
			Ink.medal(c, m, 32.0, t["icon"], Color("ffe0a0"))
			Ink.say(c, Ink.bold, Rect2(end - 110.0, y, 110.0, 42.0), "装身具", 28, Ink.GOLD, 1.0)
			Ink.say(c, Ink.serif, Rect2(x, y, end - x - 120.0, 42.0), t["name"], 34, Ink.PALE)
			Ink.say(c, Ink.bold, Rect2(x, y + 41.0, end - x, 38.0), t["more"], 28, Ink.MUTED)
		"skill":
			Ink.gem(c, m, 34.0, {"固有": Color("7a5a1e"), "兵種": Color("2c5fa8")}.get(t["tag"], Color("2b3e74")), Ink.GOLD_HI, 2.0)
			Ink.icon(c, t["icon"], Rect2(m - Vector2(16, 16), Vector2(32, 32)), Ink.PALE)
			Ink.say(c, Ink.bold, Rect2(end - 100.0, y, 100.0, 42.0), t["tag"], 28, Ink.GOLD, 1.0)
			Ink.say(c, Ink.serif, Rect2(x, y, end - x - 110.0, 42.0), t["name"], 34, Ink.PALE)
			Ink.say(c, Ink.bold, Rect2(x, y + 41.0, end - x, 38.0), t["more"], 28, Ink.MUTED)


## Dim label, bright number, evenly spread over the line.
static func numbers(c: CanvasItem, r: Rect2, parts: Array) -> void:
	var used: float = 0.0
	for q: Array in parts:
		used += Ink.wide(Ink.bold, q[0], 28) + Ink.wide(Ink.bold, q[1], 28) + 5.0
	var gap: float = minf(28.0, (r.size.x - used) / maxf(1.0, float(parts.size() - 1)))
	var at: float = r.position.x
	for q: Array in parts:
		at += Ink.say(c, Ink.bold, Rect2(at, r.position.y, 90.0, r.size.y), q[0], 28, Ink.MUTED) + 5.0
		at += Ink.say(c, Ink.bold, Rect2(at, r.position.y, 90.0, r.size.y), q[1], 28, Ink.PALE) + gap


## How a person grows: what they bring themselves in gold, what their present class adds in blue. Used by the camp too.
static func paint_rates(c: CanvasItem, r: Rect2, p: RefCounted, mode: String) -> void:
	var x: float = r.position.x
	var w: float = r.size.x
	_head(c, Rect2(x, r.position.y, w, 44.0), "成長率", "固定成長" if mode == "fixed" else "ランダム成長")
	var y: float = r.position.y + 50.0
	for i: int in range(2):
		var at: float = x + 190.0 * float(i)
		Ink.gem(c, Vector2(at + 12.0, y + 20.0), 10.0, [Ink.GOLD, Ink.ALLY][i], Ink.GOLD_HI, 1.5)
		Ink.say(c, Ink.bold, Rect2(at + 30.0, y, 150.0, 40.0), ["人の素質", "いまの兵種"][i], 28, Ink.MUTED)
	y += 46.0
	var step: float = minf(88.0, (r.end.y - y) / 8.0)
	for i: int in range(8):
		var k: String = STATS[i][0]
		var whole: int = p.rate(k)
		var own_: int = clampi(int(p.growth.get(k, 0)), 0, whole)
		var top: float = y + step * float(i)
		Ink.say(c, Ink.bold, Rect2(x, top, 76.0, step), STATS[i][1], 30, Ink.MUTED)
		var bar: Rect2 = Rect2(x + 84.0, top + step * 0.5 - 8.0, w - 84.0 - 240.0, 16.0)
		Ink.bar(c, bar, float(whole), 100.0, -1.0, Ink.ALLY, 0.0)
		if own_ > 0:
			var part: float = bar.size.x * minf(1.0, float(own_) / 100.0)
			Ink._fill(c, Rect2(bar.position, Vector2(part, bar.size.y)), Ink.GOLD, 1.0)
		Ink.say(c, Ink.bold, Rect2(x + w - 222.0, top, 112.0, step), "%d%+d" % [int(p.growth.get(k, 0)), int(p.job()["growth_bonus"][k])], 28, Ink.MUTED, 1.0)
		Ink.say(c, Ink.serif, Rect2(x + w - 106.0, top, 106.0, step), "%d%%" % whole, 38, Ink.GOLD_HI, 1.0)
