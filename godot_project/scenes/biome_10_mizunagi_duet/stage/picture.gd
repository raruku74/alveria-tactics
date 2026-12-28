extends CanvasLayer
## The picture: the world is drawn small (270 lines at 1080p), blurred copies are made of it, and one full-screen pass
## enlarges it by a whole number, grades it, adds glow and softens the top and bottom rims.

const Look := preload("res://scenes/biome_10_mizunagi_duet/stage/look.gd")
const MARGIN: int = 2                ## spare world pixels round the picture for smooth scrolling

var world: SubViewport = SubViewport.new()
var scale_px: int = 4
var low: bool = false
var _fine: bool = false
var _half: SubViewport
var _glow: SubViewport
var _wide: SubViewport
var _sheet: ColorRect = ColorRect.new()
var _mat: ShaderMaterial


func _init() -> void:
	layer = -10


func setup(mirror: SubViewport) -> void:
	world.name = "World"
	world.own_world_3d = true
	world.msaa_3d = Viewport.MSAA_DISABLED
	world.positional_shadow_atlas_size = 0
	world.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world.add_child(mirror)              # a child is drawn first: the sea finds this frame's mirror picture ready
	_half = _pass("half", world)
	_glow = _pass("glow", _half)
	_wide = _pass("wide", _glow)
	add_child(_wide)
	_mat = ShaderMaterial.new()
	_mat.shader = load(Look.HOME + "shaders/picture.gdshader")
	_mat.set_shader_parameter("world_tex", world.get_texture())
	_mat.set_shader_parameter("half_tex", _half.get_texture())
	_mat.set_shader_parameter("glow_tex", _glow.get_texture())
	_mat.set_shader_parameter("wide_tex", _wide.get_texture())
	_sheet.material = _mat
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_sheet)


## A small 2D viewport that holds its source as a child, so the source is always drawn first.
func _pass(kind: String, source: SubViewport) -> SubViewport:
	var v: SubViewport = SubViewport.new()
	v.name = kind.capitalize()
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	v.add_child(source)
	var r: ColorRect = ColorRect.new()
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(Look.HOME + "shaders/shrink.gdshader")
	m.set_shader_parameter("source_tex", source.get_texture())
	m.set_shader_parameter("pick", 1.0 if kind == "glow" else 0.0)
	r.material = m
	r.name = "Sheet"
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_child(r)
	return v


## Chooses the whole-number enlargement for a window; returns the number of world lines.
func fit(screen: Vector2i) -> int:
	scale_px = maxi(1, int(floorf(float(screen.y) / 270.0 + 0.001)))
	var inner: Vector2i = Vector2i(ceili(float(screen.x) / float(scale_px)), ceili(float(screen.y) / float(scale_px)))
	world.size = inner + Vector2i(MARGIN, MARGIN) * 2
	_half.size = world.size / 2
	_glow.size = world.size / 4
	_wide.size = world.size / 8
	_mat.set_shader_parameter("world_px", Vector2(world.size))
	_mat.set_shader_parameter("zoom", float(scale_px))
	_mat.set_shader_parameter("margin", float(MARGIN) + 0.5 * Vector2(float(inner.x) - float(screen.x) / scale_px, 0.0).x)
	_mat.set_shader_parameter("margin_y", float(MARGIN) + 0.5 * (float(inner.y) - float(screen.y) / scale_px))
	return world.size.y


func scroll(rest: Vector2) -> void:
	_mat.set_shader_parameter("scroll", rest)


func grade(now: Dictionary) -> void:
	for key: String in ["exposure", "saturation", "contrast", "shadow_tint", "light_tint", "vignette", "bloom", "lift", "knee"]:
		_mat.set_shader_parameter(key, now[key])


## From afar a joint is thinner than a pixel; then every pixel looks four times, so the paving does not break into dots.
func set_fine(on: bool) -> void:
	_fine = on
	var want: Viewport.MSAA = Viewport.MSAA_4X if on and not low else Viewport.MSAA_DISABLED
	if world.msaa_3d != want:
		world.msaa_3d = want


func set_low(on: bool) -> void:
	low = on
	_mat.set_shader_parameter("low", 1.0 if on else 0.0)
	set_fine(_fine)


## Screen position (real pixels of the window) -> pixel of the world viewport, and back.
func to_world_px(screen: Vector2, rest: Vector2) -> Vector2:
	return screen / float(scale_px) + Vector2(_mat.get_shader_parameter("margin"), _mat.get_shader_parameter("margin_y")) + rest


func from_world_px(p: Vector2, rest: Vector2) -> Vector2:
	return (p - rest - Vector2(_mat.get_shader_parameter("margin"), _mat.get_shader_parameter("margin_y"))) * float(scale_px)
