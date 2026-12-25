extends Control
## Buttons and the state plate. Drawn and hit-tested here, so that mouse and several fingers behave the same.
## Sizes are in the project's canvas units (1080 high); at 1872 x 864 they shrink to 80 %: about 8 mm on a 6.9 inch phone.

signal chosen(id: String)

const HOME: String = "res://scenes/biome_02_valgant_hd2d_claude/"
const INK: Color = Color("#10131c")
const EDGE: Color = Color("#8d7a55")
const LIT: Color = Color("#ffb45a")
const PAPER: Color = Color("#f1ebdd")
const DIM: Color = Color("#a9a398")

var title: String = ""
var place: String = "ヴァルガント帝国　ヴェルカストラ"
var state: Dictionary = {}           ## id -> {"on": bool, "note": String, "busy": bool}
var lines: PackedStringArray = PackedStringArray()
var _rects: Dictionary = {}
var _held: Dictionary = {}           ## finger -> id
var _text: Font
var _head: Font

const KEYS: Array = [
	{"id": "wide", "name": "全景", "key": "Z", "group": "視点"}, {"id": "normal", "name": "標準", "key": "X", "group": "視点"}, {"id": "close", "name": "接写", "key": "C", "group": "視点"}, {"id": "up", "name": "見上げ", "key": "V", "group": "視点"},
	{"id": "day", "name": "昼", "key": "1", "group": "時間"}, {"id": "dusk", "name": "夕", "key": "2", "group": "時間"}, {"id": "night", "name": "夜", "key": "3", "group": "時間"},
	{"id": "bridge", "name": "跳ね橋", "key": "G", "group": ""}, {"id": "pour", "name": "鋳込み", "key": "M", "group": ""}, {"id": "tiles", "name": "マス表示", "key": "T", "group": ""}, {"id": "cut", "name": "断面", "key": "H", "group": ""}, {"id": "light", "name": "軽量モード", "key": "L", "group": ""},
]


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
	var small: Vector2 = Vector2(132.0, 116.0)
	var x: float = m
	for i: int in range(7):
		if i == 4:
			x += 26.0
		_rects[KEYS[i]["id"]] = Rect2(Vector2(x, h - m - small.y), small)
		x += small.x + 8.0
	var big: Vector2 = Vector2(270.0, 112.0)
	for i: int in range(5):
		_rects[KEYS[7 + i]["id"]] = Rect2(Vector2(w - m - big.x, h - m - big.y - float(4 - i) * (big.y + 10.0)), big)
	queue_redraw()


func rect_of(id: String) -> Rect2:
	return _rects[id]


func hit(p: Vector2) -> String:
	for id: String in _rects:
		if (_rects[id] as Rect2).grow(4.0).has_point(p):
			return id
	return ""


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


func _draw() -> void:
	_plate()
	for g: Array in [["視点", "wide"], ["時間", "day"]]:
		var r: Rect2 = _rects[g[1]]
		_write(_text, r.position + Vector2(2.0, -12.0), g[0], 24, PAPER, 200.0, HORIZONTAL_ALIGNMENT_LEFT, 6)
	for k: Dictionary in KEYS:
		_button(k)


func _plate() -> void:
	var r: Rect2 = Rect2(34.0, 30.0, 552.0, 74.0 + 34.0 * float(lines.size()) + 18.0)
	_box(r, INK, 0.78, EDGE, 2.0)
	draw_rect(Rect2(r.position + Vector2(16.0, 18.0), Vector2(5.0, 50.0)), LIT)
	_write(_head, r.position + Vector2(34.0, 56.0), title, 42, PAPER, 260.0)
	_write(_text, r.position + Vector2(258.0, 53.0), place, 17, DIM, 250.0)
	for i: int in range(lines.size()):
		_write(_text, r.position + Vector2(34.0, 104.0 + 34.0 * float(i)), lines[i], 22, PAPER if i < 2 else DIM, 470.0)


func _button(k: Dictionary) -> void:
	var id: String = k["id"]
	var r: Rect2 = _rects[id]
	var s: Dictionary = state.get(id, {})
	var on: bool = s.get("on", false)
	var held: bool = id in _held.values()
	var fill: Color = Color("#5a2c14") if on else INK
	if held:
		fill = fill.lightened(0.18)
	_box(r, fill, 0.88 if on else 0.80, LIT if on or s.get("busy", false) else EDGE, 4.0 if on else 2.0)
	var wide: bool = r.size.x > 200.0
	var tone: Color = Color("#fff2d8") if on else PAPER
	if wide:
		_write(_text, r.position + Vector2(24.0, 50.0), k["name"], 32, tone, r.size.x - 80.0)
		_write(_text, r.position + Vector2(24.0, 89.0), str(s.get("note", "")), 23, LIT if s.get("busy", false) or on else DIM, r.size.x - 36.0)
		_key(r.position + Vector2(r.size.x - 48.0, 18.0), k["key"])
	else:
		_write(_text, r.position + Vector2(0.0, 66.0), k["name"], 32, tone, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		_key(r.position + Vector2(r.size.x * 0.5 - 15.0, 78.0), k["key"])


func _key(p: Vector2, letter: String) -> void:
	draw_rect(Rect2(p, Vector2(30.0, 28.0)), Color(1, 1, 1, 0.10))
	draw_rect(Rect2(p, Vector2(30.0, 28.0)), Color(EDGE, 0.8), false, 1.5)
	draw_string(_text, p + Vector2(0.0, 22.0), letter, HORIZONTAL_ALIGNMENT_CENTER, 30.0, 20, DIM)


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
