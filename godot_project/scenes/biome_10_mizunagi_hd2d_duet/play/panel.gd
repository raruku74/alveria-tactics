extends Control
## Buttons, the state plate and the tide gauge. Drawn and hit-tested here, so that mouse and several fingers behave the same.
## Sizes are in the project's canvas units (1080 high); at 1872 x 864 they shrink to 80 %: about 8 mm on a 6.9 inch phone.

signal chosen(id: String)

const HOME: String = "res://scenes/biome_10_mizunagi_hd2d_duet/"
const INK: Color = Color("#10131c")
const EDGE: Color = Color("#8c8a7a")
const LIT: Color = Color("#ffb56b")
const PAPER: Color = Color("#f1ebdd")
const DIM: Color = Color("#a9a398")

var title: String = ""
var place: String = "瑞凪自治領　常葉島の沖"
var state: Dictionary = {}           ## id -> {"on": bool, "note": String, "busy": bool}
var lines: PackedStringArray = PackedStringArray()
var gauge: float = 0.0               ## the sea on the little gauge: 0 干潮, 0.41 中潮, 1 満潮
var _rects: Dictionary = {}
var _held: Dictionary = {}           ## finger -> id
var _text: Font
var _head: Font

const KEYS: Array = [
	{"id": "wide", "name": "全景", "key": "Z", "group": "視点"}, {"id": "normal", "name": "標準", "key": "X", "group": "視点"}, {"id": "close", "name": "接写", "key": "C", "group": "視点"},
	{"id": "morning", "name": "朝", "key": "1", "group": "時間"}, {"id": "noon", "name": "昼", "key": "2", "group": "時間"}, {"id": "evening", "name": "宵", "key": "3", "group": "時間"},
	{"id": "tide", "name": "潮", "key": "G", "group": ""}, {"id": "tiles", "name": "マス表示", "key": "T", "group": ""}, {"id": "light", "name": "軽量モード", "key": "L", "group": ""},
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
	var small: Vector2 = Vector2(150.0, 122.0)
	var x: float = m
	for i: int in range(6):
		if i == 3:
			x += 26.0
		_rects[KEYS[i]["id"]] = Rect2(Vector2(x, h - m - small.y), small)
		x += small.x + 8.0
	var big: Vector2 = Vector2(330.0, 124.0)
	for i: int in range(3):
		_rects[KEYS[6 + i]["id"]] = Rect2(Vector2(w - m - big.x, h - m - big.y - float(2 - i) * (big.y + 14.0)), big)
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
	for g: Array in [["視点", "wide"], ["時間", "morning"]]:
		var r: Rect2 = _rects[g[1]]
		_write(_text, r.position + Vector2(2.0, -12.0), g[0], 24, PAPER, 200.0, HORIZONTAL_ALIGNMENT_LEFT, 6)
	for k: Dictionary in KEYS:
		_button(k)


func _plate() -> void:
	var r: Rect2 = Rect2(34.0, 30.0, 640.0, 74.0 + 34.0 * float(lines.size()) + 18.0)
	_box(r, INK, 0.78, EDGE, 2.0)
	draw_rect(Rect2(r.position + Vector2(16.0, 18.0), Vector2(5.0, 50.0)), LIT)
	_write(_head, r.position + Vector2(34.0, 56.0), title, 42, PAPER, 320.0)
	_write(_text, r.position + Vector2(48.0 + _head.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 42).x, 53.0), place, 17, DIM, 220.0)
	_gauge(Rect2(r.end.x - 96.0, r.position.y + 14.0, 40.0, r.size.y - 28.0))
	for i: int in range(lines.size()):
		_write(_text, r.position + Vector2(34.0, 104.0 + 34.0 * float(i)), lines[i], 21, PAPER if i < 2 else DIM, 500.0)


## The tide gauge: a leg of the torii with the three water lines.
func _gauge(r: Rect2) -> void:
	var leg: Rect2 = Rect2(r.position + Vector2(10.0, 0.0), Vector2(18.0, r.size.y))
	draw_rect(leg, Color("#c23f2a"))
	draw_rect(Rect2(leg.position + Vector2(0.0, r.size.y * 0.22), Vector2(18.0, r.size.y * 0.78)), Color("#6b5a48"))
	var marks: Array = [["満", 1.0], ["中", 0.41], ["干", 0.0]]
	var top: float = r.position.y + r.size.y * 0.24
	var low: float = r.end.y - 12.0
	var y: float = lerpf(low, top, clampf(gauge, 0.0, 1.0))
	draw_rect(Rect2(r.position.x, y, 38.0, r.end.y - y), Color(0.16, 0.55, 0.72, 0.72))
	draw_line(Vector2(r.position.x - 3.0, y), Vector2(r.position.x + 41.0, y), PAPER, 3.0)
	for m: Array in marks:
		var at: float = lerpf(low, top, float(m[1]))
		var here: bool = absf(gauge - float(m[1])) < 0.03
		draw_line(Vector2(r.position.x + 28.0, at), Vector2(r.position.x + 46.0, at), LIT if here else DIM, 2.0)
		_write(_text, Vector2(r.position.x + 52.0, at + 8.0), str(m[0]), 22, LIT if here else DIM, 30.0)


func _button(k: Dictionary) -> void:
	var id: String = k["id"]
	var r: Rect2 = _rects[id]
	var s: Dictionary = state.get(id, {})
	var on: bool = s.get("on", false)
	var held: bool = id in _held.values()
	var fill: Color = Color("#23406b") if on else INK
	if held:
		fill = fill.lightened(0.18)
	_box(r, fill, 0.88 if on else 0.80, LIT if on or s.get("busy", false) else EDGE, 4.0 if on else 2.0)
	var wide: bool = r.size.x > 200.0
	var tone: Color = Color("#fff2d8") if on else PAPER
	if wide:
		_write(_text, r.position + Vector2(24.0, 56.0), str(s.get("name", k["name"])), 34, tone, r.size.x - 80.0)
		_write(_text, r.position + Vector2(24.0, 97.0), str(s.get("note", "")), 23, LIT if s.get("busy", false) or on else DIM, r.size.x - 36.0)
		_key(r.position + Vector2(r.size.x - 48.0, 18.0), k["key"])
	else:
		_write(_text, r.position + Vector2(0.0, 72.0), k["name"], 34, tone, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		_key(r.position + Vector2(r.size.x * 0.5 - 15.0, 84.0), k["key"])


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
