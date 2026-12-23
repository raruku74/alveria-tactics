class_name HD2DPostProcessor
extends CanvasLayer

## Reusable HD-2D compositor (PC gl_compatibility / Android identical).
##
## The 3D world is rendered into a SubViewport whose pixels are an exact integer multiple of
## the screen's pixels ("pixel grid"), then backdrop, bloom, lamp glow, depth of field, grading
## and UI are layered on top at full HD resolution.

signal quality_changed

enum GrainMode {
	PIXEL_270,  ## ~270 lines. 1 sprite texel == 1 world pixel. Production default.
	PIXEL_360,  ## ~360 lines. Finer world, sprites shrink to stay pixel-perfect.
	HD_NATIVE,  ## Full-resolution world with pixel-art textures (comparison).
}

const POST_SHADER: Shader = preload("res://shaders/hd2d_post_process.gdshader")
const BLUR_SHADER: Shader = preload("res://shaders/hd2d_bloom_blur.gdshader")
const FOREGROUND_SHADER: Shader = preload("res://shaders/hd2d_foreground_blur.gdshader")
const BACKDROP_SHADER: Shader = preload("res://shaders/hd2d_backdrop.gdshader")
const NOISE_TEX: Texture2D = preload("res://assets/terrain/noise_fbm_256.png")
const MAX_GLOWS: int = 10

@export_group("Master")
@export var post_enabled: bool = true:
	set(v):
		post_enabled = v
		_sync_shader_params()
@export var grain_mode: GrainMode = GrainMode.PIXEL_270:
	set(v):
		grain_mode = v
		_sync_viewport_scale()
		_sync_shader_params()
		quality_changed.emit()

@export_group("Low-Spec / Mobile")
@export var low_spec_mode: bool = false:
	set(v):
		low_spec_mode = v
		_sync_viewport_scale()
		_sync_shader_params()
		quality_changed.emit()
## Only used by HD_NATIVE; the pixel grid modes are already 1/16 of the screen's pixels.
@export_range(0.5, 1.0, 0.05) var low_spec_render_scale: float = 0.75:
	set(v):
		low_spec_render_scale = v
		_sync_viewport_scale()

@export_group("Backdrop")
@export var backdrop_enabled: bool = true:
	set(v):
		backdrop_enabled = v
		_sync_shader_params()
## Screen height (0 = top) where the valley fog line sits.
@export_range(0.05, 0.6, 0.005) var backdrop_horizon: float = 0.235:
	set(v):
		backdrop_horizon = v
		_sync_shader_params()
@export var backdrop_pan: Vector2 = Vector2.ZERO:
	set(v):
		backdrop_pan = v
		_sync_shader_params()

@export_group("Depth of Field")
@export_range(0.0, 1.0, 0.01) var dof_strength: float = 0.8:
	set(v):
		dof_strength = v
		_sync_shader_params()
@export_range(0.0, 6.0, 0.1) var dof_backdrop_blur: float = 1.2:
	set(v):
		dof_backdrop_blur = v
		_sync_shader_params()
@export_range(0.7, 1.0, 0.01) var dof_bottom_start: float = 0.92:
	set(v):
		dof_bottom_start = v
		_sync_shader_params()
@export_range(0.0, 16.0, 0.5) var dof_bottom_radius: float = 6.0:
	set(v):
		dof_bottom_radius = v
		_sync_shader_params()

## Height of the tilt-shift band at the top of the frame (0 = off).
@export_range(0.0, 0.5, 0.01) var dof_top_end: float = 0.0:
	set(v):
		dof_top_end = v
		_sync_shader_params()
@export_range(0.0, 16.0, 0.5) var dof_top_radius: float = 4.0:
	set(v):
		dof_top_radius = v
		_sync_shader_params()

@export_group("Foreground Frame")
## Opacity of the blurred framing layer (needs bind_foreground_viewport()).
@export_range(0.0, 1.0, 0.01) var foreground_opacity: float = 1.0:
	set(v):
		foreground_opacity = v
		_sync_shader_params()
## Lens blur radius in 1080p pixels.
@export_range(0.0, 60.0, 1.0) var foreground_blur: float = 22.0:
	set(v):
		foreground_blur = v
		_sync_viewport_scale()

@export_group("Light Shafts")
@export_range(0.0, 1.0, 0.01) var shaft_strength: float = 0.0:
	set(v):
		shaft_strength = v
		_sync_shader_params()
