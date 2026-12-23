extends RefCounted
## Shared, reversible lighting and screen treatment. The overlay lives ABOVE the HD composite
## and BELOW the lab controls. Only the short refraction pass reads the screen texture.
const Fx := preload("res://scripts/vfx/geometry.gd")
const Banner := preload("res://scripts/vfx/skill_banner.gd")
const Cue := preload("res://scripts/vfx/vfx_cue.gd")
const Sequence := preload("res://scripts/vfx/sequence.gd")
var lamp: OmniLight3D = OmniLight3D.new()
var _rim: OmniLight3D = OmniLight3D.new()
var _overlay: CanvasLayer = CanvasLayer.new()
var _banner: Banner = Banner.new()
var _veil: ColorRect
var _lens: ColorRect
var _camera: Camera3D
var _post: HD2DPostProcessor
var _environment: Environment
var _key: DirectionalLight3D
var _ambient: float
var _key_power: float
var _caster: Vector3
var _target: Vector3
var _base_pan: Vector2
var _applied_pan: Vector2


func _init(world: Node3D, post: HD2DPostProcessor, environment: Environment, key: DirectionalLight3D) -> void:
	_post = post
	_environment = environment
	_key = key
	lamp.name = "VfxBounce"
	# The ground and upright pixel cards need different exposure at contact.
	lamp.light_cull_mask = 1
	lamp.omni_attenuation = 1.10
	lamp.hide()
	world.add_child(lamp)
	_rim.name = "VfxUnitRim"
	_rim.light_cull_mask = 2
	_rim.omni_range = 2.3
	_rim.omni_attenuation = 1.10
	_rim.hide()
	world.add_child(_rim)
	_overlay.name = "VfxOverlay"
	_overlay.layer = post.layer + 1
	post.add_child(_overlay)
	_veil = _pass(preload("res://scripts/vfx/veil.gdshader"))
	_lens = _pass(preload("res://scripts/vfx/shock.gdshader"))
	_overlay.add_child(_banner)
	_overlay.hide()


func _pass(shader: Shader) -> ColorRect:
	var rect: ColorRect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = Fx.material(shader, 0)
	_overlay.add_child(rect)
	return rect


func prepare(cue: Cue) -> void:
	_banner.prepare(cue)


func start(cue: Cue, camera: Camera3D, caster: Vector3, target: Vector3) -> void:
	_caster = caster
	_target = target
	_camera = camera
	_base_pan = _post.scroll_px
	_applied_pan = _base_pan
	if _environment:
		_ambient = _environment.ambient_light_energy
	if is_instance_valid(_key):
		_key_power = _key.light_energy
	lamp.omni_range = cue.light_radius
	lamp.light_color = cue.light_color
	_rim.light_color = cue.accent
	_banner.setup(cue)
	_overlay.show()


func _uv(pos: Vector3) -> Vector2:
	return _post.world_viewport_to_screen(_camera.unproject_position(pos)) / _post.get_viewport().get_visible_rect().size


func sample(seq: Sequence, time: float, hit: float) -> void:
	var cue: Cue = seq.cue
	var dim: float = cue.dim * smoothstep(0.0, minf(seq.contact, 0.19), time) * (1.0 - smoothstep(0.05, cue.tail * 0.83, hit))
	if _environment:
		_environment.ambient_light_energy = _ambient * (1.0 - dim)
	if is_instance_valid(_key):
		_key.light_energy = _key_power * (1.0 - dim * 0.84)
	lamp.visible = seq.light_envelope > 0.003
	lamp.light_energy = seq.light_envelope * cue.light_power
	lamp.global_position = _target + seq.light_position
	_rim.visible = lamp.visible and not seq.low
	_rim.global_position = lamp.global_position + seq.right * 0.45
	_rim.light_energy = lamp.light_energy * 0.18

	var shake: float = Sequence.impulse(hit, 12.5)
	for echo: float in cue.echoes:
		shake += 0.52 * Sequence.impulse(hit - echo, 19.0)
	var kick: Vector2 = Vector2(cos(hit * 114.0 + 0.85), cos(hit * 93.0)) * shake * cue.shake_px
	# A host camera can publish its own snap remainder each frame. Never subtract last
	# frame's kick from a new camera value, particularly on cancel / rewind.
	if _post.scroll_px != _applied_pan:
		_base_pan = _post.scroll_px
	_applied_pan = _base_pan + kick
	_post.scroll_px = _applied_pan
	var uv: Vector2 = _uv(_target + Vector3.UP * 0.41)
	var veil: ShaderMaterial = _veil.material as ShaderMaterial
	veil.set_shader_parameter("caster", _uv(_caster + seq.caster_offset + Vector3.UP * 0.40))
	veil.set_shader_parameter("target", uv)
	veil.set_shader_parameter("darkness", dim)
	_lens.visible = cue.shockwave and not seq.low and hit >= 0.0 and hit < 0.32
	if _lens.visible:
		var lens: ShaderMaterial = _lens.material as ShaderMaterial
		lens.set_shader_parameter("origin", uv)
		lens.set_shader_parameter("age", hit)
	_banner.animate(time, hit)


func clear() -> void:
	if _environment:
		_environment.ambient_light_energy = _ambient
	if is_instance_valid(_key):
		_key.light_energy = _key_power
	if is_instance_valid(_post) and _post.scroll_px == _applied_pan:
		_post.scroll_px = _base_pan
	if is_instance_valid(_overlay):
		_overlay.hide()
	lamp.hide()
	_rim.hide()
	lamp.light_energy = 0.0


func dispose() -> void:
	if is_instance_valid(_overlay):
		_overlay.queue_free()
	if is_instance_valid(lamp):
		lamp.queue_free()
	if is_instance_valid(_rim):
		_rim.queue_free()
