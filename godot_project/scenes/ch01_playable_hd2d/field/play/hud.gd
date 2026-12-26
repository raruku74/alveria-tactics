extends Control
## The battle interface. One surface draws everything and owns every pointer: a tap goes to a button or to the board,
## a drag pans, two fingers or the wheel zoom. It never changes the battle; it only sends commands.
## Shapes come from the building: lancet windows for people, leaded panes for plates.

signal command(key: String)
signal tapped(pos: Vector2)
signal hovered(pos: Vector2)
signal dragged(delta: Vector2)
signal pinched(factor: float)
signal back

const Battle := preload("res://scripts/core/battle.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Selection := preload("res://scenes/battle_prototype/battle_selection.gd")
const Text := preload("res://scenes/battle_prototype/hud_text.gd")
const Ink := preload("res://scenes/battle_prototype/ink.gd")
const Actor := preload("res://scenes/ch01_playable_hd2d/field/play/actor.gd")
const Bank := preload("res://scenes/ch01_playable_hd2d/field/play/bank.gd")
const ROSE: Shader = preload("res://scenes/ch01_playable_hd2d/field/shaders/rose_ui.gdshader")
const NONE: Vector2i = Vector2i(-1, -1)
const GOLD: Color = Color("ecc987")
const PALE: Color = Color("f8efdd")
const MUTED: Color = Color("b7bdd0")
const DEEP: Color = Color(0.030, 0.045, 0.095, 0.92)
const DEEP2: Color = Color(0.075, 0.100, 0.180, 0.86)
const ALLY: Color = Color("6fc4ff")
const FOE: Color = Color("ff8069")
const GOOD: Color = Color("8fe8b0")
const TONES: Dictionary = {"sword": Color("9fd8ff"), "lance": Color("7df0dc"), "axe": Color("ffb070"), "bow": Color("c8f48e"), "fire": Color("ff9a5c"), "wind": Color("8df5bf"), "thunder": Color("ffe27a"), "staff": Color("a5f5b2")}
const PAGE: int = 5
const DRAG: float = 26.0

var game: Battle
var selection: Selection
var actors: Dictionary = {}
var heroes: Dictionary = {}            ## unit id -> BattleHero, party only
var buttons: Dictionary = {}           ## key -> {rect, enabled}
var mode: String = ""                  ## "", end, rewind, retry, supply, guide
var choice: int = -1
var page: int = 0
var notice: String = ""
var busy: bool = false                 ## something is being staged
var paused: bool = false               ## the enemy phase waits (after resuming or rewinding into it)
var hover_tile: Vector2i = NONE
var cinema: float = 0.0                ## 1 = everything out of the way
var low_spec: bool = false
var brisk: bool = false
var duel_a: Actor
var duel_b: Actor

var _serif: SystemFont = SystemFont.new()
var _bold: Font = Ink.font(true)
var _plain: Font = Ink.font(false)
var _tex: Dictionary
var _cinema_now: float = 0.0
var _down: Dictionary = {}             ## pointer -> position
var _press: Vector2 = Vector2.ZERO
var _press_key: String = ""
var _moved: bool = false
var _span: float = 0.0
var _hover: Vector2 = Vector2(-1, -1)
var _banner: Dictionary = {}
var _phase: Dictionary = {}
var _title: Dictionary = {}
var _rose: TextureRect = TextureRect.new()
var _rose_mat: ShaderMaterial = ShaderMaterial.new()
var _clock: float = 0.0
var _duel_k: float = 0.0
var _faces: Dictionary = {}
var _result_t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_serif.font_names = PackedStringArray(["Yu Mincho", "Noto Serif CJK JP", "Noto Serif JP", "Hiragino Mincho ProN", "Source Han Serif", "Noto Sans CJK JP"])
	_serif.font_weight = 700
	_tex = (load("res://scenes/ch01_playable_hd2d/field/tex/ui.res") as Resource).get_meta("tex")
	_rose_mat.shader = ROSE
	_rose.texture = _tex["ui_rose"]
	_rose.material = _rose_mat
	_rose.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rose.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rose.show_behind_parent = true
	_rose.visible = false
	add_child(_rose)


func safe() -> Rect2:
	var r: Rect2 = Rect2(Vector2.ZERO, size)
	if OS.has_feature("android"):
		var area: Rect2 = Rect2(DisplayServer.get_display_safe_area())
		var win: Vector2 = Vector2(get_window().size)
		if area.has_area() and win.x > 0.0 and win.y > 0.0:
			r = Rect2(area.position * size / win, area.size * size / win)
	return r.grow_individual(-28.0, -22.0, -28.0, -22.0)


## The part of the screen no plate ever covers: what the camera centres on.
func free_area() -> Rect2:
	return Rect2(0.0, 0.0, size.x - 250.0, size.y - 170.0)


func open(what: String) -> void:
	mode = what
	choice = -1
	page = 0
	queue_redraw()


# --- Pointer ------------------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseMotion:
		_hover = event.position
		if _down.has(-1):
			_move(-1, event.position, event.relative)
		else:
			hovered.emit(event.position)
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_touch(-1, event.position, event.pressed, event.canceled)
			MOUSE_BUTTON_RIGHT:
				if event.pressed:
					back.emit()
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:
					pinched.emit(1.12)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					pinched.emit(1.0 / 1.12)
	elif event is InputEventScreenTouch:
		_hover = Vector2(-1, -1)
		_touch(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag:
		_move(event.index, event.position, event.relative)
	accept_event()


func _touch(id: int, pos: Vector2, down: bool, canceled: bool) -> void:
	if down and not canceled:
		_down[id] = pos
		if _down.size() == 1:
			_press = pos
			_press_key = _key_at(pos)
			_moved = false
		else:
			_moved = true
			_span = _spread()
		return
	if not _down.has(id):
		return
	_down.erase(id)
	if _down.is_empty():
		if not canceled and not _moved:
			if _press_key != "":
				if _key_at(pos) == _press_key:
					command.emit(_press_key)
			elif mode == "" and not _plate_at(pos):
				tapped.emit(pos)
		_press_key = ""
	queue_redraw()


func _move(id: int, pos: Vector2, relative: Vector2) -> void:
	if not _down.has(id):
		return
	_down[id] = pos
	if _down.size() >= 2:
		var s: float = _spread()
		if _span > 1.0 and s > 1.0:
			pinched.emit(s / _span)
		_span = s
		return
	if not _moved and pos.distance_to(_press) > DRAG:
		_moved = true
		if _press_key == "" and mode == "":
			dragged.emit(pos - _press)
	elif _moved and _press_key == "" and mode == "":
		dragged.emit(relative)


func _spread() -> float:
	var p: Array = _down.values()
	return (p[0] as Vector2).distance_to(p[1])


func _key_at(pos: Vector2) -> String:
	for key: String in buttons:
		if buttons[key]["enabled"] and (buttons[key]["rect"] as Rect2).has_point(pos):
			return key
	return ""


## Plates swallow taps, so nobody orders a unit through a card.
func _plate_at(pos: Vector2) -> bool:
	for key: String in buttons:
		if (buttons[key]["rect"] as Rect2).has_point(pos):
			return true
	for r: Rect2 in _solid:
		if r.has_point(pos):
			return true
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_down.clear()
		_press_key = ""
	elif what == NOTIFICATION_MOUSE_EXIT:
		_hover = Vector2(-1, -1)


# --- Announcements ------------------------------------------------------------------------------------------

func banner(title: String, family: String, foe: bool) -> void:
	_banner = {"text": title, "family": family, "foe": foe, "t": 0.0}


func phase_card(player: bool, turn: int) -> void:
	_phase = {"player": player, "turn": turn, "t": 0.0}


func phase_busy() -> bool:
	return not _phase.is_empty() and float(_phase["t"]) < 0.95


func title_card() -> void:
	_title = {"t": 0.0}


func title_done() -> void:
	if not _title.is_empty():
		_title["t"] = maxf(float(_title["t"]), 4.4)


func duel(a: Actor, b: Actor) -> void:
	if a != null:
		duel_a = a
		duel_b = b
	_duel_on = a != null


var _duel_on: bool = false
var _solid: Array[Rect2] = []


func _process(delta: float) -> void:
	var real: float = minf(delta / maxf(Engine.time_scale, 0.03), 0.05)
	_clock += real
	_cinema_now = move_toward(_cinema_now, cinema, real * 5.0)
	_duel_k = move_toward(_duel_k, 1.0 if _duel_on else 0.0, real * 6.0)
	for d: Dictionary in [_banner, _phase, _title]:
		if not d.is_empty():
			d["t"] += real
	if not _banner.is_empty() and float(_banner["t"]) > 1.7:
		_banner = {}
	if not _phase.is_empty() and float(_phase["t"]) > 1.35:
		_phase = {}
	if not _title.is_empty() and float(_title["t"]) > 5.0:
		_title = {}
	_result_t = _result_t + real if _over() else 0.0
	_emblem()
	queue_redraw()


func _over() -> bool:
	return game != null and game.state != null and game.state.result != "" and not busy


func _emblem() -> void:
	var c: Vector2 = size * 0.5
	_rose.visible = false
	_rose_mat.set_shader_parameter("washed", 0.0)
	if not _phase.is_empty() and _title.is_empty():
		var t: float = _phase["t"]
		_rose_mat.set_shader_parameter("washed", 0.72)
		_rose_mat.set_shader_parameter("wash", Color(0.22, 0.50, 0.95) if _phase["player"] else Color(0.90, 0.22, 0.18))
		_place_rose(c, 360.0 + 60.0 * t, 1.0, 0.75 * smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(1.0, 1.3, t)))
	elif _over() and mode == "" and game.state.result != "victory":      # a victory shows the real window
		_rose_mat.set_shader_parameter("washed", 0.9)
		_rose_mat.set_shader_parameter("wash", Color(0.35, 0.10, 0.16))
		_place_rose(Vector2(c.x, 400.0), 560.0, minf(1.0, _result_t / 1.0), 0.85 * minf(1.0, _result_t * 2.0))


func _place_rose(at: Vector2, side: float, open_k: float, alpha: float) -> void:
	_rose.visible = alpha > 0.01
	_rose.size = Vector2(side, side)
	_rose.position = at - _rose.size * 0.5
	_rose.modulate.a = alpha
	_rose_mat.set_shader_parameter("open", open_k)


# --- Drawing kit --------------------------------------------------------------------------------------------

func _cut(r: Rect2, c: float) -> PackedVector2Array:
	var a: Vector2 = r.position
	var b: Vector2 = r.end
	return PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c), Vector2(b.x - c, b.y), Vector2(a.x + c, b.y), Vector2(a.x, b.y - c), Vector2(a.x, a.y + c)])


