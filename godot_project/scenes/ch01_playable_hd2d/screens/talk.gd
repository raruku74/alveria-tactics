extends Control
## Screen 3, conversations: two official portraits over the place they speak in, a framed box below. Whoever speaks
## stands forward in full light with the name plate on their side; the other steps back into the dusk.
## Lines are data: [who, face, face of the listener, words].

signal go(where: String)

const Ink := preload("res://scenes/ch01_playable_hd2d/kit/ink.gd")
const Sound := preload("res://scenes/ch01_playable_hd2d/kit/sound.gd")
const Tap := preload("res://scenes/ch01_playable_hd2d/kit/tap.gd")
const Safe := preload("res://scenes/ch01_playable_hd2d/kit/safe.gd")
const Cast := preload("res://scenes/ch01_playable_hd2d/kit/cast.gd")
const Bust := preload("res://scenes/ch01_playable_hd2d/kit/bust.gd")
const Base := preload("res://scenes/ch01_playable_hd2d/screens/base.gd")
const PLACE: Texture2D = preload("res://scenes/ch01_playable_hd2d/art/talk.res")
const PX: int = 46
const SPEED: float = 34.0                ## characters a second

var talks: Array = []
var story: bool = false                  ## the conversation of the chapter itself: it leads on to the camp
var index: int = 0
var at: int = 0
var shown: float = 0.0
var auto: bool = false
var logging: bool = false
var over: bool = false
var left: Bust = Bust.new()
var right: Bust = Bust.new()
var log_key: Tap
var auto_key: Tap
var skip_key: Tap
var close_key: Tap
var again: Tap
var other: Tap
var leave: Tap
var _back: Control = Control.new()
var _box: Control = Control.new()
var _log: Control = Control.new()
var _lines: PackedStringArray = PackedStringArray()
var _wait: float = 0.0
var _focus: float = 0.0                  ## -1 left speaks, 1 right speaks
var _enter: float = 0.0
var _clock: float = 0.0
var _scroll: float = 0.0
var _drag_from: float = -1.0
var _over_k: float = 0.0


func _ready() -> void:
	name = "Talk"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	mouse_filter = Control.MOUSE_FILTER_STOP
	for c: Control in [_back, _box, _log]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.draw.connect(_paint_back)
	_box.draw.connect(_paint_box)
	_log.draw.connect(_paint_log)
	_back.name = "Backdrop"
	_box.name = "Box"
	_log.name = "Log"
	add_child(_back)
	for b: Bust in [left, right]:
		add_child(b)
		b.set_foot(1.0)
		b.region = Rect2(0.0, 0.0, 1.0, 0.80)          # nothing shows below the message box
	left.set_rim(Color(1.0, 0.70, 0.42, 0.50), Vector2(1.0, -0.6))
	right.set_rim(Color(1.0, 0.70, 0.42, 0.50), Vector2(-1.0, -0.6))
	add_child(_box)
	log_key = _key(Tap.Look.PLAIN, "ログ", "log", func() -> void: show_log(true))
	auto_key = _key(Tap.Look.PLAIN, "オート", "auto", func() -> void: set_auto(not auto))
	skip_key = _key(Tap.Look.PLAIN, "スキップ", "skip", skip)
	again = _key(Tap.Look.PLAIN, "もう一度", "restart", func() -> void: start(index), 34)
	other = _key(Tap.Look.PLAIN, "次の会話", "talk", func() -> void: start(index + 1), 34)
	leave = _key(Tap.Look.GOLD, "拠点へ", "back", func() -> void: go.emit("base"), 38)
	_log.visible = false
	_log.mouse_filter = Control.MOUSE_FILTER_STOP
	_log.gui_input.connect(_log_input)
	add_child(_log)
	close_key = Tap.closer()
	close_key.pressed.connect(func() -> void: show_log(false))
	_log.add_child(close_key)
	resized.connect(_seat)
	_seat()


func _key(look: Tap.Look, label: String, symbol: String, act: Callable, px: int = 28) -> Tap:
	var b: Tap = Tap.make(look, label, symbol, px)
	b.pressed.connect(act)
	add_child(b)
	return b


func box() -> Rect2:
	var s: Rect2 = Safe.rect(self)
	var w: float = minf(s.size.x, 1800.0)
	return Rect2(s.get_center().x - w * 0.5, s.end.y - 316.0, w, 316.0)


