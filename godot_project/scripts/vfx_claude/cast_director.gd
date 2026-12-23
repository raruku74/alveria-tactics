extends Node3D
## Plays one skill at a time on top of an HD2DPostProcessor scene and puts everything back afterwards.
##   add_child(fx); fx.bind(post, {"environment": env, "key": sun, "frost": [water_mat, rime_mat], ...})
##   fx.play(&"blizzard", caster_feet, target_feet, {"height_at": Callable, "strike_delay": 0.25, ...})
## Battle state, Engine.time_scale and the global random generator are never touched. cancel() is safe at any moment:
## an interrupted skill sends neither a late `impact` nor `finished`.
signal sampled                      ## after every step: read `cast` for poses and offsets
signal impact(id: StringName)       ## exactly once, on the first held frame
signal finished(id: StringName)     ## only after a natural end
signal reset_pose                   ## put sprites, camera and lamps back
const Cast := preload("res://scripts/vfx_claude/cast.gd")
const Title := preload("res://scripts/vfx_claude/title.gd")
const Kit := preload("res://scripts/vfx_claude/kit.gd")
const CASTS: Dictionary = {
	&"blizzard": preload("res://scripts/vfx_claude/blizzard.gd"),
	&"silver_pierce": preload("res://scripts/vfx_claude/silver_pierce.gd"),
}

var speed: float = 1.0
var low_spec: bool = false:
	set(value):
		low_spec = value
		if is_instance_valid(_post) and _post.low_spec_mode != value:
			_post.low_spec_mode = value
		if cast != null:
			cast.low = value
			_render()
var active_id: StringName
var cast: Cast
var age: float
var local_time: float
var holding: float = -1.0           ## seconds into the current hold, -1 while time runs

var _post: HD2DPostProcessor
var _environment: Environment
var _key: DirectionalLight3D
var _frost: Array[ShaderMaterial] = []
var _camera: Camera3D
var _ready_casts: Dictionary[StringName, Cast] = {}
var _keys: Dictionary[StringName, String] = {}
var _lamp: OmniLight3D = OmniLight3D.new()
var _edge: OmniLight3D = OmniLight3D.new()
var _layer: CanvasLayer = CanvasLayer.new()
var _lens: ColorRect = ColorRect.new()
var _glass: ShaderMaterial
var _title: Title = Title.new()
var _struck: bool
var _ambient: float
var _key_power: float
var _scroll: Vector2
var _applied: Vector2


func bind(post: HD2DPostProcessor, scene: Dictionary = {}) -> void:
	cancel()
	_post = post
	_environment = scene.get("environment")
	_key = scene.get("key")
	_frost.assign(scene.get("frost", []))
	for mat: ShaderMaterial in _frost:
		mat.set_shader_parameter("frost_amount", 0.0)
	if _lamp.get_parent() == null:
		_lamp.light_cull_mask = 1       # stone and props
		_edge.light_cull_mask = 2       # pixel units: need far less
		for lamp: OmniLight3D in [_lamp, _edge]:
			lamp.omni_attenuation = 1.15
			lamp.hide()
			add_child(lamp)
		_layer.layer = post.layer + 1
		_layer.hide()
		post.add_child(_layer)
		_glass = Kit.material(preload("res://scripts/vfx_claude/lens.gdshader"))
		_lens.material = _glass
		_lens.set_anchors_preset(Control.PRESET_FULL_RECT)
		_lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(_lens)
		_layer.add_child(_title)
	low_spec = post.low_spec_mode


## Builds meshes and glyphs ahead of time (loading screen). play() does it on demand otherwise.
func prepare(id: StringName, caster: Vector3, target: Vector3, options: Dictionary = {}) -> void:
	if CASTS.has(id) and id != active_id and get_viewport().get_camera_3d() != null:
		_take(id, caster, target, options)


func _take(id: StringName, caster: Vector3, target: Vector3, options: Dictionary) -> Cast:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var stamp: String = "%s %s %s %s" % [caster, target, camera.global_basis, options]
	if _ready_casts.has(id):
		if _keys[id] == stamp:
			return _ready_casts[id]
		_ready_casts[id].queue_free()
	var made: Cast = CASTS[id].new()
	made.from = caster
	made.to = target
	made.dir = (target - caster).slide(Vector3.UP).normalized()
	made.reach = (target - caster).slide(Vector3.UP).length()
	made.view = camera.global_basis
	made.height_at = options.get("height_at", Callable())
	made.strike_delay = maxf(0.0, options.get("strike_delay", 0.25))
	made.rng.seed = options.get("seed", 1207)
	made.set_meta("options", options)
	made.hide()
	add_child(made)
	made.global_transform = Transform3D.IDENTITY
	made.configure()
	made.build()
	_title.prepare(made.title, made.caption)
	_ready_casts[id] = made
	_keys[id] = stamp
	return made


func play(id: StringName, caster: Vector3, target: Vector3, options: Dictionary = {}) -> bool:
	if _post == null or not is_inside_tree() or not CASTS.has(id):
		return false
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not caster.is_finite() or not target.is_finite() or (target - caster).slide(Vector3.UP).length() < 0.2:
		return false
	cancel()
	_camera = camera
	active_id = id
	age = 0.0
	holding = -1.0
	_struck = false
	if _environment:
		_ambient = _environment.ambient_light_energy
	if is_instance_valid(_key):
		_key_power = _key.light_energy
	_scroll = _post.scroll_px
	_applied = _scroll
	cast = _take(id, caster, target, options)
	cast.low = low_spec
	cast.show()
	_title.begin(cast.title, cast.caption, cast.tone, id == &"silver_pierce")
	_layer.show()
	_render()
	return true