func _pane(r: Rect2, line: Color = GOLD, alpha: float = 1.0, c: float = 14.0, top: Color = DEEP2, bottom: Color = DEEP) -> void:
	var p: PackedVector2Array = _cut(r, c)
	var cols: PackedColorArray = PackedColorArray()
	for v: Vector2 in p:
		var k: Color = top.lerp(bottom, (v.y - r.position.y) / maxf(1.0, r.size.y))
		k.a *= alpha
		cols.append(k)
	draw_polygon(p, cols)
	p.append(p[0])
	draw_polyline(p, Color(line, 0.90 * alpha), 2.0, true)
	var q: PackedVector2Array = _cut(r.grow(-6.0), maxf(2.0, c - 3.0))
	q.append(q[0])
	draw_polyline(q, Color(line, 0.22 * alpha), 1.0, true)


func _text(font: Font, at: Vector2, words: String, px: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, outline: int = 0) -> void:
	if outline > 0:
		draw_string_outline(font, at, words, align, width, px, outline, Color(0.02, 0.03, 0.07, color.a * 0.9))
	draw_string(font, at, words, align, width, px, color)


func _wide(font: Font, words: String, px: int) -> float:
	return font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func _icon(family: String, at: Vector2, times: float, alpha: float = 1.0) -> void:
	var t: Texture2D = _tex.get("ui_icon_" + (family if _tex.has("ui_icon_" + family) else "shield"))
	draw_texture_rect(t, Rect2(at, t.get_size() * times), false, Color(1, 1, 1, alpha))


func _bar(r: Rect2, value: float, whole: float, after: float, tone: Color, alpha: float) -> void:
	draw_rect(r.grow(2.0), Color(0.01, 0.015, 0.04, 0.95 * alpha))
	draw_rect(r, Color(0.17, 0.18, 0.26, alpha))
	var k: float = clampf(value / maxf(1.0, whole), 0.0, 1.0)
	var f: float = clampf(after / maxf(1.0, whole), 0.0, 1.0)
	var low: Rect2 = Rect2(r.position, Vector2(r.size.x * minf(k, f), r.size.y))
	draw_rect(low, Color(tone, alpha))
	draw_rect(Rect2(low.position, Vector2(low.size.x, r.size.y * 0.38)), Color(tone.lightened(0.45), 0.75 * alpha))
	if absf(k - f) > 0.001:
		var blink: float = 0.55 + 0.45 * sin(_clock * 8.0)
		draw_rect(Rect2(r.position.x + r.size.x * minf(k, f), r.position.y, r.size.x * absf(k - f), r.size.y), Color(Color(1.0, 0.95, 0.70) if f < k else GOOD, blink * alpha))