## The settings key keeps its corner beside the log.
func log_box() -> Rect2:
	return Safe.rect(self).grow_individual(0.0, 0.0, -Safe.GEAR - 14.0, 0.0)


func _seat() -> void:
	var s: Rect2 = Safe.rect(self)
	var x: float = s.end.x - 144.0 - Safe.GEAR
	for b: Tap in [skip_key, auto_key, log_key]:
		b.place(Rect2(x, s.position.y, 136.0, 118.0))
		x -= 146.0
	var m: float = size.x * 0.5
	again.place(Rect2(m - 510.0, size.y * 0.5 + 10.0, 320.0, 120.0))
	other.place(Rect2(m - 170.0, size.y * 0.5 + 10.0, 320.0, 120.0))
	leave.place(Rect2(m + 170.0, size.y * 0.5 + 10.0, 340.0, 120.0))
	if story:
		again.place(Rect2(m - 360.0, size.y * 0.5 + 10.0, 320.0, 120.0))
		leave.place(Rect2(m - 10.0, size.y * 0.5 + 10.0, 370.0, 120.0))
	close_key.place(Tap.corner(log_box()))
	if not talks.is_empty():
		_fold()
	_stand()


func open() -> void:
	visible = true
	_seat()
	set_process(true)
	start(index)


func close() -> void:
	visible = false
	set_process(false)
	show_log(false)


func start(i: int) -> void:
	index = posmod(i, talks.size())
	at = 0
	over = false
	leave.set_words("出撃準備へ" if story else "拠点へ")
	leave.symbol = "next" if story else "back"
	_enter = 0.0
	_focus = 0.0
	_scroll = 0.0
	var t: Dictionary = talks[index]
	Cast.prefetch(t["left"])
	Cast.prefetch(t["right"])
	_say()


func line() -> Array:
	return talks[index]["lines"][at]


func _say() -> void:
	var t: Dictionary = talks[index]
	var l: Array = line()
	var by_left: bool = l[0] == t["left"]
	left.show_person(t["left"], l[1] if by_left else l[2])
	right.show_person(t["right"], l[2] if by_left else l[1])
	shown = 0.0
	_wait = 0.0
	_fold()


func _fold() -> void:
	_lines = Ink.fold(Ink.serif, line()[3], PX, box().size.x - 260.0)


func total() -> int:
	var n: int = 0
	for s: String in _lines:
		n += s.length()
	return n


## One tap finishes the line, the next one turns the page.
func advance() -> void:
	if over or logging:
		return
	Sound.se("ui_cursor_move")
	if shown < float(total()):
		shown = float(total())
		return
	if at + 1 < (talks[index]["lines"] as Array).size():
		at += 1
		_say()
	else:
		over = true


func skip() -> void:
	at = (talks[index]["lines"] as Array).size() - 1
	_say()
	shown = float(total())
	over = true


func set_auto(on: bool) -> void:
	auto = on
	_wait = 0.0
	auto_key.set_lit(on)


func show_log(on: bool) -> void:
	logging = on
	_log.visible = on
	_scroll = 0.0
	_drag_from = -1.0
	_log.queue_redraw()


func key(e: InputEventKey) -> bool:
	match e.keycode:
		KEY_ENTER, KEY_SPACE:
			if over:
				if story:
					go.emit("base")
				else:
					start(index + 1)
			elif logging:
				show_log(false)
			else:
				advance()
		KEY_L:
			show_log(not logging)
		KEY_A:
			set_auto(not auto)
		KEY_S:
			skip()
		KEY_ESCAPE, KEY_BACKSPACE:
			if logging:
				show_log(false)
			elif story:
				skip()
			else:
				go.emit("base")
		_:
			return false
	return true


func _gui_input(e: InputEvent) -> void:
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed) or (e is InputEventScreenTouch and e.pressed and e.index == 0):
		advance()
		accept_event()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
		show_log(true)


