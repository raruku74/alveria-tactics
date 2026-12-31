extends Node3D
## Everything laid on the ground for the player: panes of reach and threat, the route, the cursor.

const Ground := preload("res://scenes/map_v8_hd2d/field/play/ground.gd")
const PANE: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/tile.gdshader")
const CURSOR: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/cursor.gdshader")
const GHOST: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/ghost.gdshader")
const PATH: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/path.gdshader")
const L_OVERLAY: int = 2
const MOVE: int = 1
const STRIKE: int = 2
const HEAL: int = 3
const CANTO: int = 4
const DOOM: int = 5
const THREAT: int = 6
const SQUAD: int = 7
const TONES: Array[Vector3] = [Vector3.ZERO, Vector3(0.20, 0.72, 1.0), Vector3(1.0, 0.36, 0.20), Vector3(0.36, 0.96, 0.56), Vector3(0.46, 0.60, 1.0), Vector3(1.0, 0.16, 0.10), Vector3(1.0, 0.30, 0.26), Vector3(1.0, 0.72, 0.30)]

var ground: Ground
var _mm: MultiMesh = MultiMesh.new()
var _mat: ShaderMaterial = ShaderMaterial.new()
var _cells: Array[Vector2i] = []
var _kind: PackedInt32Array = PackedInt32Array()
var _born: PackedFloat32Array = PackedFloat32Array()
var _risk: PackedByteArray = PackedByteArray()
var _clock: float = 0.0
var _gm: MultiMesh = MultiMesh.new()
var _gmat: ShaderMaterial = ShaderMaterial.new()
var _behind: PackedByteArray = PackedByteArray()
var _eye: Vector3 = Vector3.INF
var _stale: bool = true
var _live: float = 0.0
var _cursor: MeshInstance3D = MeshInstance3D.new()
var _target: MeshInstance3D = MeshInstance3D.new()
var _route: MeshInstance3D = MeshInstance3D.new()
var _route_tiles: Array = []
var _shown: float = 1.0


func setup(g: Ground) -> void:
	ground = g
	for y: int in range(g.size.y):
		for x: int in range(g.size.x):
			if not g.solid(Vector2i(x, y)):
				_cells.append(Vector2i(x, y))
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2.ONE
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = quad
	_mm.instance_count = _cells.size()
	_kind.resize(_cells.size())
	_born.resize(_cells.size())
	_risk.resize(_cells.size())
	for i: int in range(_cells.size()):
		_mm.set_instance_transform(i, seat(_cells[i]))
	_mat.shader = PANE
	_mat.set_shader_parameter("tone", TONES)
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.material_override = _mat
	mi.layers = L_OVERLAY
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_behind.resize(_cells.size())
	_gm.transform_format = MultiMesh.TRANSFORM_3D
	_gm.use_custom_data = true
	_gm.mesh = quad
	_gm.instance_count = _cells.size()
	for i: int in range(_cells.size()):
		_gm.set_instance_transform(i, seat(_cells[i]))
	_gmat.shader = GHOST
	_gmat.render_priority = 6
	_gmat.set_shader_parameter("tone", TONES)
	var gi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	gi.multimesh = _gm
	gi.material_override = _gmat
	gi.layers = L_OVERLAY
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gi)
	_write_ghosts()
	for pair: Array in [[_cursor, Vector3(1.0, 0.88, 0.48), 4], [_target, Vector3(1.0, 0.40, 0.26), 5]]:
		var m: MeshInstance3D = pair[0]
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = CURSOR
		mat.set_shader_parameter("tone", pair[1])
		mat.render_priority = pair[2]
		m.mesh = quad
		m.material_override = mat
		m.layers = L_OVERLAY
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)
	var pm: ShaderMaterial = ShaderMaterial.new()
	pm.shader = PATH
	pm.render_priority = 3
	_route.material_override = pm
	_route.layers = L_OVERLAY
	_route.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_route)


## A tile-sized pane resting on the ground, or just above the water.
func seat(t: Vector2i) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(float(t.x) + 0.5, ground.pane(t) + 0.03, float(t.y) + 0.5))


## Which tiles lie behind a house or a crown for this eye: they get a thin contour that shows through the wall. Asked again when the
## camera has moved.
func look_behind(eye: Vector3, hides: Callable) -> void:
	_eye = eye
	_stale = false
	for i: int in range(_cells.size()):
		var c: Vector3 = ground.center(_cells[i])
		var n: int = 0
		if _kind[i] > 0:
			for o: Vector2 in [Vector2.ZERO, Vector2(-0.3, 0.0), Vector2(0.3, 0.0)]:
				if hides.call(c + Vector3(o.x, 0.04, o.y), eye):
					n += 1
		_behind[i] = 1 if n >= 2 else 0
	_write_ghosts()


func wants_look(eye: Vector3) -> bool:
	return _stale or eye.distance_squared_to(_eye) >= 0.0025


func look_again() -> void:
	_stale = true


## Marked tiles that are shown through a wall now (for the checks).
func ghosts() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i: int in range(_cells.size()):
		if _behind[i] == 1 and _kind[i] > 0:
			out.append(_cells[i])
	return out


func _write_ghosts() -> void:
	for i: int in range(_cells.size()):
		_gm.set_instance_custom_data(i, Color(float(_kind[i]) if _behind[i] == 1 else 0.0, 0.0, 0.0, 0.0))


