extends MultiMeshInstance3D
## Seeded GPU particles. INSTANCE_CUSTOM encodes azimuth, speed, launch time and shape.
## Using the local clock in the vertex stage lets slow motion and hit-stop freeze every mote.
const Fx := preload("res://scripts/vfx/geometry.gd")
const Cue := preload("res://scripts/vfx/vfx_cue.gd")
const SHADER: Shader = preload("res://scripts/vfx/sparks.gdshader")

var _mat: ShaderMaterial
var _full_count: int
var _low_count: int


func _init(parent: Node3D, cue: Cue, rng: RandomNumberGenerator, fire: bool, gather: bool = false, shards: bool = false) -> void:
	_full_count = cue.particles if not gather else 36
	_low_count = cue.low_particles if not gather else 14
	if shards:
		_full_count = 42
		_low_count = 16
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = _full_count
	for i: int in _full_count:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	if shards:
		_mat = Fx.material(preload("res://scripts/vfx/shards.gdshader"), 17, {"fire": fire})
	else:
		_mat = Fx.material(SHADER, 16, {"fire": fire, "gather": gather})
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-5, -2, -5), Vector3(10, 8, 10))
	layers = 2
	parent.add_child(self)


func sample(time: float, low: bool, caster: Vector3 = Vector3.ZERO) -> void:
	visible = time >= 0.0 and time < 1.12
	if visible:
		multimesh.visible_instance_count = _low_count if low else _full_count
		_mat.set_shader_parameter("age", time)
		_mat.set_shader_parameter("caster", caster)
