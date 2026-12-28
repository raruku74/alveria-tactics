extends Node3D
## The oasis as a picture: sand, walls, gate, pool, sun and lamps. It shows states, it never decides them: board.gd owns the rules, the
## main scene passes the state on.

const Look := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/look.gd")
const Mirror := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/mirror.gd")
const Kit := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/kit.gd")
const Cuts := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/cuts.gd")
const L_WORLD: int = 1
const L_OVERLAY: int = 2
const SHADOW_MAP: int = 2048         ## normal; light mode halves it
const DUST: int = 420

var sun: DirectionalLight3D = DirectionalLight3D.new()
var hour: float = 0.0
var level: float = -0.3              ## where the water stands, metres
var mirror: Mirror
var cuts: Cuts = Cuts.new()
var phone: bool = false

var _env: Environment = Environment.new()
var _pool: MeshInstance3D
var _dust: MultiMeshInstance3D
var _spare: Array[MeshInstance3D] = []       ## small litter that light mode leaves out
var _outer: Array[MeshInstance3D] = []       ## shadows of the houses round the board: off on phones and in light mode
var _near: Array[ShaderMaterial] = []        ## everything that may come close to the camera fades there
var _crowns: Array[ShaderMaterial] = []      ## foliage opens round a hidden figure
var _low: bool = false


func build(m: Mirror) -> void:
	mirror = m
	level = float(Look.stage["level"])
	cuts.setup(Look.stage["cuts"], Look.stage["boxes"])
	Kit.sun_and_sky(self, sun, _env)
	_solids()
	_water()
	_lamps()
	_motes()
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
	home.name = "Oasis"
	add_child(home)
	var plain: StandardMaterial3D = StandardMaterial3D.new()
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	var whole: Dictionary = {}
	var below: Dictionary = {}
	for id: String in ["matter", "tile", "cloth", "dune", "leaf"]:
		whole[id] = Look.make(id)
		if id != "dune":
			below[id] = Look.make(id + "_below")
	var edge: ShaderMaterial = Look.make("matter_cut")             # things at the near rim that may stand before the camera
	_near.append(edge)
	_near.append(whole["leaf"])
	_near.append(whole["cloth"])
	_crowns.append(whole["leaf"])
	var spring: ShaderMaterial = Look.make("spring")
	spring.render_priority = 8
	var opened: Dictionary = {}
	for rec: Dictionary in (load(Look.HOME + "res/oasis.res") as Resource).get_meta("meshes"):
		var mesh: Mesh = rec["mesh"]
		var kind: String = rec["material"]
		if kind == "shade":                                          # plain bodies that only throw shadows
			var s: MeshInstance3D = _mesh(mesh, plain, home, true)
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			s.name = String(rec["name"])
			if rec["group"] == "shadefar":
				_outer.append(s)
			continue
		var mat: ShaderMaterial = spring if kind == "spring" else whole.get(kind)
		if rec["cut"] != "":
			var key: String = rec["cut"] + "/" + kind
			if not opened.has(key):
				opened[key] = Look.make("cap" if kind == "cap" else ("cloth" if kind == "cloth" else kind + "_cut"))
				cuts.add(rec["cut"], opened[key])
				if kind != "cap":
					_near.append(opened[key])
			mat = opened[key]
		elif rec["group"] == "world" and (mesh.get_aabb().end.z > 11.0 or mesh.get_aabb().position.x < 4.0):
			mat = edge
		var mi: MeshInstance3D = _mesh(mesh, mat, home, rec["cast"] == 1, L_OVERLAY if kind == "spring" else L_WORLD)
		mi.name = String(rec["name"])
		if rec["spare"] == 1:
			_spare.append(mi)
		if rec["mirror"] == 1 and below.has(kind):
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


func _water() -> void:
	var r: Array = Look.stage["pool_rect"]
	var m: ShaderMaterial = Look.make("pool", {"mirror_tex": mirror.get_texture()})
	m.render_priority = -40
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(r[2], r[3])
	_pool = _mesh(plane, m, self, false, L_OVERLAY)
	_pool.name = "Pool"
	_pool.position = Vector3(float(r[0]) + float(r[2]) * 0.5, level, float(r[1]) + float(r[3]) * 0.5)


# --- where feet go ---------------------------------------------------------------------------------------------------------------

