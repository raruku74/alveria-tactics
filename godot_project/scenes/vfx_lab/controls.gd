extends CanvasLayer

signal action(index: int)
const Art := preload("res://scripts/vfx/skill_banner.gd")
const KEYS: Array[String] = ["1", "2", "L", "S"]
const WIDTHS: Array[float] = [456.0, 288.0, 284.0, 234.0]
const HEIGHT: float = 94.0
const GAP: float = 18.0
var _buttons: Array[Command] = []


class Command extends BaseButton:
	var caption: String
	var hotkey: String
	var accent: Color
	var motif: StringName
	var label: SystemFont = Art.typeface(false)
	var title: SystemFont = Art.typeface(true)
	var active: bool = false

	func _draw() -> void:
		var ink: Color = Color("10142b")
		var focus: bool = is_hovered() or active or is_pressed()
		var trim: Color = accent if focus else Color("a89373")
		var pad: float = 13
		var w: float = size.x
		var h: float = size.y
		var mid: float = h * 0.5
		var points: PackedVector2Array = PackedVector2Array([
			Vector2(0,pad), Vector2(pad,0), Vector2(w-pad,0), Vector2(w,pad),
			Vector2(w,h-pad), Vector2(w-pad,h), Vector2(pad,h), Vector2(0,h-pad), Vector2(0,pad)
		])
		draw_colored_polygon(points, Color(ink.lerp(accent, 0.21 if focus else 0.02), 0.96))
		draw_polyline(points, trim, 2.0 if focus else 1.5, true)
		draw_line(Vector2(13,5), Vector2(w-13,5), Color(trim,0.42), 1.0)
		draw_line(Vector2(13,h-5), Vector2(w-13,h-5), Color(trim,0.42), 1.0)
		draw_rect(Rect2(20, mid-21, 43, 42), Color(trim,0.18))
		draw_rect(Rect2(20, mid-21, 43, 42), trim, false, 1.5)
		draw_string(label, Vector2(20,mid+10), hotkey, HORIZONTAL_ALIGNMENT_CENTER, 43, 28, Art.PAPER)
		if motif != &"":
			Art.crest(self, Vector2(113,mid), 0.78, motif, accent)
			draw_string(title, Vector2(164,mid+12), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 33, Art.PAPER)
		else:
			draw_string(label, Vector2(82,mid+10), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 31, accent if active else Art.PAPER)
			Art.diamond(self, Vector2(w-33,mid), Vector2(10,10), trim)
			if not active:
				Art.diamond(self, Vector2(w-33,mid), Vector2(7,7), ink)


func setup(entries: Dictionary) -> void:
	layer = 24
	for i: int in 4:
		var button: Command = Command.new()
		button.size = Vector2(WIDTHS[i], HEIGHT)
		button.hotkey = KEYS[i]
		button.focus_mode = Control.FOCUS_NONE
		if i < 2:
			var cue: Resource = entries.values()[i]
			button.caption = cue.title
			button.motif = cue.motif
			button.accent = cue.accent
		else:
			button.caption = "Low-Spec" if i == 2 else "× 0.35"
			button.accent = Art.GOLD
		button.pressed.connect(action.emit.bind(i))
		button.mouse_entered.connect(button.queue_redraw)
		button.mouse_exited.connect(button.queue_redraw)
		add_child(button)
		_buttons.append(button)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var width: float = GAP * 3
	for w: float in WIDTHS:
		width += w
	var x: float = (screen.x - width) * 0.5
	for button: Command in _buttons:
		button.position = Vector2(x, screen.y - HEIGHT - 46.0)
		x += button.size.x + GAP


func toggle(index: int, active: bool) -> void:
	_buttons[index].active = active
	_buttons[index].queue_redraw()