func _button(key: String, r: Rect2, label: String, enabled: bool = true, look: String = "", family: String = "", note: String = "", alpha: float = 1.0) -> void:
	buttons[key] = {"rect": r, "enabled": enabled and alpha > 0.6}
	var hot: bool = enabled and (_press_key == key or r.has_point(_hover))
	var line: Color = GOLD if look != "danger" else FOE
	var a: float = alpha * (1.0 if enabled else 0.45)
	var top: Color = DEEP2
	var bottom: Color = DEEP
	var ink: Color = PALE
	if look == "gold":
		top = Color(0.98, 0.84, 0.52, 0.98)
		bottom = Color(0.80, 0.56, 0.24, 0.98)
		ink = Color(0.12, 0.07, 0.06)
		line = Color(1.0, 0.96, 0.82)
	elif look == "on":
		top = Color(0.20, 0.32, 0.56, 0.96)
		bottom = Color(0.09, 0.15, 0.32, 0.96)
		line = Color("9fd8ff")
	if hot:
		top = top.lightened(0.14)
		bottom = bottom.lightened(0.10)
	var rr: Rect2 = r if _press_key != key else r.grow(-3.0)
	_pane(rr, line, a, 14.0, top, bottom)
	ink.a = a
	var x: float = rr.position.x + 18.0
	if family != "":
		_icon(family, Vector2(x - 6.0, rr.get_center().y - 25.0), 2.8, a)
		x += 52.0
		var px: int = 25
		while _wide(_bold, label, px) > rr.end.x - x - 12.0 and px > 15:
			px -= 1
		_text(_bold, Vector2(x, rr.get_center().y + (9.0 if note == "" else -2.0)), label, px, ink)
		if note != "":
			_text(_plain, Vector2(x, rr.get_center().y + 24.0), note, 18, Color(ink, a * 0.75))
	else:
		_text(_bold, Vector2(rr.position.x, rr.get_center().y + (10.0 if note == "" else 1.0)), label, 27, ink, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)
		if note != "":
			_text(_plain, Vector2(rr.position.x, rr.get_center().y + 28.0), note, 18, Color(ink, a * 0.78), HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)


## A pointed window: straight jambs, two arcs meeting at the top.
func _lancet(r: Rect2) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var w: float = r.size.x
	var spring: float = r.position.y + w * 0.866
	out.append(Vector2(r.position.x, r.end.y))
	for i: int in range(9):
		var a: float = PI + (PI / 3.0) * float(i) / 8.0
		out.append(Vector2(r.end.x, spring) + Vector2(cos(a), sin(a)) * w)
	for i: int in range(1, 9):
		var a: float = PI * 5.0 / 3.0 + (PI / 3.0) * float(i) / 8.0
		out.append(Vector2(r.position.x, spring) + Vector2(cos(a), sin(a)) * w)
	out.append(Vector2(r.end.x, r.end.y))
	return out


## A person behind leaded glass.
func _window(r: Rect2, unit: Unit, grey: bool, alpha: float, lead: Color, zoom: float = 3.6) -> void:
	var p: PackedVector2Array = _lancet(r)
	var hero: BattleHero = heroes.get(unit.id)
	var tone: Color = hero.theme.lightened(0.18) if hero != null else Color(0.34, 0.09, 0.12)
	if grey:
		tone = Color(0.22, 0.24, 0.30)
	var cols: PackedColorArray = PackedColorArray()
	for v: Vector2 in p:
		var c: Color = tone.lightened(0.34).lerp(tone.darkened(0.45), clampf((v.y - r.position.y) / r.size.y, 0.0, 1.0))
		c.a = alpha
		cols.append(c)
	draw_polygon(p, cols)
	var uv: PackedVector2Array = PackedVector2Array()
	var tint: Color = Color(1, 1, 1, alpha) if not grey else Color(0.50, 0.54, 0.64, alpha)
	if hero != null:
		var wide: float = hero.eye_left.distance_to(hero.eye_right) * zoom
		var tall: float = wide * r.size.y / r.size.x
		var src: Rect2 = Rect2(hero.eyes().x - wide * 0.5 - hero.look * wide * 0.02, hero.eyes().y - tall * 0.44, wide, tall)
		var ts: Vector2 = hero.calm.get_size()
		for v: Vector2 in p:
			uv.append((src.position + (v - r.position) / r.size * src.size) / ts)
		draw_colored_polygon(p, tint, uv, hero.calm)
	else:
		var f: Dictionary = _face(unit)
		var times: float = maxf(2.0, floorf(r.size.x / 34.0))
		var side: Vector2 = r.size / times
		var src2: Rect2 = Rect2(Vector2(roundf(64.0 - side.x * 0.5), 10.0 - (side.y - 40.0) * 0.45), side)
		var sheet: Texture2D = f["tex"]
		for v: Vector2 in p:
			var q: Vector2 = (v - r.position) / r.size
			q.x = 1.0 - q.x
			uv.append((src2.position + q * src2.size) / Vector2(sheet.get_size()))
		draw_colored_polygon(p, tint, uv, f["big"])
	p.append(p[0])
	draw_polyline(p, Color(0.02, 0.03, 0.06, alpha), 7.0, true)
	draw_polyline(p, Color(lead, alpha), 3.0, true)


## Nearest-neighbour enlargement, so pixel people stay pixels under the linear filter of the interface.
func _face(unit: Unit) -> Dictionary:
	var a: Actor = actors[unit.id]
	if not _faces.has(a.who):
		var c: Dictionary = Bank.clips(a.who)["idle"]
		var img: Image = (c["tex"] as Texture2D).get_image().get_region(Rect2i(0, 0, int(c["w"]), 64))
		if img.is_compressed():
			img.decompress()
		var small: ImageTexture = ImageTexture.create_from_image(img)
		img = img.duplicate()
		img.resize(img.get_width() * 6, img.get_height() * 6, Image.INTERPOLATE_NEAREST)
		img.generate_mipmaps()
		_faces[a.who] = {"tex": small, "big": ImageTexture.create_from_image(img)}
	return _faces[a.who]


# --- Screen -------------------------------------------------------------------------------------------------

func _draw() -> void:
	buttons.clear()
	_solid.clear()
	if game == null or game.state == null:
		return
	var s: Rect2 = safe()
	var show: float = (1.0 - _cinema_now) * (1.0 - _duel_k) * (0.0 if game.state.result == "victory" else 1.0)
	if _over():
		show = 0.0
	if not _title.is_empty():
		show *= smoothstep(4.3, 5.0, float(_title["t"]))
	if show > 0.02:
		_corner(s, show)
		if not busy and mode == "" and game.state.phase == "player":
			_orders(s, show)
		elif busy or game.state.phase == "enemy":
			_waiting(s, show)
		_ground_plate(s, show)
	if _duel_k > 0.02 and _cinema_now < 0.98:
		_duel(s, _duel_k * (1.0 - _cinema_now))
	if not _banner.is_empty():
		_draw_banner(s)
	if not _phase.is_empty():
		_draw_phase()
	if not _title.is_empty():
		_draw_title()
	if _over() and mode == "":
		_draw_result(s)
	if mode != "":
		_draw_mode(s)


