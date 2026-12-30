extends Control
## Buttons, the state plate, the marks over chests, doors and houses, and the message box. Drawn and hit-tested here, so that mouse and
## several fingers behave the same. Sizes are in the project's canvas units (1080 high); at 1872 x 864 they shrink to 80 %: a button is
## then about 8 mm wide on a 6.9 inch phone.

signal chosen(id: String)

const HOME: String = "res://scenes/biome_01_leordia_hd2d_duet/"
const INK: Color = Color("#10201a")
const EDGE: Color = Color("#9c8f63")
const LIT: Color = Color("#f0c05a")
const PAPER: Color = Color("#f4eedd")
const DIM: Color = Color("#b3ac98")
const ON: Color = Color("#2f5d3a")

var title: String = ""
var place: String = "レオルディア王国　HD-2D見本"
var state: Dictionary = {}           ## id -> {"on": bool, "note": String, "busy": bool, "name": String, "gone": bool}
var lines: PackedStringArray = PackedStringArray()
var message: Dictionary = {}         ## {"title", "speaker", "text", "item", "icon"}: empty = no box
var badges: Array = []               ## [place on the canvas, icon, bright, id]: marks over things that can be used
var _rects: Dictionary = {}
var _held: Dictionary = {}           ## finger -> id
var _text: Font
var _head: Font

const KEYS: Array = [
	{"id": "wide", "name": "俯瞰", "key": "Z"}, {"id": "normal", "name": "通常", "key": "X"}, {"id": "close", "name": "見上げ", "key": "C"},
	{"id": "morning", "name": "朝霧", "key": "1"}, {"id": "noon", "name": "昼", "key": "2"}, {"id": "evening", "name": "夕", "key": "3"},
	{"id": "next", "name": "次へ", "key": "G"}, {"id": "reset", "name": "戻す", "key": "B"},
	{"id": "water", "name": "川の水位", "key": "R"}, {"id": "fire", "name": "麦畑", "key": "F"},
	{"id": "tiles", "name": "マス表示", "key": "T"}, {"id": "cut", "name": "断面カット", "key": "H"}, {"id": "light", "name": "軽量モード", "key": "L"},
	{"id": "act", "name": "使う", "key": "E"},
]
const SMALL: int = 8                 ## so many of them stand in the row at the bottom
const COLUMN: int = 5                ## and so many in the column at the right


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_text = load(HOME + "res/font_text.res")
	_head = load(HOME + "res/font_title.res")
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	_rects.clear()
	var w: float = size.x
	var h: float = size.y
	var m: float = 34.0
	var small: Vector2 = Vector2(146.0, 118.0)
	var x: float = m
	for i: int in range(SMALL):
		if i == 3 or i == 6:
			x += 24.0
		_rects[KEYS[i]["id"]] = Rect2(Vector2(x, h - m - small.y), small)
		x += small.x + 8.0
	var big: Vector2 = Vector2(296.0, 108.0)
	for i: int in range(COLUMN):
		_rects[KEYS[SMALL + i]["id"]] = Rect2(Vector2(w - m - big.x, h - m - big.y - float(COLUMN - 1 - i) * (big.y + 10.0)), big)
	_rects["act"] = Rect2(Vector2(x + 2.0, h - m - small.y), Vector2(minf(296.0, w - m - big.x - 14.0 - x - 2.0), small.y))
	queue_redraw()


func rect_of(id: String) -> Rect2:
	return _rects[id]


## Where the message box stands: in the middle, above the row of buttons, clear of both sides.
func message_rect() -> Rect2:
	var room: float = (_rects["water"] as Rect2).position.x - 34.0 - 40.0
	var w: float = minf(980.0, room)
	var h: float = 74.0 + 38.0 * float(_folded(str(message.get("text", "")), 27, w - 64.0).size()) + (52.0 if str(message.get("item", "")) != "" else 16.0)
	return Rect2(34.0 + (room - w) * 0.5, size.y - 34.0 - 118.0 - 52.0 - h, w, h)


func hit(p: Vector2) -> String:
	if not message.is_empty() and message_rect().has_point(p):
		return "message"
	for id: String in _rects:
		if not bool(state.get(id, {}).get("gone", false)) and (_rects[id] as Rect2).grow(4.0).has_point(p):
			return id
	return ""


## True where a button, the plate or a message lies: marks over the map keep away from there.
func covers(p: Vector2) -> bool:
	return hit(p) != "" or plate_rect().grow(20.0).has_point(p)


## Returns true when the finger belongs to a button.
func press(finger: int, p: Vector2) -> bool:
	var id: String = hit(p)
	if id == "":
		return false
	_held[finger] = id
	queue_redraw()
	return true