@export var shaft_origin: Vector2 = Vector2(-0.15, -0.35):
	set(v):
		shaft_origin = v
		_sync_shader_params()
@export var shaft_color: Color = Color(1.0, 0.62, 0.40):
	set(v):
		shaft_color = v
		_sync_shader_params()

@export_group("Bloom")
@export_range(0.0, 2.0, 0.01) var bloom_strength: float = 0.7:
	set(v):
		bloom_strength = v
		_sync_shader_params()
@export_range(0.3, 1.0, 0.01) var bloom_threshold: float = 0.72:
	set(v):
		bloom_threshold = v
		_sync_shader_params()
@export_range(0.0, 1.0, 0.01) var bloom_warm_bias: float = 0.6:
	set(v):
		bloom_warm_bias = v
		_sync_shader_params()
@export_range(0.0, 2.0, 0.01) var lamp_glow_strength: float = 1.0:
	set(v):
		lamp_glow_strength = v
		_sync_shader_params()

@export_group("Vignette")
@export_range(0.0, 1.0, 0.01) var vignette_strength: float = 0.48:
	set(v):
		vignette_strength = v
		_sync_shader_params()
@export var vignette_color: Color = Color(0.030, 0.028, 0.080):
	set(v):
		vignette_color = v
		_sync_shader_params()

@export_group("Color Grading")
@export_range(0.0, 1.0, 0.01) var grade_strength: float = 1.0:
	set(v):
		grade_strength = v
		_sync_shader_params()
@export_range(0.5, 1.8, 0.01) var exposure: float = 1.0:
	set(v):
		exposure = v
		_sync_shader_params()
@export_range(0.7, 1.4, 0.01) var contrast: float = 1.10:
	set(v):
		contrast = v
		_sync_shader_params()
@export_range(0.5, 1.5, 0.01) var saturation: float = 1.05:
	set(v):
		saturation = v
		_sync_shader_params()
@export var shadow_tint: Color = Color(0.96, 0.95, 1.05):
	set(v):
		shadow_tint = v
		_sync_shader_params()
@export var highlight_tint: Color = Color(1.05, 1.0, 0.93):
	set(v):
		highlight_tint = v
		_sync_shader_params()
## Palette steps per channel on the pixel grid (0 = off).
@export_range(0.0, 64.0, 1.0) var color_levels: float = 30.0:
	set(v):
		color_levels = v
		_sync_shader_params()

var _rect: ColorRect
var _mat: ShaderMaterial
var _source_viewport: SubViewport
var _backdrop_vp: SubViewport
var _backdrop_mat: ShaderMaterial
var _bloom_vps: Array[SubViewport] = []
var _bloom_mats: Array[ShaderMaterial] = []
var _glows: Array[Dictionary] = []
var _foreground_vp: SubViewport
var _foreground_blur_vp: SubViewport
var _foreground_mat: ShaderMaterial

## Remainder (in world pixels) of a pixel-snapped camera. The world image is shifted by it at full
## resolution, so slow pans stay smooth while the low-res world never re-rasterises.
var scroll_px: Vector2 = Vector2.ZERO:
	set(v):
		scroll_px = v
		if _mat != null:
			_mat.set_shader_parameter("u_scroll", v)


func _ready() -> void:
	layer = 10
	_backdrop_mat = ShaderMaterial.new()
	_backdrop_mat.shader = BACKDROP_SHADER
	_backdrop_mat.set_shader_parameter("noise_tex", NOISE_TEX)
	_backdrop_vp = _make_pass_viewport("Backdrop", _backdrop_mat)

	for i: int in range(3):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = BLUR_SHADER
		m.set_shader_parameter("u_pass", i)
		if i > 0:
			m.set_shader_parameter("source_tex", _bloom_vps[i - 1].get_texture())
		_bloom_mats.append(m)
		_bloom_vps.append(_make_pass_viewport("Bloom%d" % i, m))

	_mat = ShaderMaterial.new()
	_mat.shader = POST_SHADER
	_mat.set_shader_parameter("backdrop_tex", _backdrop_vp.get_texture())
	_mat.set_shader_parameter("bloom_tex", _bloom_vps[2].get_texture())
	_rect = ColorRect.new()
	_rect.name = "PostProcessRect"
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _mat
	add_child(_rect)

	get_window().size_changed.connect(_sync_viewport_scale)
	_sync_viewport_scale()
	_sync_shader_params()


