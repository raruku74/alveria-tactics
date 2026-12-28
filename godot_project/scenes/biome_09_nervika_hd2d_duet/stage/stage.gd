extends Node3D
## The village as a picture: snow, lake, buildings, trees, sun, lamps, fire, falling snow. It shows states, it never decides them: board.gd
## owns the rules, the main scene passes the state on.

const Look := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/look.gd")
const Mirror := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/mirror.gd")
const Kit := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/kit.gd")
const Cuts := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/cuts.gd")
const L_WORLD: int = 1
const L_OVERLAY: int = 2
const SHADOW_MAP: int = 2048         ## normal; light mode halves it
const FLAKES: int = 1500

var sun: DirectionalLight3D = DirectionalLight3D.new()
var hour: float = 0.0
var level: float = -0.06             ## the surface of the ice, metres
var mirror: Mirror
var cuts: Cuts = Cuts.new()          ## buildings: windows round hidden figures
var crowns: Cuts = Cuts.new()        ## trees: asked only who stands behind them
var phone: bool = false

var _env: Environment = Environment.new()
var _lake: MeshInstance3D
var _snowfall: MultiMeshInstance3D
var _curtains: Array[MeshInstance3D] = []    ## the hint of northern lights
var _spare: Array[MeshInstance3D] = []       ## small litter that light mode leaves out
var _outer: Array[MeshInstance3D] = []       ## shadows of the houses round the board: off on phones and in light mode
var _near: Array[ShaderMaterial] = []        ## everything that may come close to the camera fades there
var _crowns: Array[ShaderMaterial] = []      ## foliage opens round a hidden figure
var _low: bool = false


func build(m: Mirror) -> void:
	mirror = m
	level = float(Look.stage["level"])
	Kit.sun_and_sky(self, sun, _env)
	_solids()
	_ice()
	_lamps()
	_flakes()
	_lights_of_the_north()
	set_hour(0.0)


func _mesh(mesh: Mesh, mat: Material, parent: Node3D, shadow: bool, layer: int = L_WORLD) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = layer
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _solids() -> void:
	var home: Node3D = Node3D.new()
	home.name = "Village"
	add_child(home)
	var pack: Resource = load(Look.HOME + "res/village.res")
	var plain: StandardMaterial3D = StandardMaterial3D.new()
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	var whole: Dictionary = {}
	var below: Dictionary = {}
	for id: String in ["matter", "cloth", "snow", "field", "rime", "leaf", "flame", "smoke"]:
		whole[id] = Look.make(id)
		if id in ["matter", "cloth", "leaf"]:
			below[id] = Look.make(id + "_below")
	(whole["flame"] as ShaderMaterial).render_priority = 9
	(whole["smoke"] as ShaderMaterial).render_priority = 20
	below["flame"] = whole["flame"]
	var edge: ShaderMaterial = Look.make("matter_cut")             # things at the near rim that may stand before the camera
	_near.append_array([edge, whole["leaf"], whole["cloth"], whole["snow"]])
	_crowns.append_array([whole["leaf"], whole["snow"]])
	var bodies: Dictionary = pack.get_meta("bodies")
	for id: String in bodies:
		if id == "leaf":
			crowns.admit("leaf", bodies[id])
		else:
			cuts.admit(id, bodies[id])
	var opened: Dictionary = {}
	for rec: Dictionary in pack.get_meta("meshes"):
		var mesh: Mesh = rec["mesh"]
		var kind: String = rec["material"]
		if kind == "shade":                                          # plain bodies that only throw shadows
			var s: MeshInstance3D = _mesh(mesh, plain, home, true)
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			s.name = String(rec["name"])
			if rec["group"] == "shadefar":
				_outer.append(s)
			continue
		if String(rec["group"]).begins_with("field"):
			kind = "field"
		var mat: ShaderMaterial = whole.get(kind)
		if rec["cut"] != "" and kind in ["matter", "rime", "cloth"]:
			var key: String = rec["cut"] + "/" + kind
			if not opened.has(key):
				opened[key] = Look.make("matter_cut" if kind == "matter" else kind)
				cuts.add(rec["cut"], opened[key])
				_near.append(opened[key])
			mat = opened[key]
		elif rec["group"] == "world" and (mesh.get_aabb().end.z > 11.0 or mesh.get_aabb().position.x < 4.0):
			mat = edge
		var over: bool = kind in ["flame", "smoke"]
		var mi: MeshInstance3D = _mesh(mesh, mat, home, rec["cast"] == 1, L_OVERLAY if over else L_WORLD)
		mi.name = String(rec["name"])
		if kind == "smoke":
			mi.extra_cull_margin = 1.0
		if rec["spare"] == 1:
			_spare.append(mi)
		if below.has(kind) and (rec["mirror"] == 1 or kind == "flame"):
			mirror.copy(mesh, below[kind], Transform3D.IDENTITY)


