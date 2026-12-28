extends Node3D
## The bay as a picture: sand, walls, shrine, sun, and a sea that rises and falls. It shows states, it never decides them:
## board.gd owns the rules, the main scene passes the state on.

const Look := preload("res://scenes/biome_10_mizunagi_hd2d_duet/stage/look.gd")
const Mirror := preload("res://scenes/biome_10_mizunagi_hd2d_duet/stage/mirror.gd")
const L_WORLD: int = 1
const L_OVERLAY: int = 2
const DRY_SPEED: float = 0.030       ## metres per second by which the wet zone sinks after the sea has left
const NEVER_DRY: float = -0.60        ## the mudflat lies below this and keeps its sheen through the whole ebb
const DRAFT: float = 0.10            ## how deep the boats lie in the water

var sun: DirectionalLight3D = DirectionalLight3D.new()
var hour: float = 0.0
var level: float = -0.9              ## where the sea stands, metres
var levels: Array[float] = []        ## 干潮, 中潮, 満潮
var wet: float = -0.85
var slots: Dictionary = {}           ## "tripo_slot_*" -> Node3D
var mirror: Mirror
var drumming: float = 0.0            ## 1 right after a beat

var _matter: ShaderMaterial
var _below: ShaderMaterial           ## the same for the mirror picture
var _water: ShaderMaterial
var _sea: MeshInstance3D
var _detail: Array[MeshInstance3D] = []
var _outer: Array[MeshInstance3D] = []        ## stands off the board, throws no shadow in light mode
var _far: ShaderMaterial
var _far_quad: MeshInstance3D
var _solid: Array[ShaderMaterial] = []   ## everything built that may come close to the camera
var _crowns: ShaderMaterial              ## foliage: opens round a hidden figure
var _env: Environment = Environment.new()
var _floats: Dictionary = {}         ## slot -> resting height of the node
var _twins: Dictionary = {}          ## slot -> its copy in the mirror
var _petals: MultiMeshInstance3D
var _guests: Dictionary = {}         ## material of a swapped model -> the one for the mirror picture
var _low: bool = false
var _surge: float = 0.0
var _last: float = -0.9


static func _is_mobile() -> bool:
	return OS.has_feature("mobile") or bool(Engine.get_meta("alveria_force_mobile", false))


func build(m: Mirror) -> void:
	mirror = m
	for v: Variant in Look.stage["tide"]:
		levels.append(float(v))
	_light()
	_solids()
	_waters()
	_lanterns()
	_blossom()
	_far_sheet()
	set_hour(0.0)
	level = levels[0]
	wet = levels[0] + 0.10
	_last = level
	set_level(level)


func _light() -> void:
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color.BLACK
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR          # the finishing pass does this
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0
	sun.shadow_blur = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	sun.look_at_from_position(-Look.vec(Look.stage["sun_dir"]) * 20.0, Vector3.ZERO, Vector3.UP)


