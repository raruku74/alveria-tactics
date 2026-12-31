extends "res://scenes/map_v8_hd2d/field/play/actor.gd"
## A covered wagon: a solid model that takes the place of a drawn figure. It turns smoothly towards its way, its wheels roll as far as it
## moves, and everything the staging asks of a figure (flash, thin, dissolve, lean) works here, too.

const WOOD: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/wagon.gdshader")
const SHAPE: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/wagon_hidden.gdshader")
const HULL: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/wagon_hull.gdshader")
const SHOWS: Color = Color(1.0, 0.56, 0.05)     ## both wagons behind a house; the band and the ring tell which one
const RADIUS: float = 0.150
const AXLES: Array[Vector3] = [Vector3(0.245, 0.158, 0.265), Vector3(0.245, 0.158, -0.265), Vector3(-0.245, 0.158, 0.265), Vector3(-0.245, 0.158, -0.265)]
const BOX: AABB = AABB(Vector3(-0.46, 0.0, -0.30), Vector3(0.96, 0.82, 0.60))
const TURN: float = 5.5                ## how eagerly it follows its heading

var band: Color = Color.WHITE
var waiting: bool = false              ## told to stand still
var heading: float = 0.0               ## where the shaft should point: turn round the vertical axis, 0 = east
var rolling: bool = false              ## the director drives it: it follows the way at once
var _hull: ShaderMaterial = ShaderMaterial.new()
var _wheels: Array[Node3D] = []
var _model: Node3D = Node3D.new()
var _roll: float = 0.0
var _last: Vector3 = Vector3.INF
var _bump: float = 0.0
var _tilt: float = 0.0


## parts = stage.cart: wagon_body, wagon_cover, wagon_wheel -> meshes
func build(unit: RefCounted, parts: Dictionary, colour: Color) -> void:
	id = unit.id
	name = id.to_pascal_case()
	who = "wagon"
	team = unit.team
	title = str(unit.title)
	max_hp = int(unit.stats.hp)
	band = colour
	_clips = {}
	var pr: Array = Kit.stage["probe"]
	_mat = Kit.make(WOOD, {"probe_tex": load("res://scenes/map_v8_hd2d/res/probe.res"), "probe_rect": Vector4(pr[0], pr[1], pr[2], pr[3]), "band": band})
	_veil.shader = SHAPE
	_veil.set_shader_parameter("tone", SHOWS)
	_hull.shader = HULL
	_hull.render_priority = 4
	_veil.render_priority = 3
	_mat.next_pass = _veil
	add_child(_card)
	_card.add_child(_model)
	for part: String in ["wagon_body", "wagon_cover"]:
		for mesh: Mesh in parts[part]:
			_model.add_child(_piece(mesh))
	for at: Vector3 in AXLES:
		var w: Node3D = Node3D.new()
		w.position = at
		_model.add_child(w)
		for mesh: Mesh in parts["wagon_wheel"]:
			var p: MeshInstance3D = _piece(mesh)
			if at.z < 0.0:                         # the hub looks outwards on both sides
				p.rotation.y = PI
			w.add_child(p)
		_wheels.append(w)
	for unused: Node3D in [_body, _caster]:              # parts of a drawn figure; they stay in the tree so that they go with it
		unused.visible = false
		add_child(unused)
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(1.04, 0.74)
	_contact.mesh = quad
	var shade: ShaderMaterial = ShaderMaterial.new()
	shade.shader = CONTACT
	shade.render_priority = -5
	_contact.material_override = shade
	_contact.layers = L_OVERLAY
	_contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_contact)
	lift = 0.0
	clip = "idle"


func _piece(mesh: Mesh) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat
	mi.layers = L_ACTOR
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


func play(name_: String, _offset: float = 0.0) -> void:
	clip = name_


func length(_name: String) -> float:
	return 0.4


func mark(_mark: String, _name: String = "attack") -> float:
	return 0.2


func has_clip(_name: String) -> bool:
	return true


func _show() -> void:
	pass


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	if _last != Vector3.INF:
		var gone: Vector3 = position - _last
		if gone.length_squared() > 1e-9 and gone.length() < 1.0:
			_roll = fposmod(_roll + gone.length() / RADIUS, TAU)
			_bump = 1.0
	_last = position
	_bump = move_toward(_bump, 0.0, delta * 4.0)
	_model.rotation.y = lerp_angle(_model.rotation.y, heading, 1.0 - exp(-(11.0 if rolling else TURN) * delta))
	_model.rotation.x = _tilt + 0.014 * sin(_time * 17.0) * _bump
	_model.position.y = 0.006 * absf(sin(_time * 23.0)) * _bump
	_contact.rotation.y = _model.rotation.y
	for w: Node3D in _wheels:
		w.rotation.z = -_roll


## Look along d (metres on the ground). at_once: loading and rewinding.
func aim(d: Vector3, at_once: bool = false) -> void:
	if Vector2(d.x, d.z).length_squared() < 1e-6:
		return
	heading = atan2(-d.z, d.x)
	if at_once:
		_model.rotation.y = heading


func faces() -> float:
	return _model.rotation.y


func _seat() -> void:
	_card.position = shift + Vector3(0.0, lift, 0.0)
	_contact.position = Vector3(shift.x, 0.022, shift.z)


func chest() -> Vector3:
	return position + shift + Vector3(0.0, 0.46 + lift, 0.0)


## The solid body under this pixel of the world picture.
func covers(px: Vector2, camera: Camera3D) -> bool:
	var into: Transform3D = _model.global_transform.affine_inverse()
	return BOX.intersects_ray(into * camera.project_ray_origin(px), into.basis * camera.project_ray_normal(px)) != null


func set_masked(on: bool, shut: float) -> void:
	super(on, shut)                       # canvas is pale: it keeps its own light
	_mat.set_shader_parameter("self_fill", 0.56 + 0.12 * masked)
	_hull.set_shader_parameter("loud", loud)
	var over: Material = _hull if loud > 0.01 and _solid else null      # the outline costs nothing while nobody needs it
	if _veil.next_pass != over:
		_veil.next_pass = over


func set_spent(_on: bool) -> void:
	pass


func set_nudge(_px: Vector2) -> void:
	pass


func set_lean(texels: float) -> void:
	_tilt = clampf(texels, -9.0, 9.0) * 0.012


func set_dissolve(k: float) -> void:
	_mat.set_shader_parameter("dissolve", k)
	_solid = k < 0.35
	_veil.set_shader_parameter("tone", Color(SHOWS, 1.0 if k <= 0.0 else 0.0))
	_contact.visible = _solid


func afterimage(color: Color, seconds: float) -> void:
	var m: ShaderMaterial = _mat.duplicate() as ShaderMaterial
	m.next_pass = null
	m.set_shader_parameter("ghost_color", color)
	m.set_shader_parameter("ghost", 0.35)
	var g: Node3D = _model.duplicate() as Node3D
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = L_OVERLAY
	get_parent().add_child(g)
	g.global_transform = _model.global_transform.translated(-get_viewport().get_camera_3d().global_basis.z * 0.12)
	var tw: Tween = g.create_tween()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("ghost", k), 0.35, 1.0, seconds)
	tw.tween_callback(g.queue_free)


func sync(state: Dictionary, ground: RefCounted, weapon_family: String) -> void:
	super(state, ground, weapon_family)
	shown_acted = false
	rolling = false
	_last = position
