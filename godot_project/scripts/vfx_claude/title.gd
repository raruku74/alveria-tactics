extends Control
## Skill name at output resolution. No box: brushed ink, one hairline, letters that settle into place.
## `cut` slides the two halves apart along the line of the thrust.
const PAPER: Color = Color("fbf6ea")
const INK: Color = Color(0.030, 0.036, 0.090)
const SIZE: int = 66
var _serif: SystemFont = face(true)
var _sans: SystemFont = face(false)
var _name: String
var _note: String
var _tone: Color
var _time: float
var _after: float
var _severed: bool
var _halves: Array[Control] = []


class Half extends Control:
	var host: Control
	func _draw() -> void:
		host.letters(self, -position.y)


static func face(serif: bool) -> SystemFont:
	var font: SystemFont = SystemFont.new()
	font.font_names = PackedStringArray(["Yu Mincho", "MS PMincho", "Noto Serif CJK JP", "Noto Serif JP", "serif"] if serif
		else ["Yu Gothic UI", "Meiryo", "Noto Sans CJK JP", "Noto Sans JP", "sans-serif"])
	font.font_weight = 600 if serif else 500
	return font


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(820, 170)
	for i: int in 2:
		var half: Half = Half.new()
		half.host = self
		half.clip_contents = true
		half.mouse_filter = Control.MOUSE_FILTER_IGNORE
		half.position = Vector2(0, 0 if i == 0 else 92)
		half.size = Vector2(820, 92 if i == 0 else 78)
		add_child(half)
		_halves.append(half)


## Shape the glyphs while loading, not on the first cast.
func prepare(words: String, note: String) -> void:
	_serif.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE)
	_sans.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 23)


func begin(words: String, note: String, tone: Color, severed: bool) -> void:
	_name = words
	_note = note
	_tone = tone
	_severed = severed


func animate(t: float, after: float) -> void:
	_time = t
	_after = after
	var out: float = smoothstep(0.10, 0.45, after) if _severed else smoothstep(0.25, 0.75, after)
	modulate.a = smoothstep(0.0, 0.10, t) * (1.0 - out)
	var slip: float = (1.0 - exp(-maxf(after, 0.0) * 11.0)) * 26.0 if _severed else 0.0
	_halves[0].position = Vector2(slip, -slip * 0.10)
	_halves[1].position = Vector2(-slip, 92 + slip * 0.10)
	visible = modulate.a > 0.003
	if visible:
		queue_redraw()
		for half: Control in _halves:
			half.queue_redraw()


func _draw() -> void:
	var w: float = 760.0 * (1.0 - pow(1.0 - clampf(_time / 0.30, 0.0, 1.0), 3.0))
	var clear: Color = Color(INK, 0.0)
	var deep: Color = Color(INK, 0.80)
	draw_polygon(PackedVector2Array([Vector2(-120, 6), Vector2(150, 6), Vector2(w, 34), Vector2(w, 128), Vector2(150, 158), Vector2(-120, 158)]),
		PackedColorArray([clear, deep, clear, clear, deep, clear]))


func letters(on: CanvasItem, shift: float) -> void:
	var base: Vector2 = Vector2(58, 106 + shift)
	var x: float = base.x
	for i: int in _name.length():
		var k: float = clampf((_time - 0.03 - i * 0.028) / 0.20, 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 3.0)
		var at: Vector2 = Vector2(x + 30.0 * (1.0 - k), base.y)
		var glyph: String = _name[i]
		on.draw_string_outline(_serif, at, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 10, Color(INK, 0.72 * k))
		on.draw_string(_serif, at, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color(PAPER, k))
		x += _serif.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x + 9.0
	var line: float = 1.0 - pow(1.0 - clampf((_time - 0.05) / 0.34, 0.0, 1.0), 4.0)
	var y: float = base.y + 25.0
	on.draw_line(Vector2(base.x - 46, y), Vector2(base.x - 46 + (x - base.x + 92) * line, y), Color(_tone, 0.95), 2.0, true)
	var tip: Vector2 = Vector2(base.x - 46 + (x - base.x + 92) * line, y)
	on.draw_colored_polygon(PackedVector2Array([tip - Vector2(9, 0), tip - Vector2(0, 4), tip + Vector2(16, 0), tip + Vector2(0, 4)]), PAPER)
	on.draw_string(_sans, Vector2(base.x + 2, base.y - 70), _note, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color(_tone.lerp(PAPER, 0.25), line))
