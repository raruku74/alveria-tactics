class_name BattleCard
extends Control

## Status card and combat forecast in the free lower-left corner. Never takes input; it moves to the
## upper-left (or fades) when a tile the player is working on lies underneath.

const Ink := preload("res://scenes/battle_prototype/ink.gd")
const Words := preload("res://scenes/battle_prototype/hud_text.gd")
const SIZE: Vector2 = Vector2(560, 208)
const PANEL: Color = Color(0.045, 0.050, 0.115, 0.93)

var views: Dictionary[String, BattleUnitView] = {}
var free_area: Rect2 = Rect2(0, 0, 1300, 1080)

var _bold: Font = Ink.font(true)
var _font: Font = Ink.font()
var _unit: RefCounted
var _plan: Dictionary = {}
var _other: RefCounted
var _data: RefCounted
var _slot: int = -1
var _goal_alpha: float = 0.0
var _seen: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE
	modulate.a = 0.0


## `busy_points`: canvas positions of the tiles that must stay visible.
func refresh(battle: Control, busy_points: PackedVector2Array) -> void:
	var sel: RefCounted = battle.selection
	_data = battle.game.data
	_unit = sel.unit
	_slot = sel.slot
	_plan = sel.pending
	_other = battle.game.state.units.get(_plan.get("other", ""))
	_goal_alpha = 0.0 if _unit == null or battle.hud.mode != "" else 1.0
	var low: Vector2 = Vector2(free_area.position.x + 24.0, free_area.end.y - SIZE.y - 24.0)
	var high: Vector2 = Vector2(low.x, free_area.position.y + 132.0)
	position = low
	if _covers(low, busy_points):
		if _covers(high, busy_points):
			_goal_alpha *= 0.30
		else:
			position = high
	queue_redraw()


func _covers(at: Vector2, points: PackedVector2Array) -> bool:
	# The portrait rises above the card, and a unit needs room above its tile.
	var r: Rect2 = Rect2(at - Vector2(20, 76), SIZE + Vector2(40, 96))
	for p: Vector2 in points:
		if r.has_point(p) or r.has_point(p - Vector2(0, 90)):
			return true
	return false


func _process(delta: float) -> void:
	modulate.a = move_toward(modulate.a, _goal_alpha, delta * 7.0)
	_seen += delta
	if modulate.a > 0.0:
		queue_redraw()


func _draw() -> void:
	if _unit == null:
		return
	draw_rect(Rect2(Vector2(5, 6), SIZE), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(Vector2.ZERO, SIZE), PANEL)
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("73664f"), false, 2.0)
	Ink.frame(self, Rect2(Vector2.ZERO, SIZE), Ink.GOLD, 20.0, 3.0)
	if _plan.get("kind", "") in ["attack", "heal", "status"] and _other != null:
		_forecast()
	else:
		_status()


func _status() -> void:
	var v: BattleUnitView = views[_unit.id]
	_face(v, Rect2(10, 0, 176, SIZE.y), false)
	var tone: Color = Ink.BLUE if _unit.team == "player" else Ink.RED
	_line(200, 44, 240, v.title, 34, tone, true)
	_line(400, 44, 138, _unit.job.name, 22, Ink.MUTED, false, HORIZONTAL_ALIGNMENT_RIGHT)
	_hp(Rect2(200, 92, 338, 12), _unit.hp, _unit.hp, int(_unit.stats.hp), tone)
	_line(200, 78, 338, "HP  %d / %d" % [_unit.hp, _unit.stats.hp], 24, Ink.LIGHT, true)
	_line(200, 134, 338, Words.weapon_name(_unit, _slot), 24, Ink.GOLD)
	var note: String = ""
	if _unit.max_shields > 0:
		note = "シールド %d / %d　弱点 %s" % [_unit.shields, _unit.max_shields, Words.weaknesses(_unit)]
	elif _unit.squad != "":
		note = "小隊  " + str(_data.chapter.squads.get(_unit.squad, ""))
	else:
		note = "行動済み" if _unit.acted else "移動 %d　守備 %d　魔防 %d" % [_unit.stats.mov, _unit.stats["def"], _unit.stats.res]
	_line(200, 174, 338, note, 22, Ink.LIGHT)


