extends Control
## Buttons, the state plate and the message box; nothing in here floats over the map. Drawn and hit-tested here, so that mouse and
## several fingers behave the same. Sizes are in the project's canvas units (1080 high); at 1872 x 864 they shrink to 80 %: a button is
## then about 8 mm wide on a 6.9 inch phone.

signal chosen(id: String)

const HOME: String = "res://scenes/biome_08_altan_hd2d_duet/"
const INK: Color = Color("#161b22")
const EDGE: Color = Color("#8f97a3")
const LIT: Color = Color("#e2ac55")
const PAPER: Color = Color("#f1efe9")
const DIM: Color = Color("#aeb0b2")
const ON: Color = Color("#6a4c1e")

var title: String = ""
var place: String = "アルタン草原連合　HD-2D見本"
var state: Dictionary = {}           ## id -> {"on": bool, "note": String, "busy": bool, "name": String, "gone": bool}
var lines: PackedStringArray = PackedStringArray()
var message: Dictionary = {}         ## {"title", "text"}: empty = no box
var _rects: Dictionary = {}
var _held: Dictionary = {}           ## finger -> id
var _text: Font
var _head: Font

const KEYS: Array = [
	{"id": "wide", "name": "俯瞰", "key": "Z"}, {"id": "normal", "name": "通常", "key": "X"}, {"id": "close", "name": "見上げ", "key": "C"},
	{"id": "morning", "name": "朝風", "key": "1"}, {"id": "noon", "name": "白昼", "key": "2"}, {"id": "evening", "name": "夕陽", "key": "3"},
	{"id": "reset", "name": "戻す", "key": "B"},
	{"id": "fire", "name": "穂草の野火", "key": "R"}, {"id": "herd", "name": "白馬の早駆け", "key": "F"}, {"id": "wind", "name": "風向き", "key": "G"},
	{"id": "tiles", "name": "マス表示", "key": "T"}, {"id": "cut", "name": "断面カット", "key": "H"}, {"id": "light", "name": "軽量モード", "key": "L"},
	{"id": "act", "name": "使う", "key": "E"},
]
const SMALL: int = 7                 ## so many of them stand in the row at the bottom
const COLUMN: int = 6                ## and so many in the column at the right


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
	var room: float = (_rects["fire"] as Rect2).position.x - 34.0 - 40.0
	var w: float = minf(980.0, room)
	var h: float = 74.0 + 38.0 * float(_folded(str(message.get("text", "")), 27, w - 64.0).size()) + 16.0
	return Rect2(34.0 + (room - w) * 0.5, size.y - 34.0 - 118.0 - 52.0 - h, w, h)


func hit(p: Vector2) -> String:
	if not message.is_empty() and message_rect().has_point(p):
		return "message"
	for id: String in _rects:
		if not bool(state.get(id, {}).get("gone", false)) and (_rects[id] as Rect2).grow(4.0).has_point(p):
			return id
	return ""


## True where a button, the plate or a message lies.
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


func update(new_state: Dictionary, new_lines: PackedStringArray) -> void:
	if new_state.hash() != state.hash() or new_lines != lines:
		state = new_state
		lines = new_lines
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
	_plate()
	for g: Array in [["視点", "wide"], ["時間", "morning"], ["仕掛け", "reset"]]:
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


# --- messages ----------------------------------------------------------------------------------------------------------------------------

func _message() -> void:
	var r: Rect2 = message_rect()
	_box(r, INK, 0.92, LIT, 3.0)
	_write(_head, r.position + Vector2(30.0, 48.0), str(message.get("title", "")), 32, LIT, -1.0)
	var y: float = 92.0
	for l: String in _folded(str(message.get("text", "")), 27, r.size.x - 64.0):
		_write(_text, r.position + Vector2(30.0, y), l, 27, PAPER, -1.0)
		y += 38.0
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