func duration() -> float:
	if cast == null:
		return 0.0
	var total: float = cast.contact + cast.tail
	for hold: Vector2 in cast.holds:
		total += hold.y
	return total


func cancel() -> void:
	if cast == null:
		return
	cast.hide()
	cast = null
	active_id = &""
	holding = -1.0
	if _environment:
		_environment.ambient_light_energy = _ambient
	if is_instance_valid(_key):
		_key.light_energy = _key_power
	if is_instance_valid(_post) and _post.scroll_px == _applied:
		_post.scroll_px = _scroll
	for mat: ShaderMaterial in _frost:
		mat.set_shader_parameter("frost_amount", 0.0)
	_lamp.hide()
	_edge.hide()
	if is_instance_valid(_layer):
		_layer.hide()
	reset_pose.emit()


func _exit_tree() -> void:
	cancel()
	if is_instance_valid(_layer):
		_layer.queue_free()


func _process(delta: float) -> void:
	advance(delta)


## One step of the private clock. Contact is never stepped over, however long the frame was.
func advance(delta: float) -> void:
	if cast == null or speed <= 0.0 or delta <= 0.0:
		return
	age += delta * speed
	if not _struck and age + 0.000001 >= cast.contact:
		age = clampf(age, cast.contact, cast.contact + cast.holds[0].y)
		_struck = true
		var playing: Cast = cast
		_render()
		if cast == playing:
			impact.emit(active_id)
		return
	if age >= duration():
		var done: StringName = active_id
		cancel()
		finished.emit(done)
		return
	_render()


## Wall clock -> picture clock: subtract every hold that has passed.
func _picture_time() -> float:
	var t: float = age
	holding = -1.0
	for hold: Vector2 in cast.holds:
		var at: float = cast.contact + hold.x
		if t < at - 0.000001:
			return t
		if t < at + hold.y:
			holding = maxf(0.0, t - at)
			return at
		t -= hold.y
	return t


func _uv(p: Vector3) -> Vector2:
	return _post.world_viewport_to_screen(_camera.unproject_position(p)) / _post.get_viewport().get_visible_rect().size


func _render() -> void:
	local_time = _picture_time()
	var h: float = local_time - cast.contact
	cast.sample(local_time, h)
	if _environment:
		_environment.ambient_light_energy = _ambient * (1.0 - 0.72 * cast.dim)
	if is_instance_valid(_key):
		_key.light_energy = _key_power * (1.0 - 0.60 * cast.dim)
	_lamp.visible = cast.light_power > 0.004
	_lamp.position = cast.light_at
	_lamp.light_color = cast.light
	_lamp.omni_range = cast.light_range
	_lamp.light_energy = cast.light_power
	_edge.visible = _lamp.visible and not low_spec
	_edge.position = cast.light_at + cast.view.z * 0.5
	_edge.light_color = cast.light
	_edge.omni_range = cast.light_range * 0.8
	_edge.light_energy = cast.light_power * 0.16
	for mat: ShaderMaterial in _frost:
		for key: String in cast.frost:
			mat.set_shader_parameter(key, cast.frost[key])
		mat.set_shader_parameter("spell_pos", [Vector4(cast.light_at.x, cast.light_at.y, cast.light_at.z, 1), cast.glow_from])
		mat.set_shader_parameter("spell_col", [
			Vector4(cast.light.r, cast.light.g, cast.light.b, clampf(cast.light_power * 0.30, 0.0, 1.0)),
			Vector4(cast.tone.r, cast.tone.g, cast.tone.b, cast.glow_from.w)])
	# The host's camera may publish its own remainder: `sampled` handlers write scroll_px, so add the shake last.
	if _post.scroll_px != _applied:
		_scroll = _post.scroll_px
	sampled.emit()
	if cast == null:
		return
	if _post.scroll_px != _applied:
		_scroll = _post.scroll_px
	_applied = _scroll + cast.shake
	_post.scroll_px = _applied

	var active: bool = cast.dim > 0.002 or cast.mono > 0.0 or cast.shock_age >= 0.0
	_lens.visible = active
	if active:
		var target_uv: Vector2 = _uv(cast.to + cast.target_offset + Vector3.UP * 0.5)
		_glass.set_shader_parameter("plain", low_spec and cast.mono <= 0.0)
		_glass.set_shader_parameter("aspect", _lens.size.x / maxf(_lens.size.y, 1.0))
		_glass.set_shader_parameter("at_caster", _uv(cast.from + cast.caster_offset + Vector3.UP * 0.5))
		_glass.set_shader_parameter("at_target", target_uv)
		_glass.set_shader_parameter("shock_at", target_uv)
		_glass.set_shader_parameter("dark", cast.dim)
		_glass.set_shader_parameter("mono", cast.mono)
		_glass.set_shader_parameter("shock_age", cast.shock_age)
		_glass.set_shader_parameter("shock_power", cast.shock_power)
	_title.position = Vector2(74, 74)
	_title.animate(local_time, h)