func _corner(s: Rect2, a: float) -> void:
	var r: Rect2 = Rect2(s.position, Vector2(452, 96))
	_solid.append(r)
	var player: bool = game.state.phase == "player"
	_pane(r, GOLD, a)
	var c: Vector2 = r.position + Vector2(54, 48)
	var tone: Color = ALLY if player else FOE
	Ink.diamond(self, c, 42.0, Color(tone.darkened(0.62), a))
	draw_polyline(PackedVector2Array([c + Vector2(0, -42), c + Vector2(42, 0), c + Vector2(0, 42), c + Vector2(-42, 0), c + Vector2(0, -42)]), Color(tone, a), 2.5, true)
	_text(_serif, c + Vector2(-40, 13), str(game.state.turn), 38, Color(PALE, a), HORIZONTAL_ALIGNMENT_CENTER, 80)
	_text(_bold, r.position + Vector2(112, 37), "自軍フェイズ" if player else "帝国軍フェイズ", 22, Color(tone, a))
	_text(_plain, r.position + Vector2(300, 37), "残敵 %d" % game.state.living("enemy").size(), 20, Color(MUTED, a), HORIZONTAL_ALIGNMENT_RIGHT, 130)
	_text(_serif, r.position + Vector2(112, 74), str(game.data.map.objectives.victory.summary), 27, Color(PALE, a))


func _ground_plate(s: Rect2, a: float) -> void:
	var t: Vector2i = hover_tile if hover_tile != NONE else selection.focus
	if t == NONE or not game.state.grid.cells.has(t):
		return
	var tile: Dictionary = game.state.grid.tile(t)
	var r: Rect2 = Rect2(s.end.x - 372.0, s.position.y, 372.0, 84.0)
	_solid.append(r)
	_pane(r, Color(GOLD, 0.6), a)
	var name_: String = str(game.data.rules.terrain_titles.get(tile.terrain, tile.terrain))
	if game.state.grid.obstacles.has(t):
		name_ += "　耐久 %d" % int(game.state.grid.obstacles[t])
	_text(_serif, r.position + Vector2(22, 35), name_, 25, Color(PALE, a))
	_text(_plain, r.position + Vector2(230, 34), "高さ " + str(float(tile.elevation)).trim_suffix(".0"), 20, Color(MUTED, a), HORIZONTAL_ALIGNMENT_RIGHT, 120)
	var x: float = r.position.x + 22.0
	for pair: Array in [["移動", int(tile.move_cost), 1], ["守備", int(tile.def_bonus), 0], ["回避", int(tile.avoid_bonus), 0]]:
		var v: int = pair[1]
		var tone: Color = MUTED
		if pair[0] == "移動":
			tone = MUTED if v == 1 else FOE
		elif v != 0:
			tone = GOOD if v > 0 else FOE
		var words: String = str(pair[0]) + " " + (("%+d" % v) if pair[0] != "移動" else ("―" if v > 90 else str(v)))
		_text(_plain, Vector2(x, r.position.y + 66), words, 20, Color(tone, a))
		x += _wide(_plain, words, 20) + 24.0
	if float(tile.get("heal_pct_turn_start", 0)) > 0.0:
		_text(_plain, Vector2(x, r.position.y + 66), "回復", 20, Color(GOOD, a))


## Your turn: orders on the right, people or the chosen fighter along the bottom.
func _orders(s: Rect2, a: float) -> void:
	var w: float = 224.0
	var x: float = s.end.x - w
	var y: float = s.end.y
	if selection.unit == null:
		_button("end", Rect2(x, y - 104, w, 104), "ターン終了", true, "gold" if game.state.remaining() == 0 else "", "", "行動可能 %d人" % game.state.remaining(), a)
		_button("rewind", Rect2(x, y - 222, w, 104), "時を戻す", game.rewinds > 0 and not game.history.is_empty(), "", "", "残り %d回" % game.rewinds, a)
		_button("danger", Rect2(x, y - 340, w, 104), "敵の射程", true, "on" if selection.show_danger else "", "", "表示中" if selection.show_danger else "一覧表示", a)
		_button("guide", Rect2(x, y - 442, w, 88), "メニュー", true, "", "", "", a)
		_roster(s, a)
	else:
		var ready: bool = not selection.pending.is_empty()
		if selection.actionable():
			var word: String = "待機"
			if ready:
				word = {"wait": "ここへ移動", "attack": "攻撃", "heal": "回復", "status": "妨害", "barricade": "壊す"}.get(selection.pending.kind, "決定")
				if selection.pending.kind == "wait" and selection.pending.to == selection.unit.pos:
					word = "その場で待機"
			_button("confirm", Rect2(x, y - 132, w, 132), word, true, "gold", "", "決定", a)
			_button("clear" if not ready else "back", Rect2(x, y - 246, w, 100), "戻る", true, "", "", "", a)
			_button("danger", Rect2(x, y - 360, w, 100), "敵の射程", true, "on" if selection.show_danger else "", "", "", a)
			if game.state.convoy_access(selection.unit) and not game.state.convoy.is_empty():
				_button("supply", Rect2(x, y - 474, w, 100), "輸送隊", true, "", "", "", a)
		else:
			_button("clear", Rect2(x, y - 104, w, 104), "戻る", true, "", "", "", a)
		_chosen(s, a)
	var words: String = notice if notice != "" else selection.hint
	if words != "":
		var tw: float = _wide(_bold, words, 23) + 60.0
		var r: Rect2 = Rect2(s.get_center().x - tw * 0.5, s.position.y + 2.0, tw, 52)
		_pane(r, Color(GOLD, 0.5), a, 10.0)
		_text(_bold, r.position + Vector2(0, 34), words, 23, Color(PALE, a), HORIZONTAL_ALIGNMENT_CENTER, tw)


