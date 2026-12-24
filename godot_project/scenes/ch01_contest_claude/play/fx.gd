extends Node3D
## Combat light and matter in the 270-line world: a pool of pixel particles, rings, rose-window circles, pillars,
## flames, wind and bolts. Short-lived nodes are children, so clear() removes everything at once (turn rewind).

const Kit := preload("res://scenes/ch01_contest_claude/world/kit.gd")
const RING: Shader = preload("res://scenes/ch01_contest_claude/shaders/ring.gdshader")
const CIRCLE: Shader = preload("res://scenes/ch01_contest_claude/shaders/circle.gdshader")
const PILLAR: Shader = preload("res://scenes/ch01_contest_claude/shaders/pillar.gdshader")
const RIBBON: Shader = preload("res://scenes/ch01_contest_claude/shaders/ribbon.gdshader")
const ORB: Shader = preload("res://scenes/ch01_contest_claude/shaders/orb.gdshader")
const PIXEL: Shader = preload("res://scenes/ch01_contest_claude/shaders/pixel.gdshader")
const FLAME: Shader = preload("res://shaders/hd2d_flame.gdshader")
const L_WORLD: int = 1
const L_OVERLAY: int = 2
const CAP: int = 640
const TONE: Dictionary = {
	"sword": Color(0.60, 0.86, 1.0), "lance": Color(0.42, 0.98, 0.92), "axe": Color(1.0, 0.62, 0.30), "bow": Color(0.76, 0.98, 0.50),
	"fire": Color(1.0, 0.46, 0.14), "wind": Color(0.46, 1.0, 0.72), "thunder": Color(1.0, 0.90, 0.42), "staff": Color(0.62, 1.0, 0.66),
}

var stage: Node3D
var ground: RefCounted
var low: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _mm: MultiMesh = MultiMesh.new()
var _holder: Node3D = Node3D.new()
var _n: int = 0
var _pos: PackedVector3Array = PackedVector3Array()
var _vel: PackedVector3Array = PackedVector3Array()
var _life: PackedFloat32Array = PackedFloat32Array()
var _span: PackedFloat32Array = PackedFloat32Array()
var _fall: PackedFloat32Array = PackedFloat32Array()
var _drag: PackedFloat32Array = PackedFloat32Array()
var _floor: PackedFloat32Array = PackedFloat32Array()
var _size: PackedFloat32Array = PackedFloat32Array()
var _solid: PackedFloat32Array = PackedFloat32Array()
var _shape: PackedFloat32Array = PackedFloat32Array()
var _col: PackedColorArray = PackedColorArray()
var _light: Dictionary = {}
var _light_on: bool = false
var _rose: Texture2D


func setup(world_stage: Node3D, g: RefCounted) -> void:
	stage = world_stage
	ground = g
	_rng.seed = 90217
	_rose = ((load("res://scenes/ch01_contest_claude/tex/units.res") as Resource).get_meta("tex") as Dictionary)["ui_rose"]
	_pos.resize(CAP)
	_vel.resize(CAP)
	_col.resize(CAP)
	_life.resize(CAP)
	_span.resize(CAP)
	_fall.resize(CAP)
	_drag.resize(CAP)
	_floor.resize(CAP)
	_size.resize(CAP)
	_solid.resize(CAP)
	_shape.resize(CAP)
	var quad: QuadMesh = QuadMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = quad
	_mm.instance_count = CAP
	_mm.visible_instance_count = 0
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.multimesh = _mm
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = PIXEL
	mat.render_priority = 9
	mi.material_override = mat
	mi.layers = L_OVERLAY
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-10, -3, -6), Vector3(40, 24, 32))
	add_child(mi)
	add_child(_holder)


func clear() -> void:
	for c: Node in _holder.get_children():
		c.queue_free()
	_n = 0
	_mm.visible_instance_count = 0
	_light = {}
	if _light_on:
		Kit.set_all("cast_light", Vector4.ZERO)
		_light_on = false