func _log_input(e: InputEvent) -> void:
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_scroll += 90.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -90.0
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_scroll += e.relative.y
	elif e is InputEventScreenDrag:
		_scroll += e.relative.y
	_log.queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
	_enter = minf(1.0, _enter + delta * 2.2)
	if left.loaded() and right.loaded() and not logging:
		shown = minf(float(total()), shown + delta * SPEED)
	var goal: float = -1.0 if line()[0] == talks[index]["left"] else 1.0
	_focus = lerpf(_focus, goal, 1.0 - exp(-9.0 * delta))
	if auto and not over and not logging and shown >= float(total()):
		_wait += delta
		if _wait > 0.9 + 0.045 * float(total()):
			advance()
	_over_k = move_toward(_over_k, 1.0 if over else 0.0, delta * 5.0)
	for b: Tap in [again, other, leave]:
		b.visible = _over_k > 0.0 and not (story and b == other)
		b.modulate.a = _over_k
	for b: Tap in [log_key, auto_key, skip_key]:
		b.enable(not over)
	_stand()
	_back.queue_redraw()
	_box.queue_redraw()


func _stand() -> void:
	var e: float = Ink.ease_out(_enter)
	for i: int in range(2):
		var b: Bust = [left, right][i]
		var side: float = -1.0 if i == 0 else 1.0
		var on: float = clampf(0.5 + 0.5 * _focus * side, 0.0, 1.0)
		var h: float = lerpf(930.0, 985.0, on)
		b.size = Vector2(h * 683.0 / 1024.0, h * 0.80)
		var x: float = size.x * 0.5 + side * minf(size.x * 0.245, 540.0) - side * 26.0 * on + side * (1.0 - e) * 160.0
		b.position = Vector2(x - b.size.x * 0.5, box().position.y + 150.0 - h * 0.80 + 26.0 * (1.0 - on))
		b.modulate.a = e
		b.set_dim(lerpf(0.72, 0.0, on) if not over else 0.72)
	if left.get_index() > right.get_index() != (_focus < 0.0):       # the speaker stands in front
		move_child(left, 2 if _focus < 0.0 else 1)


func _paint_back() -> void:
	Base.cover(_back, PLACE, size, Vector2(sin(_clock * 0.07) - _focus * 0.12, 0.2), 1.05)
	_back.draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.11, 0.42))
	Ink.blend(_back, PackedVector2Array([Vector2(0, size.y * 0.45), Vector2(size.x, size.y * 0.45), size, Vector2(0, size.y)]), Color(Ink.NIGHT, 0.0), Color(Ink.NIGHT, 0.90))


func _paint_box() -> void:
	var c: Control = _box
	var s: Rect2 = Safe.rect(self)
	var t: Dictionary = talks[index]
	# where we are
	var w: float = s.position.x + 470.0
	Ink.band(c, Rect2(0.0, s.position.y, w, 72.0), [[0.0, Color(Ink.NIGHT, 0.88)], [0.6, Color(Ink.NIGHT, 0.85)], [1.0, Color(Ink.NIGHT, 0.0)]])
	Ink.band(c, Rect2(0.0, s.position.y + 70.0, w, 2.5), [[0.0, Ink.GOLD], [0.6, Ink.GOLD], [1.0, Color(Ink.GOLD, 0.0)]])
	Ink.say(c, Ink.serif, Rect2(s.position.x + 8.0, s.position.y + 4.0, 400.0, 64.0), t["place"], 36, Ink.PALE, 0.0, 6)
	# the box
	var r: Rect2 = box()
	var p: PackedVector2Array = Ink.cut(r, 26.0)
	Ink.blend(c, p, Color("1c2f68", 0.95), Color("0a1230", 0.97))
	Ink.cloth(c, r.grow(-12.0), 0.055, Color("8fb0ff"))
	Ink.outline(c, p, Ink.NIGHT, 14.0)
	Ink.outline(c, p, Ink.GOLD_LO, 9.0)
	Ink.outline(c, p, Ink.GOLD_HI, 3.0)
	Ink.outline(c, Ink.cut(r.grow(-13.0), 20.0), Color(Ink.GOLD, 0.7), 2.0)
	for i: int in range(4):
		var k: Vector2 = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)][i]
		Ink.scroll(c, k + Vector2(16.0 if i in [0, 3] else -16.0, 16.0 if i < 2 else -16.0), 104.0, i, Color(Ink.GOLD, 0.78))
	var by_left: bool = line()[0] == t["left"]
	var n: Rect2 = Rect2(r.position.x + 110.0 if by_left else r.end.x - 110.0 - 420.0, r.position.y - 42.0, 420.0, 76.0)
	var q: PackedVector2Array = PackedVector2Array([Vector2(n.position.x + 26.0, n.position.y), Vector2(n.end.x - 26.0, n.position.y), Vector2(n.end.x, n.get_center().y), Vector2(n.end.x - 26.0, n.end.y), Vector2(n.position.x + 26.0, n.end.y), Vector2(n.position.x, n.get_center().y)])
	var tone: Color = Cast.tint(line()[0])
	Ink.blend(c, q, tone.lightened(0.16), tone.darkened(0.40))
	Ink.outline(c, q, Ink.NIGHT, 11.0)
	Ink.outline(c, q, Ink.GOLD_LO, 7.0)
	Ink.outline(c, q, Ink.GOLD_HI, 2.5)
	Ink.say(c, Ink.serif, n.grow_individual(-34.0, 0.0, -34.0, 0.0), Cast.short_name(line()[0]), 44, Ink.PALE, 0.5, 8)
	# the words
	var left_over: int = floori(shown)
	var y: float = r.position.y + 50.0
	for text: String in _lines:
		var part: String = text.substr(0, left_over)
		left_over -= part.length()
		Ink.say(c, Ink.serif, Rect2(r.position.x + 130.0, y, r.size.x - 220.0, 72.0), part, PX, Ink.PALE, 0.0, 8)
		y += 74.0
		if left_over <= 0:
			break
	if shown >= float(total()) and not over:
		var bob: float = 5.0 * sin(_clock * 5.0)
		var tip: Vector2 = Vector2(r.end.x - 86.0, r.end.y - 56.0 + bob)
		var tri: PackedVector2Array = PackedVector2Array([tip + Vector2(-20, -14), tip + Vector2(20, -14), tip + Vector2(0, 16)])
		c.draw_colored_polygon(tri, Ink.GOLD_HI)
		Ink.outline(c, tri, Ink.GOLD_LO, 2.0)
	if _over_k > 0.0:
		Ink.band(c, Rect2(0.0, size.y * 0.5 - 140.0, size.x, 300.0), [[0.0, Color(Ink.NIGHT, 0.0)], [0.25, Color(Ink.NIGHT, 0.88 * _over_k)], [0.75, Color(Ink.NIGHT, 0.88 * _over_k)], [1.0, Color(Ink.NIGHT, 0.0)]])
		Ink.say(c, Ink.serif, Rect2(size.x * 0.5 - 400.0, size.y * 0.5 - 116.0, 800.0, 80.0), "会話終了", 56, Color(Ink.GOLD_HI, _over_k), 0.5, 8)