func _roster(s: Rect2, a: float) -> void:
	var x: float = s.position.x
	for unit: Unit in game.state.units.values():
		if unit.team != "player":
			continue
		var down: bool = not unit.alive()
		var spent: bool = unit.acted or down
		var r: Rect2 = Rect2(x, s.end.y - 172.0, 116.0, 146.0)
		var key: String = "unit/" + unit.id
		buttons[key] = {"rect": r.grow_individual(4, 0, 4, 26), "enabled": not down and a > 0.6}
		var hot: bool = r.has_point(_hover) or _press_key == key
		var rise: float = 6.0 if hot and not down else 0.0
		r.position.y -= rise
		_window(r, unit, spent, a, GOLD if not spent else Color(0.45, 0.48, 0.58))
		var hp: Rect2 = Rect2(r.position.x + 4.0, s.end.y - 18.0, r.size.x - 8.0, 10.0)
		_bar(hp, unit.hp, unit.stats.hp, unit.hp, ALLY if not spent else Color(0.50, 0.56, 0.66), a)
		_text(_bold, Vector2(r.position.x, r.end.y - 9.0), Text.title(unit) if heroes.get(unit.id) == null else (heroes[unit.id] as BattleHero).short_name, 19, Color(PALE if not spent else MUTED, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 6)
		if down:
			_text(_bold, Vector2(r.position.x, r.get_center().y + 8.0), "撤退", 24, Color(FOE, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 8)
		x += 130.0


func _chosen(s: Rect2, a: float) -> void:
	var u: Unit = selection.unit
	var plan: Dictionary = selection.pending
	var foe: Unit = null
	if not plan.is_empty() and str(plan.get("other", "")) != "":
		foe = game.state.units.get(plan.other)
	var w: float = 560.0
	var r: Rect2 = Rect2(s.position.x, s.end.y - 200.0, w, 200.0)
	var line: Dictionary = plan.get("attack", {}) if not plan.is_empty() else {}
	var after: float = float(plan.get("hp", u.hp)) if not line.is_empty() else float(u.hp)
	_card(r, u, false, line, after, selection.slot, selection.art, a, "")
	if selection.actionable():
		var x: float = r.position.x + 190.0
		var y: float = r.position.y - 96.0
		for slot: int in selection.selectable_slots():
			var item: Dictionary = u.weapon(slot)
			_button("slot/%d" % slot, Rect2(x, y, 214, 84), str(item.name), true, "on" if slot == selection.slot else "", str(item.family), "%d / %d" % [u.durability(slot), item.uses], a)
			x += 224.0
		for art: String in selection.art_choices():
			if art == "":
				continue
			var info: Dictionary = game.data.arts[art]
			_button("art/" + art, Rect2(x, y, 190, 84), str(info.name), true, "gold" if art == selection.art else "", "", "戦技" if art != selection.art else "使用する", a)
			x += 200.0
	if foe != null:
		var mid: float = r.end.x + 42.0
		var q: Rect2 = Rect2(r.end.x + 84.0, r.position.y, w, 200.0)
		var reply: Dictionary = plan.get("counter", {}) if plan.kind == "attack" else {}
		var fa: float = float(plan.get("target_hp", foe.hp))
		if plan.kind == "heal":
			fa = minf(float(foe.stats.hp), float(foe.hp) + float(plan.get("amount", 0)))
		var why: String = ""
		if plan.kind == "attack" and reply.is_empty():
			why = "反撃なし"
		elif plan.kind == "heal":
			why = "回復 +%d" % int(plan.get("amount", 0))
		elif plan.kind == "status":
			why = "命中 %d%%" % int(plan.get("hit", 0))
		_card(q, foe, true, reply, fa, foe.equipped, "", a, why)
		var c: Vector2 = Vector2(mid, r.position.y + 118.0)
		Ink.diamond(self, c, 46.0, Color(0.03, 0.04, 0.09, a))
		draw_polyline(PackedVector2Array([c + Vector2(0, -46), c + Vector2(46, 0), c + Vector2(0, 46), c + Vector2(-46, 0), c + Vector2(0, -46)]), Color(GOLD, a), 2.5, true)
		_icon(str(u.weapon(selection.slot).get("family", "sword")), c - Vector2(27, 27), 3.0, a)
		var tags: PackedStringArray = PackedStringArray()
		if plan.kind == "attack":
			if bool(plan.get("target_broken", false)) and foe.max_shields > 0:
				tags.append("全盾破壊")
			elif bool(plan.get("shield_break", false)) or int(plan.get("target_shields", foe.shields)) < foe.shields:
				tags.append("盾 −%d" % maxi(1, foe.shields - int(plan.get("target_shields", foe.shields))))
			elif bool(plan.get("target_broken", false)):
				tags.append("ブレイク")
			var extra: String = Text.modifiers(line)
			if extra != "":
				tags.append_array(extra.split("   ", false))
			if fa <= 0.0:
				tags.append("撃破")
		var tx: float = q.position.x + 6.0
		for tag: String in tags:
			var tw: float = _wide(_bold, tag, 21) + 30.0
			var t: Rect2 = Rect2(tx, q.position.y - 46.0, tw, 38.0)
			var hot: bool = tag in ["ブレイク", "全盾破壊", "撃破", "特効 ×3"] or tag.begins_with("盾")
			_pane(t, GOLD if hot else Color(MUTED, 0.6), a, 8.0, Color(0.42, 0.14, 0.12, 0.95) if hot else DEEP2, Color(0.24, 0.06, 0.08, 0.95) if hot else DEEP)
			_text(_bold, t.position + Vector2(0, 27), tag, 21, Color(PALE, a), HORIZONTAL_ALIGNMENT_CENTER, tw)
			tx += tw + 8.0


## One fighter: window, name, life, and either the numbers of the coming blow or the weapon and the body.
func _card(r: Rect2, u: Unit, right: bool, line: Dictionary, after: float, slot: int, art: String, a: float, why: String) -> void:
	_solid.append(r)
	var tone: Color = ALLY if u.team == "player" else FOE
	_pane(r, tone.lerp(GOLD, 0.45), a)
	var win: Rect2 = Rect2(r.end.x - 174.0 if right else r.position.x + 14.0, r.position.y - 38.0, 160.0, 224.0)
	_window(win, u, false, a, GOLD, 3.3)
	var x: float = r.position.x + (24.0 if right else 194.0)
	var wide: float = r.size.x - 216.0
	var full: String = (heroes[u.id] as BattleHero).short_name if heroes.has(u.id) else Text.title(u)
	_text(_serif, Vector2(x, r.position.y + 40), full, 30, Color(PALE, a))
	_text(_plain, Vector2(x, r.position.y + 39), str(u.job.name), 19, Color(MUTED, a), HORIZONTAL_ALIGNMENT_RIGHT, wide)
	draw_line(Vector2(x, r.position.y + 52), Vector2(x + wide, r.position.y + 52), Color(tone, 0.45 * a), 1.5)
	var hp: String = str(u.hp)
	_text(_bold, Vector2(x, r.position.y + 90), "HP", 18, Color(tone, a))
	_text(_bold, Vector2(x + 34, r.position.y + 91), hp, 34, Color(PALE, a))
	var hx: float = x + 40.0 + _wide(_bold, hp, 34)
	if absf(after - float(u.hp)) > 0.5:
		var t: String = "▶ %d" % int(maxf(0.0, after))
		_text(_bold, Vector2(hx + 4, r.position.y + 90), t, 28, Color(FOE if after < float(u.hp) else GOOD, a))
	else:
		_text(_plain, Vector2(hx, r.position.y + 90), "/ %d" % int(u.stats.hp), 20, Color(MUTED, a))
	if u.max_shields > 0:
		for i: int in range(u.max_shields):
			_icon("shield", Vector2(x + wide - 34.0 * float(u.max_shields - i), r.position.y + 62), 1.8, a * (1.0 if i < u.shields else 0.25))
	_bar(Rect2(x, r.position.y + 102, wide, 12), float(u.hp), float(u.stats.hp), maxf(0.0, after), tone, a)
	var item: Dictionary = u.weapon(slot)
	if not line.is_empty():
		var cw: float = wide / 3.0
		var i: int = 0
		for pair: Array in [["威力", Text.damage(line)], ["命中", str(int(line.hit))], ["必殺", str(int(line.crit))]]:
			var cx: float = x + cw * float(i)
			_text(_plain, Vector2(cx, r.position.y + 141), pair[0], 18, Color(MUTED, a))
			var px: int = 38
			while _wide(_bold, pair[1], px) > cw - 8.0:
				px -= 2
			_text(_bold, Vector2(cx, r.position.y + 182), pair[1], px, Color(Color(1.0, 0.93, 0.70) if i == 0 else PALE, a))
			i += 1
		return
	if why != "":
		_text(_serif, Vector2(x, r.position.y + 172), why, 32, Color(GOOD if why.begins_with("回復") else PALE, a))
		return
	if not item.is_empty():
		_icon(str(item.family), Vector2(x - 4, r.position.y + 124), 1.9, a)
		_text(_bold, Vector2(x + 38, r.position.y + 149), str(item.name) + ("" if art == "" else "　" + str(game.data.arts[art].name)), 22, Color(PALE, a))
	var words: String = ""
	if u.max_shields > 0 and u.shields > 0:
		words = "弱点　" + Text.weaknesses(u)
	else:
		words = "力 %d　魔 %d　速 %d　守 %d　抗 %d　移 %d" % [u.stats.str, u.stats.mag, u.stats.spd, u.stats.def, u.stats.res, u.movement_points()]
	var px2: int = 19
	while _wide(_plain, words, px2) > wide and px2 > 13:
		px2 -= 1
	_text(_plain, Vector2(x, r.position.y + 183), words, px2, Color(MUTED, a))


func _waiting(s: Rect2, a: float) -> void:
	if paused:
		_button("resume", Rect2(s.end.x - 300.0, s.end.y - 120.0, 300, 120), "続ける", true, "gold", "", "帝国軍の行動を再開", a)
		_button("rewind", Rect2(s.end.x - 300.0, s.end.y - 236.0, 300, 104), "さらに戻す", game.rewinds > 0 and not game.history.is_empty(), "", "", "残り %d回" % game.rewinds, a)


## While blows are exchanged the two fighters keep their life in view, everything else leaves.
func _duel(s: Rect2, k: float) -> void:
	var bar: float = 58.0 * k
	draw_rect(Rect2(0, 0, size.x, bar), Color(0.01, 0.012, 0.03, 0.96))
	draw_rect(Rect2(0, size.y - bar, size.x, bar), Color(0.01, 0.012, 0.03, 0.96))
	draw_line(Vector2(0, bar), Vector2(size.x, bar), Color(GOLD, 0.5 * k), 1.5)
	draw_line(Vector2(0, size.y - bar), Vector2(size.x, size.y - bar), Color(GOLD, 0.5 * k), 1.5)
	var who: Array = [duel_a, duel_b]
	if duel_b != null and duel_a != null and duel_a.facing_left and duel_a != duel_b:
		who = [duel_b, duel_a]
	if duel_b == null:
		who = [null, duel_a] if duel_a != null and duel_a.team == "enemy" else [duel_a, null]
	for i: int in range(2):
		var v: Actor = who[i]
		if v == null:
			continue
		var right: bool = i == 1
		var w: float = 500.0
		var x: float = s.end.x - w + (1.0 - k) * 560.0 if right else s.position.x - (1.0 - k) * 560.0
		var r: Rect2 = Rect2(x, s.end.y - 118.0, w, 112.0)
		var u: Unit = game.state.units[v.id]
		var tone: Color = ALLY if v.team == "player" else FOE
		_pane(r, tone.lerp(GOLD, 0.4), k)
		var win: Rect2 = Rect2(r.end.x - 142.0 if right else r.position.x + 12.0, r.position.y - 74.0, 130.0, 176.0)
		_window(win, u, false, k, GOLD, 3.3)
		var tx: float = r.position.x + (22.0 if right else 160.0)
		var tw: float = w - 182.0
		_text(_serif, Vector2(tx, r.position.y + 42), (heroes[u.id] as BattleHero).short_name if heroes.has(u.id) else Text.title(u), 29, Color(PALE, k))
		_text(_bold, Vector2(tx, r.position.y + 44), str(roundi(v.shown_hp)), 40, Color(PALE, k), HORIZONTAL_ALIGNMENT_RIGHT, tw)
		_bar(Rect2(tx, r.position.y + 64, tw, 16), v.shown_hp, v.max_hp, v.shown_hp, tone, k)
		if v.max_shields > 0:
			for n: int in range(v.max_shields):
				_icon("shield", Vector2(tx + 30.0 * float(n), r.position.y - 40.0), 1.8, k * (1.0 if n < v.shown_shields else 0.22))


func _draw_banner(s: Rect2) -> void:
	var t: float = _banner["t"]
	var a: float = smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(1.25, 1.6, t))
	var foe: bool = _banner["foe"]
	var family: String = _banner["family"]
	var tone: Color = TONES.get(family, GOLD)
	var words: String = _banner["text"]
	var w: float = maxf(420.0, _wide(_serif, words, 42) + 190.0)
	var slide: float = 90.0 * pow(1.0 - minf(1.0, t / 0.22), 3.0) * (1.0 if foe else -1.0)
	var r: Rect2 = Rect2(s.get_center().x - w * 0.5 + slide, 84.0, w, 86.0)
	_pane(r, Color(1.0, 0.45, 0.36) if foe else GOLD, a, 30.0, Color(0.26, 0.05, 0.08, 0.92) if foe else Color(0.07, 0.10, 0.20, 0.92), Color(0.08, 0.02, 0.05, 0.94) if foe else DEEP)
	var run: float = clampf(t / 0.5, 0.0, 1.0)
	draw_line(Vector2(r.position.x + 40, r.end.y - 12), Vector2(lerpf(r.position.x + 40, r.end.x - 40, run), r.end.y - 12), Color(tone, a), 2.5)
	if family != "":
		_icon(family, Vector2(r.position.x + 34, r.position.y + 14), 3.0, a)
	_text(_serif, Vector2(r.position.x + (64.0 if family != "" else 0.0), r.position.y + 57), words, 42, Color(PALE, a), HORIZONTAL_ALIGNMENT_CENTER, w - (64.0 if family != "" else 0.0), 6)


func _draw_phase() -> void:
	var t: float = _phase["t"]
	var a: float = smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(1.0, 1.3, t))
	var player: bool = _phase["player"]
	var tone: Color = ALLY if player else FOE
	var y: float = size.y * 0.5
	var h: float = 150.0 * (0.4 + 0.6 * minf(1.0, t / 0.18))
	var mid: Color = Color(0.03, 0.07, 0.17, 0.90 * a) if player else Color(0.17, 0.02, 0.05, 0.90 * a)
	var side: Color = Color(mid, 0.0)
	for part: Array in [[0.0, 0.5, side, mid], [0.5, 1.0, mid, side]]:
		draw_polygon(PackedVector2Array([Vector2(size.x * part[0], y - h * 0.5), Vector2(size.x * part[1], y - h * 0.5), Vector2(size.x * part[1], y + h * 0.5), Vector2(size.x * part[0], y + h * 0.5)]), PackedColorArray([part[2], part[3], part[3], part[2]]))
		for e: float in [-0.5, 0.5]:
			draw_polygon(PackedVector2Array([Vector2(size.x * part[0], y + h * e - 1.5), Vector2(size.x * part[1], y + h * e - 1.5), Vector2(size.x * part[1], y + h * e + 1.5), Vector2(size.x * part[0], y + h * e + 1.5)]), PackedColorArray([Color(GOLD, 0.0 if part[0] == 0.0 else a), Color(GOLD, a if part[0] == 0.0 else 0.0), Color(GOLD, a if part[0] == 0.0 else 0.0), Color(GOLD, 0.0 if part[0] == 0.0 else a)]))
	var dx: float = 60.0 * pow(1.0 - minf(1.0, t / 0.3), 3.0) * (-1.0 if player else 1.0) - 14.0 * (t - 0.4) * (-1.0 if player else 1.0)
	_text(_serif, Vector2(dx, y + 14.0), "自軍フェイズ" if player else "帝国軍フェイズ", 74, Color(PALE, a), HORIZONTAL_ALIGNMENT_CENTER, size.x, 10)
	_text(_bold, Vector2(-dx * 0.5, y + 56.0), "T U R N   %d" % int(_phase["turn"]), 26, Color(tone, a), HORIZONTAL_ALIGNMENT_CENTER, size.x, 6)


