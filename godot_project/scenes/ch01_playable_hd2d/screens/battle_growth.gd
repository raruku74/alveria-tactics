extends Control
## What a fight has taught: a small gauge of experience that passes by, and for a new level the sheet that everybody
## waits for. The numbers are already true when it opens; this only tells them, one bright line after another.

const Ink := preload("res://scenes/ch01_playable_hd2d/kit/ink.gd")
const Cast := preload("res://scenes/ch01_playable_hd2d/kit/cast.gd")
const Safe := preload("res://scenes/ch01_playable_hd2d/kit/safe.gd")
const Sound := preload("res://scenes/ch01_playable_hd2d/kit/sound.gd")
const Bust := preload("res://scenes/ch01_playable_hd2d/kit/bust.gd")
const Options := preload("res://scenes/ch01_playable_hd2d/kit/options.gd")
const STATS: Array = [["hp", "HP"], ["str", "力"], ["mag", "魔力"], ["skl", "技"], ["spd", "速さ"], ["lck", "幸運"], ["def", "守備"], ["res", "魔防"]]
const FIRST: float = 0.85                ## the fanfare has the sheet to itself
const BEAT: float = 0.30
const REST: float = 4.0                  ## then the sheet leaves by itself
const GAUGE: float = 1.7

var shown: int = 0                       ## sheets that have been opened, for the checks
var _wait: Array = []                    ## gains whose blows are still being played
var _gauges: Array = []                  ## [{person, amount, exp, exp_after, ups, t}]
var _sheets: Array = []                  ## [{person, level, gains, stats}]
var _now: Dictionary = {}
var _t: float = 0.0
var _told: int = 0                       ## raised lines already shown
var _bust: Bust = Bust.new()
var _front: Control = Control.new()


func _ready() -> void:
	name = "Growth"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bust.set_foot(0.94)
	add_child(_bust)
	_bust.visible = false
	_front.name = "GrowthWords"
	_front.set_anchors_preset(Control.PRESET_FULL_RECT)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.draw.connect(_paint)
	add_child(_front)


func push(gains: Array) -> void:
	_wait.append_array(gains)


func waiting() -> bool:
	return not _wait.is_empty()


## A new level is on its way or on the screen.
func blocking() -> bool:
	return open_sheet() or not _sheets.is_empty() or _wait.any(func(g: Dictionary) -> bool: return not (g["ups"] as Array).is_empty())


func open_sheet() -> bool:
	return not _now.is_empty()


func complete() -> bool:
	return open_sheet() and _told >= _raised().size() and _t > FIRST


func clear() -> void:
	_wait.clear()
	_gauges.clear()
	_sheets.clear()
	_close()


## The blows are over: tell what came of them.
func begin() -> void:
	_gauges.clear()
	for g: Dictionary in _wait:
		if (g["ups"] as Array).is_empty():
			_gauges.append({"g": g, "t": 0.0})
		for up: Dictionary in g["ups"]:
			_sheets.append({"person": g["person"], "level": up["level"], "gains": up["gains"], "stats": up["stats"], "amount": g["amount"]})
	_wait.clear()
	if not open_sheet():
		_next()


func _next() -> void:
	if _sheets.is_empty():
		_close()
		return
	_now = _sheets.pop_front()
	_t = 0.0
	_told = 0
	shown += 1
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bust.show_person(_now["person"], "smile" if "smile" in Cast.faces(_now["person"]) else "default")
	_bust.visible = true
	Sound.se("se_level_up")
	queue_redraw()
	_front.queue_redraw()


func _close() -> void:
	_now = {}
	_bust.visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()
	_front.queue_redraw()


func _raised() -> Array:
	return STATS.filter(func(s: Array) -> bool: return int((_now["gains"] as Dictionary).get(s[0], 0)) > 0)