func _paint_log() -> void:
	var c: Control = _log
	c.draw_rect(Rect2(Vector2.ZERO, size), Color(Ink.NIGHT, 0.72))
	var r: Rect2 = log_box()
	Ink.plate(c, r, 1.0, 22.0, Ink.NAVY2, Ink.NIGHT, Ink.GOLD, 0.97)
	Ink.say(c, Ink.serif, Rect2(r.position.x + 40.0, r.position.y + 26.0, 500.0, 76.0), "会話ログ", 46, Ink.GOLD_HI, 0.0, 6)
	Ink.rule(c, Vector2(r.position.x + 30.0, r.position.y + 126.0), r.size.x - 60.0, Ink.GOLD)
	var width: float = r.size.x - 480.0
	var top: float = r.position.y + 142.0
	var bottom: float = r.end.y - 34.0
	var entries: Array = []
	var whole: float = 0.0
	for i: int in range(at + 1):
		var l: Array = talks[index]["lines"][i]
		var f: PackedStringArray = Ink.fold(Ink.serif, l[3], 38, width)
		var h: float = 60.0 * float(f.size()) + 26.0
		entries.append([l[0], f, h])
		whole += h
	_scroll = clampf(_scroll, 0.0, maxf(0.0, whole - (bottom - top)))
	var y: float = bottom - whole + _scroll if whole > bottom - top else top
	for e: Array in entries:
		if y >= top - 1.0 and y + float(e[2]) <= bottom + 26.0:
			Ink.gem(c, Vector2(r.position.x + 60.0, y + 32.0), 12.0, Cast.tint(e[0]).lightened(0.2), Ink.GOLD, 1.5)
			Ink.say(c, Ink.serif, Rect2(r.position.x + 90.0, y, 260.0, 60.0), Cast.short_name(e[0]), 38, Ink.GOLD_HI)
			for k: int in range((e[1] as PackedStringArray).size()):
				Ink.say(c, Ink.serif, Rect2(r.position.x + 360.0, y + 60.0 * float(k), width + 60.0, 60.0), e[1][k], 38, Ink.PALE)
		y += float(e[2])
