extends CanvasLayer
## The picture: the world is drawn at the full resolution of the window with multisampling; a chain of small copies makes
## the glow, one last pass grades it. Nothing is reduced, blurred or outlined.

const Look := preload("res://scenes/biome_02_valgant_hd2d_claude/stage/look.gd")

var world: SubViewport = SubViewport.new()
var low: bool = false
var _steps: Array[SubViewport] = []
var _sheet: ColorRect = ColorRect.new()
var _mat: ShaderMaterial = ShaderMaterial.new()
var _screen: Vector2i = Vector2i(1920, 1080)


static func is_mobile() -> bool:
	return OS.has_feature("mobile") or bool(Engine.get_meta("alveria_force_mobile", false))


func _init() -> void:
	layer = -10


func setup() -> void:
	world.name = "World"
	world.own_world_3d = true
	world.positional_shadow_atlas_size = 0
	world.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var source: SubViewport = world
	for i: int in range(4):                       # 1/2 (what shines), 1/4, 1/8, 1/16
		source = _pass("Glow%d" % i, source, 1.0 if i == 0 else 0.0)
		_steps.append(source)
	add_child(source)
	_mat.shader = load(Look.HOME + "shaders/picture.gdshader")
	_mat.set_shader_parameter("world_tex", world.get_texture())
	_mat.set_shader_parameter("glow_a", _steps[1].get_texture())
	_mat.set_shader_parameter("glow_b", _steps[2].get_texture())
	_mat.set_shader_parameter("glow_c", _steps[3].get_texture())
	_sheet.name = "Sheet"
	_sheet.material = _mat
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_sheet)
	set_low(false)


## A small 2D viewport that holds its source as a child, so the source is always drawn first.
func _pass(id: String, source: SubViewport, pick: float) -> SubViewport:
	var v: SubViewport = SubViewport.new()
	v.name = id
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	v.add_child(source)
	var r: ColorRect = ColorRect.new()
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(Look.HOME + "shaders/shrink.gdshader")
	m.set_shader_parameter("source_tex", source.get_texture())
	m.set_shader_parameter("pick", pick)
	r.material = m
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_child(r)
	return v


## Returns the number of lines of the window (used by camera pan/zoom in window pixels).
## On mobile, the 3D SubViewport is capped cleanly (default 900p / 720p low) while 2D HUD stays native.
func fit(screen: Vector2i) -> int:
	_screen = screen
	var render_size: Vector2i = screen
	if is_mobile() and screen.y > 0:
		var cap: int = int(Engine.get_meta("alveria_mobile_3d_lines", 900))
		if low:
			cap = mini(cap, 720)
		var k: float = minf(1.0, float(cap) / float(screen.y))
		render_size = Vector2i(maxi(8, roundi(float(screen.x) * k)), maxi(8, roundi(float(screen.y) * k)))
	world.size = render_size
	for i: int in range(_steps.size()):
		_steps[i].size = (Vector2i(ceili(float(render_size.x) / float(2 << i)), ceili(float(render_size.y) / float(2 << i)))).max(Vector2i(8, 8))
	return screen.y


func grade(now: Dictionary) -> void:
	for key: String in ["exposure", "saturation", "contrast", "shadow_tint", "light_tint", "vignette", "bloom"]:
		_mat.set_shader_parameter(key, now[key])


func set_low(on: bool) -> void:
	low = on
	if is_mobile():
		world.msaa_3d = Viewport.MSAA_DISABLED
	else:
		world.msaa_3d = Viewport.MSAA_2X if on else Viewport.MSAA_4X
	_mat.set_shader_parameter("low", 1.0 if on else 0.0)
	if is_mobile():
		fit(_screen)
