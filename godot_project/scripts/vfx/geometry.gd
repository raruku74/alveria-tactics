extends RefCounted
## Static effect geometry is uploaded once per cast. Animation lives in uniforms and transforms.

static func material(shader: Shader, priority: int, params: Dictionary = {}) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = priority
	for key: String in params:
		mat.set_shader_parameter(key, params[key])
	return mat


static func mesh(parent: Node3D, shape: Mesh, mat: Material, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.mesh = shape
	instance.layers = 2
	instance.material_override = mat
	instance.position = at
	parent.add_child(instance)
	return instance


static func floor_disc(parent: Node3D, diameter: float, mat: Material, y: float = 0.024) -> MeshInstance3D:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2.ONE * diameter
	return mesh(parent, plane, mat, Vector3.UP * y)


static func card(parent: Node3D, size: Vector2, mat: Material, at: Vector3, facing: Basis) -> MeshInstance3D:
	var face: QuadMesh = QuadMesh.new()
	face.size = size
	var instance: MeshInstance3D = mesh(parent, face, mat, at)
	instance.basis = facing
	return instance


## x along a sweep, y across it. Join multiple strips in one SurfaceTool for a single draw.
static func strip(st: SurfaceTool, spine: PackedVector3Array, radii: PackedVector3Array, tint: Color = Color.WHITE) -> void:
	for i: int in range(1, spine.size()):
		for corner: int in [0, 1, 2, 2, 1, 3]:
			var index: int = i - 1 + (corner >> 1)
			var edge: int = corner & 1
			st.set_color(tint)
			st.set_uv(Vector2(float(index) / (spine.size() - 1), edge))
			st.add_vertex(spine[index] + radii[index] * (2.0 * edge - 1.0))
