extends CanvasLayer

signal action(index: int)
const Art := preload("res://scripts/vfx/skill_banner.gd")
const KEYS: Array[String] = ["1", "2", "L", "S", "3", "4", "5", "6", "7", "8", "9", "0", "B", "M", "D", "Y"]
const MOUNTS: Array[String] = ["歩兵", "騎馬", "ペガサス", "ドラゴン"]
const ROWS: Array = [[4, 5, 6, 7, 8, 9, 10, 11, 12], [0, 1, 13, 14, 15, 2, 3]]
const WIDTHS: Array[float] = [
	354.0, 228.0, 220.0, 183.0, 174.0, 174.0, 174.0, 174.0, 209.0, 174.0, 174.0,
	174.0, 234.0, 245.0, 206.0, 245.0,
]
const HEIGHT: float = 84.0
const GAP: float = 12.0
var _buttons: Array[Command] = []


class Command extends BaseButton:
	var caption: String
	var hotkey: String
	var accent: Color
	var motif: StringName
	var effect: StringName
	var label: SystemFont
	var title: SystemFont
	var active: bool = false
	var cycle: bool = false

	func _draw() -> void:
		var ink: Color = Color("10142b")
		var focus: bool = is_hovered() or active or is_pressed()
		var trim: Color = accent if focus else Color("a89373")
		var pad: float = 11
		var w: float = size.x
		var h: float = size.y
		var mid: float = h * 0.5
		var points: PackedVector2Array = PackedVector2Array([
			Vector2(0,pad), Vector2(pad,0), Vector2(w-pad,0), Vector2(w,pad),
			Vector2(w,h-pad), Vector2(w-pad,h), Vector2(pad,h), Vector2(0,h-pad), Vector2(0,pad)
		])
		draw_colored_polygon(points, Color(ink.lerp(accent, 0.22 if focus else 0.02), 0.96))
		draw_polyline(points, trim, 2.0 if focus else 1.5, true)
		draw_line(Vector2(11,5), Vector2(w-11,5), Color(trim,0.36), 1.0)
		draw_line(Vector2(11,h-5), Vector2(w-11,h-5), Color(trim,0.36), 1.0)
		draw_rect(Rect2(13, mid-16, 31, 32), Color(trim,0.18))
		draw_rect(Rect2(13, mid-16, 31, 32), trim, false, 1.3)
		draw_string(label, Vector2(13,mid+8), hotkey, HORIZONTAL_ALIGNMENT_CENTER, 31, 23, Art.PAPER)
		if motif != &"":
			if motif in [&"bolt", &"fire"]:
				Art.crest(self, Vector2(76,mid), 0.60, motif, accent)
			else:
				_emblem(Vector2(77,mid))
			var font_px: int = 26 if motif == &"break" else 28
			draw_string(title, Vector2(108,mid+10), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, Art.PAPER)
		else:
			draw_string(label, Vector2(59,mid+10), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, accent if active else Art.PAPER)
			if cycle:
				draw_polyline(PackedVector2Array([Vector2(w-30,mid-8), Vector2(w-22,mid), Vector2(w-30,mid+8)]), trim, 3.0, true)
			else:
				Art.diamond(self, Vector2(w-25,mid), Vector2(9,9), trim)
				if not active:
					Art.diamond(self, Vector2(w-25,mid), Vector2(6,6), ink)
		if active:
			draw_line(Vector2(23, h-4), Vector2(w-23, h-4), accent, 3.5, true)

	# Small brass weapon silhouettes stay independent of actor textures.
	func _emblem(at: Vector2) -> void:
		var ink: Color = Art.INK
		var pale: Color = Art.PAPER
		draw_set_transform(at)
		draw_circle(Vector2.ZERO, 24, ink)
		draw_circle(Vector2.ZERO, 24, Color(accent,0.55), false, 1.4, true)
		match motif:
			&"shuriken":
				for i: int in 4:
					draw_set_transform(at, i * PI * 0.50 + 0.24)
					_shape([Vector2(-6,3), Vector2(0,-19), Vector2(5,-4), Vector2(0,5)], accent)
				draw_circle(Vector2.ZERO, 4, ink)
			&"bow":
				draw_arc(Vector2(-9, 8), 23, -1.88, 0.34, 18, accent, 4.0, true)
				draw_line(Vector2(-16,-14), Vector2(13,15), pale, 1.5, true)
				draw_line(Vector2(-12,12), Vector2(14,-14), pale, 2.5, true)
				_shape([Vector2(15,-15), Vector2(6,-12), Vector2(12,-6)], pale)
			&"fist":
				for i: int in 4:
					draw_rect(Rect2(-13+i*7, -10-3*sin(i*1.04), 5.5, 12), accent)
				_shape([Vector2(-13,3), Vector2(13,3), Vector2(9,14), Vector2(-7,14)], accent)
				draw_line(Vector2(-13,3), Vector2(2,2), pale, 5.0, true)
			&"break":
				_shape([Vector2(-16,-12), Vector2(0,-16), Vector2(-6,-1), Vector2(0,0), Vector2(-5,13), Vector2(-14,5)], accent)
				_shape([Vector2(5,-13), Vector2(16,-11), Vector2(13,5), Vector2(-1,17), Vector2(6,-3), Vector2(0,-2)], pale)
			_:
				draw_set_transform(at, 0.74)
				draw_line(Vector2(0,17), Vector2(0,-14), Art.GOLD, 3.5, true)
				if motif in [&"axe", &"hatchet"]:
					_shape([Vector2(-12,-15), Vector2(2,-12), Vector2(11,-16), Vector2(15,-5), Vector2(10,4), Vector2(0,-4), Vector2(-12,-7)], accent)
					draw_line(Vector2(11,-16),Vector2(15,-5),pale,2,true)
				else:
					var blade: float = 6.0 if motif == &"sword" else -4.0
					_shape([Vector2(0,-20), Vector2(5,-10), Vector2(3,blade), Vector2(-3,blade), Vector2(-5,-10)], accent)
					draw_line(Vector2(0,-18),Vector2(0,blade),pale,1.5,true)
					if motif == &"sword":
						draw_line(Vector2(-10,7),Vector2(10,7),Art.GOLD,3,true)
				if motif in [&"javelin", &"hatchet"]:
					for i: int in 2:
						draw_line(Vector2(7+i*5,12-i*4),Vector2(7+i*5,5-i*4),pale,2,true)
		draw_set_transform(Vector2.ZERO)

	func _shape(points: PackedVector2Array, color: Color) -> void:
		draw_colored_polygon(points, color)


