extends Node3D
## 白馬の群れ: horses that stand in their pen, or gallop along a lane to another one. One draw for all of them (shaders/beast.gdshader), one more for
## the dust and the spray they raise. Where they are follows from one number, 0 .. 1, so a picture of any moment can be asked for.
##
##   herd.setup(mesh, [[x, y, z, heading, head down, coat, size], ..])     animals that only graze
##   herd.course(mesh, pen_a, pen_b, lane, height)                        a herd that runs from Rect2 pen_a to pen_b through Vector2(z0, z1)
##   herd.show_at(k, dt)                                                  0 in the first pen .. 1 in the second

const Look := preload("res://scenes/biome_08_altan_hd2d_duet/stage/look.gd")
const STRIDE: float = 2.6            ## metres of one leap
const PUFFS: int = 150
const LATE: float = 0.20             ## the last horse starts so much later than the first

var k: float = 0.0
var clock: float = 0.0
var _mm: MultiMesh = MultiMesh.new()
var _dark: MultiMesh                 ## the same animals once more, simple ones that are never seen and only throw the shadows
var _runs: bool = false
var _home: Array = []                ## for each horse: [place in pen a, place in pen b, its row in the lane, delay, coat, size, head down]
var _heading: PackedFloat32Array = PackedFloat32Array()
var _last: PackedVector3Array = PackedVector3Array()
var _pace: PackedFloat32Array = PackedFloat32Array()
var _stride: PackedFloat32Array = PackedFloat32Array()
var _height: Callable
var _wet: Callable
var _puffs: MultiMesh
var _puff_mat: ShaderMaterial
var _next: int = 0
var _due: PackedFloat32Array = PackedFloat32Array()
var _way: float = 1.0                ## 1 on the way to the second pen, -1 back


func setup(mesh: Mesh, list: Array, shadow: bool = true, sheep: bool = false) -> void:
	_sheet(mesh, list.size(), shadow, sheep, not sheep)
	for i: int in range(list.size()):
		var a: Array = list[i]
		var s: float = float(a[6])
		_put(i, Transform3D(Basis(Vector3.UP, deg_to_rad(float(a[3]))).scaled(Vector3.ONE * s), Vector3(a[0], a[1], a[2])), Color(0.0, 0.0, float(a[4]), float(a[5])))


func _sheet(mesh: Mesh, count: int, shadow: bool, sheep: bool = false, mixed: bool = false) -> void:
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.use_colors = true                                      # without it this renderer hands the shader black
	_mm.mesh = mesh
	_mm.instance_count = count
	for i: int in range(count):
		_mm.set_instance_color(i, Color.WHITE)
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = "Horses"
	mi.multimesh = _mm
	mi.material_override = Look.make("beast", {"sheep": sheep, "mixed": mixed})
	mi.extra_cull_margin = 1.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if shadow:
		_dark = MultiMesh.new()
		_dark.transform_format = MultiMesh.TRANSFORM_3D
		_dark.use_custom_data = true
		_dark.mesh = (load(Look.HOME + "res/beasts.res") as Resource).get_meta("beasts")["horse_far"]
		_dark.instance_count = count
		var below: MultiMeshInstance3D = MultiMeshInstance3D.new()
		below.name = "Shadows"
		below.multimesh = _dark
		below.material_override = mi.material_override
		below.extra_cull_margin = 1.0
		below.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(below)


func _put(i: int, where: Transform3D, state: Color) -> void:
	_mm.set_instance_transform(i, where)
	_mm.set_instance_custom_data(i, state)
	if _dark != null:
		_dark.set_instance_transform(i, where)
		_dark.set_instance_custom_data(i, state)


## height(x, z) -> metres of the ground, water bed included; wet(x, z) -> true where the hooves throw up water.
func course(mesh: Mesh, pen_a: Rect2, pen_b: Rect2, lane: Vector2, height: Callable, wet: Callable, count: int = 6) -> void:
	_runs = true
	_height = height
	_wet = wet
	_sheet(mesh, count, true)
	var mi: MultiMeshInstance3D = get_node("Horses")
	var all: Rect2 = pen_a.merge(pen_b).merge(Rect2(pen_a.position.x, lane.x, 0.1, lane.y - lane.x)).grow(4.0)
	mi.custom_aabb = AABB(Vector3(all.position.x, -4.0, all.position.y), Vector3(all.size.x, 12.0, all.size.y))
	(get_node("Shadows") as MultiMeshInstance3D).custom_aabb = mi.custom_aabb
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 6
	for i: int in range(count):
		var spot: Vector2 = Vector2(float(i % 2) * 0.86 + 0.07 + rng.randf_range(-0.06, 0.06), float(i / 2) / maxf(ceilf(count / 2.0) - 1.0, 1.0) * 0.80 + 0.20 * float(i % 2))
		var a: Vector2 = pen_a.grow(-0.72).position + pen_a.grow(-0.72).size * spot
		var b: Vector2 = pen_b.grow(-0.72).position + pen_b.grow(-0.72).size * spot
		_home.append([a, b, lerpf(lane.x, lane.y, clampf(spot.y * 1.1 - 0.05, 0.0, 1.0)), 0.0, rng.randf(), rng.randf_range(0.78, 0.86), 1.0 if i in [1, 4, 6] else 0.0])
	var order: Array = range(count)
	var first: bool = pen_a.position.x > pen_b.position.x
	order.sort_custom(func(p: int, q: int) -> bool: return (_home[p][0].x < _home[q][0].x) == first)
	for n: int in range(count):
		_home[order[n]][3] = LATE * float(n) / float(count - 1)
	for l: PackedFloat32Array in [_heading, _pace, _stride, _due]:
		l.resize(count)
	_last.resize(count)
	_puffs = MultiMesh.new()
	_puffs.transform_format = MultiMesh.TRANSFORM_3D
	_puffs.use_custom_data = true
	_puffs.use_colors = true
	var quad: QuadMesh = QuadMesh.new()
	_puffs.mesh = quad
	_puffs.instance_count = PUFFS
	for i: int in range(PUFFS):
		_puffs.set_instance_custom_data(i, Color(-100.0, 0.0, 0.0, 1.0))
	var dust: MultiMeshInstance3D = MultiMeshInstance3D.new()
	dust.name = "Dust"
	dust.multimesh = _puffs
	_puff_mat = Look.make("puff", {"kind": 1})
	_puff_mat.render_priority = 22
	dust.material_override = _puff_mat
	dust.layers = 2
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.custom_aabb = mi.custom_aabb
	add_child(dust)
	show_at(0.0, 0.0)