func stand(t: Vector2i) -> Vector3:
	return Look.vec(Look.stage["stands"].get("%d,%d" % [t.x, t.y], [float(t.x) + 0.5, level, float(t.y) + 0.5]))


## The plane of a tile pane: height in the middle, slope along x, slope along z.
func seat(t: Vector2i) -> Vector3:
	return Look.vec(Look.stage["seats"].get("%d,%d" % [t.x, t.y], [level, 0.0, 0.0]))


# --- lamps and dust ------------------------------------------------------------------------------------------------------------

func _lamps() -> void:
	for l: Array in Look.stage["lamps"]:               # position, strength, radius of the glass, cut it belongs to
		var size: float = 1.3 + 7.0 * float(l[4])
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2.ONE * size
		var m: ShaderMaterial = Look.make("halo", {"strength": 0.105 * float(l[3])})
		m.render_priority = 30
		if String(l[5]) != "":
			cuts.add(l[5], m)
		var mi: MeshInstance3D = _mesh(quad, m, self, false, L_OVERLAY)
		mi.position = Look.vec(l)
		mi.name = "Halo"
		if mi.position.z > 2.0 and mi.position.y < 9.0:
			mirror.copy(quad, m, Transform3D(Basis.IDENTITY, mi.position))


func _motes() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = DUST
	for i: int in range(DUST):
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	_dust = MultiMeshInstance3D.new()
	_dust.name = "Dust"
	_dust.multimesh = mm
	var m: ShaderMaterial = Look.make("dust")
	m.render_priority = 25
	_dust.material_override = m
	_dust.layers = L_OVERLAY
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.custom_aabb = AABB(Vector3(-60, -10, -60), Vector3(160, 40, 160))
	add_child(_dust)


# --- states --------------------------------------------------------------------------------------------------------------------

## Everything that depends on where the camera stands: sharp shadows, the air, the dust round it, what fades close by.
func follow(at: Vector3, reach: float, raise: float) -> void:
	sun.directional_shadow_max_distance = clampf(reach * 1.25 + 15.0, 24.0, 62.0)
	Look.set_all("haze_from", lerpf(reach + 12.0, 26.0, raise))
	var m: ShaderMaterial = _dust.material_override
	m.set_shader_parameter("box_mid", at + Vector3(0.0, 2.2, 0.0))
	m.set_shader_parameter("box_size", Vector3(clampf(reach * 1.1, 14.0, 34.0), 7.0, clampf(reach * 1.0, 12.0, 30.0)))
	for n: ShaderMaterial in _near:
		n.set_shader_parameter("close_by", lerpf(maxf(1.4, reach * 0.36), 3.4, raise))


func set_hour(h: float) -> void:
	hour = h
	Look.set_hour(h)
	Kit.turn(sun)
	var m: ShaderMaterial = _dust.material_override if _dust != null else null
	if m != null:
		m.set_shader_parameter("amount", Look.now["mote_amount"])
		m.set_shader_parameter("glow", Look.now["mote_glow"])


## Light mode: a shadow map of 1024, no small litter, no mirror picture (the pool keeps sky, ripples and the net of light), fewer specks.
func set_low(on: bool) -> void:
	_low = on
	for m: MeshInstance3D in _spare:
		m.visible = not on
	for m: MeshInstance3D in _outer:
		m.visible = not on and not phone
	_dust.multimesh.visible_instance_count = DUST / 3 if on else (DUST * 2 / 3 if phone else DUST)
	mirror.set_on(not on)
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_MAP / 2 if on else SHADOW_MAP, true)


func set_peek(spots: PackedVector4Array) -> void:
	spots.resize(6)
	for m: ShaderMaterial in _crowns:
		m.set_shader_parameter("peek", spots)


## Does a crown of leaves stand between this point and the camera?
func leafy(p: Vector3, to_eye: Vector3) -> bool:
	for b: Array in Look.stage["boxes"]:
		if b[0] == "leaf" and AABB(Vector3(b[1], b[2], b[3]), Vector3(b[4] - b[1], b[5] - b[2], b[6] - b[3])).intersects_segment(p, p + to_eye * 26.0) != null:
			return true
	return false


func _process(_delta: float) -> void:
	var t: float = float(Time.get_ticks_msec()) * 0.001
	Look.set_all("lamp_light", (Look.now["lamp"] as Vector3) * float(Look.now["lamp_power"]) * (0.97 + 0.03 * sin(t * 2.3) + 0.015 * sin(t * 7.1)))