# --- Particles ----------------------------------------------------------------------------------------------

## o: spread (Vector3 box), dir, cone (degrees), speed (Vector2), fall, drag, life (Vector2), size (Vector2), solid, shape, floor
func emit(count: int, at: Vector3, colors: Array, o: Dictionary = {}) -> void:
	var many: int = ceili(float(count) * (0.45 if low else 1.0))
	var box: Vector3 = o.get("spread", Vector3.ZERO)
	var dir: Vector3 = (o.get("dir", Vector3.UP) as Vector3).normalized()
	var cone: float = deg_to_rad(float(o.get("cone", 40.0)))
	var speed: Vector2 = o.get("speed", Vector2(1.0, 3.0))
	var life: Vector2 = o.get("life", Vector2(0.3, 0.7))
	var size: Vector2 = o.get("size", Vector2(1.0, 2.0))
	for i: int in range(many):
		if _n >= CAP:
			return
		var tilt: float = cone * sqrt(_rng.randf())
		var side: Vector3 = dir.cross(Vector3.RIGHT if absf(dir.x) < 0.8 else Vector3.UP).normalized().rotated(dir, _rng.randf() * TAU)
		_pos[_n] = at + Vector3(_rng.randf_range(-box.x, box.x), _rng.randf_range(-box.y, box.y), _rng.randf_range(-box.z, box.z))
		_vel[_n] = (dir * cos(tilt) + side * sin(tilt)) * _rng.randf_range(speed.x, speed.y)
		_span[_n] = _rng.randf_range(life.x, life.y)
		_life[_n] = _span[_n]
		_fall[_n] = float(o.get("fall", 0.0))
		_drag[_n] = float(o.get("drag", 1.2))
		_floor[_n] = float(o.get("floor", -99.0))
		_size[_n] = roundf(_rng.randf_range(size.x, size.y))
		_solid[_n] = float(o.get("solid", 0.0))
		_shape[_n] = float(o.get("shape", 0.0))
		_col[_n] = colors[_rng.randi() % colors.size()]
		_n += 1


func _process(delta: float) -> void:
	if _n > 0:
		var dt: float = minf(delta, 0.05)
		var i: int = 0
		while i < _n:
			_life[i] -= dt
			if _life[i] <= 0.0:
				_n -= 1
				_pos[i] = _pos[_n]
				_vel[i] = _vel[_n]
				_life[i] = _life[_n]
				_span[i] = _span[_n]
				_fall[i] = _fall[_n]
				_drag[i] = _drag[_n]
				_floor[i] = _floor[_n]
				_size[i] = _size[_n]
				_solid[i] = _solid[_n]
				_shape[i] = _shape[_n]
				_col[i] = _col[_n]
				continue
			var v: Vector3 = _vel[i]
			v.y -= _fall[i] * dt
			v *= maxf(0.0, 1.0 - _drag[i] * dt)
			var p: Vector3 = _pos[i] + v * dt
			if p.y < _floor[i]:
				p.y = _floor[i]
				v = Vector3(v.x * 0.45, absf(v.y) * 0.32, v.z * 0.45)
			_vel[i] = v
			_pos[i] = p
			var k: float = _life[i] / _span[i]
			var c: Color = _col[i]
			_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
			_mm.set_instance_color(i, Color(c.r, c.g, c.b, c.a * minf(1.0, k * 2.4)))
			_mm.set_instance_custom_data(i, Color(maxf(1.0, roundf(_size[i] * (0.55 + 0.45 * k))), _solid[i], _shape[i], 0.0))
			i += 1
		_mm.visible_instance_count = _n
	elif _mm.visible_instance_count > 0:
		_mm.visible_instance_count = 0
	_cast(delta)


# --- Light on the stage -------------------------------------------------------------------------------------