## Where a horse is at k, without its height.
func _place(h: Array, at: float) -> Vector2:
	var u: float = clampf((at - float(h[3])) / (1.0 - LATE), 0.0, 1.0)
	var s: float = smoothstep(0.0, 1.0, u) * 0.35 + clampf((u - 0.04) / 0.92, 0.0, 1.0) * 0.65        # it breaks into a gallop at once and brakes late
	var a: Vector2 = h[0]
	var b: Vector2 = h[1]
	var x: float = lerpf(a.x, b.x, s)
	var far: float = absf(b.x - a.x)
	var gone: float = s * far
	var z: float = lerpf(a.y, float(h[2]), smoothstep(0.0, 2.6, gone))
	return Vector2(x, lerpf(z, b.y, smoothstep(far - 2.6, far, gone)))


## dt = 0: put there at once, as they stand or run at that moment.
func show_at(at: float, dt: float) -> void:
	if at != k:
		_way = signf(at - k)
	k = at
	for i: int in range(_home.size()):
		var h: Array = _home[i]
		var p: Vector2 = _place(h, k)
		var ahead: Vector2 = _place(h, clampf(k + 0.004 * _way, 0.0, 1.0)) - _place(h, clampf(k - 0.004 * _way, 0.0, 1.0))
		var y: float = _height.call(p.x, p.y)
		var here: Vector3 = Vector3(p.x, y, p.y)
		var fast: float = clampf(ahead.length() / 0.11, 0.0, 1.0)
		var rest: float = (0.35 if k < 0.5 else PI - 0.35) * (1.0 if i % 2 == 0 else -1.0) + (0.4 if i % 3 == 0 else 0.0)
		var want: float = atan2(-ahead.y, ahead.x) if fast > 0.05 else rest
		if dt <= 0.0:
			_heading[i] = want
			_pace[i] = fast
			_stride[i] = fposmod(p.x / STRIDE + float(h[4]), 1.0)
		else:
			_heading[i] = rotate_toward(_heading[i], want, dt * (9.0 if fast > 0.05 else 2.4))
			_pace[i] = move_toward(_pace[i], fast, dt * 3.0)
			var run: float = Vector2(here.x - _last[i].x, here.z - _last[i].z).length()
			_stride[i] = fposmod(_stride[i] + run / STRIDE, 1.0)
			_due[i] -= run
			if _due[i] <= 0.0 and fast > 0.3:
				_due[i] = 0.55
				_puff(here - Vector3(cos(_heading[i]), 0.0, -sin(_heading[i])) * 0.5, _wet.call(p.x, p.y))
		_last[i] = here
		_put(i, Transform3D(Basis(Vector3.UP, _heading[i]).scaled(Vector3.ONE * float(h[5])), here), Color(_stride[i], _pace[i], float(h[6]), float(h[4])))


func _puff(at: Vector3, wet: bool) -> void:
	for n: int in range(3 if wet else 1):
		_puffs.set_instance_transform(_next, Transform3D(Basis.IDENTITY, at + Vector3(randf_range(-0.25, 0.25), 0.18 if wet else 0.05, randf_range(-0.2, 0.2))))
		_puffs.set_instance_custom_data(_next, Color(clock + float(n) * 0.04, randf(), 1.0 if wet else 0.0, randf_range(0.8, 1.2)))
		_next = (_next + 1) % PUFFS


## Dust for a picture of a single moment: as if they had been running for a while.
func raise_dust() -> void:
	for i: int in range(_home.size()):
		for n: int in range(7):
			var at: float = k - _way * 0.012 * float(n + 1)
			if at > 0.0 and at < 1.0 and _pace[i] > 0.3:
				var p: Vector2 = _place(_home[i], at)
				var was: float = clock
				clock = was - 0.06 * float(n + 1)
				_puff(Vector3(p.x, _height.call(p.x, p.y), p.y), _wet.call(p.x, p.y))
				clock = was


func horses() -> PackedVector3Array:
	return _last


func _process(delta: float) -> void:
	clock += delta
	if _puff_mat != null:
		_puff_mat.set_shader_parameter("clock", clock)
