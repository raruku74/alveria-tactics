extends MultiMeshInstance3D
## One instanced cylindrical lattice. The shader shapes each instance into a twisting tongue.
## Instance 0 is the white core, 1..4 form the crown, and 5..12 are optional outer flames.
const Fx := preload("res://scripts/vfx/geometry.gd")
const INNER: int = 5
const FULL: int = 13
var _mat: ShaderMaterial


func _init(parent: Node3D, rng: RandomNumberGenerator) -> void:
	_mat = Fx.material(preload("res://scripts/vfx/pyre.gdshader"), 8, {
		"noise_tex": preload("res://assets/terrain/noise_fbm_256.png"),
	})
	var lattice: CylinderMesh = CylinderMesh.new()
	lattice.radial_segments = 12
	lattice.rings = 15
	lattice.height = 1.0
	lattice.top_radius = 1.0
	lattice.bottom_radius = 1.0
	lattice.cap_top = false
	lattice.cap_bottom = false
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = lattice
	multimesh.instance_count = FULL
	material_override = _mat
	layers = 2
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-1.6, -0.1, -1.6), Vector3(3.2, 3.1, 3.2))
	parent.add_child(self)
	_tongue(0, 0.0, 0.0, 0.42, 2.18, 0.06, 0.0)
	for rank: int in 2:
		var count: int = 4 if rank == 0 else 8
		for i: int in count:
			var a: float = TAU * float(i) / count + 0.74 * rank
			var r: float = rng.randf_range(0.27, 0.42) + rank * 0.19
			var height: float = rng.randf_range(1.15, 1.85) - rank * 0.36
			_tongue(1 + 4 * rank + i, r, a, rng.randf_range(0.13, 0.24) - rank * 0.046, height, rng.randf(), rng.randf())


func _tongue(i: int, radius: float, angle: float, width: float, height: float, style: float, lag: float) -> void:
	var basis: Basis = Basis(Vector3.UP, -angle).scaled_local(Vector3(1, height, 1))
	multimesh.set_instance_transform(i, Transform3D(basis, Vector3.ZERO))
	multimesh.set_instance_custom_data(i, Color(style, lag, radius, width))


func sample(age: float, low: bool) -> void:
	visible = age >= 0.0 and age < 0.94
	multimesh.visible_instance_count = INNER if low else FULL
	_mat.set_shader_parameter("age", age)
