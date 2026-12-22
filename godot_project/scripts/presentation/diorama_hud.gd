class_name DioramaHud
extends CanvasLayer

## Map title, view buttons and the tile card: coordinates, terrain, tier and height difference.

signal view_requested(view: String)
signal low_spec_toggled

const GOLD: Color = Color(0.93, 0.76, 0.44)
const INK: Color = Color(0.045, 0.050, 0.115, 0.86)
const PAPER: Color = Color(0.95, 0.92, 0.85)
const MARGIN: float = 36.0

var _font: SystemFont = SystemFont.new()
var _title: Label
var _coord: Label
var _terrain: Label
var _tier: Label
var _diff: Label
var _detail: Label
var _card: PanelContainer
var _buttons: HBoxContainer
var _fps: Label


func _ready() -> void:
	layer = 20
	_font.font_names = PackedStringArray(["Yu Mincho", "Noto Serif CJK JP", "Hiragino Mincho ProN", "serif"])
	_font.font_weight = 600
	_build_title()
	_build_buttons()
	_build_card()


func set_title(text: String) -> void:
	_title.text = text


func set_clean(clean: bool) -> void:
	visible = not clean


func set_card_visible(on: bool) -> void:
	_card.visible = on


func set_fps(text: String) -> void:
	_fps.text = text


func show_tile(map: DioramaMapData, t: Vector2i, reference: Vector2i) -> void:
	_card.visible = true
	_coord.text = "( %d , %d )" % [t.x, t.y]
	_terrain.text = map.terrain_label(t)
	if map.is_ramp(t):
		var r: Vector2 = map.ramp_range(t) / map.step_height
		_tier.text = "高さ　　段%d → 段%d の途中（%+.1f m）" % [int(r.x), int(r.y), map.elevation(t)]
	else:
		_tier.text = "高さ　　段%d（%+.1f m）" % [int(map.elevation(t) / map.step_height), map.elevation(t)]
	var d: float = (map.elevation(t) - map.elevation(reference)) / map.step_height
	var word: String = "同じ高さ"
	if d > 0.01:
		word = "%s段 高い ▲" % _steps(d)
	elif d < -0.01:
		word = "%s段 低い ▼" % _steps(-d)
	_diff.text = "高低差　( %d , %d ) から %s" % [reference.x, reference.y, word]
	_diff.add_theme_color_override("font_color", Color(1.0, 0.80, 0.50) if d > 0.01 else (Color(0.62, 0.78, 1.0) if d < -0.01 else PAPER))
	var data: Dictionary = map.tile(t)
	var marks: PackedStringArray = PackedStringArray()
	for k: Array in [["infantry", "歩"], ["cavalry", "騎"], ["flier", "飛"]]:
		marks.append("%s%s" % [k[1], "○" if map.can_pass(t, k[0]) else "×"])
	var text: String = "通行　　" + "  ".join(marks)
	if map.can_pass(t, "infantry"):
		text += "　移動 %d" % int(data.get("move_cost", 1))
	if int(data.get("avoid_bonus", 0)) != 0 or int(data.get("def_bonus", 0)) != 0:
		text += "　回避+%d 守備+%d" % [int(data.get("avoid_bonus", 0)), int(data.get("def_bonus", 0))]
	_detail.text = text


func _steps(v: float) -> String:
	return "%d" % int(v) if is_equal_approx(v, roundf(v)) else "%.1f" % v


func _style(border: float = 2.0) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = INK
	s.border_color = Color(GOLD, 0.75)
	s.set_border_width_all(int(border))
	s.set_content_margin_all(18)
	s.content_margin_left = 26
	s.content_margin_right = 26
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	s.shadow_size = 10
	return s


func _label(size: int, color: Color, parent: Node) -> Label:
	var l: Label = Label.new()
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _build_title() -> void:
	var box: VBoxContainer = VBoxContainer.new()
	box.position = Vector2(MARGIN + 6.0, MARGIN - 8.0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_title = _label(34, PAPER, box)
	var rule: ColorRect = ColorRect.new()
	rule.color = Color(GOLD, 0.8)
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rule)
	_fps = _label(20, Color(PAPER, 0.7), box)


func _build_buttons() -> void:
	_buttons = HBoxContainer.new()
	_buttons.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_buttons.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_buttons.offset_right = -MARGIN
	_buttons.offset_top = MARGIN - 6.0
	_buttons.add_theme_constant_override("separation", 12)
	add_child(_buttons)
	for b: Array in [["全体", "overview"], ["戦場", "battle"], ["石橋", "bridge"], ["砦", "fortress"], ["軽量", ""]]:
		var btn: Button = Button.new()
		btn.text = b[0]
		btn.custom_minimum_size = Vector2(104.0, 62.0)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_override("font", _font)
		btn.add_theme_font_size_override("font_size", 27)
		btn.add_theme_color_override("font_color", PAPER)
		var normal: StyleBoxFlat = _style()
		normal.set_content_margin_all(8)
		var hot: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
		hot.bg_color = Color(0.22, 0.17, 0.20, 0.92)
		hot.border_color = GOLD
		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hot)
		btn.add_theme_stylebox_override("pressed", hot)
		var view: String = b[1]
		if view == "":
			btn.pressed.connect(func() -> void: low_spec_toggled.emit())
		else:
			btn.pressed.connect(func() -> void: view_requested.emit(view))
		_buttons.add_child(btn)


func _build_card() -> void:
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", _style())
	_card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.offset_right = -MARGIN
	_card.offset_bottom = -MARGIN
	_card.custom_minimum_size = Vector2(560.0, 0.0)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(v)
	var head: HBoxContainer = HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	_terrain = _label(38, GOLD, head)
	_terrain.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_coord = _label(38, PAPER, head)
	var rule: ColorRect = ColorRect.new()
	rule.color = Color(GOLD, 0.45)
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE  # taps go through the card to the tiles behind it
	v.add_child(rule)
	_tier = _label(26, PAPER, v)
	_diff = _label(26, PAPER, v)
	_detail = _label(26, Color(PAPER, 0.86), v)
	_card.visible = false