func _draw_title() -> void:
	var t: float = _title["t"]
	var a: float = smoothstep(0.6, 1.5, t) * (1.0 - smoothstep(4.2, 4.8, t))
	var y: float = size.y * 0.70
	var dark: Color = Color(0.05, 0.03, 0.08, 0.66 * a)
	var none: Color = Color(dark, 0.0)
	for band: Array in [[-190.0, -60.0, none, dark], [-60.0, 90.0, dark, dark], [90.0, 200.0, dark, none]]:
		draw_polygon(PackedVector2Array([Vector2(0, y + band[0]), Vector2(size.x, y + band[0]), Vector2(size.x, y + band[1]), Vector2(0, y + band[1])]), PackedColorArray([band[2], band[2], band[3], band[3]]))
	var gap: float = 26.0 + 5.0 * t
	var px: int = 108
	var words: String = "落日の水聖堂"
	var whole: float = float(words.length()) * float(px) + gap * float(words.length() - 1)
	var x: float = (size.x - whole) * 0.5
	for i: int in range(words.length()):
		var k: float = smoothstep(0.6 + 0.13 * float(i), 1.3 + 0.13 * float(i), t) * (1.0 - smoothstep(4.2, 4.8, t))
		_text(_serif, Vector2(x + float(i) * (float(px) + gap), y + 28.0 + 12.0 * (1.0 - k)), words[i], px, Color(PALE, k), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14)
	_text(_serif, Vector2(0, y - 100.0), "第　一　章", 36, Color(GOLD, a), HORIZONTAL_ALIGNMENT_CENTER, size.x, 10)
	var w: float = 430.0 * smoothstep(1.1, 2.2, t)
	draw_line(Vector2(size.x * 0.5 - w, y + 66), Vector2(size.x * 0.5 + w, y + 66), Color(GOLD, a), 2.0)
	Ink.diamond(self, Vector2(size.x * 0.5, y + 66), 9.0, Color(GOLD, a))
	_text(_bold, Vector2(0, y + 116.0), "勝利条件　" + str(game.data.map.objectives.victory.summary), 27, Color(PALE, a * smoothstep(1.6, 2.4, t)), HORIZONTAL_ALIGNMENT_CENTER, size.x, 8)


