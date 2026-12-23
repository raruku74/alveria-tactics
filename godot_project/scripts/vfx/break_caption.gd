extends Control
## Display-resolution lettering stays legible over the 270-line world.
const Art := preload("res://scripts/vfx/skill_banner.gd")
const WARM: Color = Color("ffb432")
const RUBY: Color = Color("b52c2e")
const SIZE: int = 86

var _font: SystemFont = SystemFont.new()
var _text: String
var _width: float


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font.font_names = PackedStringArray(["Georgia", "Cambria", "Noto Serif", "serif"])
	_font.font_weight = 900
	_font.font_italic = true
	hide()


func prepare() -> void:
	_font.get_string_size("SHIELD BREAK!!", HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE)


func setup(shields: bool) -> void:
	_text = "SHIELD BREAK!!" if shields else "BREAK!!"
	_width = _font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
	queue_redraw()


func animate(hit: float, at: Vector2, screen: Vector2) -> void:
	visible = hit >= 0 and hit < 0.65
	if not visible:
		return
	var linger: float = 1.0 - smoothstep(0.38, 0.65, hit)
	var k: float = 1.0 + (1.0 - smoothstep(0.0, 0.14, hit)) * 0.22
	var w: float = (_width * 0.5 + 99) * k
	scale = Vector2.ONE * k
	position = Vector2(clampf(at.x, w, screen.x - w), maxf(102.0, at.y - 285 - 55 * (1.0 - linger)))
	rotation = -0.082
	modulate.a = linger


func _draw() -> void:
	if _text.is_empty():
		return
	var start: Vector2 = Vector2(-_width * 0.50, 21)
	var outline: Color = Color("230d25")
	for s: float in [-1.0, 1.0]:
		var a: Vector2 = Vector2(s * (_width * 0.50 + 27.0), -4.0)
		draw_colored_polygon(PackedVector2Array([a, a + Vector2(68 * s, -7), a + Vector2(9 * s, 3)]), WARM)
		Art.diamond(self, a, Vector2(12, 17), outline)
		Art.diamond(self, a, Vector2(9, 14), WARM)
		Art.diamond(self, a, Vector2(5, 8), Art.PAPER)
	draw_string_outline(_font, start + Vector2(1, 6), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 17, outline)
	draw_string_outline(_font, start + Vector2(0, 4), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 9, RUBY)
	draw_string_outline(_font, start, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 5, WARM)
	draw_string(_font, start, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color("fff4c2"))
	draw_colored_polygon(PackedVector2Array([start + Vector2(-15, 19), start + Vector2(_width, 8),
		start + Vector2(44, 22)]), WARM)
