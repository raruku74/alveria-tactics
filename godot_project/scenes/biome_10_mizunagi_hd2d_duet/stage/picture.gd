extends CanvasLayer
## The picture: the world is drawn at the full size of the window (at most 1080 lines) in linear HDR, small copies of it carry the
## far blur and the glow, and one last pass (shaders/finish.gdshader) puts them together and grades the hour.

const Look := preload("res://scenes/biome_10_mizunagi_hd2d_duet/stage/look.gd")
const LINES: int = 1080              ## more lines than this are never drawn; larger windows show the picture enlarged
const LIGHT_SCALE: float = 0.75      ## share of the lines that light mode draws

var world: SubViewport = SubViewport.new()
var low: bool = false
var _half: SubViewport
var _glows: Array[SubViewport] = []
var _sheet: ColorRect = ColorRect.new()
var _mat: ShaderMaterial
var _screen: Vector2i = Vector2i(1920, 1080)


static func is_mobile() -> bool:
	return OS.has_feature("mobile") or bool(Engine.get_meta("alveria_force_mobile", false))


func _init() -> void:
	layer = -10


func setup(mirror: SubViewport) -> void:
	world.name = "World"
	world.own_world_3d = true
	world.use_hdr_2d = true
	world.transparent_bg = not is_mobile()          # on mobile, far depth blur is off so opaque target saves bandwidth
	world.msaa_3d = Viewport.MSAA_DISABLED if is_mobile() else Viewport.MSAA_4X
	world.positional_shadow_atlas_size = 0
	world.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world.add_child(mirror)              # a child is drawn first: the sea finds this frame's mirror picture ready
	_half = _pass("Half", world, "bokeh", {})
	_glows.append(_pass("GlowA", _half, "shrink", {"pick": 1.0}))
	_glows.append(_pass("GlowB", _glows[0], "shrink", {}))
	_glows.append(_pass("GlowC", _glows[1], "shrink", {}))
	add_child(_glows[2])
	_mat = ShaderMaterial.new()
	_mat.shader = load(Look.HOME + "shaders/finish.gdshader")
	_mat.set_shader_parameter("world_tex", world.get_texture())
	_mat.set_shader_parameter("half_tex", _half.get_texture())
	for i: int in range(3):
		_mat.set_shader_parameter(["glow_a", "glow_b", "glow_c"][i], _glows[i].get_texture())
	_sheet.material = _mat
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_sheet)
	if is_mobile():
		_mat.set_shader_parameter("low", 1.0)
		((_half.get_node("Sheet") as ColorRect).material as ShaderMaterial).set_shader_parameter("low", 1.0)


## A small 2D viewport that holds its source as a child, so the source is always drawn first.
func _pass(id: String, source: SubViewport, shader: String, params: Dictionary) -> SubViewport:
	var v: SubViewport = SubViewport.new()
	v.name = id
	v.disable_3d = true
	v.use_hdr_2d = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	v.add_child(source)
	var r: ColorRect = ColorRect.new()
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(Look.HOME + "shaders/" + shader + ".gdshader")
	m.set_shader_parameter("source_tex", source.get_texture())
	for key: String in params:
		m.set_shader_parameter(key, params[key])
	r.material = m
	r.name = "Sheet"
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_child(r)
	return v


func fit(screen: Vector2i) -> void:
	_screen = screen
	var cap: float = float(LINES)
	var scale_k: float = LIGHT_SCALE if low else 1.0
	if is_mobile():
		cap = float(int(Engine.get_meta("alveria_mobile_3d_lines", 900)))
		if low:
			cap = minf(cap * 0.78, 720.0)
		scale_k = 1.0
	var k: float = minf(1.0, cap / float(maxi(1, screen.y))) * scale_k
	world.size = Vector2i(maxi(8, roundi(float(screen.x) * k)), maxi(8, roundi(float(screen.y) * k)))
	_half.size = (world.size / 2).max(Vector2i(8, 8))
	for i: int in range(3):
		_glows[i].size = (world.size / (4 << i)).max(Vector2i(8, 8))
	((_half.get_node("Sheet") as ColorRect).material as ShaderMaterial).set_shader_parameter("radius", float(_half.size.y) * 0.0068)


func grade(now: Dictionary) -> void:
	for key: String in Look.GRADE:
		_mat.set_shader_parameter(key, now[key])
	((_glows[0].get_node("Sheet") as ColorRect).material as ShaderMaterial).set_shader_parameter("knee", 1.15 / float(now["exposure"]))


func set_low(on: bool) -> void:
	low = on
	if is_mobile():
		world.msaa_3d = Viewport.MSAA_DISABLED
		_mat.set_shader_parameter("low", 1.0)
		((_half.get_node("Sheet") as ColorRect).material as ShaderMaterial).set_shader_parameter("low", 1.0)
	else:
		world.msaa_3d = Viewport.MSAA_DISABLED if on else Viewport.MSAA_4X
		_mat.set_shader_parameter("low", 1.0 if on else 0.0)
		((_half.get_node("Sheet") as ColorRect).material as ShaderMaterial).set_shader_parameter("low", 1.0 if on else 0.0)
	fit(_screen)


## Pixel of the world picture -> pixel of the window.
func from_world_px(p: Vector2) -> Vector2:
	return p * Vector2(_screen) / Vector2(world.size)
