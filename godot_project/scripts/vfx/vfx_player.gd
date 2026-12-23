class_name VfxPlayer
extends Node3D

## Put one player under the active 3D world, then bind its HD2DPostProcessor.
## play() takes global foot positions. No battle state, global time scale or global RNG is touched.
## Call cancel() before rewinding. An interrupted effect never signals a late impact or finish.
signal sampled
signal impact(vfx_id: StringName)
signal finished(vfx_id: StringName)
signal reset_pose

const Cue := preload("res://scripts/vfx/vfx_cue.gd")
const Sequence := preload("res://scripts/vfx/sequence.gd")
const Feedback := preload("res://scripts/vfx/feedback.gd")
const Mount := preload("res://scripts/vfx/mount_profile.gd")
const IDLE_LIMIT: int = 2
const CATALOG := preload("res://scripts/vfx/catalog.tres")

var speed: float = 1.0
var low_spec: bool = false:
	set(value):
		low_spec = value
		if is_instance_valid(_post) and _post.low_spec_mode != value:
			_post.low_spec_mode = value
		if sequence != null:
			sequence.low = value
			_render()

var active_id: StringName
var cue: Cue
var sequence: Sequence
var age: float
var contact: float
var local_time: float
var target_offset: Vector3
var target_flash: float

var _feedback: Feedback
var _post: HD2DPostProcessor
var _struck: bool = false
# Bound the idle pool even when a large catalog is used on an actual map.
var _idle: Dictionary[StringName, Sequence] = {}


func bind(post: HD2DPostProcessor, environment: Environment = null, key_light: DirectionalLight3D = null) -> void:
	cancel()
	if _feedback != null:
		_feedback.dispose()
	_post = post
	low_spec = post.low_spec_mode
	_feedback = Feedback.new(self, post, environment, key_light)


func play(vfx_id: StringName, caster_pos: Vector3, target_pos: Vector3, options: Dictionary = {}) -> bool:
	if not is_inside_tree() or _feedback == null or not is_instance_valid(_post):
		return false
	var definition: Cue = CATALOG.effects.get(vfx_id)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if definition == null or definition.choreography == null or camera == null or not caster_pos.is_finite() or not target_pos.is_finite():
		return false
	var delay: float = float(options.get("strike_delay", definition.strike_delay)) if definition.sync_attack else 0.0
	if not is_finite(delay) or delay < 0.0:
		return false
	var mount: StringName = &"infantry"
	if definition.mounted:
		var requested: Variant = options.get("mount_type", mount)
		if not (requested is String or requested is StringName) or not StringName(requested) in Mount.TYPES:
			return false
		mount = StringName(requested)
	cancel()
	active_id = vfx_id
	cue = definition
	age = 0.0
	_struck = false
	contact = cue.windup + delay
	sequence = _take(vfx_id, caster_pos - target_pos, camera.global_basis, contact, int(options.get("seed", cue.seed_value)), mount)
	sequence.global_transform = Transform3D(Basis.IDENTITY, target_pos)
	sequence.low = low_spec
	sequence.show()
	_feedback.start(cue, camera, caster_pos, target_pos, options.get("shield_break", false) == true)
	_render()
	return true


## Optional loading-screen preparation. No camera, pose or lighting changes.
func prepare(vfx_id: StringName, caster_pos: Vector3, target_pos: Vector3) -> void:
	if not is_inside_tree() or _feedback == null:
		return
	var definition: Cue = CATALOG.effects.get(vfx_id)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if definition == null or definition.choreography == null or camera == null or vfx_id == active_id:
		return
	_feedback.prepare(definition)
	var cast: Sequence = _take(vfx_id, caster_pos - target_pos, camera.global_basis,
		definition.windup + definition.strike_delay, definition.seed_value)
	_park(vfx_id, cast)


func _take(id: StringName, origin: Vector3, view: Basis, timing: float, seed_value: int, mount: StringName = &"infantry") -> Sequence:
	var cast: Sequence = _idle.get(id)
	if cast != null:
		_idle.erase(id)
		if cast.rng.seed == seed_value and cast.origin.is_equal_approx(origin) and cast.plane.is_equal_approx(view) \
				and cast.mount_type == mount and cast.contact == timing:
			return cast
		cast.queue_free()
	var definition: Cue = CATALOG.effects[id]
	cast = definition.choreography.new()
	cast.hide()
	add_child(cast)
	cast.mount_type = mount
	cast.configure(definition, origin, view, timing, seed_value)
	cast.build()
	return cast


func _park(id: StringName, cast: Sequence) -> void:
	cast.hide()
	cast.retire()
	if _idle.size() >= IDLE_LIMIT:
		var oldest: StringName = _idle.keys()[0]
		_idle[oldest].queue_free()
		_idle.erase(oldest)
	_idle[id] = cast


func cancel() -> void:
	if sequence == null:
		return
	_park(active_id, sequence)
	sequence = null
	cue = null
	active_id = &""
	target_flash = 0.0
	target_offset = Vector3.ZERO
	_feedback.clear()
	reset_pose.emit()


func _exit_tree() -> void:
	cancel()
	if _feedback != null:
		_feedback.dispose()
		_feedback = null


func _process(delta: float) -> void:
	advance(delta)


## Frame stepping for both live input and reproducible captures. Hold the local clock, including
## trails and sprite poses, for exactly the configured interval. Even a long frame sees contact.
func advance(delta: float) -> void:
	if sequence == null or speed <= 0.0 or delta <= 0.0:
		return
	age += delta * speed
	if not _struck and age + 0.000001 >= contact:
		age = clampf(age, contact, contact + cue.stop)
		_struck = true
		var cast: Sequence = sequence
		_render()
		if sequence == cast and _struck:
			impact.emit(active_id)
		return
	if age >= duration():
		var completed: StringName = active_id
		cancel()
		finished.emit(completed)
		return
	_render()


func duration() -> float:
	return contact + cue.stop + cue.tail if cue != null else 0.0


func _render() -> void:
	local_time = minf(age, contact) + maxf(0.0, age - contact - cue.stop)
	var hit: float = local_time - contact
	sequence.sample(local_time, hit)
	var recoil: float = 0.0
	target_flash = 0.0
	if hit >= 0.0:
		target_flash = cue.flash * Sequence.impulse(hit, 26.0)
		recoil = 0.25 + 0.75 * (1.0 - exp(-hit * 30.0))
		recoil *= 1.0 - smoothstep(0.10, minf(0.44, cue.tail * 0.97), hit)
		for echo: float in cue.echoes:
			var jolt: float = Sequence.impulse(hit - echo, 30.0)
			target_flash += jolt * cue.flash * 0.61
			recoil += 0.24 * jolt
	var away: Vector3 = -sequence.origin.slide(Vector3.UP).normalized()
	target_offset = (away + Vector3.UP * 0.20) * recoil * cue.recoil * sequence.recoil_scale
	_feedback.sample(sequence, local_time, hit)
	sampled.emit()