## The bridge has moved: its panes lie at another height now.
func reseat() -> void:
	for i: int in range(_cells.size()):
		_mm.set_instance_transform(i, seat(_cells[i]))
		_gm.set_instance_transform(i, seat(_cells[i]))
	_stale = true


func show_layers(l: Dictionary) -> void:
	var moves: Dictionary = l["move"]
	var reach: Dictionary = l["range"]
	var doom: Dictionary = l["warnings"]
	var canto: Dictionary = l["canto"]
	var origin: Vector2i = l["selected"]
	var fires: bool = false
	for i: int in range(_cells.size()):
		var c: Vector2i = _cells[i]
		var k: int = 0
		if doom.has(c):
			k = DOOM
		elif canto.has(c):
			k = CANTO
		elif moves.has(c) and not (l["origin_locked"] and l["target"] != Ground.NONE):
			k = MOVE
		elif reach.has(c):
			k = HEAL if l["healing"] else (STRIKE if not moves.is_empty() else THREAT)
		elif (l["squad"] as Dictionary).has(c):
			k = SQUAD
		var r: int = 1 if (l["danger"] as Dictionary).has(c) else 0
		if k != _kind[i] or r != _risk[i]:
			if k != _kind[i]:
				var steps: int = absi(c.x - origin.x) + absi(c.y - origin.y) if origin != Ground.NONE else 0
				_born[i] = _clock + float(steps) * 0.022
			_kind[i] = k
			_risk[i] = r
			fires = true
	if fires:
		_stale = true
		_live = 1.4
		_write()
	_place(_target, l["target"], true)
	route(l["path"], l["origin_locked"] or l["target"] != Ground.NONE)


func clear() -> void:
	_kind.fill(0)
	_risk.fill(0)
	_behind.fill(0)
	_write()
	_write_ghosts()
	_target.visible = false
	_cursor.visible = false
	route([], false)


## Fades the panes out while a blow is being staged.
func veil(k: float) -> void:
	if absf(k - _shown) > 0.004:
		_shown = k
		_mat.set_shader_parameter("shown", k)
		_gmat.set_shader_parameter("shown", k)
		_route.visible = k > 0.5 and _route.mesh != null


func cursor(t: Vector2i) -> void:
	_place(_cursor, t, false)


func _place(m: MeshInstance3D, t: Vector2i, locked: bool) -> void:
	m.visible = t != Ground.NONE and ground.has(t)
	if m.visible:
		m.transform = seat(t).translated(Vector3(0.0, 0.012, 0.0))
		(m.material_override as ShaderMaterial).set_shader_parameter("bias", 0.08)
		(m.material_override as ShaderMaterial).set_shader_parameter("locked", 1.0 if locked else 0.0)


func _process(delta: float) -> void:
	_clock += delta
	if _live > 0.0:
		_live -= delta
		_write()


func _write() -> void:
	for i: int in range(_cells.size()):
		_mm.set_instance_custom_data(i, Color(float(_kind[i]), clampf(_clock - _born[i], 0.0, 9.0), float(_risk[i]), 0.0))


func route(tiles: Array, on: bool) -> void:
	if not on or tiles.size() < 2:
		_route.mesh = null
		_route_tiles = []
		return
	if tiles == _route_tiles:
		return
	_route_tiles = tiles.duplicate()
	var pts: PackedVector3Array = PackedVector3Array()
	for i: int in range(tiles.size()):
		var a: Vector3 = ground.center(tiles[i]) + Vector3(0.0, 0.06, 0.0)
		if i > 0 and i < tiles.size() - 1:       # round the corners
			var prev: Vector3 = ground.center(tiles[i - 1]) + Vector3(0.0, 0.06, 0.0)
			var next: Vector3 = ground.center(tiles[i + 1]) + Vector3(0.0, 0.06, 0.0)
			for k: int in range(5):
				var t: float = float(k) / 4.0
				var p: Vector3 = a.lerp(prev, 0.36 * (1.0 - t)) if t < 0.5 else a.lerp(next, 0.36 * t)
				var q: Vector3 = a.lerp(prev, 0.36).lerp(a, t).lerp(a.lerp(next, 0.36), t)
				pts.append(q if a.distance_to(p) < 9.0 else p)
		else:
			pts.append(a)
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	var run: float = 0.0
	var tip: Vector3 = pts[pts.size() - 1]
	var aim: Vector3 = (tip - pts[pts.size() - 2])
	aim.y = 0.0
	aim = aim.normalized()
	for i: int in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		if i == pts.size() - 1:
			b -= aim * 0.16
		var side: Vector3 = Vector3(-(b - a).z, 0.0, (b - a).x).normalized() * 0.13
		var n: float = a.distance_to(b)
		for v: Array in [[a - side, run, 0.0], [b - side, run + n, 0.0], [b + side, run + n, 1.0], [a - side, run, 0.0], [b + side, run + n, 1.0], [a + side, run, 1.0]]:
			verts.append(v[0])
			uvs.append(Vector2(v[1], v[2]))
			cols.append(Color.BLACK)
		run += n
	var wing: Vector3 = Vector3(-aim.z, 0.0, aim.x) * 0.26
	for v: Vector3 in [tip + aim * 0.20, tip - aim * 0.16 - wing, tip - aim * 0.16 + wing]:
		verts.append(v)
		uvs.append(Vector2(run + 1.0, 0.5))
		cols.append(Color(1, 1, 1))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_route.mesh = mesh
	_route.visible = _shown > 0.5
