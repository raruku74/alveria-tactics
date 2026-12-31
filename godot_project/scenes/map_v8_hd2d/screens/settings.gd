extends Control
## The small gear in the upper right corner of every screen, and the sheet it opens. The game holds its breath while the
## sheet is up; the picture behind it changes at once, so the difference can be seen.

signal changed
signal restart
signal war(conquest: bool)                ## the other battle, from its first turn

const Ink := preload("res://scenes/map_v8_hd2d/kit/ink.gd")
const Tap := preload("res://scenes/map_v8_hd2d/kit/tap.gd")
const Safe := preload("res://scenes/map_v8_hd2d/kit/safe.gd")
const Options := preload("res://scenes/map_v8_hd2d/kit/options.gd")
const Sound := preload("res://scenes/map_v8_hd2d/kit/sound.gd")
const BOX: Vector2 = Vector2(1180.0, 1012.0)
const FOOT: float = 132.0                   ## the last row, only there while there is something to begin anew
const ROW: float = 120.0

var gear: Tap
var opened: bool = false
var in_battle: bool = false                ## offers a new beginning
var sheet: Control = Control.new()
var keys: Dictionary = {}                  ## "lines/900" -> Tap
var dials: Dictionary = {}
var close_key: Tap
var again_key: Tap
var _asked: bool = false


class Dial extends Control:
	signal moved(value: float)
	signal let_go
	var value: float = 0.8
	var _held: bool = false

	func _gui_input(e: InputEvent) -> void:
		if e.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.index == 0):
			_held = e.pressed
			if e.pressed:
				_set_from(e.position.x)
			else:
				let_go.emit()
			accept_event()
		elif _held and (e is InputEventMouseMotion or e is InputEventScreenDrag):
			_set_from(e.position.x)
			accept_event()

	func _set_from(x: float) -> void:
		var v: float = snappedf(clampf((x - 30.0) / (size.x - 60.0), 0.0, 1.0), 0.05)
		if v != value:
			value = v
			moved.emit(v)
			queue_redraw()

	func _draw() -> void:
		var y: float = size.y * 0.5
		var w: float = size.x - 60.0
		draw_rect(Rect2(28.0, y - 9.0, w + 4.0, 18.0), Ink.NIGHT)
		Ink.blend(self, PackedVector2Array([Vector2(30, y - 7), Vector2(30 + w * value, y - 7), Vector2(30 + w * value, y + 7), Vector2(30, y + 7)]), Ink.GOLD_HI, Ink.GOLD_LO)
		draw_rect(Rect2(28.0, y - 9.0, w + 4.0, 18.0), Ink.GOLD, false, 2.0)
		for i: int in range(1, 10):
			draw_rect(Rect2(30.0 + w * 0.1 * float(i), y + 14.0, 2.0, 8.0), Color(Ink.GOLD, 0.6))
		Ink.gem(self, Vector2(30.0 + w * value, y), 25.0, Color("3b66b4"), Ink.GOLD_HI, 3.0)


func _ready() -> void:
	name = "Settings"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	gear = Tap.make(Tap.Look.BARE, "", "", 28)
	gear.name = "Gear"
	gear.voice = "ui_menu_open"
	gear.painter = _paint_gear
	gear.pressed.connect(open)
	add_child(gear)
	sheet.name = "Sheet"
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	sheet.visible = false
	sheet.draw.connect(_paint)
	add_child(sheet)
	for d: Array in [["lines", 1080, "高　1080p"], ["lines", 900, "標準　900p"], ["lines", 720, "省電力　720p"], ["fps", 60, "60"], ["fps", 120, "120"], ["low", false, "切"], ["low", true, "入"], ["brisk", false, "標準"], ["brisk", true, "速い"], ["auto_end", true, "入"], ["auto_end", false, "切"], ["conquest", false, "通常"], ["conquest", true, "暗夜"]]:
		var b: Tap = Tap.make(Tap.Look.PLAIN, d[2], "", 32)
		var k: String = "%s/%s" % [d[0], d[1]]
		b.name = "Key_" + k.replace("/", "_")
		b.inset = Vector4(0, 14, 0, 14)
		b.pressed.connect(_choose.bind(d[0], d[1]))
		sheet.add_child(b)
		keys[k] = b
	for id: String in ["bgm", "se"]:
		var dial: Dial = Dial.new()
		dial.name = "Dial_" + id
		dial.moved.connect(_turn.bind(id))
		dial.let_go.connect(func() -> void:
			Options.save()
			if id == "se":
				Sound.se("se_hit_flesh"))
		sheet.add_child(dial)
		dials[id] = dial
	close_key = Tap.closer()
	close_key.pressed.connect(close)
	sheet.add_child(close_key)
	again_key = Tap.make(Tap.Look.PLAIN, "この戦いをはじめから", "restart", 32)
	again_key.pressed.connect(_ask)
	sheet.add_child(again_key)
	resized.connect(_seat)
	_seat()