func _forecast() -> void:
	var a: BattleUnitView = views[_unit.id]
	var b: BattleUnitView = views[_other.id]
	_face(a, Rect2(6, 0, 128, SIZE.y), false)
	_face(b, Rect2(SIZE.x - 134, 0, 128, SIZE.y), true)
	var mid: float = SIZE.x * 0.5
	var kind: String = _plan.kind
	_line(mid - 140, 30, 134, a.title, 23, Ink.BLUE, true)
	_line(mid + 6, 30, 134, b.title, 23, Ink.RED if _other.team == "enemy" else Ink.BLUE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	if kind != "attack":
		_line(mid - 140, 92, 280, "回復" if kind == "heal" else "妨害", 26, Ink.GREEN if kind == "heal" else Ink.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
		_line(mid - 140, 138, 280, "HP  %d → %d" % [_other.hp, _plan.target_hp] if kind == "heal" else "命中 %d%%" % _plan.hit, 32, Ink.LIGHT, true, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var hit: Dictionary = _plan.attack
	var back: Dictionary = _plan.get("counter", {})
	for row: Array in [["威力", Words.damage(hit), Words.damage(back), 72], ["命中", _pct(hit, "hit"), _pct(back, "hit"), 108], ["必殺", _pct(hit, "crit"), _pct(back, "crit"), 141]]:
		var y: float = row[3]
		var px: int = 29 if row[0] == "威力" else 24
		_line(mid - 140, y, 104, row[1], px, Ink.LIGHT, true, HORIZONTAL_ALIGNMENT_CENTER)
		_line(mid - 36, y, 72, row[0], 20, Ink.GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
		_line(mid + 36, y, 104, row[2], px, Ink.LIGHT, true, HORIZONTAL_ALIGNMENT_CENTER)
	_hp(Rect2(mid - 140, 188, 132, 9), _unit.hp, int(_plan.hp), int(_unit.stats.hp), Ink.BLUE)
	_hp(Rect2(mid + 8, 188, 132, 9), _other.hp, int(_plan.target_hp), int(_other.stats.hp), Ink.RED)
	_line(mid - 140, 173, 132, "%d → %d" % [_unit.hp, _plan.hp], 21, Ink.LIGHT, true)
	_line(mid + 8, 173, 132, "%d → %d" % [_other.hp, _plan.target_hp], 21, Ink.LIGHT, true, HORIZONTAL_ALIGNMENT_RIGHT)


func _pct(line: Dictionary, key: String) -> String:
	return "―" if line.is_empty() else "%d%%" % int(line[key])


## Official portrait when there is one, otherwise the unit's own sprite, enlarged.
func _face(v: BattleUnitView, box: Rect2, mirrored: bool) -> void:
	if v.portrait != null:
		var tex: Vector2 = v.portrait.get_size()
		var tall: float = box.size.y + 62.0
		var src: Rect2 = Rect2(0, 0, tex.x, tex.x * tall / box.size.x)
		src = src.grow_individual(-tex.x * 0.13, 0, -tex.x * 0.13, 0)
		src.size.y = src.size.x * tall / box.size.x
		draw_texture_rect_region(v.portrait, Rect2(box.position.x, SIZE.y - tall - 3.0, box.size.x, tall), src)
		return
	var c: Dictionary = v.clips["idle"]
	var frame: int = int(c["first"]) + int(_seen * float(c["fps"])) % int(c["count"])
	var px: float = 3.0 if box.size.x > 150.0 else 2.0
	var side: float = 64.0 * px
	var at: Rect2 = Rect2(box.get_center().x - side * 0.5, SIZE.y - 60.0 * px - 18.0, side, side)
	draw_rect(Rect2(box.position.x + 8, 12, box.size.x - 16, SIZE.y - 24), Color(0.12, 0.15, 0.27))
	if mirrored or v.team == "enemy":
		draw_set_transform(Vector2(at.get_center().x * 2.0, 0.0), 0.0, Vector2(-1, 1))
	draw_texture_rect_region(c["tex"], at, Rect2(float(frame) * 64.0, 0, 64, 64))
	draw_set_transform(Vector2.ZERO)


func _hp(r: Rect2, now: int, after: int, full: int, tone: Color) -> void:
	draw_rect(r.grow(2.0), Color("0c111d"))
	draw_rect(Rect2(r.position, Vector2(r.size.x * float(now) / float(full), r.size.y)), Color(Ink.GOLD, 0.45 + 0.35 * absf(sin(_seen * 4.0))) if after != now else tone)
	draw_rect(Rect2(r.position, Vector2(r.size.x * float(mini(after, now)) / float(full), r.size.y)), tone)
	if after > now:
		draw_rect(Rect2(r.position + Vector2(r.size.x * float(now) / float(full), 0), Vector2(r.size.x * float(after - now) / float(full), r.size.y)), Ink.GREEN)


func _line(x: float, y: float, w: float, text: String, px: int, color: Color, strong: bool = false, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f: Font = _bold if strong else _font
	var wide: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var fit: int = px if wide <= w else maxi(15, floori(float(px) * w / wide))
	draw_string(f, Vector2(x, y + float(fit) * 0.36), text, align, w, fit, color)