## Coloured light that every stone, wave and figure answers. attack / hold / release in seconds.
func glow(at: Vector3, color: Color, power: float, reach: float, attack: float, hold: float, release: float) -> void:
	_light = {"at": at, "color": color, "power": power, "reach": reach, "a": attack, "h": hold, "r": release, "t": 0.0}


func glow_at(at: Vector3) -> void:
	if not _light.is_empty():
		_light["at"] = at


func _cast(delta: float) -> void:
	if _light.is_empty():
		if _light_on:
			Kit.set_all("cast_light", Vector4.ZERO)
			_light_on = false
		return
	_light["t"] += delta
	var t: float = _light["t"]
	var k: float = 1.0
	if t < float(_light["a"]):
		k = t / maxf(0.001, float(_light["a"]))
	elif t > float(_light["a"]) + float(_light["h"]):
		k = 1.0 - (t - float(_light["a"]) - float(_light["h"])) / maxf(0.001, float(_light["r"]))
	if k <= 0.0:
		_light = {}
		return
	var at: Vector3 = _light["at"]
	var c: Color = _light["color"]
	Kit.set_all("cast_light", Vector4(at.x, at.y, at.z, float(_light["reach"])))
	Kit.set_all("cast_color", Vector3(c.r, c.g, c.b) * float(_light["power"]) * k * k)
	_light_on = true


# --- Shapes -------------------------------------------------------------------------------------------------

func _piece(mesh: Mesh, shader: Shader, at: Vector3, priority: int, layer: int = L_WORLD) -> ShaderMaterial:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = priority
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = layer
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	mi.extra_cull_margin = 1.0
	_holder.add_child(mi)
	mat.set_meta("node", mi)
	return mat


func _run(mat: ShaderMaterial, seconds: float, step: Callable) -> void:
	var node: Node = mat.get_meta("node")
	var tw: Tween = node.create_tween()
	tw.tween_method(step, 0.0, 1.0, seconds)
	tw.tween_callback(node.queue_free)


func wave(at: Vector3, color: Color, radius: float, seconds: float, energy: float = 1.5) -> void:
	var m: PlaneMesh = PlaneMesh.new()
	m.size = Vector2.ONE * radius * 2.0
	var mat: ShaderMaterial = _piece(m, RING, at + Vector3(0.0, 0.05, 0.0), 5, L_OVERLAY)
	mat.set_shader_parameter("color", Vector3(color.r, color.g, color.b))
	mat.set_shader_parameter("cells", roundf(radius * 2.0 * 30.0))
	mat.set_shader_parameter("energy", energy)
	_run(mat, seconds, func(k: float) -> void: mat.set_shader_parameter("progress", k))


## Thin ring facing the camera, right in front of the blow.
func halo(at: Vector3, color: Color, radius: float, seconds: float, width: float = 0.08) -> void:
	var m: QuadMesh = QuadMesh.new()
	m.size = Vector2.ONE * radius * 2.0
	var cam: Basis = stage.eye.camera.global_basis
	var mat: ShaderMaterial = _piece(m, RING, at + cam.z * 0.6, 8, L_OVERLAY)
	(mat.get_meta("node") as Node3D).basis = cam
	mat.set_shader_parameter("color", Vector3(color.r, color.g, color.b))
	mat.set_shader_parameter("cells", roundf(radius * 2.0 * 44.0))
	mat.set_shader_parameter("width", width)
	_run(mat, seconds, func(k: float) -> void: mat.set_shader_parameter("progress", k))


## The rose window written on the floor: opens, burns, fades.
func circle(at: Vector3, color: Color, size: float, open: float, hold: float, fade: float, stained: float = 0.5) -> void:
	var m: PlaneMesh = PlaneMesh.new()
	m.size = Vector2.ONE * size
	var mat: ShaderMaterial = _piece(m, CIRCLE, at + Vector3(0.0, 0.06, 0.0), 4, L_OVERLAY)
	mat.set_shader_parameter("rose_tex", _rose)
	mat.set_shader_parameter("noise_tex", Kit.NOISE)
	mat.set_shader_parameter("color", Vector3(color.r, color.g, color.b))
	mat.set_shader_parameter("cells", roundf(size * 46.0))
	mat.set_shader_parameter("stained", stained)
	var whole: float = open + hold + fade
	_run(mat, whole, func(k: float) -> void:
		var t: float = k * whole
		mat.set_shader_parameter("open", clampf(t / open, 0.0, 1.0))
		mat.set_shader_parameter("fade", 1.0 - smoothstep(open + hold, whole, t)))


