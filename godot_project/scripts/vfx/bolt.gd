extends Node3D

## A descending channel, its blue corona and a branching discharge. Local X follows the
## camera horizon, but every fork has a different world depth. No shape flicker in hit-stop.
const Fx := preload("res://scripts/vfx/geometry.gd")
const CHANNEL: Shader = preload("res://scripts/vfx/bolt.gdshader")
const CORONA: Shader = preload("res://scripts/vfx/corona.gdshader")
var _core: ShaderMaterial
var _light: ShaderMaterial
var _forks: ShaderMaterial
var _branches: MeshInstance3D
var _rng: RandomNumberGenerator
var _basis: Basis


func _init(parent: Node3D, camera: Basis, random: RandomNumberGenerator, side: float, width: float) -> void:
	_rng = random
	_basis = camera
	parent.add_child(self)
	_core = Fx.material(CHANNEL, 11)
	_light = Fx.material(CORONA, 8)
	_forks = Fx.material(CHANNEL, 9, {"fork": true})
	var divide: SurfaceTool = SurfaceTool.new()
	divide.begin(Mesh.PRIMITIVE_TRIANGLES)
	var path: PackedVector3Array = []
	var radius: PackedVector3Array = []
	var glow: PackedVector3Array = []
	# Alternate leaps with clusters of short return hooks. A descending line with
	# uniformly spaced joints reads as a sawtooth, particularly at 270 lines.
	var stops: Array[Vector2] = [
		Vector2(0.12, 3.87), Vector2(-0.12, 3.35), Vector2(-0.06, 3.21),
		Vector2(-0.21, 2.88), Vector2(0.18, 2.53), Vector2(0.07, 2.54),
		Vector2(0.29, 2.23), Vector2(-0.29, 1.94), Vector2(-0.12, 1.87),
		Vector2(-0.24, 1.78), Vector2(0.19, 1.28), Vector2(0.02, 1.30),
		Vector2(-0.14, 1.02), Vector2(0.05, 0.76), Vector2(-0.08, 0.48),
		Vector2(0.07, 0.33), Vector2(0.0, 0.065),
	]
	var last: Vector3
	for i: int in stops.size():
		var key: Vector2 = stops[i]
		var t: float = 1.0 - key.y / 3.87
		var offset: float = key.y * side * 0.39 + key.x * (-1.0 if side > 0.0 else 1.0)
		if i + 1 < stops.size():
			offset += _rng.randf_range(-0.05, 0.05)
		var next: Vector3 = camera.x * offset + Vector3.UP * key.y
		next += camera.z * (0.16 if i + 1 == stops.size() else _rng.randf_range(-0.05, 0.16))
		if i > 0:
			var delta: Vector3 = next - last
			if delta.length() > 0.25:
				var normal: Vector3 = delta.cross(camera.z).normalized()
				for f: float in [0.27, 0.46, 0.69]:
					path.append(last + delta * f + normal * _rng.randf_range(-0.065, 0.065))
		path.append(next)
		if i in [2, 3, 4, 6, 7, 9, 10, 12, 13]:
			var dir: float = 1.0 if key.x > 0.0 else -1.0
			if side > 0.0:
				dir *= -1.0
			var end: Vector3 = next + camera.x * _rng.randf_range(0.64, 1.36) * dir + Vector3.DOWN * _rng.randf_range(0.30, 1.19)
			end.y = maxf(end.y, 0.06)
			_fork(divide, next, end, width * _rng.randf_range(0.24, 0.50), t, true)
		last = next
	# A thin strand that splits off and rejoins the main discharge.
	for i: int in range(6, path.size() - 7, 11):
		var loop: Vector3 = path[i].lerp(path[i + 7], 0.62) + camera.x * _rng.randf_range(-0.37, 0.41)
		var start: float = float(i) / path.size()
		_fork(divide, path[i], loop, width * 0.22, start, false)
		_fork(divide, path[i + 7], loop, width * 0.24, start, false)
	for i: int in path.size():
		var factor: float = _rng.randf_range(0.71, 1.25) * (1.24 - float(i) / path.size() * 0.39)
		var along: Vector3 = path[mini(i + 1, path.size() - 1)] - path[maxi(0, i - 1)]
		var normal: Vector3 = camera.z.cross(along).normalized()
		if normal.dot(camera.x) < 0.0:
			normal *= -1.0
		radius.append(normal.lerp(camera.x, 0.36).normalized() * width * factor)
		glow.append(camera.x * width * 6.8)
	for i: int in 8:
		var a: float = TAU * (i + _rng.randf()) / 8.0
		var end: Vector3 = (camera.x * cos(a) + camera.z * sin(a)) * _rng.randf_range(0.63, 1.37)
		end.y = 0.040
		_fork(divide, last, end, width * 0.28, 0.99, false)
	var body: SurfaceTool = SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	Fx.strip(body, path, radius)
	Fx.mesh(self, body.commit(), _core)
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	Fx.strip(body, path, glow)
	Fx.mesh(self, body.commit(), _light)
	_branches = Fx.mesh(self, divide.commit(), _forks)


func _fork(st: SurfaceTool, a: Vector3, b: Vector3, width: float, start: float, split: bool) -> void:
	var points: PackedVector3Array = []
	var half: PackedVector3Array = []
	var lateral: Vector3 = (b - a).cross(_basis.z).normalized()
	for i: int in 10:
		var u: float = float(i) / 9.0
		var p: Vector3 = a.lerp(b, u)
		if i > 0 and i < 9:
			p += lateral * _rng.randf_range(-0.089, 0.089) + _basis.z * _rng.randf_range(-0.045, 0.045)
			p.y = maxf(p.y, 0.026)
		points.append(p)
		half.append(lateral * width * (1.18 - u))
	Fx.strip(st, points, half, Color(start, _rng.randf(), 0))
	if split:
		var tip: Vector3 = points[4] + (b - a).rotated(_basis.z, _rng.randf_range(0.62, 1.16)) * 0.65
		tip.y = maxf(tip.y, 0.05)
		_fork(st, points[4], tip, width * 0.65, start + 0.34 * (1.0 - start), false)


func sample(age: float, low: bool) -> void:
	visible = age >= -0.085 and age < 0.29
	if not visible:
		return
	var power: float = smoothstep(-0.09, -0.015, age) * (1.0 - smoothstep(0.024, 0.235, age))
	power *= 0.69 if age < 0.0 else (0.72 if age > 0.048 and age < 0.080 else 1.0)
	_branches.visible = not low
	for mat: ShaderMaterial in [_core, _light, _forks]:
		mat.set_shader_parameter("age", age)
		mat.set_shader_parameter("power", power * (0.90 if mat == _forks else 1.0))
