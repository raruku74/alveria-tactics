extends MultiMeshInstance3D
## One seeded draw per burst. INSTANCE_CUSTOM never advances on the global clock.
const Cue := preload("res://scripts/vfx/vfx_cue.gd")
const Fx := preload("res://scripts/vfx/geometry.gd")
var _mat: ShaderMaterial
var _cue: Cue
var _life: float
## Keep the launch parameters available on servers without a rendering backend.
var seeds: PackedColorArray


func _init(parent: Node3D, cue: Cue, rng: RandomNumberGenerator, at: Vector3, axis: Vector3,
		force: float, life: float) -> void:
	_cue = cue
	_life = life
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = cue.particles
	seeds.resize(cue.particles)
	for i: int in cue.particles:
		seeds[i] = Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, seeds[i])
	_mat = Fx.material(preload("res://scripts/vfx/filings.gdshader"), 15, {
		"direction": axis, "hue": cue.accent, "life": life, "force": force,
	})
	material_override = _mat
	position = at
	layers = 2
	custom_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(self)


func sample(hit: float, low: bool) -> void:
	visible = hit >= 0.0 and hit < _life
	if visible:
		multimesh.visible_instance_count = _cue.low_particles if low else _cue.particles
		_mat.set_shader_parameter("age", hit)