func pillar(at: Vector3, color: Color, radius: float, tall: float, seconds: float, twist: float = 0.0, power: float = 1.0) -> void:
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = radius * 0.86
	m.bottom_radius = radius
	m.height = tall
	m.radial_segments = 20
	m.rings = 1
	m.cap_top = false
	m.cap_bottom = false
	var mat: ShaderMaterial = _piece(m, PILLAR, at + Vector3(0.0, tall * 0.5, 0.0), 6)
	mat.set_shader_parameter("noise_tex", Kit.NOISE)
	mat.set_shader_parameter("color", Vector3(color.r, color.g, color.b))
	mat.set_shader_parameter("twist", twist)
	var node: Node3D = mat.get_meta("node")
	_run(mat, seconds, func(k: float) -> void:
		mat.set_shader_parameter("power", power * smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.55, 1.0, k)))
		var w: float = 0.55 + 0.45 * smoothstep(0.0, 0.16, k) - 0.35 * smoothstep(0.7, 1.0, k)
		node.scale = Vector3(w, 1.0, w))


func flame(foot: Vector3, size: Vector2, seconds: float, delay: float = 0.0) -> void:
	var m: QuadMesh = QuadMesh.new()
	m.size = size
	var mat: ShaderMaterial = _piece(m, FLAME, foot + Vector3(0.0, size.y * 0.5, 0.0), 7)
	mat.set_shader_parameter("noise_tex", Kit.NOISE)
	mat.set_shader_parameter("grid", (size * 46.0).round())
	var node: Node3D = mat.get_meta("node")
	node.scale = Vector3(0.05, 0.05, 0.05)
	var tw: Tween = node.create_tween()
	tw.tween_interval(maxf(delay, 0.001))
	tw.tween_method(func(k: float) -> void:
		var s: float = (1.0 - pow(1.0 - minf(1.0, k * 4.0), 3.0)) * (1.0 - smoothstep(0.55, 1.0, k))
		node.scale = Vector3(maxf(0.02, s), maxf(0.02, s * 1.05), 1.0)
		node.position.y = foot.y + size.y * 0.5 * maxf(0.02, s * 1.05), 0.0, 1.0, seconds)
	tw.tween_callback(node.queue_free)


## A small sun: gathers in the air, then falls on its mark.
func orb(from: Vector3, to: Vector3, radius: float, grow: float, fall: float) -> void:
	var m: QuadMesh = QuadMesh.new()
	m.size = Vector2.ONE * radius * 2.7
	var mat: ShaderMaterial = _piece(m, ORB, from, 8)
	mat.set_shader_parameter("noise_tex", Kit.NOISE)
	mat.set_shader_parameter("cells", roundf(radius * 2.7 * 58.0))
	var node: Node3D = mat.get_meta("node")
	var tw: Tween = node.create_tween()
	tw.tween_method(func(k: float) -> void:
		mat.set_shader_parameter("size", 1.0 - pow(1.0 - k, 2.2))
		node.basis = stage.eye.camera.global_basis
		if _rng.randf() < 0.8:
			var a: float = _rng.randf() * TAU
			var o: Vector3 = (stage.eye.camera.global_basis.x * cos(a) + stage.eye.camera.global_basis.y * sin(a)) * radius * 2.1
			emit(2, from + o, [Color(1.0, 0.80, 0.40), Color(1.0, 0.46, 0.16)], {"dir": -o, "cone": 5.0, "speed": Vector2(3.0, 4.4), "drag": 0.4, "life": Vector2(0.22, 0.34)}), 0.0, 1.0, grow)
	tw.tween_method(func(k: float) -> void:
		node.position = from.lerp(to, k * k)
		emit(3, node.position, [Color(1.0, 0.86, 0.5), Color(1.0, 0.44, 0.14)], {"spread": Vector3.ONE * radius * 0.5, "speed": Vector2(0.3, 1.2), "life": Vector2(0.25, 0.5)}), 0.0, 1.0, fall)
	tw.tween_callback(node.queue_free)