func _mesh(mesh: Mesh, mat: Material, parent: Node3D, shadow: bool, layer: int = L_WORLD) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = layer
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _solids() -> void:
	var groups: Dictionary = (load(Look.HOME + "res/bay.res") as Resource).get_meta("groups")
	var surfaces: Dictionary = {"paint_tex": load(Look.HOME + "res/floor.res"), "ground_tex": load(Look.HOME + "res/floor_relief.res"), "floorlight_tex": load(Look.HOME + "res/floorlight.res"), "mirror_tex": mirror.get_texture()}
	_matter = Look.make("matter", surfaces)
	_below = Look.make("below", surfaces)
	var ground: ShaderMaterial = Look.make("ground", surfaces)
	var leaf: ShaderMaterial = Look.make("leaf")
	var leaf_below: ShaderMaterial = Look.make("leaf_below")
	_solid = [_matter]
	_crowns = leaf
	var home: Node3D = Node3D.new()
	home.name = "Bay"
	add_child(home)
	var plain: StandardMaterial3D = StandardMaterial3D.new()
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	for key: String in groups:
		var g: Dictionary = groups[key]
		var green: bool = key in ["leaf", "farleaf", "sprig"]
		for m: Mesh in g["meshes"]:
			if not g["draw"]:                         # plain bodies that only throw shadows
				_mesh(m, plain, home, true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				continue
			var mi: MeshInstance3D = _mesh(m, leaf if green else (ground if key in ["flat", "far", "detail"] else _matter), home, g["cast"])
			mi.name = key + "_" + str(home.get_child_count())
			if key in ["detail", "sprig"]:
				_detail.append(mi)
			var box: AABB = m.get_aabb()
			if g["cast"] and (box.end.x < -3.0 or box.position.x > 31.0 or box.end.z < -4.0 or box.position.z > 20.0):
				_outer.append(mi)
			if m in g["mirror"]:
				mirror.copy(m, leaf_below if green else _below, Transform3D.IDENTITY)


## Takes over the replaceable props of the scene file. Whatever stands below a tripo_slot_* node besides its "placeholder"
## replaces it; imported materials are turned into ones that follow the light, the tide and the mirror of the stage.
func take_slots(holder: Node3D) -> void:
	holder.reparent(self, false)
	for s: Node3D in holder.get_children():
		var id: String = String(s.name)
		slots[id] = s
		var spec: Dictionary = Look.stage["slots"].get(id.trim_prefix("tripo_slot_"), {})
		if spec.get("floats", false):
			_floats[id] = s.position.y
		var twin: Node3D = Node3D.new()
		twin.transform = s.transform
		mirror.add_child(twin)
		_twins[id] = twin
		var stand_in: MeshInstance3D = s.get_node_or_null("placeholder")
		var guests: Array = s.find_children("*", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return n != stand_in)
		if stand_in != null:
			stand_in.visible = guests.is_empty() and stand_in.visible
			stand_in.material_override = _matter
			stand_in.layers = L_WORLD
			if stand_in.visible:
				if s.position.y < 0.5:                      # what stands on the terraces never shows in the sea
					mirror.copy(stand_in.mesh, _below, stand_in.transform).reparent(twin, false)
		for g: MeshInstance3D in guests:
			g.layers = L_WORLD
			for i: int in range(g.mesh.get_surface_count() if g.mesh != null else 0):
				g.set_surface_override_material(i, _guest(g.get_active_material(i)))
			var c: MeshInstance3D = mirror.copy(g.mesh, null, s.global_transform.affine_inverse() * g.global_transform)
			for i: int in range(g.mesh.get_surface_count() if g.mesh != null else 0):
				var o: Material = g.get_surface_override_material(i)
				c.set_surface_override_material(i, _guests.get(o, o))
			c.reparent(twin, false)


func _guest(from: Material) -> Material:
	if from is ShaderMaterial:
		return from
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
	_solid.append(m)
	_guests[m] = Look.make("guest_below", p)
	return m


# --- water ------------------------------------------------------------------------------------------------------------------

func _waters() -> void:
	var r: Array = Look.stage["sea_rect"]
	_water = Look.make("water", {"sea_tex": load(Look.HOME + "res/sea.res"), "sealight_tex": load(Look.HOME + "res/sealight.res"), "sea_rect": Vector4(r[0], r[1], r[2], r[3]), "mirror_tex": mirror.get_texture()})
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(400.0, 400.0)               # far enough that its rim never shows; the haze has closed long before
	_sea = _mesh(plane, _water, self, false, L_OVERLAY)
	_sea.name = "Sea"
	_sea.position = Vector3(14.0, level, 4.0)
	_water.render_priority = -40


## Moves the sea. Boats go with it, the ground remembers for a while how high it stood.
func set_level(y: float) -> void:
	level = y
	wet = maxf(wet, maxf(y + 0.055, NEVER_DRY))
	_sea.position.y = y
	Look.set_all("level", y)
	Look.set_all("wet_line", wet)


## Height of the keel of a floating boat.
func keel(id: String) -> float:
	return level - DRAFT + 0.012 * sin(float(Time.get_ticks_msec()) * 0.0011 + float(id.length()))


# --- where feet go ---------------------------------------------------------------------------------------------------------------

func stand(t: Vector2i) -> Vector3:
	var a: Array = Look.stage["stands"].get("%d,%d" % [t.x, t.y], [float(t.x) + 0.5, level, float(t.y) + 0.5])
	if Look.map["grid_rows"][t.y][t.x] == "d":                 # in the moored boat, which goes up and down with the tide
		return Vector3(a[0], level - DRAFT + 0.09, a[2])
	return Look.vec(a)


## The plane of a tile pane: height in the middle, slope along x, slope along z.
func seat(t: Vector2i) -> Vector3:
	if Look.map["grid_rows"][t.y][t.x] == "d":
		return Vector3(level + 0.06, 0.0, 0.0)
	return Look.vec(Look.stage["seats"].get("%d,%d" % [t.x, t.y], [level, 0.0, 0.0]))


# --- lanterns and blossom ------------------------------------------------------------------------------------------------------------

func _lanterns() -> void:
	for l: Array in Look.stage["lamps"]:               # position, strength, radius of the paper, 1 = seen by the sea
		_halo(Look.vec(l), 1.5 + 5.0 * float(l[4]), (0.13 if float(l[4]) > 0.08 else 0.055) * float(l[3]), l[5] > 0.5)


func _halo(p: Vector3, size: float, strength: float, sea: bool) -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * size
	var m: ShaderMaterial = Look.make("halo", {"strength": strength})
	m.render_priority = 30
	var mi: MeshInstance3D = _mesh(quad, m, self, false, L_OVERLAY)
	mi.position = p
	mi.name = "Halo"
	if sea:
		mirror.copy(quad, m, Transform3D(Basis.IDENTITY, p))


func _blossom() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = 110
	var trees: Array = [Vector3(27.7, 5.2, 3.2), Vector3(24.7, 4.8, 10.2)]
	for i: int in range(mm.instance_count):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, (trees[i % 2] as Vector3) + Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(-0.6, 0.9), rng.randf_range(-1.6, 1.6))))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf_range(0.7, 1.3), 0.0))
	_petals = MultiMeshInstance3D.new()
	_petals.name = "Petals"
	_petals.multimesh = mm
	_petals.material_override = Look.make("petal")
	(_petals.material_override as ShaderMaterial).render_priority = 25
	_petals.layers = L_OVERLAY
	_petals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_petals.custom_aabb = AABB(Vector3(2, -2, -4), Vector3(32, 9, 26))
	add_child(_petals)