func bind_source_viewport(vp: SubViewport) -> void:
	_source_viewport = vp
	if vp != null and _mat != null:
		_mat.set_shader_parameter("source_tex", vp.get_texture())
		_bloom_mats[0].set_shader_parameter("source_tex", vp.get_texture())
	_sync_viewport_scale()
	_sync_shader_params()


## Registers a transparent SubViewport holding only the framing props; it is lens-blurred as a whole.
func bind_foreground_viewport(vp: SubViewport) -> void:
	_foreground_vp = vp
	if _foreground_blur_vp == null:
		_foreground_mat = ShaderMaterial.new()
		_foreground_mat.shader = FOREGROUND_SHADER
		_foreground_blur_vp = _make_pass_viewport("ForegroundBlur", _foreground_mat)
		_foreground_blur_vp.transparent_bg = true
	_foreground_mat.set_shader_parameter("source_tex", vp.get_texture())
	_mat.set_shader_parameter("foreground_tex", _foreground_blur_vp.get_texture())
	_sync_viewport_scale()
	_sync_shader_params()


func is_pixel_grid() -> bool:
	return grain_mode != GrainMode.HD_NATIVE


## Registers a world-space lamp that gets a soft HD glow (max MAX_GLOWS on screen).
func add_glow(world_pos: Vector3, radius: float, color: Color, energy: float) -> void:
	if _glows.size() < MAX_GLOWS:
		_glows.append({"pos": world_pos, "radius": radius, "color": color, "energy": energy})


## Converts a root-canvas position (mouse / touch) to world-SubViewport pixels for ray picking.
func screen_to_world_viewport(canvas_pos: Vector2) -> Vector2:
	if _source_viewport == null:
		return canvas_pos
	var uv: Vector2 = canvas_pos / get_viewport().get_visible_rect().size
	return uv * _source_uv_scale() * Vector2(_source_viewport.size) + scroll_px


## Inverse of screen_to_world_viewport(): where a world-SubViewport pixel lands on the root canvas.
func world_viewport_to_screen(world_px: Vector2) -> Vector2:
	if _source_viewport == null:
		return world_px
	var uv: Vector2 = (world_px - scroll_px) / (_source_uv_scale() * Vector2(_source_viewport.size))
	return uv * get_viewport().get_visible_rect().size


func _process(_delta: float) -> void:
	if _source_viewport == null or _mat == null:
		return
	var cam: Camera3D = _source_viewport.get_camera_3d()
	if cam == null:
		return
	var pos: PackedVector4Array = PackedVector4Array()
	var col: PackedVector3Array = PackedVector3Array()
	var t: float = float(Time.get_ticks_msec()) * 0.001
	var visible_px: Vector2 = Vector2(_source_viewport.size) * _source_uv_scale()
	for i: int in range(_glows.size()):
		var g: Dictionary = _glows[i]
		var wp: Vector3 = g["pos"]
		if cam.is_position_behind(wp):
			continue
		var uv: Vector2 = (cam.unproject_position(wp) - scroll_px) / visible_px
		var flick: float = 0.95 + 0.03 * sin(t * 7.1 + float(i) * 2.0) + 0.02 * sin(t * 13.7 + float(i))
		var c: Color = g["color"]
		pos.append(Vector4(uv.x, uv.y, float(g["radius"]), float(g["energy"]) * flick * lamp_glow_strength))
		col.append(Vector3(c.r, c.g, c.b))
	_mat.set_shader_parameter("u_glow_count", pos.size())
	pos.resize(MAX_GLOWS)
	col.resize(MAX_GLOWS)
	_mat.set_shader_parameter("u_glow_pos", pos)
	_mat.set_shader_parameter("u_glow_color", col)


func _make_pass_viewport(vp_name: String, mat: ShaderMaterial) -> SubViewport:
	var vp: SubViewport = SubViewport.new()
	vp.name = vp_name
	vp.disable_3d = true
	vp.size = Vector2i(240, 135)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var r: ColorRect = ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.material = mat
	vp.add_child(r)
	add_child(vp)
	return vp


func _window_px() -> Vector2i:
	var px: Vector2i = get_window().size if is_inside_tree() else Vector2i(1920, 1080)
	return px if (px.x > 0 and px.y > 0) else Vector2i(1920, 1080)


