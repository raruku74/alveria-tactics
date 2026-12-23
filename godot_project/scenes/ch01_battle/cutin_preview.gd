class_name CutinPreview
extends PanelContainer

## Screening room for the critical cut-ins: choose a staging, tap a party member, and the whole blow plays on
## the board. Only the pictures move; the battle state is untouched and every view returns afterwards.
## P: open / close    Z X C: pattern A B C    1-6: party member    V: slow

const Ink := preload("res://scenes/battle_prototype/ink.gd")

signal chosen(unit_id: String)

var scene: Node
var _patterns: Dictionary[String, Button] = {}
var _slow: Button
var _party: Array[String] = []


func build(owner_scene: Node, party: Array[String]) -> void:
	scene = owner_scene
	_party = party
	visible = false
	add_theme_stylebox_override("panel", _box(Color(0.045, 0.050, 0.115, 0.95), Color("73664f"), 14.0))
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	add_child(rows)
	var top: HBoxContainer = _row(rows)
	for key: String in BattleCutin.NAMES:
		var b: Button = _button(top, "%s  %s" % [key, BattleCutin.NAMES[key]], Vector2(196, 60))
		b.pressed.connect(func() -> void: set_pattern(key))
		_patterns[key] = b
	_slow = _button(top, "スロー", Vector2(118, 60))
	_slow.toggle_mode = true
	_slow.toggled.connect(func(on: bool) -> void: scene.director.base_speed = 0.3 if on else 1.0)
	_button(top, "閉じる", Vector2(118, 60)).pressed.connect(toggle)
	var low: HBoxContainer = _row(rows)
	for id: String in party:
		var hero: BattleHero = scene.views[id].hero
		var b: Button = _button(low, hero.short_name, Vector2(130, 64))
		b.pressed.connect(func() -> void: chosen.emit(id))
	set_pattern(scene.cutin.pattern)


func toggle() -> void:
	visible = not visible
	if not visible:
		_slow.button_pressed = false


func set_pattern(key: String) -> void:
	scene.cutin.pattern = key
	for k: String in _patterns:
		var on: bool = k == key
		_patterns[k].add_theme_stylebox_override("normal", _box(Color("6b5426") if on else Color(0.10, 0.14, 0.22), Ink.GOLD if on else Color(Ink.GOLD, 0.4)))


func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_P:
		toggle()
	elif not visible:
		return
	elif key.keycode in [KEY_Z, KEY_X, KEY_C]:
		set_pattern({KEY_Z: "A", KEY_X: "B", KEY_C: "C"}[key.keycode])
	elif key.keycode == KEY_V:
		_slow.button_pressed = not _slow.button_pressed
	elif key.keycode >= KEY_1 and key.keycode < KEY_1 + _party.size():
		chosen.emit(_party[key.keycode - KEY_1])
	else:
		return
	get_viewport().set_input_as_handled()


func _row(parent: Node) -> HBoxContainer:
	var r: HBoxContainer = HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	parent.add_child(r)
	return r


func _button(parent: Node, text: String, least: Vector2) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = least
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", Ink.font(true))
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", Ink.LIGHT)
	b.add_theme_stylebox_override("normal", _box(Color(0.10, 0.14, 0.22), Color(Ink.GOLD, 0.4)))
	b.add_theme_stylebox_override("hover", _box(Color(0.20, 0.25, 0.36), Ink.GOLD))
	b.add_theme_stylebox_override("pressed", _box(Color("6b5426"), Ink.GOLD))
	parent.add_child(b)
	return b


func _box(fill: Color, edge: Color, pad: float = 6.0) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(2)
	s.set_content_margin_all(pad)
	return s
