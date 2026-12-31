extends Node3D
## Heraldry and roads laid on the floor for as long as they are true: the anchor on the pier, the amber frame of the winch, the way of each
## wagon (dots), what it will drive at the end of this turn (a line with a wheel at its end), and whoever stands in its way.
## Everything about the wagons comes from battle.escort_preview(); nothing is worked out here.

const Ground := preload("res://scenes/map_v8_hd2d/field/play/ground.gd")
const PANE: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/sign.gdshader")
const LANE: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/lane.gdshader")
const HIDDEN: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/lane_hidden.gdshader")
const L_OVERLAY: int = 2
const GOAL: int = 1
const LEVER: int = 2
const DECK: int = 3
const WHEEL: int = 4
const BARRED: int = 5
const WAVE: int = 6                 ## somebody will step in here: corners of light that close in
## Every wagon has its colour: on the floor, on its cover, on its ring.
const TONES: Dictionary = {"wagon1": Color(1.0, 0.70, 0.20), "wagon2": Color(0.28, 0.93, 0.74)}
const ASIDE: Dictionary = {"wagon1": 0.15, "wagon2": -0.15}          ## the two ways lie side by side in one street

var ground: Ground
var goals: Array = []
var lever: Vector2i
var deck: Array = []
var plans: Dictionary = {}           ## the last escort_preview()
var preview: bool = false:           ## the chosen one could move the bridge now: its four tiles light up
	set(v):
		if v != preview:
			preview = v
			_lay()
var threatened: bool = false:        ## an enemy stands close to the pier
	set(v):
		if v != threatened:
			threatened = v
			_lay()
var warnings: Array = []             ## reinforcements that are announced, as the rules write them
var turn: int = 1
var _gone: Dictionary = {}           ## wagons that are rolling now
var _where: Dictionary = {}          ## wagon -> tile it stands on
var _blockers: Dictionary = {}       ## wagon -> tile of whoever is in its way
var _panes: Array[MeshInstance3D] = []
var _lanes: Dictionary = {}


func setup(g: Ground, goals_: Array, lever_: Vector2i, deck_: Array) -> void:
	ground = g
	goals = goals_
	lever = lever_
	deck = deck_
	for id: String in TONES:
		var mi: MeshInstance3D = MeshInstance3D.new()
		var mat: ShaderMaterial = ShaderMaterial.new()
		var far: ShaderMaterial = ShaderMaterial.new()
		mat.shader = LANE
		far.shader = HIDDEN
		mat.render_priority = 2
		far.render_priority = 2
		for m: ShaderMaterial in [mat, far]:
			m.set_shader_parameter("tone", _rgb(TONES[id]))
		mat.next_pass = far
		mi.material_override = mat
		mi.layers = L_OVERLAY
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_lanes[id] = mi
	_lay()


static func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