## A ribbon through points, always turned towards the camera.
func ribbon(points: PackedVector3Array, color: Color, width: float, seconds: float, chase: bool = true, energy: float = 1.4) -> void:
	var look: Vector3 = stage.eye.camera.global_basis.z
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	for i: int in range(points.size()):
		var d: Vector3 = points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
		var side: Vector3 = d.cross(look).normalized() * width * 0.5
		var u: float = float(i) / float(points.size() - 1)
		verts.append(points[i] - side)
		verts.append(points[i] + side)
		uvs.append(Vector2(u, 0.0))
		uvs.append(Vector2(u, 1.0))
		if i > 0:
			var a: int = i * 2
			idx.append_array([a - 2, a, a - 1, a - 1, a, a + 1])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat: ShaderMaterial = _piece(mesh, RIBBON, Vector3.ZERO, 8)
	mat.set_shader_parameter("color", Vector3(color.r, color.g, color.b))
	mat.set_shader_parameter("energy", energy)
	_run(mat, seconds, func(k: float) -> void:
		mat.set_shader_parameter("head", minf(1.0, k * 1.7) if chase else 1.0)
		mat.set_shader_parameter("tail", clampf(k * 1.7 - 0.7, 0.0, 0.999) if chase else 0.0)
		if not chase:
			mat.set_shader_parameter("energy", energy * (1.0 - k)))


func spiral(at: Vector3, color: Color, radius: float, tall: float, turns: float, phase: float, width: float, seconds: float) -> void:
	var pts: PackedVector3Array = PackedVector3Array()
	for i: int in range(30):
		var k: float = float(i) / 29.0
		var a: float = phase + k * turns * TAU
		var r: float = radius * (0.55 + 0.65 * k)
		pts.append(at + Vector3(cos(a) * r, k * tall, sin(a) * r))
	ribbon(pts, color, width, seconds)


func bolt(from: Vector3, to: Vector3, color: Color, width: float, seconds: float, jag: float = 0.32) -> void:
	var pts: PackedVector3Array = PackedVector3Array()
	var cam: Basis = stage.eye.camera.global_basis
	for i: int in range(12):
		var k: float = float(i) / 11.0
		var j: float = jag * sin(k * PI) * (1.0 if i % 2 == 0 else -1.0) * _rng.randf_range(0.4, 1.2)
		pts.append(from.lerp(to, k) + cam.x * j + cam.y * j * 0.2)
	ribbon(pts, color, width, seconds, false, 2.2)
	ribbon(pts, Color.WHITE, width * 0.4, seconds * 0.8, false, 1.6)


# --- Matter that belongs to this place ----------------------------------------------------------------------

func splash(at: Vector3, strength: float = 1.0) -> void:
	var w: Vector3 = Vector3(at.x, 0.02, at.z)
	stage.ripple(w, strength)
	emit(int(16.0 * strength), w, [Color(0.86, 1.0, 1.0), Color(0.55, 0.90, 0.92), Color(0.30, 0.66, 0.70)], {"spread": Vector3(0.16, 0.0, 0.10), "cone": 34.0, "speed": Vector2(1.0, 2.7) * sqrt(strength), "fall": 7.5, "life": Vector2(0.30, 0.62), "size": Vector2(1, 2), "solid": 0.7, "floor": 0.0})


