class_name CutinPattern
extends Control

## One way to stage a critical hit. BattleCutin owns the clock and calls pose(t) every frame with
## 0 .. contact(); the blow lands at contact(), then strike(age) plays over the board for tail() seconds.

const Ink := preload("res://scenes/battle_prototype/ink.gd")
const PAPER: Color = Color("fbf4e4")
const INK: Color = Color("0d0a14")

var hero: BattleHero
var glow: Color
var mark: Vector2                  ## the target on the canvas
var actor: Vector2                 ## the attacker on the canvas
var unit: float = 1.0              ## canvas pixels per 1080p pixel
var low_spec: bool = false
var _t: float = 0.0
var _age: float = -1.0
var _rect: ColorRect = ColorRect.new()
var _mat: ShaderMaterial = ShaderMaterial.new()
var _type: Letters = Letters.new()
var _bold: Font = Ink.font(true)


class Letters extends Control:
	func _draw() -> void:
		(get_parent() as CutinPattern).lettering(self)


func _init(shader: Shader) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_mat.shader = shader
	_rect.material = _mat
	for c: Control in [_rect, _type]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(c)
	_type.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func open(who: BattleHero) -> void:
	hero = who
	glow = who.glow()
	_age = -1.0
	unit = size.y / 1080.0
	put({
		"canvas": size, "face_tex": who.fierce, "face_eyes": who.eyes(), "face_flip": who.flip, "face_pixels": who.pixel_art,
		"face_region": Vector4(who.region.position.x, who.region.position.y, who.region.size.x, who.region.size.y),
		"theme": who.theme, "glow": glow,
	})


func contact() -> float:
	return 0.8


func tail() -> float:
	return 0.2


func pose(t: float) -> void:
	_t = t
	_type.queue_redraw()


func strike(age: float) -> void:
	_age = age
	_type.queue_redraw()


## 1 = panel, cards and markers are out of the way.
func veil(t: float) -> float:
	return ramp(t, 0.0, 0.06) * (1.0 - ramp(t, contact() + 0.10, contact() + tail()))


## Horizontal place of the fight on the screen (0..1), or -1 to leave the board where it is.
func board_x(_t_now: float) -> float:
	return -1.0


## Speed of the world behind the cut-in.
func world_speed(_t_now: float) -> float:
	return 1.0


func lettering(_on: Control) -> void:
	pass


# --- Helpers ------------------------------------------------------------------------------------

func put(values: Dictionary) -> void:
	for key: String in values:
		_mat.set_shader_parameter(key, values[key])


## The face with its pupils around `at` and `head` canvas pixels from eyes to chin: equal heads for everyone.
func place_face(at: Vector2, head: float, turn: float) -> void:
	put({"face_at": at, "face_scale": head / hero.head(), "face_turn": turn})


## Tilt of the line through the pupils, as drawn.
func eye_tilt() -> float:
	var d: Vector2 = hero.eye_right - hero.eye_left
	return atan2(d.y, d.x)


## A blade of light: polygons thinner than a hair cannot be triangulated, so they are left out.
func sliver(on: Control, points: PackedVector2Array, thick: float, color: Color) -> void:
	if thick >= 0.4 and color.a > 0.01:
		on.draw_colored_polygon(points, color)


static func ramp(t: float, a: float, b: float) -> float:
	return clampf((t - a) / maxf(b - a, 0.0001), 0.0, 1.0)


static func out3(x: float) -> float:
	return 1.0 - pow(1.0 - x, 3.0)


static func in3(x: float) -> float:
	return x * x * x


static func back(x: float, over: float = 1.7) -> float:
	var k: float = x - 1.0
	return 1.0 + (over + 1.0) * k * k * k + over * k * k


func text_width(font: Font, words: String, px: int, gap: float) -> float:
	var w: float = 0.0
	for ch: String in words:
		w += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + gap
	return w - gap


func tracked(on: Control, font: Font, at: Vector2, words: String, px: int, gap: float, color: Color) -> void:
	var x: float = at.x
	for ch: String in words:
		on.draw_string(font, Vector2(x, at.y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
		x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + gap
