extends BaseButton
## Every button of the suite. The node's rectangle is what a finger can hit (at least 112 units each way); `inset`
## draws the visible plate smaller than that. Works with mouse, touch and code.

const Ink := preload("res://scenes/ch01_playable_hd2d/kit/ink.gd")
const Sound := preload("res://scenes/ch01_playable_hd2d/kit/sound.gd")

enum Look { PLAIN, GOLD, BLUE, RED, TAB, MENU, ARROW, CHIP, BARE, CLOSE }

var look: Look = Look.PLAIN
var label: String = ""
var note: String = ""
var symbol: String = ""
var tone: Color = Ink.PALE
var lit: bool = false                 ## chosen tab, switched-on toggle
var px: int = 32
var inset: Vector4 = Vector4.ZERO     ## left, top, right, bottom
var painter: Callable                 ## draws the inside instead: func(button, rect, alpha)
var voice: String = ""                ## sound of a press; "" = what suits the look, "-" = silent
var pips: int = -1                    ## remaining uses, shown as small stones
var pips_max: int = 0
var _press_k: float = 0.0
var _hover_k: float = 0.0
var _lit_k: float = 0.0


static func make(look_: Look, label_: String = "", symbol_: String = "", px_: int = 32) -> BaseButton:
	var b: BaseButton = load("res://scenes/ch01_playable_hd2d/kit/tap.gd").new()
	b.look = look_
	b.label = label_
	b.symbol = symbol_
	b.px = px_
	b.name = "Tap_" + (label_ if label_ != "" else symbol_).validate_node_name()
	b.focus_mode = Control.FOCUS_NONE
	return b


## The one key that puts a sheet away: the same cross in the upper right corner of every one of them.
static func closer() -> BaseButton:
	var b: BaseButton = make(Look.CLOSE, "", "cross")
	b.name = "Close"
	b.inset = Vector4(12, 12, 12, 12)
	return b


## Where that key stands on a sheet. Titles, tabs, counters and lists end to the left of it or begin below it.
static func corner(sheet: Rect2) -> Rect2:
	return Rect2(sheet.end.x - Ink.TOUCH - 8.0, sheet.position.y + 8.0, Ink.TOUCH, Ink.TOUCH)


func _pressed() -> void:
	var id: String = voice
	if id == "":
		if symbol in ["back", "cross"]:
			id = "ui_cancel"
		elif look in [Look.ARROW, Look.TAB, Look.BARE, Look.CHIP]:
			id = "ui_cursor_move"
		else:
			id = "ui_confirm"
	if id != "-":
		Sound.se(id)


func place(r: Rect2) -> void:
	position = r.position
	size = r.size


func set_words(label_: String, note_: String = "") -> void:
	if label != label_ or note != note_:
		label = label_
		note = note_
		queue_redraw()


func set_lit(on: bool) -> void:
	if lit != on:
		lit = on
		queue_redraw()


func enable(on: bool) -> void:
	if disabled == on:
		disabled = not on
		queue_redraw()


func _process(delta: float) -> void:
	var p: float = move_toward(_press_k, 1.0 if button_pressed or is_pressed() else 0.0, delta * 9.0)
	var h: float = move_toward(_hover_k, 1.0 if is_hovered() and not disabled else 0.0, delta * 7.0)
	var l: float = move_toward(_lit_k, 1.0 if lit else 0.0, delta * 7.0)
	if p != _press_k or h != _hover_k or l != _lit_k:
		_press_k = p
		_hover_k = h
		_lit_k = l
		queue_redraw()


func face() -> Rect2:
	var r: Rect2 = Rect2(Vector2(inset.x, inset.y), size - Vector2(inset.x + inset.z, inset.y + inset.w))
	return r.grow(-3.0 * _press_k)


