extends Control
## One person on screen: an official portrait, or a pixel figure for those who have none.

const Cast := preload("res://scenes/ui_showcase_claude/kit/cast.gd")
const BUST: Shader = preload("res://scenes/ui_showcase_claude/shaders/bust.gdshader")

var id: String = ""
var face: String = "default"
var flip: bool = false
var region: Rect2 = Rect2(0, 0, 1, 1)       ## part of the picture that fills the node, in 0..1
var sheet: Texture2D                          ## pixel figure instead: this sheet, this cell
var cell: Rect2
var _tex: Texture2D
var _old: Texture2D
var _mix: float = 1.0
var _mat: ShaderMaterial = ShaderMaterial.new()
var _top: Control = Control.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat.shader = BUST
	material = _mat
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.use_parent_material = true
	_top.set_anchors_preset(Control.PRESET_FULL_RECT)
	_top.draw.connect(func() -> void: _paint(_top, _tex, _mix))
	add_child(_top)
	resized.connect(func() -> void: _mat.set_shader_parameter("box", size))


func set_dim(k: float) -> void:
	_mat.set_shader_parameter("dim", k)


func set_foot(k: float) -> void:
	_mat.set_shader_parameter("foot", k)


func set_rim(c: Color, dir: Vector2) -> void:
	_mat.set_shader_parameter("rim", c)
	_mat.set_shader_parameter("rim_dir", dir)


func show_person(id_: String, face_: String) -> void:
	if id == id_ and face == face_ and sheet == null:
		return
	_old = _tex if id == id_ and sheet == null else null       # expressions melt into each other, people do not
	sheet = null
	id = id_
	face = face_
	_tex = null
	_seek()


func show_figure(sheet_: Texture2D, cell_: Rect2) -> void:
	if sheet == sheet_ and cell == cell_:
		return
	sheet = sheet_
	cell = cell_
	id = ""
	_tex = sheet_
	_old = null
	_mix = 1.0
	queue_redraw()
	_top.queue_redraw()


func loaded() -> bool:
	return _tex != null


func _seek() -> void:
	_tex = Cast.portrait(id, face) if id != "" else null
	if _tex != null:
		_mix = 0.0
		queue_redraw()
		_top.queue_redraw()


func _process(delta: float) -> void:
	if _tex == null and id != "":
		_seek()
	if _mix < 1.0 and _tex != null:
		_mix = minf(1.0, _mix + delta * 6.0)
		if _mix >= 1.0:
			_old = null
		queue_redraw()
		_top.queue_redraw()


func _draw() -> void:
	if _old != null:
		_paint(self, _old, 1.0)


func _paint(c: CanvasItem, t: Texture2D, a: float) -> void:
	if t == null:
		return
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if sheet != null else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var src: Rect2 = cell if sheet != null else Rect2(region.position * t.get_size(), region.size * t.get_size())
	if flip:
		src = Rect2(src.end.x, src.position.y, -src.size.x, src.size.y)
	c.draw_texture_rect_region(t, Rect2(Vector2.ZERO, size), src, Color(1, 1, 1, a))