func box() -> Rect2:
	var s: Vector2 = BOX if again_key.visible else BOX - Vector2(0.0, FOOT)
	return Rect2(((size - s) * 0.5).round(), s)


func _seat() -> void:
	var s: Rect2 = Safe.rect(self)
	gear.place(Rect2(s.end.x - 112.0, s.position.y - 8.0, 112.0, 112.0))
	var b: Rect2 = box()
	var x: float = b.position.x + 278.0
	var w: float = b.size.x - 318.0
	var y: float = b.position.y + 122.0
	_row(["lines/1080", "lines/900", "lines/720"], x, y, w)
	_row(["fps/60", "fps/120"], x, y + ROW, w * 2.0 / 3.0 - 4.0)
	_row(["low/false", "low/true"], x, y + ROW * 2.0, 270.0)
	_row(["brisk/false", "brisk/true"], x + w - 330.0, y + ROW * 2.0, 330.0)
	_row(["auto_end/true", "auto_end/false"], x, y + ROW * 3.0, 270.0)
	dials["bgm"].position = Vector2(x, y + ROW * 4.0)
	dials["se"].position = Vector2(x, y + ROW * 5.0)
	for d: Dial in dials.values():
		d.size = Vector2(w - 90.0, ROW - 6.0)
	close_key.place(Tap.corner(b))
	_row(["conquest/false", "conquest/true"], x, b.end.y - 141.0, 320.0)
	again_key.place(Rect2(b.end.x - 540.0, b.end.y - 142.0, 500.0, 116.0))
	sheet.queue_redraw()


func _row(names: Array, x: float, y: float, w: float) -> void:
	var step: float = w / float(names.size())
	for i: int in range(names.size()):
		(keys[names[i]] as Tap).place(Rect2(x + step * float(i), y, step - 10.0, ROW - 6.0))


func open() -> void:
	if opened:
		return
	opened = true
	_asked = false
	sheet.visible = true
	gear.visible = false
	again_key.visible = in_battle
	for k: String in ["conquest/false", "conquest/true"]:
		(keys[k] as Tap).visible = in_battle
	_seat()
	_show()
	get_tree().paused = true


func close() -> void:
	if not opened:
		return
	opened = false
	sheet.visible = false
	gear.visible = true
	get_tree().paused = false


func _show() -> void:
	for k: String in keys:
		var now: Variant = {"lines": Options.drawn_lines(), "fps": Options.fps, "low": Options.low, "brisk": Options.brisk, "auto_end": Options.auto_end, "conquest": Options.conquest}[k.get_slice("/", 0)]
		(keys[k] as Tap).set_lit(k.get_slice("/", 1) == str(now))
	dials["bgm"].value = Options.bgm
	dials["se"].value = Options.se
	for d: Dial in dials.values():
		d.queue_redraw()
	again_key.set_words("本当にやり直しますか？" if _asked else "この戦いをはじめから")
	again_key.look = Tap.Look.RED if _asked else Tap.Look.PLAIN
	again_key.queue_redraw()
	sheet.queue_redraw()


func _choose(what: String, value: Variant) -> void:
	if what == "conquest":                     # one tap: the other battle begins; its own slot keeps what was left there until the first order
		_asked = false
		if Options.conquest == bool(value):
			_show()
			return
		Options.conquest = value
		Options.save()
		close()
		war.emit(Options.conquest)
		return
	match what:
		"lines":
			Options.lines = value
			Options.low = Options.low and int(value) <= 720      # a finer picture ends light mode
		"fps": Options.fps = value
		"low": Options.low = value
		"brisk": Options.brisk = value
		"auto_end": Options.auto_end = value
	_asked = false
	Options.save()
	_show()
	changed.emit()