func _draw_result(s: Rect2) -> void:
	var won: bool = game.state.result == "victory"
	var a: float = smoothstep(0.2, 0.9, _result_t)
	var c: float = size.x * 0.5
	if won:
		_draw_victory(s)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.08, 0.62 * a))
		_text(_serif, Vector2(0, 446), "敗 北", 150, Color(1.0, 0.66, 0.62, a), HORIZONTAL_ALIGNMENT_CENTER, size.x, 18)
		_text(_bold, Vector2(0, 560), "エリアスが倒れた", 30, Color(PALE, a), HORIZONTAL_ALIGNMENT_CENTER, size.x, 8)
		_button("undo_defeat", Rect2(c - 330, s.end.y - 190, 310, 112), "時を戻す", game.rewinds > 0, "gold", "", "残り %d回" % game.rewinds, a)
		_button("retry", Rect2(c + 20, s.end.y - 190, 310, 112), "はじめから", true, "", "", "", a)


## The picture stays free: only the right edge falls into the dusk, and the word stands upright as in the cut-in.
func _draw_victory(s: Rect2) -> void:
	var t: float = _result_t
	var a: float = smoothstep(0.1, 0.8, t)
	var c: float = s.end.x - 350.0
	var ink: Color = Color(0.035, 0.03, 0.09)
	var from: float = c - 520.0
	for i: int in range(2):
		var x0: float = [from, c - 130.0][i]
		var x1: float = [c - 130.0, size.x][i]
		var a0: float = [0.0, 0.66][i] * a
		var a1: float = [0.66, 0.90][i] * a
		draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, size.y), Vector2(x0, size.y)]), PackedColorArray([Color(ink, a0), Color(ink, a1), Color(ink, a1), Color(ink, a0)]))
	for i: int in range(2):
		var k: float = smoothstep(0.35 + 0.22 * float(i), 0.80 + 0.22 * float(i), t)
		_text(_serif, Vector2(c - 160.0, 296.0 + 200.0 * float(i) - 18.0 * (1.0 - k)), "勝利"[i], 184, Color(1.0, 0.93, 0.72, k), HORIZONTAL_ALIGNMENT_CENTER, 320.0, 14)
	var b: float = smoothstep(1.0, 1.6, t)
	draw_line(Vector2(c - 190.0 * b, 556), Vector2(c + 190.0 * b, 556), Color(GOLD, 0.8 * b), 1.5)
	Ink.diamond(self, Vector2(c, 556), 7.0, Color(GOLD, b))
	var rows: Array = [["制圧", "%d ターン" % game.state.turn], ["生還", "%d / 6" % game.state.living("player").size()], ["時戻し", "残り %d 回" % game.rewinds]]
	for i: int in range(3):
		var y: float = 620.0 + 50.0 * float(i)
		_text(_bold, Vector2(c - 180.0, y), str(rows[i][0]), 28, Color(GOLD, b), HORIZONTAL_ALIGNMENT_LEFT, 160.0, 6)
		_text(_bold, Vector2(c - 20.0, y), str(rows[i][1]), 30, Color(PALE, b), HORIZONTAL_ALIGNMENT_RIGHT, 200.0, 6)
	_button("retry", Rect2(c - 320, s.end.y - 190, 310, 112), "もう一度挑む", true, "gold", "", "", b)
	_button("tour", Rect2(c + 10, s.end.y - 190, 310, 112), "聖堂を見渡す", true, "", "", "", b)


