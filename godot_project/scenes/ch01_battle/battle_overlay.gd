class_name BattleOverlay
extends Node3D

## Draws the prototype's `overlays_changed` layers on the 3D ground, one mesh per kind of area.

const SHADER: Shader = preload("res://shaders/hd2d_tactical_overlay.gdshader")
const NONE: Vector2i = Vector2i(-1, -1)
const LIFT: float = 0.022
const PATH_WIDTH: float = 0.20

## kind -> [style, fill, colour, accent, render priority]
const KINDS: Dictionary = {
	"danger": [1, 0.0, Color(0.62, 0.10, 0.34, 0.80), Color(0.96, 0.32, 0.48), -6],
	"move": [0, 0.34, Color(0.13, 0.42, 1.0), Color(0.62, 0.90, 1.0), -5],
	"canto": [0, 0.30, Color(0.10, 0.70, 0.92), Color(0.62, 1.0, 1.0), -5],
	"range": [0, 0.34, Color(1.0, 0.16, 0.13), Color(1.0, 0.62, 0.46), -4],
	"heal": [0, 0.34, Color(0.14, 0.86, 0.36), Color(0.70, 1.0, 0.70), -4],
	"squad": [3, 0.0, Color(1.0, 0.44, 0.10), Color(1.0, 0.86, 0.40), -3],
	"warning": [2, 0.0, Color(1.0, 0.07, 0.07), Color(1.0, 0.82, 0.30), -2],
	"goal": [3, 0.22, Color(0.30, 0.72, 1.0), Color(0.92, 1.0, 1.0), -2],
	"target": [3, 0.26, Color(1.0, 0.16, 0.10), Color(1.0, 0.92, 0.66), -1],
	"path": [4, 0.0, Color(0.30, 0.66, 1.0), Color(1.0, 1.0, 1.0), -1],
}

var map: DioramaMapData
var _meshes: Dictionary[String, MeshInstance3D] = {}


func setup(map_data: DioramaMapData) -> void:
	map = map_data
	for kind: String in KINDS:
		var k: Array = KINDS[kind]
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("style", k[0])
		mat.set_shader_parameter("fill", k[1])
		mat.set_shader_parameter("color", k[2])
		mat.set_shader_parameter("accent", k[3])
		mat.render_priority = k[4]
		if kind == "warning":
			var behind: ShaderMaterial = ShaderMaterial.new()
			behind.shader = preload("res://shaders/hd2d_tactical_alarm_hidden.gdshader")
			behind.set_shader_parameter("color", k[2])
			behind.set_shader_parameter("accent", k[3])
			behind.render_priority = k[4]
			mat.next_pass = behind
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = kind.capitalize()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 2
		add_child(mi)
		_meshes[kind] = mi


func show_layers(layers: Dictionary, goal: Vector2i) -> void:
	var locked: bool = layers["origin_locked"]
	var move: Dictionary = layers["move"]
	var reach: Dictionary = layers["range"]
	var target: Vector2i = layers["target"]
	var walk: Dictionary = {}
	var hit: Dictionary = {}
	# Before a destination is chosen, blue tiles win; afterwards the reach from that tile does.
	for t: Vector2i in move:
		if not (locked and reach.has(t)):
			walk[t] = true
	for t: Vector2i in reach:
		if not walk.has(t):
			hit[t] = true
	var healing: bool = layers["healing"]
	_area("danger", layers["danger"])
	_area("move", walk)
	_area("canto", layers["canto"])
	_area("range", {} if healing else hit)
	_area("heal", hit if healing else {})
	_area("squad", layers["squad"])
	_area("warning", layers["warnings"])
	_area("goal", {goal: true} if goal != NONE else {})
	_area("target", {target: true} if target != NONE else {})
	(_meshes["target"].material_override as ShaderMaterial).set_shader_parameter("color", Color(0.15, 0.9, 0.35) if healing else KINDS["target"][2])
	var tiles: Array[Vector2i] = []
	tiles.assign(layers["path"])
	if layers["canto_to"] != NONE:
		tiles.append(layers["canto_to"])
	_path(tiles)


func shown(kind: String) -> int:
	return int(_meshes[kind].get_meta("tiles", 0))


