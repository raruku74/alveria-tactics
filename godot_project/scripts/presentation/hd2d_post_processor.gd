class_name HD2DPostProcessor
extends CanvasLayer

## Reusable renderer-independent HD-2D screen-space post-processing layer.
## Exposes all Tilt-Shift DoF, Warm Bloom, Vignette, Color Grading, and Low-Spec controls
## in the Godot Inspector for identical output on PC (gl_compatibility) and Android Mobile.

const POST_SHADER_PATH: String = "res://shaders/hd2d_post_process.gdshader"

@export_group("Master")
@export var post_enabled: bool = true:
	set(v):
		post_enabled = v
		_sync_shader_params()

@export_group("Low-Spec / Mobile")
@export var low_spec_mode: bool = false:
	set(v):
		low_spec_mode = v
		_sync_shader_params()
		_sync_viewport_scale()
@export_range(0.5, 1.0, 0.05) var low_spec_render_scale: float = 0.75:
	set(v):
		low_spec_render_scale = v
		_sync_viewport_scale()

@export_group("Tilt-Shift DoF")
@export_range(0.0, 1.0, 0.01) var dof_strength: float = 0.85:
	set(v):
		dof_strength = v
		_sync_shader_params()
@export_range(0.2, 0.8, 0.01) var dof_focus_center: float = 0.56:
	set(v):
		dof_focus_center = v
		_sync_shader_params()
@export_range(0.05, 0.45, 0.01) var dof_focus_half_width: float = 0.22:
	set(v):
		dof_focus_half_width = v
		_sync_shader_params()
@export_range(0.05, 0.40, 0.01) var dof_transition: float = 0.22:
	set(v):
		dof_transition = v
		_sync_shader_params()
@export_range(0.5, 10.0, 0.1) var dof_blur_radius: float = 5.4:
	set(v):
		dof_blur_radius = v
		_sync_shader_params()

@export_group("Warm Bloom")
@export_range(0.0, 1.5, 0.01) var bloom_strength: float = 0.62:
	set(v):
		bloom_strength = v
		_sync_shader_params()
@export_range(0.4, 1.0, 0.01) var bloom_threshold: float = 0.86:
	set(v):
		bloom_threshold = v
		_sync_shader_params()
@export_range(0.05, 0.4, 0.01) var bloom_soft_knee: float = 0.14:
	set(v):
		bloom_soft_knee = v
		_sync_shader_params()
@export_range(0.0, 1.0, 0.01) var bloom_warm_bias: float = 0.65:
	set(v):
		bloom_warm_bias = v
		_sync_shader_params()
@export_range(0.5, 4.0, 0.05) var bloom_radius: float = 1.65:
	set(v):
		bloom_radius = v
		_sync_shader_params()

@export_group("Vignette")
@export_range(0.0, 1.0, 0.01) var vignette_strength: float = 0.42:
	set(v):
		vignette_strength = v
		_sync_shader_params()
@export_range(0.1, 0.9, 0.01) var vignette_inner: float = 0.40:
	set(v):
		vignette_inner = v
		_sync_shader_params()
@export_range(0.3, 1.4, 0.01) var vignette_outer: float = 0.92:
	set(v):
		vignette_outer = v
		_sync_shader_params()
@export var vignette_color: Color = Color(0.025, 0.035, 0.075, 1.0):
	set(v):
		vignette_color = v
		_sync_shader_params()

@export_group("Color Grading")
@export_range(0.0, 1.0, 0.01) var grade_strength: float = 0.75:
	set(v):
		grade_strength = v
		_sync_shader_params()
@export_range(0.5, 1.6, 0.01) var exposure: float = 0.99:
	set(v):
		exposure = v
		_sync_shader_params()
@export_range(0.7, 1.4, 0.01) var contrast: float = 1.07:
	set(v):
		contrast = v
		_sync_shader_params()
@export_range(0.5, 1.5, 0.01) var saturation: float = 1.04:
	set(v):
		saturation = v
		_sync_shader_params()