## Whole number of screen pixels covered by one world pixel (4 on 1080p, 5 on the S26 Ultra's 1440p).
func pixel_scale() -> int:
	match grain_mode:
		GrainMode.PIXEL_270:
			return maxi(1, roundi(float(_window_px().y) / 270.0))
		GrainMode.PIXEL_360:
			return maxi(1, roundi(float(_window_px().y) / 360.0))
	return 1


func _source_uv_scale() -> Vector2:
	if not is_pixel_grid():
		return Vector2.ONE
	return Vector2(_window_px()) / (Vector2(_source_viewport.size) * float(pixel_scale()))


func _sync_viewport_scale() -> void:
	if _source_viewport == null or _mat == null or not is_inside_tree():
		return
	var win: Vector2i = _window_px()
	var target: Vector2i
	if is_pixel_grid():
		target = Vector2i((Vector2(win) / float(pixel_scale())).ceil())
	else:
		target = Vector2i(Vector2(win) * (low_spec_render_scale if low_spec_mode else 1.0))
	if _source_viewport.size != target:
		_source_viewport.size = target

	var aspect: float = float(win.x) / float(win.y)
	var bloom_h: int = 90 if low_spec_mode else 135
	var bloom_size: Vector2i = Vector2i(roundi(float(bloom_h) * aspect), bloom_h)
	for i: int in range(_bloom_vps.size()):
		_bloom_vps[i].size = bloom_size
		_bloom_mats[i].set_shader_parameter("u_texel", Vector2.ONE / Vector2(bloom_size))
	_backdrop_vp.size = Vector2i(roundi(270.0 * aspect), 270)
	_backdrop_mat.set_shader_parameter("u_grid", Vector2(_backdrop_vp.size))

	if _foreground_vp != null:
		var fg_h: int = 180 if low_spec_mode else 270
		var fg_size: Vector2i = Vector2i(roundi(float(fg_h) * aspect), fg_h)
		_foreground_vp.size = fg_size
		_foreground_blur_vp.size = fg_size
		_foreground_mat.set_shader_parameter("u_radius", Vector2(foreground_blur / (1080.0 * aspect), foreground_blur / 1080.0))
		_foreground_mat.set_shader_parameter("u_taps", 16 if low_spec_mode else 40)

	_mat.set_shader_parameter("u_source_size", Vector2(target))
	_mat.set_shader_parameter("u_source_uv_scale", _source_uv_scale())
	_mat.set_shader_parameter("u_aspect", aspect)


func _sync_shader_params() -> void:
	if _mat == null:
		return
	_backdrop_mat.set_shader_parameter("u_horizon", backdrop_horizon)
	_backdrop_mat.set_shader_parameter("u_pan", backdrop_pan)
	_bloom_mats[0].set_shader_parameter("u_threshold", bloom_threshold)
	_bloom_mats[0].set_shader_parameter("u_warm_bias", bloom_warm_bias)
	var params: Dictionary = {
		"u_pixel_grid": is_pixel_grid(),
		"u_post_enabled": post_enabled,
		"u_low_spec": low_spec_mode,
		"u_has_backdrop": backdrop_enabled,
		"u_dof_strength": dof_strength,
		"u_dof_backdrop_blur": dof_backdrop_blur,
		"u_dof_bottom_start": dof_bottom_start,
		"u_dof_bottom_radius": dof_bottom_radius,
		"u_dof_top_end": dof_top_end,
		"u_dof_top_radius": dof_top_radius,
		"u_foreground_opacity": foreground_opacity if _foreground_vp != null else 0.0,
		"u_shaft_strength": shaft_strength,
		"u_shaft_origin": shaft_origin,
		"u_shaft_color": _rgb(shaft_color),
		"u_bloom_strength": bloom_strength,
		"u_vignette_strength": vignette_strength,
		"u_vignette_color": _rgb(vignette_color),
		"u_grade_strength": grade_strength,
		"u_exposure": exposure,
		"u_contrast": contrast,
		"u_saturation": saturation,
		"u_shadow_tint": _rgb(shadow_tint),
		"u_highlight_tint": _rgb(highlight_tint),
		"u_color_levels": color_levels,
	}
	for key: String in params:
		_mat.set_shader_parameter(key, params[key])


func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)
