extends Control
## PLAYER PHASE / ENEMY PHASE: a translucent ribbon that rushes in from its own side of the field, holds for a breath
## and leaves. The battlefield stays visible all the while.

const Ink := preload("res://scenes/ch01_playable_hd2d/kit/ink.gd")
const Sound := preload("res://scenes/ch01_playable_hd2d/kit/sound.gd")
const LENGTH: float = 1.45

var ours: bool = true
var turn: int = 1
var t: float = 99.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func play(ours_: bool, turn_: int) -> void:
	ours = ours_
	turn = turn_
	t = 0.0
	visible = true
	Sound.se("ui_phase_player" if ours else "ui_phase_enemy")


func running() -> bool:
	return t < LENGTH


func _process(delta: float) -> void:
	if not visible:
		return
	t += minf(delta, 0.05)
	visible = t < LENGTH
	queue_redraw()


func _draw() -> void:
	var come: float = Ink.ease_out(t / 0.28)
	var go: float = smoothstep(LENGTH - 0.30, LENGTH, t)
	var a: float = come * (1.0 - go)
	var side: float = -1.0 if ours else 1.0
	var h: float = 232.0 * (0.35 + 0.65 * come) * (1.0 - 0.6 * go)
	var y: float = size.y * 0.46
	var reach: float = size.x * lerpf(0.25, 0.80, come)
	var deep: Color = Color("0d2f78") if ours else Color("7a0f18")
	var mid: Color = Color("2f78e0") if ours else Color("d23338")
	var x: float = 0.0 if ours else size.x - reach
	var stops: Array = [[0.0, Color(mid, 0.93 * a)], [0.10, Color(deep, 0.92 * a)], [0.62, Color(deep, 0.80 * a)], [1.0, Color(deep, 0.0)]]
	if not ours:
		stops = [[0.0, Color(deep, 0.0)], [0.38, Color(deep, 0.80 * a)], [0.90, Color(deep, 0.92 * a)], [1.0, Color(mid, 0.93 * a)]]
	var r: Rect2 = Rect2(x, y - h * 0.5, reach, h)
	Ink.band(self, r, stops)
	draw_texture_rect(Ink.tex("cloth"), Rect2(r.position + Vector2(reach * 0.0 if ours else reach * 0.5, 0.0), Vector2(reach * 0.5, h)), true, Color(1, 1, 1, 0.055 * a))
	for q: float in [r.position.y, r.end.y]:
		var line: Array = [[0.0, Color(Ink.GOLD_HI, a)], [0.7, Color(Ink.GOLD, 0.8 * a)], [1.0, Color(Ink.GOLD, 0.0)]]
		if not ours:
			line = [[0.0, Color(Ink.GOLD, 0.0)], [0.3, Color(Ink.GOLD, 0.8 * a)], [1.0, Color(Ink.GOLD_HI, a)]]
		Ink.band(self, Rect2(x, q - 2.0, reach, 4.0), line)
	var edge: float = 0.0 if ours else size.x
	var beam: float = 620.0 + 160.0 * sin(clampf(t / LENGTH, 0.0, 1.0) * PI)
	draw_texture_rect(Ink.tex("flare"), Rect2(edge - beam, y - beam * 0.5, beam * 2.0, beam), false, Color(Color("cfe6ff") if ours else Color("ffd2c4"), 0.95 * a))
	var drift: float = (1.0 - come) * 260.0 * side + go * 200.0 * -side
	var box: Rect2 = Rect2(size.x * 0.5 - 640.0 + side * size.x * 0.10 + drift, y - 84.0, 1280.0, 116.0)
	Ink.say(self, Ink.roman, box, "PLAYER PHASE" if ours else "ENEMY PHASE", 104, Color(Ink.PALE, a), 0.5, 16)
	var low: Rect2 = Rect2(box.position.x, y + 34.0, box.size.x, 50.0)
	Ink.say(self, Ink.serif, low, "%s　第%dターン" % ["自軍フェイズ" if ours else "敵軍フェイズ", turn], 38, Color(Ink.GOLD_HI, a), 0.5, 8)