@export var shadow_tint: Color = Color(0.94, 0.96, 1.03, 1.0):
	set(v):
		shadow_tint = v
		_sync_shader_params()
@export var highlight_tint: Color = Color(1.04, 0.99, 0.91, 1.0):
	set(v):
		highlight_tint = v
		_sync_shader_params()

var _rect: ColorRect
var _mat: ShaderMaterial
var _source_viewport: SubViewport


func _ready() -> void:
	layer = 10
	_rect = ColorRect.new()
	_rect.name = "PostProcessRect"
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load(POST_SHADER_PATH) as Shader
	_rect.material = _mat
	add_child(_rect)
	_sync_shader_params()
	get_viewport().size_changed.connect(_sync_viewport_scale)


func bind_source_viewport(vp: SubViewport) -> void:
	_source_viewport = vp
	if _mat != null and _source_viewport != null:
		_mat.set_shader_parameter("source_tex", _source_viewport.get_texture())
	_sync_viewport_scale()
	_sync_shader_params()


func _sync_viewport_scale() -> void:
	if _source_viewport == null or not is_inside_tree():
		return
	var root_sz: Vector2i = get_viewport().get_visible_rect().size
	if root_sz.x <= 0 or root_sz.y <= 0:
		root_sz = Vector2i(1920, 1080)
	var scale_factor: float = low_spec_render_scale if (post_enabled and low_spec_mode) else 1.0
	var target_sz: Vector2i = Vector2i(
		maxi(320, int(round(float(root_sz.x) * scale_factor))),
		maxi(180, int(round(float(root_sz.y) * scale_factor)))
	)
	if _source_viewport.size != target_sz:
		_source_viewport.size = target_sz
	if _mat != null:
		# Normalize texel size against 1080p reference height so blur stays visually identical across scales/devices
		var ref_scale: float = float(target_sz.y) / 1080.0
		_mat.set_shader_parameter(
			"u_texel_size",
			Vector2(ref_scale / float(target_sz.x), ref_scale / float(target_sz.y))
		)


func _sync_shader_params() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("u_post_enabled", post_enabled)
	_mat.set_shader_parameter("u_low_spec", low_spec_mode)
	_mat.set_shader_parameter("u_dof_strength", dof_strength)
	_mat.set_shader_parameter("u_dof_focus_center", dof_focus_center)
	_mat.set_shader_parameter("u_dof_focus_half_width", dof_focus_half_width)
	_mat.set_shader_parameter("u_dof_transition", dof_transition)
	_mat.set_shader_parameter("u_dof_blur_radius", dof_blur_radius)
	_mat.set_shader_parameter("u_bloom_strength", bloom_strength)
	_mat.set_shader_parameter("u_bloom_threshold", bloom_threshold)
	_mat.set_shader_parameter("u_bloom_soft_knee", bloom_soft_knee)
	_mat.set_shader_parameter("u_bloom_warm_bias", bloom_warm_bias)
	_mat.set_shader_parameter("u_bloom_radius", bloom_radius)
	_mat.set_shader_parameter("u_vignette_strength", vignette_strength)
	_mat.set_shader_parameter("u_vignette_inner", vignette_inner)
	_mat.set_shader_parameter("u_vignette_outer", vignette_outer)
	_mat.set_shader_parameter("u_vignette_color", Vector3(vignette_color.r, vignette_color.g, vignette_color.b))
	_mat.set_shader_parameter("u_grade_strength", grade_strength)
	_mat.set_shader_parameter("u_exposure", exposure)
	_mat.set_shader_parameter("u_contrast", contrast)
	_mat.set_shader_parameter("u_saturation", saturation)
	_mat.set_shader_parameter("u_shadow_tint", Vector3(shadow_tint.r, shadow_tint.g, shadow_tint.b))
	_mat.set_shader_parameter("u_highlight_tint", Vector3(highlight_tint.r, highlight_tint.g, highlight_tint.b))