## First tap: everything at once. Second tap: on with the battle.
func tap() -> void:
	if not open_sheet() or _t < 0.25:
		return
	if not complete():
		if _told < _raised().size():
			Sound.se("se_stat_up")
		_told = _raised().size()
		_t = maxf(_t, FIRST + BEAT * float(_told) + 0.01)
	else:
		Sound.se("ui_confirm")
		_next()


func _gui_input(e: InputEvent) -> void:
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT or e is InputEventScreenTouch and e.index == 0) and e.pressed:
		tap()
	accept_event()


func _process(delta: float) -> void:
	var step: float = minf(delta, 0.1) * (1.6 if Options.brisk else 1.0)
	if not _gauges.is_empty():
		for g: Dictionary in _gauges:
			g["t"] += step
		_gauges = _gauges.filter(func(g: Dictionary) -> bool: return g["t"] < GAUGE)
		_front.queue_redraw()
	if not open_sheet():
		return
	_t += step
	var due: int = clampi(int(floorf((_t - FIRST) / BEAT)) + 1, 0, _raised().size()) if _t >= FIRST else 0
	while _told < due:
		_told += 1
		Sound.se("se_stat_up")
	if _t > FIRST + BEAT * float(_raised().size()) + REST:
		_next()
		return
	var r: Rect2 = _sheet()
	var k: float = Ink.ease_out(_t / 0.35)
	_bust.size = Vector2(r.size.y + 110.0, 0.0) * 683.0 / 1024.0 + Vector2(0.0, r.size.y + 110.0)
	_bust.position = Vector2(r.position.x + 14.0 - 60.0 * (1.0 - k), r.end.y - _bust.size.y - 6.0)
	_bust.modulate.a = k
	queue_redraw()
	_front.queue_redraw()


func _sheet() -> Rect2:
	var s: Vector2 = Vector2(1240.0, 690.0)
	return Rect2((size - s) * 0.5 + Vector2(0.0, 46.0), s)


func _draw() -> void:
	if not open_sheet():
		return
	var k: float = Ink.ease_out(_t / 0.35)
	draw_rect(Rect2(Vector2.ZERO, size), Color(Ink.NIGHT, 0.52 * k))
	var r: Rect2 = _sheet()
	Ink.plate(self, r, k, 24.0, Ink.NAVY2, Ink.NIGHT, Ink.GOLD, 0.97)
	Ink.scroll(self, Vector2(r.end.x - 14.0, r.position.y + 14.0), 118.0, 1, Color(Ink.GOLD, 0.5 * k))
	var beam: float = 760.0 * (1.0 + 0.10 * sin(_t * 2.0))
	draw_texture_rect(Ink.tex("flare"), Rect2(r.position + Vector2(280.0 - beam * 0.5, 330.0 - beam * 0.25), Vector2(beam, beam * 0.5)), false, Color(Color("ffe2a0"), 0.55 * k))