func release(finger: int, p: Vector2) -> bool:
	if not _held.has(finger):
		return false
	var id: String = _held[finger]
	_held.erase(finger)
	queue_redraw()
	if hit(p) == id:
		chosen.emit(id)
	return true


func holds(finger: int) -> bool:
	return _held.has(finger)


func update(new_state: Dictionary, new_lines: PackedStringArray, new_badges: Array = []) -> void:
	if new_state.hash() != state.hash() or new_lines != lines or new_badges.hash() != badges.hash():
		state = new_state
		lines = new_lines
		badges = new_badges
		queue_redraw()


func tell(what: Dictionary) -> void:
	message = what
	queue_redraw()


## How wide a text really is on this screen. The number of the font alone is not enough: glyphs sit on whole pixels of the window, so on a
## phone (interface at 80 %) a line can come out a few pixels longer than measured. Every line therefore gets room to spare.
func _wide(f: Font, s: String, px: int) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x


## The state plate at the top left. Its width follows the longest line, never the other way round; nothing in it is ever clipped.
func plate_rect() -> Rect2:
	var w: float = plate_text_end() - 34.0
	return Rect2(34.0, 30.0, minf(maxf(ceilf(w * 1.03) + 40.0, 560.0), size.x - 68.0), 74.0 + 34.0 * float(lines.size()) + 18.0)


## Where the longest text of the plate ends, for the checks.
func plate_text_end() -> float:
	var w: float = 34.0 + _wide(_head, title, 42) + 18.0 + _wide(_text, place, 17)
	for l: String in lines:
		w = maxf(w, 34.0 + _wide(_text, l, 21))
	return 34.0 + w


func _draw() -> void:
	for b: Array in badges:
		_badge(b[0], b[1], b[2])
	_plate()
	for g: Array in [["視点", "wide"], ["時間", "morning"], ["扉・宝箱・訪問", "next"]]:
		var r: Rect2 = _rects[g[1]]
		_write(_text, r.position + Vector2(2.0, -12.0), g[0], 24, PAPER, 320.0, HORIZONTAL_ALIGNMENT_LEFT, 6)
	for k: Dictionary in KEYS:
		if not bool(state.get(k["id"], {}).get("gone", false)):
			_button(k)
	if not message.is_empty():
		_message()


func _plate() -> void:
	var r: Rect2 = plate_rect()
	_box(r, INK, 0.80, EDGE, 2.0)
	draw_rect(Rect2(r.position + Vector2(16.0, 18.0), Vector2(5.0, 50.0)), LIT)
	_write(_head, r.position + Vector2(34.0, 56.0), title, 42, PAPER, -1.0)
	_write(_text, r.position + Vector2(52.0 + _wide(_head, title, 42), 53.0), place, 17, DIM, -1.0)
	for i: int in range(lines.size()):
		var room: float = r.size.x - 34.0 - 24.0                          # only a window narrower than any phone makes a line smaller
		var px: int = mini(21, floori(21.0 * room / maxf(_wide(_text, lines[i], 21), 1.0)))
		_write(_text, r.position + Vector2(34.0, 104.0 + 34.0 * float(i)), lines[i], px, PAPER if i != 1 else DIM, -1.0)


