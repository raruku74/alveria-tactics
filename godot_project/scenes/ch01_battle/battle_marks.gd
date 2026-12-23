class_name BattleMarks
extends Control

## Pixel markers over the 270p world: HP bar, weapon badge, squad tag, the boss's shields, break state
## and the bouncing numbers. Drawn on whole world pixels, so they share the grain of the sprites.

const BADGE_TEX: Texture2D = preload("res://scenes/ch01_battle/sprites/badges.png")
const GLYPH_TEX: Texture2D = preload("res://scenes/ch01_battle/sprites/glyphs.png")
const BADGES: PackedStringArray = ["sword", "lance", "axe", "bow", "fire", "wind", "thunder", "staff", "shield", "crown"]
const GLYPHS: String = "0123456789ABCDEHIKLMNPRST!+-"
const DARK: Color = Color(0.055, 0.045, 0.10, 0.94)
const ALLY: Color = Color(0.35, 0.66, 1.0)
const ENEMY: Color = Color(1.0, 0.36, 0.28)
const GOLD: Color = Color(1.0, 0.82, 0.34)
const BAR: int = 18

var diorama: Ch01Diorama
var views: Dictionary[String, BattleUnitView] = {}
var _popups: Array[Dictionary] = []


const TOP_BAR: float = 90.0  ## canvas units taken by the view buttons


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func popup(world: Vector3, text: String, color: Color, size_px: int = 2, delay: float = 0.0, rise: float = 0.0) -> void:
	_popups.append({"world": world, "text": text, "color": color, "size": size_px, "t": -delay, "rise": rise})


func clear_popups() -> void:
	_popups.clear()


func popup_count() -> int:
	return _popups.size()


func _process(delta: float) -> void:
	for p: Dictionary in _popups:
		p["t"] = float(p["t"]) + delta
	_popups = _popups.filter(func(p: Dictionary) -> bool: return float(p["t"]) < 1.05)
	queue_redraw()


## Canvas units covered by one world pixel.
func grain() -> float:
	return diorama.post.world_viewport_to_screen(Vector2.RIGHT).x - diorama.post.world_viewport_to_screen(Vector2.ZERO).x


## Drawn height of a sprite in world pixels (half when the map is zoomed out).
func _sprite_scale() -> float:
	var ratio: float = diorama.rig.ppm * DioramaUnitSprite.METRES_PER_PX * float(diorama.world_viewport.size.y) / 270.0
	return 0.5 if diorama.rig.ppm < Ch01Battle.HALF_SPRITE_PPM else maxf(1.0, floorf(ratio + 0.5))


func _draw() -> void:
	if diorama == null or diorama.rig == null:
		return
	var g: float = grain()
	var order: Array[BattleUnitView] = []
	for id: String in views:
		if views[id].visible:
			order.append(views[id])
	order.sort_custom(func(a: BattleUnitView, b: BattleUnitView) -> bool: return _feet(a).y < _feet(b).y)
	for v: BattleUnitView in order:
		_unit(v, _feet(v), g)
	for p: Dictionary in _popups:
		if float(p["t"]) >= 0.0:
			_draw_popup(p, g)


func _feet(v: BattleUnitView) -> Vector2:
	return diorama.canvas_position_of(v.global_position)