func _paint() -> void:
	var c: Control = _front
	if not open_sheet():
		for i: int in range(_gauges.size()):
			_gauge(c, _gauges[i], i)
		return
	var k: float = Ink.ease_out(_t / 0.35)
	var r: Rect2 = _sheet()
	var x: float = r.position.x + 560.0
	var w: float = r.end.x - 44.0 - x
	Ink.say(c, Ink.roman, Rect2(x, r.position.y + 26.0, w, 84.0), "LEVEL UP", 72, Color(Ink.GOLD_HI, k), 0.0, 10)
	Ink.say(c, Ink.serif, Rect2(x, r.position.y + 118.0, 330.0, 64.0), Cast.short_name(_now["person"]), 48, Color(Ink.PALE, k), 0.0, 6)
	Ink.say(c, Ink.serif, Rect2(x + 330.0, r.position.y + 118.0, w - 330.0, 64.0), "Lv %d → %d" % [_now["level"] - 1, _now["level"]], 48, Color(Ink.GOLD_HI, k), 1.0, 6)
	Ink.rule(c, Vector2(x, r.position.y + 196.0), w, Color(Ink.GOLD, k))
	var raised: Array = _raised()
	for i: int in range(STATS.size()):
		var s: Array = STATS[i]
		var at: Rect2 = Rect2(x + (w * 0.5 + 8.0) * floorf(float(i) / 4.0), r.position.y + 216.0 + 96.0 * float(i % 4), w * 0.5 - 8.0, 86.0)
		var n: int = raised.find(s)
		var up: int = int((_now["gains"] as Dictionary).get(s[0], 0))
		var on: bool = n >= 0 and n < _told
		var since: float = _t - FIRST - BEAT * float(n)
		if on:
			var glow: float = 0.55 + 0.45 * exp(-3.0 * maxf(0.0, since)) + 0.08 * sin(_t * 5.0)
			Ink.band(c, at, [[0.0, Color(Color("b88a34"), 0.95 * glow * k)], [0.75, Color(Color("8a6424"), 0.75 * glow * k)], [1.0, Color(Color("8a6424"), 0.15 * k)]])
			Ink.outline(c, Ink.cut(at, 8.0), Color(Ink.GOLD_HI, glow * k), 2.5)
		else:
			c.draw_rect(Rect2(at.position.x, at.end.y, at.size.x, 1.5), Color(Ink.GOLD, 0.28 * k))
		Ink.say(c, Ink.bold, Rect2(at.position.x + 16.0, at.position.y, 80.0, at.size.y), s[1], 32, Color(Ink.PALE if on else Ink.MUTED, k))
		Ink.say(c, Ink.serif, Rect2(at.position.x + 96.0, at.position.y, 90.0, at.size.y), str(int(_now["stats"][s[0]]) + (up if on else 0)), 54, Color(Ink.GOLD_HI if on else Ink.PALE, k), 1.0, 6)
		if on:
			var hop: float = 18.0 * exp(-7.0 * maxf(0.0, since))
			Ink.say(c, Ink.roman, Rect2(at.position.x + 200.0, at.position.y - hop, at.size.x - 212.0, at.size.y), "+%d" % up, 48, Color(Color("fff2b8"), k), 0.5, 8)
	if raised.is_empty() and _t > FIRST:
		Ink.say(c, Ink.bold, Rect2(x, r.end.y - 72.0, w, 50.0), "今回は能力が上がりませんでした", 30, Color(Ink.MUTED, k), 0.5)
	elif complete():
		Ink.say(c, Ink.bold, Rect2(x, r.end.y - 72.0, w, 50.0), "タップで次へ", 30, Color(Ink.PALE, k * (0.65 + 0.35 * sin(_t * 4.0))), 1.0)


func _gauge(c: Control, it: Dictionary, i: int) -> void:
	var g: Dictionary = it["g"]
	var t: float = it["t"]
	var k: float = Ink.ease_out(t / 0.2) * (1.0 - smoothstep(GAUGE - 0.3, GAUGE, t))
	var r: Rect2 = Rect2(size.x * 0.5 - 290.0, Safe.rect(self).position.y + 204.0 + 92.0 * float(i), 580.0, 84.0)
	Ink.plate(c, r, k, 12.0)
	Ink.say(c, Ink.serif, Rect2(r.position.x + 24.0, r.position.y + 6.0, 210.0, 46.0), Cast.short_name(g["person"]), 34, Color(Ink.PALE, k))
	Ink.say(c, Ink.bold, Rect2(r.end.x - 290.0, r.position.y + 6.0, 266.0, 46.0), "経験値 +%d" % g["amount"], 32, Color(Ink.GOLD_HI, k), 1.0)
	var now: float = lerpf(float(g["exp"]), float(g["exp_after"]), smoothstep(0.25, 0.9, t))
	Ink.bar(c, Rect2(r.position.x + 24.0, r.position.y + 58.0, r.size.x - 48.0, 12.0), now, 100.0, -1.0, Ink.GOLD, 0.0, k)
