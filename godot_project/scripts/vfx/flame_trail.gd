extends Node3D
## A real length-limited Trail3D carries the incandescent cutting edge. A wider analytic strip
## trails it with ragged fire, so a dropped frame cannot tear a hole in the blade silhouette.
const Fx := preload("res://scripts/vfx/geometry.gd")
const SHADER: Shader = preload("res://scripts/vfx/blade.gdshader")
const PLUME: Texture2D = preload("res://assets/terrain/noise_fbm_256.png")
var _edge: Trail3D = Trail3D.new()
var _edge_mat: ShaderMaterial
var _wake: ShaderMaterial
var _side: Vector3
var _plane: Basis
var _pivot: Vector3
var _brand: MeshInstance3D
var _brand_mat: ShaderMaterial


func _init(parent: Node3D, pivot: Vector3, side: Vector3, camera: Basis) -> void:
	parent.add_child(self)
	_pivot = pivot
	_side = side
	_plane = camera
	_edge_mat = Fx.material(SHADER, 14, {"trail": true, "plume": PLUME})
	_edge.material_mode = LineBase3D.MATERIAL_MODE_CUSTOM
	_edge.material = _edge_mat
	_edge.mesh_alignment = LineBase3D.MESH_ALIGNMENT_LOCAL
	_edge.tiling_mode = LineBase3D.TILING_MODE_STRETCH
	_edge.limit_mode = Trail3D.LIMIT_MODE_MAX_LENGTH
	_edge.max_length = 3.35
	_edge.width = 0.185
	var width: Curve = Curve.new()
	width.add_point(Vector2(0.0, 0.22))
	width.add_point(Vector2(0.12, 1.0))
	width.add_point(Vector2(0.52, 0.74))
	width.add_point(Vector2(1.0, 0.0))
	_edge.width_curve = width
	_edge.min_section_length = 0.015
	_edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_edge.emitting = false
	_edge.layers = 2
	_edge.transform = _head(0.0)
	add_child(_edge)
	var spine: PackedVector3Array = []
	var radii: PackedVector3Array = []
	for i: int in 73:
		var u: float = i / 72.0
		var tip: Transform3D = _head(u)
		var half_width: float = 0.50 * pow(maxf(0.0, sin(u * PI)), 0.58)
		spine.append(tip.origin + tip.basis.x * half_width * 0.16 - camera.z * 0.045)
		radii.append(tip.basis.x * half_width)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Fx.strip(st, spine, radii)
	_wake = Fx.material(SHADER, 12, {"plume": PLUME})
	Fx.mesh(self, st.commit(), _wake)
	_brand_mat = Fx.material(preload("res://scripts/vfx/brand.gdshader"), 13, {"plume": PLUME})
	_brand = Fx.card(self, Vector2.ONE, _brand_mat, Vector3.ZERO, _plane)


func _head(u: float) -> Transform3D:
	var a: float = lerpf(deg_to_rad(157), deg_to_rad(-24), u)
	var radial: Vector3 = (_side * cos(a) + _plane.y * sin(a)).normalized()
	var tip: Vector3 = _pivot + _side * cos(a) * 1.19 + _plane.y * sin(a) * 0.89
	tip += _plane.y * (cos(a) * 0.13 - (1.0 - u) * 0.18)
	return Transform3D(Basis(radial, _plane.z, radial.cross(_plane.z)), tip)


func reset() -> void:
	_edge.emitting = false
	_edge.clear()
	_edge.transform = _head(0.0)


func sample(hit: float, blade_at: Vector3) -> void:
	visible = hit >= -0.125 and hit < 0.30
	if not visible:
		_edge.emitting = false
		return
	var front: float = 0.87 * pow(clampf((hit + 0.125) / 0.125, 0, 1), 1.08)
	front += smoothstep(0.0, 0.078, hit) * 0.13
	_edge.transform = _head(front)
	# Bridge the discrete raised / lowered blade poses with a taper that reaches the moving edge.
	_brand.visible = hit < 0.058
	if _brand.visible:
		var from: Vector3 = blade_at
		var delta: Vector3 = (_edge.position - from).slide(_plane.z)
		var tangent: Vector3 = delta.normalized() if delta.length_squared() > 0.0001 else _plane.x
		var normal: Vector3 = _plane.z.cross(tangent)
		_brand.transform = Transform3D(Basis(tangent * (delta.length() + 0.08), normal * 0.22, _plane.z), from + delta * 0.5)
		_brand_mat.set_shader_parameter("time", hit)
	_edge.emitting = true
	_edge.max_length = maxf(0.04, 3.35 * (1.0 - smoothstep(0.006, 0.195, hit)))
	_edge_mat.set_shader_parameter("phase", hit)
	_edge_mat.set_shader_parameter("opacity", 1.0 - smoothstep(0.02, 0.18, hit))
	_wake.set_shader_parameter("opacity", 1.0 - smoothstep(0.06, 0.29, hit))
	_wake.set_shader_parameter("phase", hit)
	_wake.set_shader_parameter("front", front)
	_wake.set_shader_parameter("tail", maxf(front - 0.86, smoothstep(0.0, 0.31, hit)))
