extends CanvasLayer
## The picture: the world is drawn in linear HDR at the lines the machine is given, small copies of it carry the glow, and one last pass
## (shaders/finish.gdshader) puts them together and grades the hour. The 2D interface lies above it at the full size of the window.
##
## 規約: on a phone (or with --mobile-test) MSAA is off, always, and the 3D picture has 900 lines unless told otherwise.

const Look := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/look.gd")
const PC_LINES: int = 1080           ## more lines than this are never drawn; larger windows show the picture enlarged
const PC_LIGHT_LINES: int = 810      ## light mode on a computer
const PHONE_LIGHT_LINES: int = 720   ## light mode on a phone

var phone: bool = false
var phone_lines: int = 900           ## 1080, 900 or 720
var pc_msaa: Viewport.MSAA = Viewport.MSAA_2X
var world: SubViewport = SubViewport.new()
var low: bool = false
var _glows: Array[SubViewport] = []
var _sheet: ColorRect = ColorRect.new()
var _mat: ShaderMaterial
var _screen: Vector2i = Vector2i(1920, 1080)


static func on_phone() -> bool:
	return OS.has_feature("mobile") or OS.get_cmdline_args().has("--mobile-test") or OS.get_cmdline_user_args().has("--mobile-test")


func _init() -> void:
	layer = -10


func setup(mirror: SubViewport) -> void:
	world.name = "World"
	world.own_world_3d = true
	world.use_hdr_2d = true
	world.msaa_3d = _msaa()
	world.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	world.use_taa = false
	world.positional_shadow_atlas_size = 0
	world.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world.add_child(mirror)              # a child is drawn first: the river finds this frame's mirror picture ready
	_glows.append(_pass("GlowA", world, "shrink", {"pick": 1.0}))
	_glows.append(_pass("GlowB", _glows[0], "shrink", {}))
	_glows.append(_pass("GlowC", _glows[1], "shrink", {}))
	add_child(_glows[2])
	_mat = ShaderMaterial.new()
	_mat.shader = load(Look.HOME + "shaders/finish.gdshader")
	_mat.set_shader_parameter("world_tex", world.get_texture())
	for i: int in range(3):
		_mat.set_shader_parameter(["glow_a", "glow_b", "glow_c"][i], _glows[i].get_texture())
	_sheet.name = "Finish"
	_sheet.material = _mat
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_sheet)
	_edges()


func _msaa() -> Viewport.MSAA:
	return Viewport.MSAA_DISABLED if phone or low else pc_msaa


func _edges() -> void:
	_mat.set_shader_parameter("smooth_edges", 1.0 if world.msaa_3d == Viewport.MSAA_DISABLED else 0.0)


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


## Lines of the 3D picture. A phone always gets its fixed number, whatever its screen has; a computer never more than its window.
func lines(window_height: int) -> int:
	if phone:
		return mini(phone_lines, PHONE_LIGHT_LINES) if low else phone_lines
	return mini(window_height, PC_LIGHT_LINES if low else PC_LINES)


func fit(screen: Vector2i) -> void:
	_screen = screen
	var h: int = lines(screen.y)
	world.size = Vector2i(roundi(float(h) * float(screen.x) / float(screen.y)), h)
	for i: int in range(3):
		_glows[i].size = world.size / (4 << i)


func grade(now: Dictionary) -> void:
	for key: String in Look.GRADE:
		_mat.set_shader_parameter(key, now[key])
	((_glows[0].get_node("Sheet") as ColorRect).material as ShaderMaterial).set_shader_parameter("knee", 1.45 / float(now["exposure"]))


func set_low(on: bool) -> void:
	low = on
	world.msaa_3d = _msaa()
	_edges()
	fit(_screen)


## Pixel of the world picture -> pixel of the window.
func from_world_px(p: Vector2) -> Vector2:
	return p * Vector2(_screen) / Vector2(world.size)
