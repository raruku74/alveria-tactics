extends Control
## The two cut gems and their inscriptions are drawn at display resolution.
const Cue := preload("res://scripts/vfx/vfx_cue.gd")
const GOLD: Color = Color("efcf8e")
const PAPER: Color = Color("fff5db")
const INK: Color = Color("0d1024")
var _title: SystemFont = typeface(true)
var _detail: SystemFont = typeface(false)
var _cue: Cue
var _reveal: float


static func typeface(serif: bool) -> SystemFont:
	var font: SystemFont = SystemFont.new()
	if serif:
		font.font_names = PackedStringArray(["Yu Mincho", "MS PMincho", "Noto Serif CJK JP", "Noto Serif JP", "Noto Serif"])
	else:
		font.font_names = PackedStringArray(["Georgia", "Yu Gothic UI", "Meiryo", "Noto Sans CJK JP", "Noto Sans JP"])
	font.font_weight = 700 if serif else 500
	return font


static func diamond(canvas: CanvasItem, at: Vector2, half: Vector2, color: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([
		at - Vector2(half.x, 0), at - Vector2(0, half.y), at + Vector2(half.x, 0), at + Vector2(0, half.y)
	]), color)


static func crest(canvas: CanvasItem, at: Vector2, scale_by: float, motif: StringName, color: Color) -> void:
	diamond(canvas, at, Vector2.ONE * (44 * scale_by), GOLD)
	diamond(canvas, at, Vector2.ONE * (42 * scale_by), INK)
	diamond(canvas, at, Vector2.ONE * (36 * scale_by), color.darkened(0.54))
	diamond(canvas, at, Vector2.ONE * (34 * scale_by), INK)
	for side: float in [-1.0, 1.0]:
		diamond(canvas, at + Vector2(31 * side, 0) * scale_by, Vector2(4, 2) * scale_by, PAPER)
	var glyph: PackedVector2Array
	if motif == &"bolt":
		glyph = PackedVector2Array([Vector2(11,-26), Vector2(-16,4), Vector2(-3,4), Vector2(-11,26), Vector2(17,-6), Vector2(4,-6)])
	elif motif == &"fire":
		glyph = PackedVector2Array([Vector2(-8,18), Vector2(-16,7), Vector2(-14,-6), Vector2(-9,1), Vector2(0,-24), Vector2(8,-3), Vector2(14,-8), Vector2(16,5), Vector2(7,18), Vector2(8,8), Vector2(0,0), Vector2(-7,10)])
	else:
		glyph = PackedVector2Array([Vector2(0,-22), Vector2(14,0), Vector2(0,22), Vector2(-14,0)])
	for i: int in glyph.size():
		glyph[i] = at + glyph[i] * scale_by
	canvas.draw_colored_polygon(glyph, color)
	diamond(canvas, at + Vector2(0, 12 if motif == &"fire" else -2) * scale_by, Vector2(3, 7) * scale_by, PAPER)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Resolve the system fonts when the scene loads, before the first button press.
func prepare(cue: Cue) -> void:
	_title.get_string_size(cue.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 49)
	_detail.get_string_size(_inscription(cue), HORIZONTAL_ALIGNMENT_LEFT, -1, 19)


func _inscription(cue: Cue) -> String:
	return "  ".join(cue.category.split(""))


func setup(cue: Cue) -> void:
	_cue = cue
	queue_redraw()


func animate(time: float, after: float) -> void:
	_reveal = smoothstep(0.0, 0.15, time)
	var fade: float = smoothstep(0.17, 0.47, after)
	modulate.a = _reveal * (1.0 - fade)
	position = Vector2(124.0 - 90.0 * (1.0 - _reveal) + 33.0 * fade, 142.0)


func _draw() -> void:
	if _cue == null:
		return
	var width: float = maxf(348, _title.get_string_size(_cue.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 49).x + 152)
	var clear: Color = Color(INK, 0.0)
	var deep: Color = Color(INK, 0.93)
	var ends: PackedVector2Array = PackedVector2Array([Vector2(-128, -56), Vector2(width - 84, -56),
		Vector2(width + 50, -56), Vector2(width + 50, 56), Vector2(width - 84, 56), Vector2(-128, 56)])
	draw_polygon(ends, PackedColorArray([clear, deep, clear, clear, deep, clear]))
	for sy: float in [-1.0, 1.0]:
		var a: Vector2 = Vector2(0, sy * 55)
		var b: Vector2 = Vector2(width - 22, sy * 55)
		draw_polyline_colors(PackedVector2Array([a - Vector2(94, 0), a, b, b + Vector2(61, 0)]),
			PackedColorArray([Color(GOLD, 0), GOLD, GOLD, Color(GOLD, 0)]), 1.6, true)
		diamond(self, b, Vector2(8, 3.5), PAPER)
		diamond(self, a, Vector2(6, 6), GOLD)
		draw_line(a + Vector2(22, -6 * sy), a + Vector2(128, -6 * sy), _cue.accent, 1)
	crest(self, Vector2.ZERO, 1.15, _cue.motif, _cue.accent)
	draw_string(_detail, Vector2(68,-21), _inscription(_cue), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, _cue.accent)
	draw_string_outline(_title, Vector2(65,33), _cue.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 49, 8, Color(INK, 0.75))
	draw_string(_title, Vector2(65,33), _cue.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 49, PAPER)