func _turn(value: float, id: String) -> void:
	if id == "bgm":
		Options.bgm = value
	else:
		Options.se = value
	sheet.queue_redraw()
	changed.emit()


func _ask() -> void:
	if not _asked:
		_asked = true
		_show()
		return
	close()
	restart.emit()


## While the sheet is up the game is paused and the root no longer hears any keys: the sheet listens for itself.
func _input(event: InputEvent) -> void:
	var e: InputEventKey = event as InputEventKey
	if opened and e != null and e.pressed and not e.echo and key(e):
		get_viewport().set_input_as_handled()


func key(e: InputEventKey) -> bool:
	if not opened:
		return false
	if e.keycode in [KEY_ESCAPE, KEY_BACKSPACE, KEY_O]:
		close()
	return true


func _paint_gear(b: Tap, r: Rect2, a: float) -> void:
	var c: Vector2 = r.get_center()
	b.draw_circle(c, 34.0, Color(Ink.NIGHT, 0.62 * a), true, -1.0, true)
	b.draw_arc(c, 34.0, 0.0, TAU, 48, Color(Ink.GOLD, 0.9 * a), 2.0, true)
	var p: PackedVector2Array = PackedVector2Array()
	for i: int in range(32):                      # eight teeth
		var far: bool = i % 4 in [1, 2]
		p.append(c + Vector2.from_angle(TAU * (float(i) + 0.5 * (0.5 if i % 4 in [1, 3] else -0.5)) / 32.0) * (21.0 if far else 15.5))
	p.append(p[0])
	b.draw_polyline(p, Color(Ink.GOLD_HI, a), 3.5, true)
	b.draw_arc(c, 6.5, 0.0, TAU, 32, Color(Ink.GOLD_HI, a), 3.5, true)


func _paint() -> void:
	var c: Control = sheet
	c.draw_rect(Rect2(Vector2.ZERO, size), Color(Ink.NIGHT, 0.45))
	var b: Rect2 = box()
	Ink.plate(c, b, 1.0, 24.0, Ink.NAVY2, Ink.NIGHT, Ink.GOLD, 0.97)
	Ink.say(c, Ink.serif, Rect2(b.position.x + 200.0, b.position.y + 18.0, b.size.x - 400.0, 66.0), "設 定", 48, Ink.GOLD_HI, 0.5, 6)
	Ink.rule(c, Vector2(b.position.x + 160.0, b.position.y + 98.0), b.size.x - 320.0, Color(Ink.GOLD, 0.7))
	var x: float = b.position.x + 44.0
	var y: float = b.position.y + 122.0
	var words: Array = ["描画の細かさ", "コマ数の上限", "軽量モード", "自動ターン終了", "音楽", "効果音"]
	for i: int in range(6):
		Ink.say(c, Ink.serif, Rect2(x, y + ROW * float(i), 210.0, ROW - 6.0), words[i], 34, Ink.PALE)
	Ink.say(c, Ink.serif, Rect2(b.position.x + 560.0, y + ROW * 2.0, 230.0, ROW - 6.0), "演出の速さ", 34, Ink.PALE, 1.0)
	Ink.say(c, Ink.bold, Rect2(b.end.x - 300.0, y + ROW, 260.0, ROW - 6.0), "コマ／秒", 30, Ink.MUTED, 0.0)
	Ink.say(c, Ink.bold, Rect2(x + 520.0, y + ROW * 3.0, 570.0, ROW - 6.0), "全員が動き終えると敵の番へ進みます", 30, Ink.MUTED)
	if in_battle:
		Ink.say(c, Ink.serif, Rect2(x, b.end.y - 141.0, 210.0, ROW - 6.0), "戦いの種類", 34, Ink.PALE)
	for i: int in range(2):
		Ink.say(c, Ink.bold, Rect2(b.end.x - 140.0, y + ROW * float(4 + i), 100.0, ROW - 6.0), "%d" % roundi([Options.bgm, Options.se][i] * 100.0), 38, Ink.GOLD_HI, 1.0)