## What the rules say now. blockers: wagon -> tile of the one who bars it.
func plan(preview_: Dictionary, blockers: Dictionary) -> void:
	_gone = {}
	plans = preview_
	_blockers = blockers
	for id: String in _lanes:
		var p: Dictionary = plans.get(id, {})
		var on: bool = not p.is_empty() and not p["arrived"] and (p["route"] as Array).size() > 1
		(_lanes[id] as MeshInstance3D).mesh = _road(p["route"], (p["path"] as Array).size(), float(ASIDE[id])) if on else null
		((_lanes[id] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("faint", 0.55 if on and p["paused"] else 1.0)
	_lay()


## This one is rolling: its line would only trail behind it.
func leave(id: String) -> void:
	_gone[id] = true
	if _lanes.has(id):
		(_lanes[id] as MeshInstance3D).mesh = null
	_lay()


## What is announced now, straight from a battle state.
func warn(list: Array, now: int) -> void:
	warnings = list.filter(func(w: Dictionary) -> bool: return w["type"] == "reinforcement")
	turn = now
	_lay()


## One more has just been announced; the state itself comes when the staging is over.
func add_warning(e: Dictionary) -> void:
	come(e["unit"])
	warnings.append(e)
	_lay()


## This one has arrived.
func come(id: String) -> void:
	warnings = warnings.filter(func(w: Dictionary) -> bool: return w["unit"] != id)
	_lay()


func clear() -> void:
	warnings = []
	plans = {}
	for id: String in _lanes:
		(_lanes[id] as MeshInstance3D).mesh = null
	_lay()


## Everything that is marked now (checks): [centre, kind, width, tone, faint, alarm]
func marks() -> Array:
	var out: Array = []
	if goals.is_empty():
		return out
	var mid: Vector3 = Vector3.ZERO
	for t: Vector2i in goals:
		mid += ground.center(t) / float(goals.size())
	out.append([mid, GOAL, 2.0, Color(1.0, 0.82, 0.42), 1.0, 1.0 if threatened else 0.0])
	out.append([ground.center(lever), LEVER, 1.0, Color.WHITE, 1.0, 0.0])
	if preview:
		var c: Vector3 = Vector3.ZERO
		for t: Vector2i in deck:
			c += Vector3(float(t.x) + 0.5, 0.06, float(t.y) + 0.5) / float(deck.size())
		out.append([c, DECK, 2.0, Color.WHITE, 1.0, 0.0])
	for id: String in plans:
		var p: Dictionary = plans[id]
		if p["arrived"] or _gone.has(id):
			continue
		if (p["path"] as Array).size() > 1:
			out.append([ground.center(p["to"]), WHEEL, 0.66, TONES.get(id, Color.WHITE), 1.0, 0.0])
		if _blockers.has(id):
			out.append([ground.center(_blockers[id]), BARRED, 0.92, Color.WHITE, 1.0, 0.0])
	for w: Dictionary in warnings:
		for t: Vector2i in w["area"]:
			out.append([ground.center(t), WAVE, 1.0, Color(1.0, 0.24, 0.42), 1.0, 0.0])
	return out


func _lay() -> void:
	if ground == null:
		return
	var list: Array = marks()
	while _panes.size() < list.size():
		var p: MeshInstance3D = MeshInstance3D.new()
		var quad: PlaneMesh = PlaneMesh.new()
		quad.size = Vector2.ONE
		p.mesh = quad
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = PANE
		p.material_override = mat
		p.layers = L_OVERLAY
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_panes.append(p)
	for i: int in range(_panes.size()):
		var p: MeshInstance3D = _panes[i]
		p.visible = i < list.size()
		if not p.visible:
			continue
		var m: Array = list[i]
		p.transform = Transform3D(Basis.from_scale(Vector3(m[2], 1.0, m[2])), (m[0] as Vector3) + Vector3(0.0, 0.05, 0.0))
		var mat: ShaderMaterial = p.material_override
		mat.render_priority = 3 if m[1] in [WHEEL, BARRED] else 1
		mat.set_shader_parameter("kind", m[1])
		mat.set_shader_parameter("tone", _rgb(m[3]))
		mat.set_shader_parameter("faint", m[4])
		mat.set_shader_parameter("alarm", m[5])


## A ribbon along the middle of the tiles, moved a little to one side, with rounded corners. The first `next` tiles are drawn whole.
func _road(route: Array, next: int, aside: float) -> ArrayMesh:
	var pts: PackedVector3Array = PackedVector3Array()
	var part: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(route.size()):
		var c: Vector3 = _over(route[i])
		var one: float = 1.0 if i < next and next > 1 else 0.0
		if i == 0 or i == route.size() - 1:
			pts.append(c)
			part.append(one)
			continue
		var a: Vector3 = _over(route[i - 1])
		var b: Vector3 = _over(route[i + 1])
		if (c - a).normalized().dot((b - c).normalized()) > 0.9:
			pts.append(c)
			part.append(one)
			continue
		for k: int in range(5):
			var t: float = float(k) / 4.0
			pts.append(a.lerp(c, 0.62).lerp(c, t).lerp(c.lerp(b, 0.38), t))
			part.append(one)
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	var run: float = 0.0
	var sides: PackedVector3Array = PackedVector3Array()
	for i: int in range(pts.size()):
		var d: Vector3 = pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		d.y = 0.0
		d = d.normalized()
		sides.append(Vector3(-d.z, 0.0, d.x))
	for i: int in range(1, pts.size()):
		var a: Vector3 = pts[i - 1] + sides[i - 1] * aside
		var b: Vector3 = pts[i] + sides[i] * aside
		var n: float = a.distance_to(b)
		var w: float = 0.10
		var col: Color = Color(part[i], 0.0, 0.0)
		for v: Array in [[a - sides[i - 1] * w, run, 0.0], [b - sides[i] * w, run + n, 0.0], [b + sides[i] * w, run + n, 1.0], [a - sides[i - 1] * w, run, 0.0], [b + sides[i] * w, run + n, 1.0], [a + sides[i - 1] * w, run, 1.0]]:
			verts.append(v[0])
			uvs.append(Vector2(v[1], v[2]))
			cols.append(col)
		run += n
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


func _over(t: Vector2i) -> Vector3:
	return Vector3(float(t.x) + 0.5, maxf(ground.height(t), 0.0) + 0.055, float(t.y) + 0.5)
