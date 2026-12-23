extends RefCounted
## Geometry and particle helpers. Everything is uploaded once in build(); animation is uniforms only.
const NOISE: Texture2D = preload("res://assets/terrain/noise_fbm_256.png")


static func material(shader: Shader, priority: int = 0, params: Dictionary = {}) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = priority
	for key: String in params:
		mat.set_shader_parameter(key, params[key])
	return mat


static func mesh(parent: Node3D, shape: Mesh, mat: Material, at: Transform3D = Transform3D.IDENTITY) -> MeshInstance3D:
	var out: MeshInstance3D = MeshInstance3D.new()
	out.mesh = shape
	out.material_override = mat
	out.transform = at
	out.layers = 2
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(out)
	return out


static func card(parent: Node3D, size: Vector2, mat: Material, at: Transform3D) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	return mesh(parent, quad, mat, at)


## Particle cloud whose instance matrix is a parameter block instead of a transform:
##   column 0 = velocity (m/s), column 1 = (size m, delay s, life s), column 2 = (seed, drag 1/s, gravity m/s2),
##   origin = birth place. The shaders rebuild the vertex from these, see flecks.gdshaderinc.
static func fleck(velocity: Vector3, size: float, delay: float, life: float, seed_value: float, drag: float, gravity: float, at: Vector3) -> Transform3D:
	return Transform3D(Basis(velocity, Vector3(size, delay, life), Vector3(seed_value, drag, gravity)), at)


static func swarm(parent: Node3D, shape: Mesh, mat: Material, items: Array[Transform3D]) -> MultiMeshInstance3D:
	var cloud: MultiMesh = MultiMesh.new()
	cloud.transform_format = MultiMesh.TRANSFORM_3D
	cloud.mesh = shape
	cloud.instance_count = items.size()
	for i: int in items.size():
		cloud.set_instance_transform(i, items[i])
	cloud.custom_aabb = AABB(Vector3(-20, -4, -20), Vector3(40, 24, 40))
	var out: MultiMeshInstance3D = MultiMeshInstance3D.new()
	out.multimesh = cloud
	out.material_override = mat
	out.layers = 2
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(out)
	return out


## Mesh that is placed entirely by its shader: never culled.
static func swarm_free(parent: Node3D, shape: Mesh, mat: Material) -> MeshInstance3D:
	var out: MeshInstance3D = mesh(parent, shape, mat)
	out.custom_aabb = AABB(Vector3(-20, -4, -20), Vector3(40, 24, 40))
	return out


## Low-Spec shows a prefix of the instances, so both qualities share one buffer.
static func portion(cloud: MultiMeshInstance3D, share: float) -> void:
	cloud.multimesh.visible_instance_count = -1 if share >= 1.0 else ceili(cloud.multimesh.instance_count * share)


static func quad() -> QuadMesh:
	return QuadMesh.new()


## A quartz-like needle: six uneven sides, a bevelled off-centre tip. Unit height, unit width, foot at the origin.
## UV.x runs across a facet, UV.y from foot to tip; COLOR.r is a random number per facet.
static func crystal(rng: RandomNumberGenerator) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES: int = 6
	var low: PackedVector3Array = []
	var high: PackedVector3Array = []
	for i: int in SIDES:
		var a: float = TAU * (i + rng.randf_range(-0.16, 0.16)) / SIDES
		var r: float = rng.randf_range(0.42, 0.54)
		low.append(Vector3(cos(a) * r, -0.06, sin(a) * r))
		high.append(Vector3(cos(a) * r * 0.80, rng.randf_range(0.58, 0.80), sin(a) * r * 0.80))
	var tip: Vector3 = Vector3(rng.randf_range(-0.10, 0.10), 1.0, rng.randf_range(-0.10, 0.10))
	for i: int in SIDES:
		var j: int = (i + 1) % SIDES
		var tone: float = rng.randf()
		_face(st, [low[i], high[i], high[j], low[i], high[j], low[j]], [0.0, 0.0, 1.0, 0.0, 1.0, 1.0], tone)
		_face(st, [high[i], tip, high[j]], [0.0, 0.5, 1.0], rng.randf())
	return st.commit()


## Splinter for the shatter: a stretched, irregular octahedron.
static func splinter(rng: RandomNumberGenerator) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring: PackedVector3Array = []
	for i: int in 4:
		var a: float = TAU * i / 4.0
		ring.append(Vector3(cos(a) * rng.randf_range(0.25, 0.5), rng.randf_range(-0.2, 0.2), sin(a) * rng.randf_range(0.12, 0.3)))
	for i: int in 4:
		var j: int = (i + 1) % 4
		_face(st, [ring[i], Vector3(0.08, 0.95, 0), ring[j]], [0.0, 0.5, 1.0], rng.randf())
		_face(st, [ring[j], Vector3(-0.05, -0.75, 0), ring[i]], [0.0, 0.5, 1.0], rng.randf())
	return st.commit()


static func _face(st: SurfaceTool, points: Array, across: Array, tone: float) -> void:
	var normal: Vector3 = (points[2] - points[0]).cross(points[1] - points[0]).normalized()
	for i: int in points.size():
		st.set_normal(normal)
		st.set_color(Color(tone, 0, 0))
		st.set_uv(Vector2(across[i], clampf(points[i].y, 0.0, 1.0)))
		st.add_vertex(points[i])


## Ribbon along +X from 0 to 1, y = -0.5..0.5. Curves are applied in the shader.
static func ribbon(segments: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in segments + 1:
		var x: float = float(i) / segments
		for y: float in [-0.5, 0.5]:
			st.set_uv(Vector2(x, y + 0.5))
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3(x, y, 0))
	return st.commit()


## Flat ring in the XY plane, radius 1. UV.y runs across the band.
static func ring(segments: int = 48) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in segments + 1:
		var a: float = TAU * i / segments
		for y: float in [0.0, 1.0]:
			st.set_uv(Vector2(float(i) / segments, y))
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3(cos(a), sin(a), 0))
	return st.commit()


# --- timing ------------------------------------------------------------------------------------------

static func ramp(t: float, a: float, b: float) -> float:
	return clampf((t - a) / maxf(b - a, 0.0001), 0.0, 1.0)


static func out_cubic(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


static func in_cubic(x: float) -> float:
	return pow(clampf(x, 0.0, 1.0), 3.0)


## Full power on the first frame, then falling away.
static func hit(age: float, rate: float) -> float:
	return exp(-age * rate) if age >= 0.0 else 0.0