func _button(k: Dictionary) -> void:
	var id: String = k["id"]
	var r: Rect2 = _rects[id]
	var s: Dictionary = state.get(id, {})
	var on: bool = s.get("on", false)
	var held: bool = id in _held.values()
	var fill: Color = ON if on else INK
	if held:
		fill = fill.lightened(0.18)
	_box(r, fill, 0.90 if on else 0.82, LIT if on or s.get("busy", false) else EDGE, 4.0 if on else 2.0)
	var wide: bool = r.size.x > 200.0
	var tone: Color = Color("#fff2d8") if on else PAPER
	if wide:
		_write(_text, r.position + Vector2(20.0, 50.0), str(s.get("name", k["name"])), 32 if r.size.x > 280.0 else 30, tone, r.size.x - 60.0)
		_write(_text, r.position + Vector2(20.0, 88.0), str(s.get("note", "")), 22, LIT if s.get("busy", false) or on else DIM, r.size.x - 32.0)
		_key(r.position + Vector2(r.size.x - 44.0, 14.0), k["key"])
	else:
		_write(_text, r.position + Vector2(0.0, 70.0), k["name"], 34, tone, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		_key(r.position + Vector2(r.size.x * 0.5 - 15.0, 81.0), k["key"])


func _key(p: Vector2, letter: String) -> void:
	draw_rect(Rect2(p, Vector2(30.0, 28.0)), Color(1, 1, 1, 0.10))
	draw_rect(Rect2(p, Vector2(30.0, 28.0)), Color(EDGE, 0.8), false, 1.5)
	draw_string(_text, p + Vector2(0.0, 22.0), letter, HORIZONTAL_ALIGNMENT_CENTER, 30.0, 20, DIM)


# --- messages, marks, icons --------------------------------------------------------------------------------------------------------

func _message() -> void:
	var r: Rect2 = message_rect()
	_box(r, INK, 0.92, LIT, 3.0)
	var who: String = str(message.get("speaker", ""))
	_write(_head, r.position + Vector2(30.0, 48.0), who if who != "" else str(message.get("title", "")), 32, LIT, -1.0)
	if who != "":
		_write(_text, r.position + Vector2(48.0 + _wide(_head, who, 32), 46.0), str(message.get("title", "")), 19, DIM, -1.0)
	var y: float = 92.0
	for l: String in _folded(str(message.get("text", "")), 27, r.size.x - 64.0):
		_write(_text, r.position + Vector2(30.0, y), l, 27, PAPER, -1.0)
		y += 38.0
	if str(message.get("item", "")) != "":
		var at: Vector2 = Vector2(r.position.x + 30.0, r.end.y - 58.0)
		icon(at + Vector2(22.0, 20.0), str(message.get("icon", "")), 20.0, LIT)
		_write(_text, at + Vector2(56.0, 30.0), "%s を手に入れた" % message["item"], 29, Color("#fff2d8"), -1.0)
	_write(_text, r.position + Vector2(r.size.x - 150.0, 40.0), "タップで閉じる", 18, DIM, 140.0)


## Breaks a text into lines that fit; Japanese may break anywhere but not before 、。！ and the like.
func _folded(s: String, px: int, room: float) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var l: String = ""
	for c: String in s:
		if l != "" and _wide(_text, l + c, px) * 1.02 > room and not c in "、。！？」』）ー":
			out.append(l)
			l = ""
		l += c
	if l != "":
		out.append(l)
	return out


func message_fits() -> bool:
	return _folded(str(message.get("text", "")), 27, message_rect().size.x - 64.0).size() <= 2


func _badge(p: Vector2, what: String, bright: bool) -> void:
	var c: Vector2 = p.round()
	var q: PackedVector2Array = PackedVector2Array([c + Vector2(-23, -52), c + Vector2(23, -52), c + Vector2(29, -46), c + Vector2(29, -8), c + Vector2(23, -2), c + Vector2(8, -2), c + Vector2(0, 10), c + Vector2(-8, -2), c + Vector2(-23, -2), c + Vector2(-29, -8), c + Vector2(-29, -46)])
	draw_colored_polygon(q, Color(ON if bright else INK, 0.94))
	q.append(q[0])
	draw_polyline(q, LIT if bright else EDGE, 3.0 if bright else 2.0, true)
	icon(c + Vector2(0.0, -27.0), what, 17.0, Color("#fff2d8") if bright else PAPER)


## Small drawings, so that no picture file is needed: chest, lock, house, key, flask, sword, ring, coin.
func icon(c: Vector2, what: String, r: float, ink: Color) -> void:
	var p: Callable = func(list: Array) -> PackedVector2Array:
		var out: PackedVector2Array = PackedVector2Array()
		for v: Vector2 in list:
			out.append(c + v * r)
		return out
	var w: float = maxf(r * 0.16, 2.0)
	match what:
		"chest":
			draw_colored_polygon(p.call([Vector2(-1, -0.05), Vector2(1, -0.05), Vector2(1, 0.75), Vector2(-1, 0.75)]), ink)
			draw_colored_polygon(p.call([Vector2(-1, -0.20), Vector2(-0.85, -0.62), Vector2(-0.55, -0.78), Vector2(0.55, -0.78), Vector2(0.85, -0.62), Vector2(1, -0.20)]), ink)
			draw_rect(Rect2(c + Vector2(-0.18, -0.22) * r, Vector2(0.36, 0.46) * r), Color(INK))
			draw_rect(Rect2(c + Vector2(-0.07, -0.10) * r, Vector2(0.14, 0.20) * r), Color(LIT))
		"lock":
			draw_arc(c + Vector2(0, -0.18) * r, 0.46 * r, PI, TAU, 14, ink, w * 1.3, true)
			draw_colored_polygon(p.call([Vector2(-0.74, -0.12), Vector2(0.74, -0.12), Vector2(0.74, 0.82), Vector2(-0.74, 0.82)]), ink)
			draw_circle(c + Vector2(0, 0.24) * r, 0.17 * r, Color(INK))
			draw_rect(Rect2(c + Vector2(-0.07, 0.26) * r, Vector2(0.14, 0.32) * r), Color(INK))
		"door":
			draw_colored_polygon(p.call([Vector2(-0.6, 0.85), Vector2(-0.6, -0.35), Vector2(-0.35, -0.75), Vector2(0, -0.88), Vector2(0.35, -0.75), Vector2(0.6, -0.35), Vector2(0.6, 0.85)]), ink)
			draw_circle(c + Vector2(0.32, 0.10) * r, 0.11 * r, Color(INK))
		"house":
			draw_colored_polygon(p.call([Vector2(-1.05, -0.02), Vector2(0, -0.92), Vector2(1.05, -0.02)]), ink)
			draw_colored_polygon(p.call([Vector2(-0.76, 0.06), Vector2(0.76, 0.06), Vector2(0.76, 0.85), Vector2(-0.76, 0.85)]), ink)
			draw_rect(Rect2(c + Vector2(-0.20, 0.28) * r, Vector2(0.40, 0.57) * r), Color(INK))
		"key":
			draw_arc(c + Vector2(-0.52, 0) * r, 0.36 * r, 0.0, TAU, 18, ink, w * 1.4, true)
			draw_line(c + Vector2(-0.16, 0) * r, c + Vector2(0.98, 0) * r, ink, w * 1.4)
			draw_line(c + Vector2(0.62, 0) * r, c + Vector2(0.62, 0.40) * r, ink, w * 1.4)
			draw_line(c + Vector2(0.92, 0) * r, c + Vector2(0.92, 0.32) * r, ink, w * 1.4)
		"flask":
			draw_colored_polygon(p.call([Vector2(-0.22, -0.55), Vector2(0.22, -0.55), Vector2(0.22, -0.18), Vector2(0.66, 0.42), Vector2(0.52, 0.86), Vector2(-0.52, 0.86), Vector2(-0.66, 0.42), Vector2(-0.22, -0.18)]), ink)
			draw_rect(Rect2(c + Vector2(-0.32, -0.90) * r, Vector2(0.64, 0.24) * r), ink)
			draw_colored_polygon(p.call([Vector2(-0.42, 0.34), Vector2(0.42, 0.34), Vector2(0.46, 0.68), Vector2(-0.46, 0.68)]), Color("#4f9a52"))
		"sword":
			draw_colored_polygon(p.call([Vector2(0.90, -0.94), Vector2(0.98, -0.62), Vector2(-0.14, 0.46), Vector2(-0.44, 0.16)]), ink)
			draw_line(c + Vector2(-0.68, -0.04) * r, c + Vector2(0.04, 0.70) * r, ink, w * 1.3)
			draw_line(c + Vector2(-0.36, 0.38) * r, c + Vector2(-0.82, 0.84) * r, ink, w * 1.5)
		"ring":
			draw_arc(c + Vector2(0, 0.24) * r, 0.58 * r, 0.0, TAU, 24, ink, w * 1.5, true)
			draw_colored_polygon(p.call([Vector2(0, -0.98), Vector2(0.36, -0.66), Vector2(0, -0.26), Vector2(-0.36, -0.66)]), Color("#5fb87a"))
		"coin":
			draw_circle(c, 0.82 * r, ink)
			draw_arc(c, 0.60 * r, 0.0, TAU, 24, Color(INK, 0.8), w * 0.8, true)
			draw_colored_polygon(p.call([Vector2(0, -0.40), Vector2(0.26, 0), Vector2(0, 0.40), Vector2(-0.26, 0)]), Color(INK, 0.85))


func _box(r: Rect2, fill: Color, alpha: float, edge: Color, width: float) -> void:
	var c: float = 10.0
	var p: PackedVector2Array = PackedVector2Array([r.position + Vector2(c, 0), Vector2(r.end.x - c, r.position.y), Vector2(r.end.x, r.position.y + c), Vector2(r.end.x, r.end.y - c), r.end - Vector2(c, 0), Vector2(r.position.x + c, r.end.y), Vector2(r.position.x, r.end.y - c), r.position + Vector2(0, c)])
	draw_colored_polygon(p, Color(fill, alpha))
	p.append(p[0])
	draw_polyline(p, edge, width, true)


func _write(f: Font, p: Vector2, s: String, px: int, c: Color, w: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, outline: int = 0) -> void:
	if outline > 0:
		draw_string_outline(f, p, s, align, w, px, outline, Color(INK, 0.9))
	draw_string(f, p, s, align, w, px, c)