func _draw_mode(s: Rect2) -> void:
	buttons.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.06, 0.62))
	var tall: float = {"end": 330.0, "retry": 330.0, "rewind": 790.0, "supply": 790.0, "guide": 860.0}[mode]
	var w: float = 1060.0 if mode != "guide" else 1240.0
	var r: Rect2 = Rect2(s.get_center() - Vector2(w, tall) * 0.5, Vector2(w, tall))
	_pane(r, GOLD, 1.0, 26.0, Color(0.09, 0.12, 0.22, 0.97), Color(0.03, 0.045, 0.10, 0.98))
	var title: String = {"end": "ターン終了", "retry": "はじめから", "rewind": "時を戻す", "supply": "輸送隊", "guide": "メニュー"}[mode]
	_text(_serif, r.position + Vector2(0, 70), title, 44, PALE, HORIZONTAL_ALIGNMENT_CENTER, w)
	draw_line(r.position + Vector2(w * 0.5 - 220, 92), r.position + Vector2(w * 0.5 + 220, 92), Color(GOLD, 0.7), 1.5)
	Ink.diamond(self, r.position + Vector2(w * 0.5, 92), 7.0, GOLD)
	var by: float = r.end.y - 128.0
	match mode:
		"end":
			var left: int = game.state.remaining()
			_text(_bold, r.position + Vector2(0, 150), "まだ %d人が行動できます。ターンを終えますか？" % left if left > 0 else "全員が行動を終えました。", 28, PALE, HORIZONTAL_ALIGNMENT_CENTER, w)
			_button("accept", Rect2(r.get_center().x + 20, by, 300, 100), "ターン終了", true, "gold")
		"retry":
			_text(_bold, r.position + Vector2(0, 150), "この戦いを最初からやり直しますか？", 28, PALE, HORIZONTAL_ALIGNMENT_CENTER, w)
			_button("accept", Rect2(r.get_center().x + 20, by, 300, 100), "やり直す", true, "gold")
		"rewind":
			_rows(r, game.history.size(), func(i: int) -> Array:
				var h: Dictionary = game.history[i]
				var who: String = Text.title(game.state.units[h.unit]) if h.unit != "" else "自軍"
				var what: String = str(Text.LABELS.get(h.kind, h.kind))
				if str(h.other) != "" and game.state.units.has(h.other):
					what = "%s を%s" % [Text.title(game.state.units[h.other]), {"attack": "攻撃", "heal": "回復", "status": "妨害"}.get(h.kind, what)]
				return ["%d" % h.turn, who + "　" + what, "自軍" if h.phase == "player" else "帝国軍"], true)
			_button("accept", Rect2(r.get_center().x + 20, by, 340, 100), "この直前へ戻す", choice >= 0, "gold", "", "残り %d回" % game.rewinds)
		"supply":
			_rows(r, game.state.convoy.size(), func(i: int) -> Array:
				var it: Dictionary = game.state.convoy[i]
				var def: Dictionary = game.data.weapons.get(it.id, {})
				return ["%d" % (i + 1), str(def.get("name", game.data.accessories.get(it.id, {}).get("name", it.id))), "%d 回" % int(it.get("uses", 0)) if it.has("uses") else "装飾品"], false)
			_button("accept", Rect2(r.get_center().x + 20, by, 340, 100), "受け取る", choice >= 0, "gold", "", "行動を終了します")
		"guide":
			var y: float = r.position.y + 146.0
			for l: Array in [["移動", "味方をタップし、青いマスを選ぶ。もう一度タップで決定。"], ["攻撃", "橙に光る敵を直接タップすると、最も近い足場から予測を出す。"], ["高低差", "上段から撃てば命中と威力が上がり、弓は射程も伸びる。"], ["浅瀬", "水の中は足が重く、避けにくい。床石と石棺を伝って進む。"], ["ブレイク", "三すくみで勝つと敵は反撃できなくなる。"], ["敵将", "弱点の剣・炎・戦技で盾を3枚割ると、奥義の構えも崩れる。"], ["カメラ", "ドラッグで移動、ピンチかホイールで拡大・縮小。"]]:
				Ink.diamond(self, Vector2(r.position.x + 62, y - 9), 7.0, GOLD)
				_text(_bold, Vector2(r.position.x + 86, y), l[0], 26, GOLD)
				_text(_plain, Vector2(r.position.x + 230, y), l[1], 25, PALE)
				y += 58.0
			var x: float = r.position.x + 60.0
			_button("speed", Rect2(x, by - 122, 260, 100), "演出の速さ", true, "on" if brisk else "", "", "速い" if brisk else "標準")
			_button("quality", Rect2(x + 280, by - 122, 260, 100), "描画", true, "on" if low_spec else "", "", "軽量" if low_spec else "標準")
			_button("tour", Rect2(x + 560, by - 122, 260, 100), "聖堂を見渡す", true)
			_button("retry", Rect2(x + 840, by - 122, 260, 100), "はじめから", true, "danger")
	_button("close", Rect2(r.get_center().x - (320 if mode != "guide" else 150), by, 300, 100), "閉じる" if mode in ["guide"] else "やめる", true)


## A page of rows; newest first for the timeline.
func _rows(r: Rect2, count: int, line: Callable, newest: bool) -> void:
	if count == 0:
		_text(_bold, r.position + Vector2(0, 330), "何もありません", 28, MUTED, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	for n: int in range(PAGE):
		var k: int = page * PAGE + n
		if k >= count:
			break
		var i: int = count - 1 - k if newest else k
		var row: Rect2 = Rect2(r.position.x + 50, r.position.y + 118 + 96.0 * float(n), r.size.x - 200, 86)
		var cells: Array = line.call(i)
		buttons["row/%d" % i] = {"rect": row, "enabled": true}
		var on: bool = choice == i
		var hot: bool = row.has_point(_hover) or _press_key == "row/%d" % i
		_pane(row, GOLD if on else Color(MUTED, 0.5), 1.0, 10.0, Color(0.20, 0.32, 0.56, 0.96) if on else (DEEP2.lightened(0.08) if hot else DEEP2), Color(0.09, 0.15, 0.32, 0.96) if on else DEEP)
		_text(_serif, row.position + Vector2(20, 54), cells[0], 30, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 60)
		_text(_bold, row.position + Vector2(100, 53), cells[1], 27, PALE, HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 260)
		_text(_plain, row.position + Vector2(row.size.x - 160, 52), cells[2], 22, MUTED, HORIZONTAL_ALIGNMENT_RIGHT, 136)
	_button("newer", Rect2(r.end.x - 130, r.position.y + 118, 90, 220), "▲", page > 0)
	_button("older", Rect2(r.end.x - 130, r.position.y + 372, 90, 220), "▼", (page + 1) * PAGE < count)