## Models dropped below the node "Guests" get materials that follow light, cut and mirror of the stage.
func take_guests(holder: Node3D) -> void:
	holder.reparent(self, false)
	for g: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		if g.mesh == null:
			continue
		var twin: MeshInstance3D = mirror.copy(g.mesh, null, g.global_transform)
		for i: int in range(g.mesh.get_surface_count()):
			var from: Material = g.get_active_material(i)
			if from is ShaderMaterial:
				continue
			var p: Dictionary = {}
			if from is BaseMaterial3D:
				var b: BaseMaterial3D = from
				p = {"color": b.albedo_color, "cut": b.alpha_scissor_threshold if b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.0}
				if b.albedo_texture != null:
					p["color_tex"] = b.albedo_texture
				if b.normal_enabled and b.normal_texture != null:
					p["normal_tex"] = b.normal_texture
					p["relief"] = b.normal_scale
				if b.emission_enabled:
					p["glow"] = b.emission * b.emission_energy_multiplier
					if b.emission_texture != null:
						p["glow_map"] = b.emission_texture
			var m: ShaderMaterial = Look.make("guest", p)
			_near.append(m)
			g.set_surface_override_material(i, m)
			twin.set_surface_override_material(i, Look.make("guest_below", p))


func _ice() -> void:
	_lake = Kit.ice_plane(Rect2(-560.0, -640.0, 1180.0, 730.0), level, mirror)
	add_child(_lake)


# --- where feet go ---------------------------------------------------------------------------------------------------------------

func stand(t: Vector2i) -> Vector3:
	return Look.vec(Look.stage["stands"].get("%d,%d" % [t.x, t.y], [float(t.x) + 0.5, level, float(t.y) + 0.5]))


## The plane of a tile pane: height in the middle, slope along x, slope along z.
func seat(t: Vector2i) -> Vector3:
	return Look.vec(Look.stage["seats"].get("%d,%d" % [t.x, t.y], [level, 0.0, 0.0]))


# --- lamps, snow, northern lights ------------------------------------------------------------------------------------------------------------

func _lamps() -> void:
	for l: Array in Look.stage["lamps"]:               # position, strength, radius of the glass
		var mi: MeshInstance3D = Kit.halo(Look.vec(l), float(l[3]), float(l[4]))
		add_child(mi)
		if mi.position.z > 1.0 and mi.position.y < 9.0:
			mirror.copy(mi.mesh, mi.material_override, Transform3D(Basis.IDENTITY, mi.position))


func _flakes() -> void:
	_snowfall = Kit.snowfall(FLAKES)
	add_child(_snowfall)


func _lights_of_the_north() -> void:
	for c: Array in [[Vector3(-40.0, 58.0, -600.0), 520.0, 230.0, 0.0], [Vector3(300.0, 96.0, -620.0), 420.0, 190.0, 3.7]]:
		var mi: MeshInstance3D = Kit.aurora(c[0], c[1], c[2], c[3])
		_curtains.append(mi)
		add_child(mi)


# --- states --------------------------------------------------------------------------------------------------------------------

## Everything that depends on where the camera stands: sharp shadows, the air, the dust round it, what fades close by.
func follow(at: Vector3, reach: float, raise: float) -> void:
	sun.directional_shadow_max_distance = clampf(reach * 1.25 + 15.0, 24.0, 62.0)
	Look.set_all("haze_from", lerpf(reach + 12.0, 26.0, raise))
	Kit.snow_round(_snowfall, at, reach)
	for n: ShaderMaterial in _near:
		n.set_shader_parameter("close_by", lerpf(maxf(1.4, reach * 0.36), 3.4, raise))


func set_hour(h: float) -> void:
	hour = h
	Look.set_hour(h)
	Kit.turn(sun)
	(_snowfall.material_override as ShaderMaterial).set_shader_parameter("amount", Look.now["flake_amount"])
	for c: MeshInstance3D in _curtains:
		c.visible = (Look.now["aurora"] as Vector3).y > 0.004


## Light mode: a shadow map of 1024, no small litter, no mirror picture (the ice keeps sky, cracks and depth), fewer flakes.
func set_low(on: bool) -> void:
	_low = on
	for m: MeshInstance3D in _spare:
		m.visible = not on
	for m: MeshInstance3D in _outer:
		m.visible = not on and not phone
	_snowfall.multimesh.visible_instance_count = FLAKES / 3 if on else (FLAKES * 2 / 3 if phone else FLAKES)
	mirror.set_on(not on)
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_MAP / 2 if on else SHADOW_MAP, true)


func set_peek(spots: PackedVector4Array) -> void:
	spots.resize(6)
	for m: ShaderMaterial in _crowns:
		m.set_shader_parameter("peek", spots)


func _process(_delta: float) -> void:
	var t: float = float(Time.get_ticks_msec()) * 0.001
	Look.set_all("lamp_light", (Look.now["lamp"] as Vector3) * float(Look.now["lamp_power"]) * (0.97 + 0.03 * sin(t * 2.3) + 0.015 * sin(t * 7.1)))
