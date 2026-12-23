class_name BattleCutin
extends Control

## Critical-hit band: the stage darkens, a slanted strip slams in with the attacker's portrait and speed lines.

const Ink := preload("res://scenes/battle_prototype/ink.gd")
const SECONDS: float = 0.95

var free_area: Rect2 = Rect2(0, 0, 1300, 1080)
var _t: float = SECONDS
var _view: BattleUnitView
var _bold: Font = Ink.font(true)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_for(view: BattleUnitView) -> void:
	_view = view
	_t = 0.0
	visible = true


func stop() -> void:
	_t = SECONDS
	visible = false


func active() -> bool:
	return _t < SECONDS


func _process(delta: float) -> void:
	if active():
		_t += delta
		queue_redraw()
		if not active():
			visible = false


func _draw() -> void:
	if _view == null or not active():
		return
	var w: float = size.x
	var enter: float = 1.0 - pow(1.0 - clampf(_t / 0.16, 0.0, 1.0), 3.0)
	var leave: float = clampf((_t - 0.78) / 0.17, 0.0, 1.0)
	var ally: bool = _view.team == "player"
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.06, 0.58 * enter * (1.0 - leave)))
	var mid: float = size.y * 0.44
	var half: float = 168.0 * enter * (1.0 - leave)
	if half < 2.0:
		return
	var tilt: float = 46.0
	var band: PackedVector2Array = [Vector2(0, mid - half + tilt), Vector2(w, mid - half - tilt), Vector2(w, mid + half - tilt), Vector2(0, mid + half + tilt)]
	var deep: Color = Color(0.05, 0.16, 0.14) if ally else Color(0.22, 0.03, 0.06)
	var glow: Color = Color(0.16, 0.46, 0.33) if ally else Color(0.62, 0.10, 0.10)
	draw_polygon(band, PackedColorArray([glow, deep, deep, glow.darkened(0.35)]))
	# Speed lines in chunky steps, like the pixel world behind them
	for i: int in range(30):
		var seed_f: float = float(hash(i * 7919) % 1000) / 1000.0
		var y: float = lerpf(-1.0, 1.0, fposmod(seed_f * 3.7 + float(i) * 0.13, 1.0)) * half * 0.94
		var len_f: float = 180.0 + 420.0 * seed_f
		var x: float = fposmod(seed_f * w * 3.0 + _t * (2400.0 + 1500.0 * seed_f) * (1.0 if ally else -1.0), w + len_f) - len_f
		var slope: float = -2.0 * tilt / w
		var p: Vector2 = Vector2(roundf(x / 4.0) * 4.0, mid + tilt + y + slope * x)
		draw_line(p, p + Vector2(len_f, slope * len_f), Color(1, 1, 1, 0.07 + 0.16 * seed_f), 4.0 if i % 3 > 0 else 8.0)
	for k: float in [-1.0, 1.0]:
		draw_line(Vector2(0, mid + k * half + tilt), Vector2(w, mid + k * half - tilt), Ink.GOLD, 6.0)
		draw_line(Vector2(0, mid + k * (half + 11.0) + tilt), Vector2(w, mid + k * (half + 11.0) - tilt), Color(Ink.GOLD, 0.45), 3.0)
	var drift: float = _t * 34.0
	var slide: float = (1.0 - enter) * -520.0 + drift - leave * -900.0
	var cx: float = free_area.position.x + free_area.size.x * 0.33
	if _view.portrait != null:
		var tex: Vector2 = _view.portrait.get_size()
		var tall: float = half * 2.0 + 26.0
		var src: Rect2 = Rect2(tex.x * 0.06, tex.y * 0.0, tex.x * 0.88, 0.0)
		var wide: float = 620.0
		src.size.y = src.size.x * tall / wide
		draw_texture_rect_region(_view.portrait, Rect2(cx - wide * 0.5 + slide, mid - half - 26.0 + 12.0, wide, tall), src)
	else:
		var c: Dictionary = _view.clips["attack"]
		var px: float = 5.0
		var cut: float = clampf(half * 2.0 / px, 0.0, 64.0)
		var at: Rect2 = Rect2(cx - 32.0 * px + slide, mid - half, 64.0 * px, cut * px)
		if not ally:
			draw_set_transform(Vector2(at.get_center().x * 2.0, 0), 0.0, Vector2(-1, 1))
		draw_texture_rect_region(c["tex"], at, Rect2(float(int(c["first"]) + 1) * 64.0, 0, 64, cut))
		draw_set_transform(Vector2.ZERO)
	var pop: float = clampf((_t - 0.12) / 0.12, 0.0, 1.0)
	if pop > 0.0:
		var font_px: int = int(lerpf(230.0, 136.0, 1.0 - pow(1.0 - pop, 3.0)))
		var tx: Vector2 = Vector2(free_area.position.x + free_area.size.x * 0.56 - leave * -900.0, mid + 34.0)
		draw_set_transform(tx, -0.065, Vector2.ONE)
		draw_string_outline(_bold, Vector2(0, 0), "必殺", HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, 22, Color(0.10, 0.03, 0.05, pop))
		draw_string(_bold, Vector2(0, 0), "必殺", HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, Color(1.0, 0.86, 0.42, pop))
		draw_string_outline(_bold, Vector2(6, 58), _view.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 10, Color(0.05, 0.03, 0.08, pop))
		draw_string(_bold, Vector2(6, 58), _view.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 0.97, 0.90, pop))
		draw_set_transform(Vector2.ZERO)