func _draw() -> void:
	var r: Rect2 = face()
	var a: float = 0.42 if disabled else 1.0
	var glow: float = 0.10 * _hover_k + 0.16 * _press_k
	var word: Color = Ink.PALE
	match look:
		Look.GOLD:
			var p: PackedVector2Array = Ink.cut(r, 16.0)
			Ink.blend(self, p, Color(Color("f3d58e").lightened(glow), a), Color(Color("b27d35").lightened(glow), a))
			Ink.outline(self, p, Color(Ink.NIGHT, a), 6.0)
			Ink.outline(self, p, Color(Ink.GOLD_HI, a), 2.5)
			Ink.outline(self, Ink.cut(r.grow(-8.0), 11.0), Color(Color("6b4517"), 0.55 * a), 1.5)
			word = Color("24160a")
		Look.TAB:
			var fill: Color = Ink.NAVY.lerp(Color("35528f"), _lit_k).lightened(glow)
			var p: PackedVector2Array = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x - 14.0, r.end.y), Vector2(r.position.x + 14.0, r.end.y)])
			Ink.blend(self, p, Color(fill, 0.92 * a), Color(fill.darkened(0.35), 0.92 * a))
			Ink.outline(self, p, Color(Ink.GOLD_LO.lerp(Ink.GOLD_HI, _lit_k), a), 2.0)
			word = Ink.MUTED.lerp(Ink.GOLD_HI, _lit_k)
		Look.MENU:
			_menu(r, a, glow)
			word = Ink.PALE.lerp(Color("fff3cf"), _lit_k)
		Look.ARROW:
			var beat: float = 3.0 * _press_k
			var box: Rect2 = Rect2(r.get_center() - Vector2(23, 23), Vector2(46, 46))
			draw_circle(r.get_center(), 34.0, Color(Ink.NIGHT, 0.55 * a), true, -1.0, true)
			draw_arc(r.get_center(), 34.0, 0.0, TAU, 48, Color(Ink.GOLD, (0.75 + _hover_k * 0.25) * a), 2.0, true)
			Ink.icon(self, symbol, box.grow(-beat), Color(Ink.GOLD_HI.lightened(glow), a))
			return
		Look.CLOSE:
			_cross(r, a)
			return
		Look.BARE:
			pass
		_:
			var top: Color = Ink.NAVY2
			var low: Color = Ink.NIGHT
			var line: Color = Ink.GOLD
			if look == Look.BLUE:
				top = Ink.ALLY_FILL
				low = Ink.ALLY_DEEP
			elif look == Look.RED:
				top = Ink.FOE_FILL
				low = Ink.FOE_DEEP
			top = top.lerp(Color("8a6a2e"), 0.75 * _lit_k).lightened(glow)
			low = low.lerp(Color("4a3412"), 0.75 * _lit_k).lightened(glow * 0.5)
			Ink.plate(self, r, a, 14.0, top, low, line.lerp(Ink.GOLD_HI, _lit_k), 0.94)
	if painter.is_valid():
		painter.call(self, r, a)
		return
	_inside(r, a, word)


## Bright cross on a framed plate: it warms up under the pointer and turns to gold under the finger.
func _cross(r: Rect2, a: float) -> void:
	var warm: float = maxf(0.45 * _hover_k, _press_k)
	var p: PackedVector2Array = Ink.cut(r, 16.0)
	Ink.blend(self, p, Color(Color("35528f").lerp(Color("f3d58e"), warm), a), Color(Color("16264f").lerp(Color("b27d35"), warm), a))
	Ink.outline(self, p, Color(Ink.NIGHT, a), 7.0)
	Ink.outline(self, p, Color(Ink.GOLD_HI, a), 3.0 + 1.5 * _hover_k)
	var c: Vector2 = r.get_center()
	var arm: Vector2 = Vector2(19.0, 19.0)
	for v: Vector2 in [arm, Vector2(arm.x, -arm.y)]:
		draw_line(c - v * 1.1, c + v * 1.1, Color(Ink.NIGHT, 0.8 * (1.0 - _press_k) * a), 13.0, true)
	for v: Vector2 in [arm, Vector2(arm.x, -arm.y)]:
		draw_line(c - v, c + v, Color(Ink.PALE.lerp(Color("24160a"), _press_k), a), 7.0, true)