## A sheet over the whole picture that writes into its alpha how far away everything is; the last pass blurs only what lies out at sea.
func _far_sheet() -> void:
	_far = ShaderMaterial.new()
	_far.shader = load(Look.HOME + "shaders/far.gdshader")
	_far.render_priority = 100
	_far_quad = _mesh(QuadMesh.new(), _far, self, false, L_OVERLAY)
	_far_quad.name = "Far"
	_far_quad.extra_cull_margin = 16384.0


## Everything that depends on how far the camera stands from the board: sharp shadows, the air, the far blur.
func follow(reach: float) -> void:
	sun.directional_shadow_max_distance = clampf(reach * 1.25 + 17.0, 24.0, 70.0)
	Look.set_all("haze_from", reach + 15.0)
	_far.set_shader_parameter("blur_from", reach + 16.0)
	_far.set_shader_parameter("blur_len", 40.0)
	for m: ShaderMaterial in _solid + [_crowns]:
		m.set_shader_parameter("close_by", maxf(1.2, reach * 0.33))


# --- states --------------------------------------------------------------------------------------------------------------------

func set_hour(h: float) -> void:
	hour = h
	Look.set_hour(h)
	var c: Vector3 = Look.now["haze_color"]
	_env.background_color = Color(c.x, c.y, c.z)


## Light mode: no small litter, no mirror picture (the sea keeps sky, foam and glitter), no far blur, a smaller shadow map.
func set_low(on: bool) -> void:
	_low = on
	var mob: bool = _is_mobile()
	for m: MeshInstance3D in _detail:
		m.visible = not on
	for m: MeshInstance3D in _outer:                       # houses, wood and islands off the board throw no shadow then
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if (on or mob) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_far_quad.visible = (not on) and (not mob)
	Look.set_all("low", 1.0 if on else 0.0)
	mirror.set_on(not on)
	var shadow_sz: int = (1024 if on else 2048) if mob else (2048 if on else 4096)
	RenderingServer.directional_shadow_atlas_set_size(shadow_sz, true)


## Does something tall stand between this point and the camera?
func covered(p: Vector3, to_eye: Vector3) -> bool:
	for b: Array in Look.stage["boxes"]:
		var box: AABB = AABB(Vector3(b[0], b[1], b[2]), Vector3(b[3] - b[0], b[4] - b[1], b[5] - b[2]))
		if not box.has_point(p) and box.intersects_segment(p, p + to_eye * 26.0) != null:
			return true
	return false


func set_peek(spots: PackedVector4Array) -> void:
	spots.resize(6)
	_crowns.set_shader_parameter("peek", spots)


func beat() -> void:
	drumming = 1.0


func _process(delta: float) -> void:
	var t: float = float(Time.get_ticks_msec()) * 0.001
	wet = maxf(maxf(level + 0.055, NEVER_DRY), wet - DRY_SPEED * delta)
	Look.set_all("wet_line", wet)
	var pace: float = (level - _last) / maxf(delta, 0.0001)
	_last = level
	_surge = lerpf(_surge, clampf(pace * 4.0, -1.0, 1.0), 1.0 - exp(-4.0 * delta))
	_water.set_shader_parameter("surge", _surge)
	Look.set_all("lamp_light", (Look.now["lamp"] as Vector3) * float(Look.now["lamp_power"]) * (0.97 + 0.03 * sin(t * 2.3)))
	for id: String in _floats:
		var s: Node3D = slots[id]
		s.position.y = keel(id)
		s.rotation.z = 0.030 * sin(t * 0.9 + float(id.length()))
		(_twins[id] as Node3D).transform = s.transform
	drumming = maxf(0.0, drumming - delta * 2.6)
	if slots.has("tripo_slot_tide_drum"):
		var d: Node3D = slots["tripo_slot_tide_drum"]
		d.scale = Vector3.ONE * (1.0 + 0.035 * drumming * sin(t * 40.0))
