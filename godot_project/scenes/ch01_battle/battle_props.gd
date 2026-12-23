class_name BattleProps
extends Node3D

## Scenery that the battle changes: the wooden barricade and the east chest. Each has two complete looks,
## and sync() simply shows the one that matches a snapshot, so a rewind restores them exactly.

const OBSTACLE_PROP: Dictionary = {Vector2i(9, 5): "barricade_e"}
const CHEST_PROP: Dictionary = {Vector2i(11, 1): "chest_east"}
const LID_CUT: float = 0.56

var fx: BattleFx
var _map: DioramaMapData
var _placer: DioramaPropPlacer
var _whole: Dictionary[Vector2i, Node3D] = {}
var _rubble: Dictionary[Vector2i, Node3D] = {}
var _chests: Dictionary[Vector2i, Dictionary] = {}


func setup(map: DioramaMapData, placer: DioramaPropPlacer, effects: BattleFx) -> void:
	_map = map
	_placer = placer
	fx = effects
	for t: Vector2i in OBSTACLE_PROP:
		_whole[t] = placer.instances[OBSTACLE_PROP[t]]
		_rubble[t] = _make_rubble(t)
	for t: Vector2i in CHEST_PROP:
		_chests[t] = _make_open_chest(placer.instances[CHEST_PROP[t]])


func sync(snapshot: Dictionary) -> void:
	for t: Vector2i in _whole:
		_show_barricade(t, (snapshot["obstacles"] as Dictionary).has(t))
	for t: Vector2i in _chests:
		_set_lid(t, 0.0 if (snapshot["chests"] as Dictionary).has(t) else 1.0)


func barricade_standing(t: Vector2i) -> bool:
	return _whole.has(t) and _whole[t].visible


func chest_open(t: Vector2i) -> bool:
	return _chests.has(t) and float(_chests[t]["open"]) > 0.5


func break_barricade(t: Vector2i) -> void:
	var at: Vector3 = _map.tile_center(t) + Vector3(0.0, 0.40, 0.0)
	_show_barricade(t, false)
	fx.shards(at, Color(0.44, 0.27, 0.15), 18, Vector3(0.30, 0.055, 0.075), 4.2)
	fx.shards(at, Color(0.66, 0.44, 0.25), 12, Vector3(0.14, 0.04, 0.05), 5.0)
	fx.sparks(at, Color(0.86, 0.68, 0.46), 18, 1.7)


func open_chest(t: Vector2i) -> void:
	if not _chests.has(t):
		return
	var at: Vector3 = _map.tile_center(t) + Vector3(0.0, 0.45, 0.0)
	var tw: Tween = create_tween()
	tw.tween_method(func(k: float) -> void: _set_lid(t, k), 0.0, 1.0, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_chests[t]["tween"] = tw
	fx.motes(at, Color(1.0, 0.84, 0.42), 22)
	fx.flash(at + Vector3(0.0, 0.25, 0.2), Color(1.0, 0.80, 0.40), 3.2, 2.6, 0.8)


func _show_barricade(t: Vector2i, standing: bool) -> void:
	_whole[t].visible = standing
	_rubble[t].visible = not standing


## The same prop crushed flat plus two tilted halves: reads as wreckage and leaves the tile open.
func _make_rubble(t: Vector2i) -> Node3D:
	var holder: Node3D = Node3D.new()
	add_child(holder)
	var home: Node3D = _placer.world
	_placer.world = holder
	var c: Vector3 = _map.tile_center(t)
	var look: Dictionary = {"albedo_tint": Color(0.52, 0.46, 0.44)}
	_placer.spawn("prop_wooden_barricade_01", c + Vector3(-0.10, 0.0, 0.05), Vector3(0.92, 0.13, 0.95), 24.0, look)
	_placer.spawn("prop_wooden_barricade_01", c + Vector3(0.30, 0.0, -0.22), Vector3(0.42, 0.22, 0.46), -48.0, look)
	_placer.world = home
	holder.visible = false
	return holder


func _make_open_chest(chest: Node3D) -> Dictionary:
	var body: Array[ShaderMaterial] = []
	var box: AABB = AABB()
	var local_cut: float = 0.0
	for node: Node in chest.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		var a: AABB = mi.get_aabb()
		local_cut = a.position.y + a.size.y * LID_CUT
		var world_box: AABB = mi.global_transform * a
		box = world_box if not box.has_surface() else box.merge(world_box)
		for s: int in range(mi.mesh.get_surface_count()):
			body.append(mi.get_surface_override_material(s) as ShaderMaterial)
	var hinge: Vector3 = Vector3(box.get_center().x, box.position.y + box.size.y * LID_CUT, box.position.z + box.size.z * 0.10)
	var pivot: Node3D = Node3D.new()
	pivot.position = hinge
	add_child(pivot)
	var lid: Node3D = chest.duplicate() as Node3D
	pivot.add_child(lid)
	lid.global_transform = chest.global_transform
	for node: Node in lid.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		for s: int in range(mi.mesh.get_surface_count()):
			var m: ShaderMaterial = mi.get_surface_override_material(s).duplicate() as ShaderMaterial
			m.set_shader_parameter("local_keep_y", Vector2(local_cut, 1000.0))
			mi.set_surface_override_material(s, m)
	# Dark hollow with a last glint of gold, seen once the lid is up
	var hollow: MeshInstance3D = MeshInstance3D.new()
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(box.size.x * 0.84, box.size.z * 0.74)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.050, 0.026, 0.022)
	quad.material = mat
	hollow.mesh = quad
	hollow.position = Vector3(box.get_center().x, hinge.y - 0.015, box.get_center().z)
	hollow.layers = 2
	add_child(hollow)
	return {"body": body, "cut": local_cut, "pivot": pivot, "hollow": hollow, "open": 0.0}


func _set_lid(t: Vector2i, k: float) -> void:
	var c: Dictionary = _chests[t]
	c["open"] = k
	var split: bool = k > 0.001
	for m: ShaderMaterial in c["body"]:
		m.set_shader_parameter("local_keep_y", Vector2(-1000.0, c["cut"] if split else 1000.0))
	(c["pivot"] as Node3D).visible = split
	(c["hollow"] as Node3D).visible = split
	(c["pivot"] as Node3D).rotation_degrees.x = -104.0 * k


func cancel_tweens() -> void:
	for t: Vector2i in _chests:
		var tw: Tween = _chests[t].get("tween")
		if tw != null and tw.is_valid():
			tw.kill()