func _area(kind: String, tiles: Dictionary) -> void:
	var mi: MeshInstance3D = _meshes[kind]
	mi.set_meta("tiles", tiles.size())
	mi.visible = not tiles.is_empty()
	if tiles.is_empty():
		mi.mesh = null
		return
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t: Vector2i in tiles:
		if not map.in_bounds(t):
			continue
		var open: Color = Color(
			float(not tiles.has(t + Vector2i.UP)), float(not tiles.has(t + Vector2i.RIGHT)),
			float(not tiles.has(t + Vector2i.DOWN)), float(not tiles.has(t + Vector2i.LEFT)))
		var strips: Array[Vector4] = DioramaTileSurface.strips(map, t)
		var total: float = 0.0
		for s: Vector4 in strips:
			total += Vector2(s.z - s.x, s.w - s.y).length()
		var run: float = 0.0
		for s: Vector4 in strips:
			var v0: float = run / total
			run += Vector2(s.z - s.x, s.w - s.y).length()
			var out: Vector3 = Vector3(0.0, 0.0, LIFT) if is_equal_approx(s.x, s.z) else Vector3(0.0, LIFT, 0.0)
			_quad(st, float(t.x), float(t.x) + 1.0, s, v0, run / total, open, out)
	mi.mesh = st.commit()


func _quad(st: SurfaceTool, x0: float, x1: float, s: Vector4, v0: float, v1: float, c: Color, out: Vector3) -> void:
	var p: Array[Vector3] = [Vector3(x0, s.y, s.x), Vector3(x1, s.y, s.x), Vector3(x1, s.w, s.z), Vector3(x0, s.w, s.z)]
	var uv: Array[Vector2] = [Vector2(0.0, v0), Vector2(1.0, v0), Vector2(1.0, v1), Vector2(0.0, v1)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(c)
		st.set_uv(uv[i])
		st.add_vertex(p[i] + out)


## A dashed ribbon with an arrow head that climbs along the same line the unit will walk.
func _path(tiles: Array[Vector2i]) -> void:
	var mi: MeshInstance3D = _meshes["path"]
	mi.set_meta("tiles", tiles.size())
	mi.visible = tiles.size() > 1
	if tiles.size() < 2:
		mi.mesh = null
		return
	var pts: PackedVector3Array = DioramaTileSurface.walk_line(map, tiles)
	for i: int in range(pts.size()):
		var on_ramp: bool = map.is_ramp(Vector2i(floori(pts[i].x), floori(pts[i].z - 0.001))) or map.is_ramp(Vector2i(floori(pts[i].x), floori(pts[i].z + 0.001)))
		pts[i] += Vector3(0.0, 0.14 if on_ramp else 0.05, 0.06 if on_ramp else 0.0)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run: float = 0.0
	for i: int in range(pts.size() - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		if i == pts.size() - 2:
			b = b.move_toward(a, 0.20)
		var along: Vector3 = b - a
		if along.length() < 0.001:
			continue
		var flat: Vector3 = Vector3(along.x, 0.0, along.z)
		var side: Vector3 = Vector3.RIGHT if flat.length() < 0.05 else flat.normalized().cross(Vector3.UP)
		var w: Vector3 = side * PATH_WIDTH * 0.5
		var u0: float = run
		run += along.length()
		var tip: Vector3 = along.normalized() * PATH_WIDTH * 0.36
		_ribbon(st, a - tip, b + tip, w, u0, run)
		if i == pts.size() - 2:
			for c: Array in [[b - w * 2.6, 0.12], [b + w * 2.6, 0.88], [pts[i + 1], 0.5]]:
				st.set_uv(Vector2(0.0, 0.5))
				st.add_vertex((c[0] as Vector3) + Vector3(0.0, 0.004, 0.0))
	mi.mesh = st.commit()


func _ribbon(st: SurfaceTool, a: Vector3, b: Vector3, w: Vector3, u0: float, u1: float) -> void:
	var p: Array[Vector3] = [a - w, b - w, b + w, a + w]
	var uv: Array[Vector2] = [Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uv[i])
		st.add_vertex(p[i])