func _unit(v: BattleUnitView, feet: Vector2, g: float) -> void:
	var o: Vector2 = (feet / g).round() + Vector2(-14, 2)
	var tone: Color = ALLY if v.team == "player" else ENEMY
	if v.shown_acted:
		tone = tone.lerp(Color(0.55, 0.57, 0.64), 0.75)
	# Weapon badge
	_box(Rect2(o, Vector2(11, 11)), DARK, g)
	_box(Rect2(o, Vector2(11, 1)), tone, g)
	_box(Rect2(o + Vector2(0, 10), Vector2(11, 1)), tone, g)
	_badge(v.family, o + Vector2(1, 1), Color(1.0, 0.95, 0.84) if not v.shown_acted else Color(0.70, 0.70, 0.74), g, 9)
	# HP bar
	var bar: Vector2 = o + Vector2(11, 3)
	_box(Rect2(bar, Vector2(BAR + 2, 5)), DARK, g)
	var part: float = clampf(v.shown_hp / float(v.max_hp), 0.0, 1.0)
	var width: int = ceili(part * float(BAR))
	var fill: Color = ALLY if v.team == "player" else ENEMY
	if part <= 0.30:
		fill = Color(1.0, 0.76, 0.20)
	_box(Rect2(bar + Vector2(1, 1), Vector2(BAR, 3)), Color(0.20, 0.17, 0.26), g)
	_box(Rect2(bar + Vector2(1, 1), Vector2(width, 3)), fill, g)
	_box(Rect2(bar + Vector2(1, 1), Vector2(width, 1)), fill.lightened(0.45), g)
	# Squad tag
	if v.squad != "":
		_box(Rect2(o + Vector2(24, 7), Vector2(7, 9)), DARK, g)
		_text(v.squad, o + Vector2(24, 7), GOLD, g)
	var head: Vector2 = (feet / g).round() - Vector2(0, 60.0 * _sprite_scale() + 3.0)
	if v.is_boss:
		if feet.y > TOP_BAR + 110.0:
			head.y = maxf(head.y, ceilf(TOP_BAR / g) + 13.0)  # below the view buttons while the boss is in view
		var pitch: int = 12
		var left: Vector2 = head + Vector2(-float(v.max_shields * pitch) * 0.5, -11.0)
		for i: int in range(v.max_shields):
			var at: Vector2 = left + Vector2(float(i * pitch), 0.0)
			var up: bool = i < v.shown_shields
			for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
				_badge("shield", at + d, DARK, g)
			_badge("shield", at, GOLD if up else Color(0.24, 0.20, 0.30), g)
			if up:
				_box(Rect2(at + Vector2(2, 2), Vector2(2, 5)), Color(1.0, 0.97, 0.80), g)
				_box(Rect2(at + Vector2(7, 2), Vector2(2, 5)), Color(0.74, 0.46, 0.14), g)
	if (v.shown_broken or (v.is_boss and v.shown_shields == 0)) and not _popups.any(func(p: Dictionary) -> bool: return str(p["text"]).ends_with("BREAK!")):
		var blink: float = 0.70 + 0.30 * signf(sin(float(Time.get_ticks_msec()) * 0.008))
		_text("BREAK", head + Vector2(-15, 1 if v.is_boss else -8), Color(1.0, 0.56, 0.20, blink), g)


func _draw_popup(p: Dictionary, g: float) -> void:
	var t: float = p["t"]
	var s: int = p["size"]
	var hop: float = 0.0
	if t < 0.26:
		hop = sin(t / 0.26 * PI) * 15.0
	elif t < 0.42:
		hop = sin((t - 0.26) / 0.16 * PI) * 5.0
	var lift: float = float(p["rise"]) + 30.0 * _sprite_scale()
	var c: Color = p["color"]
	c.a = clampf((1.05 - t) * 5.0, 0.0, 1.0)
	var text: String = p["text"]
	var at: Vector2 = (diorama.canvas_position_of(p["world"]) / g).round() + Vector2(-float(text.length() * 6 * s) * 0.5, -lift - hop - 5.0 * float(s)).round()
	at.y = maxf(at.y, ceilf(TOP_BAR / g) + 2.0)
	for i: int in range(text.length()):
		# Digits land one after another
		var late: float = clampf((t - float(i) * 0.03) / 0.07, 0.0, 1.0)
		if late > 0.0:
			_glyph(text[i], at + Vector2(float(i * 6 * s), roundf((1.0 - late) * 6.0)), c, g, s)


func _text(text: String, at: Vector2, color: Color, g: float) -> void:
	for i: int in range(text.length()):
		_glyph(text[i], at + Vector2(float(i * 6), 0.0), color, g, 1)


func _glyph(ch: String, at: Vector2, color: Color, g: float, s: int) -> void:
	var i: int = GLYPHS.find(ch)
	if i >= 0:
		draw_texture_rect_region(GLYPH_TEX, Rect2(at * g, Vector2(7, 9) * float(s) * g), Rect2(float(i) * 7.0, 0.0, 7.0, 9.0), color)


func _badge(family: String, at: Vector2, color: Color, g: float, px: int = 11) -> void:
	var i: int = maxi(0, BADGES.find(family))
	draw_texture_rect_region(BADGE_TEX, Rect2(at * g, Vector2(px, px) * g), Rect2(float(i) * 11.0, 0.0, 11.0, 11.0), color)


func _box(r: Rect2, color: Color, g: float) -> void:
	draw_rect(Rect2(r.position * g, r.size * g), color)