func setup(entries: Dictionary) -> void:
	layer = 24
	var label: SystemFont = Art.typeface(false)
	var title: SystemFont = Art.typeface(true)
	for i: int in KEYS.size():
		var button: Command = Command.new()
		button.size = Vector2(WIDTHS[i], HEIGHT)
		button.hotkey = KEYS[i]
		button.focus_mode = Control.FOCUS_NONE
		button.label = label
		button.title = title
		if i < 2 or (i >= 4 and i <= 12):
			var entry: int = i if i < 2 else i - 2
			var cue: Resource = entries.values()[entry]
			button.effect = entries.keys()[entry]
			button.caption = cue.title
			button.motif = cue.motif
			button.accent = cue.accent
		else:
			button.caption = "Low-Spec" if i == 2 else "× 0.35"
			button.accent = Art.GOLD
			button.cycle = i >= 13
		button.pressed.connect(action.emit.bind(i))
		button.mouse_entered.connect(button.queue_redraw)
		button.mouse_exited.connect(button.queue_redraw)
		add_child(button)
		_buttons.append(button)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var width: float = minf(1810.0, screen.x - 52.0)
	for row: int in ROWS.size():
		var ids: Array = ROWS[row]
		var sum: float = 0.0
		for id: int in ids:
			sum += WIDTHS[id]
		var zoom: float = (width - GAP * (ids.size() - 1)) / sum
		var x: float = (screen.x - width) * 0.5
		for id: int in ids:
			var button: Command = _buttons[id]
			button.scale = Vector2(zoom, 1.0)
			button.position = Vector2(x, screen.y - 31.0 - HEIGHT - (1 - row) * (HEIGHT + GAP))
			x += WIDTHS[id] * zoom + GAP


func settings(mount: int, distance: int, rise: float, selected: StringName) -> void:
	_buttons[13].caption = MOUNTS[mount]
	_buttons[14].caption = "距離  %d" % distance
	_buttons[15].caption = "高低  %+.1f" % rise if rise != 0.0 else "高低  ±0"
	for i: int in _buttons.size():
		if _buttons[i].effect != &"":
			toggle(i, _buttons[i].effect == selected)
		if i >= 13:
			_buttons[i].queue_redraw()


func toggle(index: int, active: bool) -> void:
	if _buttons[index].active != active:
		_buttons[index].active = active
		_buttons[index].queue_redraw()