## A wall of water thrown up around a heavy landing.
func crown(at: Vector3, strength: float = 1.0) -> void:
	var w: Vector3 = Vector3(at.x, 0.02, at.z)
	stage.ripple(w, 1.6 * strength)
	for i: int in range(18):
		var a: float = TAU * float(i) / 18.0
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		emit(5, w + out * 0.30, [Color(0.92, 1.0, 1.0), Color(0.62, 0.94, 0.96), Color(0.34, 0.72, 0.76)], {"dir": out * 0.7 + Vector3.UP * 1.6, "cone": 9.0, "speed": Vector2(1.6, 3.9) * strength, "fall": 8.0, "life": Vector2(0.4, 0.85), "size": Vector2(1, 3), "solid": 0.75, "floor": 0.0})


func dust(at: Vector3, count: int = 10, reach: float = 1.0) -> void:
	emit(count, at + Vector3(0.0, 0.05, 0.0), [Color(0.70, 0.62, 0.50, 0.75), Color(0.52, 0.46, 0.38, 0.7), Color(0.86, 0.78, 0.62, 0.7)], {"spread": Vector3(0.20, 0.02, 0.12), "cone": 78.0, "speed": Vector2(0.4, 1.5) * reach, "drag": 3.4, "fall": -0.3, "life": Vector2(0.25, 0.6), "size": Vector2(1, 3), "solid": 0.9})


func chips(at: Vector3, count: int, power: float) -> void:
	emit(count, at, [Color(0.72, 0.68, 0.60), Color(0.46, 0.44, 0.42), Color(0.90, 0.86, 0.76)], {"spread": Vector3(0.25, 0.05, 0.25), "cone": 48.0, "speed": Vector2(1.4, 3.6) * power, "fall": 9.0, "life": Vector2(0.5, 1.0), "size": Vector2(1, 3), "solid": 1.0, "floor": at.y})


func sparks(at: Vector3, dir: Vector3, count: int, power: float, tone: Color) -> void:
	emit(count, at, [Color(1.0, 1.0, 0.94), tone.lightened(0.45), tone], {"dir": dir, "cone": 46.0, "speed": Vector2(2.0, 5.6) * power, "fall": 6.5, "drag": 2.2, "life": Vector2(0.16, 0.42), "size": Vector2(1, 2)})


## Splinters of coloured glass: the signature of every heavy blow in the cathedral.
func glass(at: Vector3, count: int, power: float) -> void:
	emit(count, at, [Color(1.0, 0.34, 0.26), Color(1.0, 0.74, 0.26), Color(0.30, 0.62, 1.0), Color(0.46, 0.96, 0.62), Color(0.86, 0.46, 1.0), Color(1.0, 0.98, 0.90)],
		{"spread": Vector3(0.1, 0.1, 0.1), "cone": 120.0, "speed": Vector2(1.2, 4.4) * power, "fall": 4.2, "drag": 1.6, "life": Vector2(0.5, 1.15), "size": Vector2(2, 4), "shape": 1.0, "solid": 0.35, "floor": at.y - 0.45})


func petals(at: Vector3, count: int, spread: Vector3) -> void:
	emit(count, at, [Color(1.0, 0.90, 0.92), Color(1.0, 0.78, 0.84), Color(1.0, 0.97, 0.94)], {"spread": spread, "cone": 60.0, "speed": Vector2(0.4, 1.6), "fall": 0.55, "drag": 1.0, "life": Vector2(1.0, 2.2), "size": Vector2(2, 3), "shape": 1.0, "solid": 0.9})


func motes(at: Vector3, tone: Color, count: int, spread: float = 0.35) -> void:
	emit(count, at + Vector3(0.0, 0.1, 0.0), [tone, tone.lightened(0.5), Color(1.0, 1.0, 0.92)], {"spread": Vector3(spread, 0.05, spread * 0.8), "cone": 8.0, "speed": Vector2(0.5, 1.6), "fall": -0.4, "drag": 0.6, "life": Vector2(0.6, 1.3), "size": Vector2(1, 2)})