func _menu(r: Rect2, a: float, glow: float) -> void:
	var k: float = r.size.y * 0.5
	var p: PackedVector2Array = PackedVector2Array()
	for i: int in range(9):         # rounded ends, like a signet
		var t: float = PI * 0.5 + PI * float(i) / 8.0
		p.append(Vector2(r.position.x + k * 0.55, r.get_center().y) + Vector2(cos(t) * k * 0.55, -sin(t) * k) * Vector2(1.0, 1.0))
	for i: int in range(9):
		var t: float = -PI * 0.5 + PI * float(i) / 8.0
		p.append(Vector2(r.end.x - k * 0.55, r.get_center().y) + Vector2(cos(t) * k * 0.55, -sin(t) * k))
	var fill: Color = Color("16264f").lerp(Color("3d63ae"), _lit_k).lightened(glow)
	Ink.blend(self, p, Color(fill.lightened(0.08), 0.96 * a), Color(fill.darkened(0.45), 0.96 * a))
	Ink.cloth(self, r.grow_individual(-k * 0.6, -8.0, -k * 0.6, -8.0), 0.05 * a)
	Ink.outline(self, p, Color(Ink.GOLD_LO, a), 6.0)
	Ink.outline(self, p, Color(Ink.GOLD.lerp(Ink.GOLD_HI, _lit_k), a), 2.5)
	for s: float in [-1.0, 1.0]:
		Ink.gem(self, Vector2(r.get_center().x + s * (r.size.x * 0.5 - 3.0), r.get_center().y), 9.0, Color(Ink.GOLD_LO.lerp(Ink.GOLD_HI, _lit_k), a), Color(Ink.GOLD_HI, a), 1.5)


func _inside(r: Rect2, a: float, word: Color) -> void:
	var color: Color = Color(word, a)
	var font: Font = Ink.serif if look in [Look.MENU, Look.GOLD, Look.TAB] else Ink.bold
	var mark: Color = Color(word if look == Look.GOLD else tone, a)
	var extra: bool = note != "" or pips >= 0
	if symbol != "" and label != "" and r.size.y >= 100.0 and r.size.x < 200.0:      # a tall key: icon above, word below
		Ink.icon(self, symbol, Rect2(r.position + Vector2(r.size.x * 0.5 - 24.0, 12.0), Vector2(48, 48)), mark)
		if pips >= 0:
			_stones(Vector2(r.get_center().x, r.position.y + 68.0), a)
		Ink.say(self, font, Rect2(r.position.x + 8.0, r.end.y - 42.0, r.size.x - 16.0, 34.0), label, px, color, 0.5)
		return
	var x: float = r.position.x + 18.0
	if symbol != "":
		var s: float = minf(52.0, r.size.y - 22.0)
		var w: float = Ink.wide(font, label, px) + s + 12.0
		x = r.position.x + (28.0 if look == Look.MENU else maxf(16.0, (r.size.x - w) * 0.5))
		Ink.icon(self, symbol, Rect2(x, r.get_center().y - s * 0.5, s, s), mark)
		x += s + 12.0
	var room: float = r.end.x - 16.0 - x
	var h: float = 0.0 if symbol != "" else 0.5
	if extra:
		Ink.say(self, font, Rect2(x, r.get_center().y - 40.0, room, 44.0), label, px, color, h)
		Ink.say(self, Ink.bold, Rect2(x, r.get_center().y + 4.0, room, 34.0), note, Ink.FINE, Color(color, 0.85 * a), h)
	else:
		Ink.say(self, font, Rect2(x, r.position.y, room, r.size.y), label, px, color, h)


func _stones(at: Vector2, a: float) -> void:
	for i: int in range(pips_max):
		var p: Vector2 = at + Vector2((float(i) - float(pips_max - 1) * 0.5) * 26.0, 0.0)
		Ink.gem(self, p, 9.0, Color(Ink.ALLY if i < pips else Color("28304a"), a), Color(Ink.GOLD, a), 1.5)
