extends Node3D
## Builds the drowned cathedral: sculpted meshes, sun through the glass, fires, flood with its mirror, greenery,
## imperial props and everything that drifts through the air. Game rules never look in here.

const Kit := preload("res://scenes/ch01_playable_hd2d/field/world/kit.gd")
const Options := preload("res://scenes/ch01_playable_hd2d/kit/options.gd")
const Eye := preload("res://scenes/ch01_playable_hd2d/field/world/eye.gd")
const DIR: String = "res://scenes/ch01_playable_hd2d/field/"
const MATTER: Shader = preload("res://scenes/ch01_playable_hd2d/field/shaders/matter.gdshader")
const GLASS: Shader = preload("res://scenes/ch01_playable_hd2d/field/shaders/glass.gdshader")
const WATER: Shader = preload("res://scenes/ch01_playable_hd2d/field/shaders/water.gdshader")
const SKY: Shader = preload("res://scenes/ch01_playable_hd2d/field/shaders/sky.gdshader")
const LEAF: Shader = preload("res://scenes/ch01_playable_hd2d/field/shaders/leaf.gdshader")
const PROP: Shader = preload("res://scenes/ch01_playable_hd2d/field/shaders/prop.gdshader")
const MOTES: Shader = preload("res://scenes/ch01_playable_hd2d/field/shaders/motes.gdshader")
const FALL: Shader = preload("res://scenes/ch01_playable_hd2d/field/shaders/fall.gdshader")
const FLAME: Shader = preload("res://shaders/hd2d_flame.gdshader")

const L_WORLD: int = 1     ## seen by the battle camera and by the mirror
const L_OVERLAY: int = 2   ## battle camera only
const L_ACTOR: int = 4     ## units: both, but on their own bit
const L_IDOL: int = 8      ## the goddess: has her own fill light

const BOARD: Rect2 = Rect2(-0.5, -1.5, 18.0, 17.5)     ## x, z of everything that throws a shadow on the battle
const LOOK: Dictionary = {
	"prop_enemy_war_banner_01": {"joint": 0.9, "cloth_wave": 0.035, "dye": Color(0.78, 0.11, 0.12, 1.0), "sat": 0.9},
	"prop_iron_brazier_01": {"tint": Color(0.80, 0.74, 0.72), "ember": 1.0},
	"prop_treasure_chest_01_hd": {"tint": Color(1.0, 0.92, 0.84), "sat": 1.0},
	"prop_wooden_barricade_01": {"tint": Color(0.86, 0.76, 0.66)},
	"prop_crate_sack_stack_01": {"tint": Color(0.80, 0.74, 0.68), "sat": 0.72},
	"prop_weapon_rack_01": {"tint": Color(0.86, 0.80, 0.78), "sat": 0.7},
	"prop_barrel_cluster_01": {"tint": Color(0.80, 0.72, 0.66), "sat": 0.78},
	"prop_wooden_hoist_01": {"tint": Color(0.84, 0.76, 0.68), "sat": 0.7},
	"prop_battle_debris_shields_01": {"tint": Color(0.86, 0.78, 0.74)},
	"prop_mossy_boulder_01": {"tint": Color(0.70, 0.70, 0.68), "sat": 0.75, "joint": 1.1},
	"prop_frame_dead_branch_01": {"tint": Color(0.80, 0.74, 0.70), "sat": 0.5},
	"prop_lantern_post_01": {"tint": Color(0.84, 0.78, 0.74), "sat": 0.75},
}

var viewport: SubViewport
var post: HD2DPostProcessor
var eye: Eye
var sun: DirectionalLight3D
var env: Environment
var fires: Array[OmniLight3D] = []
var props: Dictionary = {}          ## stem -> Array[Node3D]
var spell_light: OmniLight3D
var columns: Dictionary = {}

var _mirror_vp: SubViewport
var _mirror_cam: Camera3D = Camera3D.new()
var _water: ShaderMaterial
var _far: Array[GeometryInstance3D] = []       ## things off the board whose shadow a phone does not draw
var _rings: PackedVector4Array = PackedVector4Array()
var _next_ring: int = 0
var _sun_energy: float = 1.0
var _dust: MultiMeshInstance3D
var _hour: float = 0.0
var _clock: Tween


func build(vp: SubViewport, processor: HD2DPostProcessor) -> void:
	viewport = vp
	post = processor
	Kit.open()
	_rings.resize(16)
	for i: int in range(16):
		_rings[i] = Vector4(0.0, 0.0, -1.0, 0.0)
	eye = Eye.new()
	eye.name = "Eye"
	add_child(eye)
	eye.setup(post, viewport)
	eye.camera.cull_mask = L_WORLD | L_OVERLAY | L_ACTOR | L_IDOL
	_light()
	_masonry()
	_greenery()
	_flood()
	_props()
	_air()
	eye.view_changed.connect(_follow)
	get_window().size_changed.connect(_resize)
	post.quality_changed.connect(_resize)
	_resize()


# --- Light --------------------------------------------------------------------------------------------------

func _light() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = Kit.make(SKY)
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.47, 0.58)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.2
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.36, 0.34, 0.38)
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.0
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Kit.rgb(Kit.stage["sun_color"])
	_sun_energy = float(Kit.stage["sun_energy"])
	sun.light_energy = _sun_energy
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 46.0
	var d: Vector3 = Kit.vec(Kit.stage["sun_dir"])
	add_child(sun)
	sun.look_at_from_position(-d * 20.0, Vector3.ZERO, Vector3.UP)
	for f: Dictionary in Kit.stage["flames"]:
		var p: Vector3 = Kit.vec(f["pos"])
		var glow: Color = Kit.rgb(f["color"])
		var tip: Vector3 = p + Vector3(0.0, float(f["lift"]), 0.0)
		if f["kind"] == "post":
			spawn("prop_lantern_post_01", p - Vector3(0.0, 0.40, 0.0), 180.0 if p.x < 8.0 else 0.0, 1.15)
			tip = p + Vector3(-0.224 if p.x < 8.0 else 0.224, 0.27, 0.0)
		else:
			_flame(p + Vector3(0.0, 0.06 if f["kind"] == "torch" else 0.0, 0.0) + Vector3(0.0, 0.36 if p.y > 2.0 and f["kind"] == "brazier" else 0.30 if f["kind"] == "brazier" else 0.0, 0.03), Vector2(0.38, 0.56) if f["kind"] == "brazier" else Vector2(0.24, 0.40))
		var o: OmniLight3D = omni(tip + Vector3(0.0, 0.10, 0.0), glow, float(f["energy"]), float(f["reach"]))
		o.set_meta("base", float(f["energy"]))
		fires.append(o)
		post.add_glow(tip, 0.22 if f["kind"] == "brazier" else 0.15, glow, 0.55)
	for c: Array in Kit.stage["candles"]:
		_flame(Kit.vec(c) - Vector3(0.0, 0.08, 0.0), Vector2(0.09, 0.17))
	var altar: OmniLight3D = omni(Vector3(8.5, 2.55, 1.0), Color(1.0, 0.66, 0.32), 1.3, 3.4)
	altar.set_meta("base", 1.3)
	fires.append(altar)
	var halo: OmniLight3D = omni(Vector3(6.6, 6.6, 5.2), Color(1.0, 0.94, 0.86), 4.4, 9.5)
	halo.light_cull_mask = L_IDOL
	spell_light = omni(Vector3.ZERO, Color.WHITE, 0.0, 5.0)


func omni(at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.2
	l.position = at
	add_child(l)
	return l


func _flame(foot: Vector3, size: Vector2) -> void:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = FLAME
	mat.set_shader_parameter("noise_tex", Kit.NOISE)
	mat.set_shader_parameter("grid", (size * 104.0).round())
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	_put(quad, mat, foot + Vector3(0.0, size.y * 0.5, 0.0), L_WORLD, false)


func _put(mesh: Mesh, mat: Material, at: Vector3, layer: int, shadow: bool) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.layers = layer
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


# --- Solid world --------------------------------------------------------------------------------------------

func _masonry() -> void:
	var pack: Resource = load(DIR + "mesh/stage.res")
	var meshes: Dictionary = pack.get_meta("meshes")
	var stone: Texture2D = load(DIR + "tex/stone.res")
	var wood: Texture2D = load(DIR + "tex/wood.res")
	var paint: Texture2D = load(DIR + "tex/floor.res")
	var g: Array = Kit.stage["glass"]
	var fr: Array = Kit.stage["floor"]
	var mats: Dictionary = {
		"stone": Kit.make(MATTER, {"kind": 0, "grain_tex": stone, "floor_tex": paint, "grain_ppm": 128.0}),
		"wood": Kit.make(MATTER, {"kind": 1, "grain_tex": wood, "floor_tex": paint, "grain_ppm": 192.0}),
		"gold": Kit.make(MATTER, {"kind": 2, "grain_tex": stone, "floor_tex": paint}),
		"wax": Kit.make(MATTER, {"kind": 3, "grain_tex": stone, "floor_tex": paint}),
		"marble": Kit.make(MATTER, {"kind": 0, "grain_tex": stone, "floor_tex": paint, "grain_ppm": 128.0, "marble": 1.0}),
		"glass": Kit.make(GLASS, {"glass_tex": load(DIR + "tex/glass.res"), "glass_size": Vector2(g[0], g[1])}),
	}
	for m: ShaderMaterial in mats.values():
		m.set_shader_parameter("floor_rect", Vector4(fr[0], fr[1], fr[2], fr[3]))
		m.set_shader_parameter("gi_scale", float(Kit.stage["gi_scale"]))
	for key: String in meshes:
		var mesh: ArrayMesh = meshes[key]
		var mat: ShaderMaterial = mats[mesh.get_meta("mat")]
		var chunk: String = mesh.get_meta("chunk")
		if mesh.get_meta("mat") == "stone" and chunk in ["goddess", "fallen_wing"]:
			mat = mats["marble"]
		var box: AABB = mesh.get_aabb()
		var casts: bool = not (chunk in ["rose", "bed", "glass", "goddess"]) and box.position.z > -2.4 and not (chunk == "" and box.end.z < 0.6)
		var mi: MeshInstance3D = _put(mesh, mat, Vector3.ZERO, L_WORLD, casts)
		mi.name = key.validate_node_name()
		if casts and not BOARD.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)):
			_far.append(mi)
		if chunk == "goddess":
			mi.layers = L_IDOL
		if chunk.begins_with("col_"):
			columns[chunk] = mi


func _greenery() -> void:
	var pack: Resource = load(DIR + "mesh/stage.res")
	var raw: PackedFloat32Array = pack.get_meta("cards")
	var n: int = raw.size() / 11
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	for part: int in range(3):  # blossom, wall growth and ground growth stay separate for culling and shadows
		var pick: PackedInt32Array = PackedInt32Array()
		for i: int in range(n):
			var cell: int = int(raw[i * 11 + 7])
			if (0 if cell == 2 else (1 if raw[i * 11] > 1.5 else 2)) == part:
				pick.append(i)
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = quad
		mm.instance_count = pick.size()
		for k: int in range(pick.size()):
			var o: int = pick[k] * 11
			var nrm: Vector3 = Vector3(raw[o + 4], 0.0, raw[o + 5]).normalized()
			mm.set_instance_transform(k, Transform3D(Basis(Vector3(nrm.z, 0.0, -nrm.x), Vector3.UP, nrm), Vector3(raw[o + 1], raw[o + 2], raw[o + 3])))
			mm.set_instance_color(k, Color(raw[o + 8], raw[o + 9], raw[o + 10]))
			mm.set_instance_custom_data(k, Color(raw[o + 7], raw[o], fposmod(raw[o + 1] * 7.31 + raw[o + 3] * 3.17, 1.0), raw[o + 6]))
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = Kit.make(LEAF, {"leaf_tex": load(DIR + "tex/foliage.res")})
		mi.layers = L_WORLD
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if part == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-10, -1, -4), Vector3(40, 14, 28))
		add_child(mi)


func _props() -> void:
	for p: Dictionary in Kit.stage["props"]:
		spawn(str(p["id"]), Kit.vec(p["pos"]), float(p["yaw"]), float(p["scale"]))


func spawn(stem: String, at: Vector3, yaw: float, size: float) -> Node3D:
	var scn: PackedScene = load("res://assets/props/" + stem + ".glb") as PackedScene
	var inst: Node3D = scn.instantiate() as Node3D
	inst.position = at
	inst.rotation_degrees.y = yaw
	inst.scale = Vector3.ONE * size
	add_child(inst)
	var off: bool = not BOARD.has_point(Vector2(at.x, at.z))
	var pr: Array = Kit.stage["probe"]
	for node: Node in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.layers = L_WORLD
		if off:
			_far.append(mi)
		for s: int in range(mi.mesh.get_surface_count()):
			var src: BaseMaterial3D = mi.get_active_material(s) as BaseMaterial3D
			var mat: ShaderMaterial = Kit.make(PROP, {"albedo_tex": src.albedo_texture, "probe_tex": load(DIR + "tex/probe.res"), "probe_rect": Vector4(pr[0], pr[1], pr[2], pr[3])})
			var look: Dictionary = LOOK.get(stem, {})
			for key: String in look:
				mat.set_shader_parameter(key, look[key])
			mi.set_surface_override_material(s, mat)
	if not props.has(stem):
		props[stem] = []
	(props[stem] as Array).append(inst)
	return inst


# --- Water, sky and air -------------------------------------------------------------------------------------

func _flood() -> void:
	_mirror_vp = SubViewport.new()
	_mirror_vp.name = "WaterMirror"
	_mirror_vp.world_3d = viewport.find_world_3d()
	_mirror_vp.positional_shadow_atlas_size = 512
	_mirror_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_parent().get_parent().add_child(_mirror_vp)
	_mirror_cam.cull_mask = L_WORLD | L_ACTOR | L_IDOL
	_mirror_vp.add_child(_mirror_cam)
	_mirror_cam.current = true
	var sr: Array = Kit.stage["shore"]
	_water = Kit.make(WATER, {
		"mirror_tex": _mirror_vp.get_texture(), "shore_tex": load(DIR + "tex/shore.res"),
		"shore_rect": Vector4(sr[0], sr[1], sr[2], sr[3]), "sun_color": _v(sun.light_color), "rings": _rings,
	})
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(120.0, 120.0)
	_put(plane, _water, Vector3(8.5, 0.0, 8.0), L_OVERLAY, false)
	_water.render_priority = -30
	_springs()


## The springs in the terrace wall: a curved sheet from each lion's mouth to the flood.
func _springs() -> void:
	var at: PackedVector3Array = PackedVector3Array()
	at.resize(4)
	var mat: ShaderMaterial = Kit.make(FALL)
	var list: Array = Kit.stage["spouts"]
	for i: int in range(list.size()):
		var mouth: Vector3 = Kit.vec(list[i]) + Vector3(0.0, -0.10, 0.16)
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var run: float = 0.0
		var last: Vector3 = mouth
		for k: int in range(11):
			var t: float = float(k) / 10.0
			var p: Vector3 = mouth + Vector3(0.0, -(mouth.y + 0.02) * t * t, 0.30 * t)
			run += p.distance_to(last)
			last = p
			var w: float = lerpf(0.055, 0.125, t)
			for side: float in [-1.0, 1.0]:
				st.set_uv(Vector2(side * 0.5 + 0.5, run))
				st.add_vertex(p + Vector3(side * w, 0.0, 0.0))
		_put(st.commit(), mat, Vector3.ZERO, L_WORLD, false)
		at[i] = Vector3(last.x, last.z, 0.20)
	_water.set_shader_parameter("spouts", at)


## The sun goes down while the battle lasts. 0 = golden, 0.5 = crimson, 1 = only the fires are left.
func set_hour(h: float, seconds: float = 0.0) -> void:
	if _clock != null:
		_clock.kill()
	if seconds <= 0.0:
		_shine(h)
		return
	_clock = create_tween()
	_clock.tween_method(_shine, _hour, h, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _shine(h: float) -> void:
	_hour = h
	var tone: Color = _three(Kit.rgb(Kit.stage["sun_color"]), Color(1.0, 0.44, 0.20), Color(0.74, 0.34, 0.52), h)
	sun.light_color = tone
	sun.light_energy = _sun_energy * _three(Color(1, 0, 0), Color(0.98, 0, 0), Color(0.36, 0, 0), h).r
	Kit.set_all("sun_color", _v(tone) * (sun.light_energy / _sun_energy))
	Kit.set_all("evening", _v(_three(Color(1, 1, 1), Color(0.92, 0.80, 0.98), Color(0.50, 0.60, 1.02), h)))
	Kit.set_all("hour", h)
	Kit.set_all("air_sun", _v(tone) * (sun.light_energy / _sun_energy))
	env.fog_light_color = _three(Color(0.36, 0.34, 0.38), Color(0.34, 0.22, 0.32), Color(0.09, 0.11, 0.22), h)
	env.ambient_light_color = _three(Color(0.42, 0.47, 0.58), Color(0.42, 0.38, 0.56), Color(0.24, 0.30, 0.56), h)


static func _three(a: Color, b: Color, c: Color, h: float) -> Color:
	return a.lerp(b, h * 2.0) if h < 0.5 else b.lerp(c, h * 2.0 - 1.0)


func _air() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = 130 + 230 + (Kit.stage["flames"] as Array).size() * 14
	for i: int in range(mm.instance_count):
		var at: Vector3
		var info: Color
		if i < 130:
			at = Vector3(rng.randf_range(-2.0, 3.0), rng.randf_range(2.6, 6.4), rng.randf_range(-1.2, 4.0))
			info = Color(rng.randf(), 0.0, rng.randf_range(0.8, 1.5), 1.0 if rng.randf() < 0.55 else 2.0)
		elif i < 360:
			at = Vector3(rng.randf_range(1.0, 16.0), rng.randf_range(0.3, 6.0), rng.randf_range(0.0, 13.0))
			info = Color(rng.randf(), 1.0, rng.randf_range(0.6, 1.4), 1.0)
		else:
			var f: OmniLight3D = fires[(i - 360) / 14]
			at = f.position + Vector3(rng.randf_range(-0.12, 0.12), -0.15, rng.randf_range(-0.12, 0.12))
			info = Color(rng.randf(), 2.0, rng.randf_range(0.7, 1.4), 1.0)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		mm.set_instance_custom_data(i, info)
	_dust = MultiMeshInstance3D.new()
	_dust.multimesh = mm
	_dust.material_override = Kit.make(MOTES, {"sun_color": _v(sun.light_color)})
	_dust.layers = L_OVERLAY
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.custom_aabb = AABB(Vector3(-10, -1, -6), Vector3(40, 16, 30))
	add_child(_dust)


static func _v(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


## Drops a ring on the water at a world position.
func ripple(at: Vector3, strength: float = 1.0) -> void:
	_rings[_next_ring] = Vector4(at.x, at.z, 0.0, strength)
	_next_ring = (_next_ring + 1) % 16


func set_waders(feet: PackedVector4Array) -> void:
	_water.set_shader_parameter("feet_count", mini(feet.size(), 20))
	feet.resize(20)
	_water.set_shader_parameter("feet", feet)


## 1 = normal daylight, lower = the stage steps back behind the fighters.
func set_dusk(v: Vector3) -> void:
	Kit.set_all("dusk", v)


## The patch of ground that keeps its light while the rest goes dark.
func set_pool(a: Vector3, b: Vector3) -> void:
	Kit.set_all("pool", Vector4(a.x, a.z, b.x, b.z))


func set_pool_strength(k: float) -> void:
	Kit.set_all("pool_size", Vector2(k, 2.4))


const CHEST: String = "prop_treasure_chest_01_hd"
const FENCE: String = "prop_wooden_barricade_01"


## Chest and barricade follow the rules snapshot; nothing here is remembered elsewhere.
func settle(snapshot: Dictionary) -> void:
	var fence: Node3D = props[FENCE][0]
	if fence.has_meta("fall"):
		(fence.get_meta("fall") as Tween).kill()
		fence.remove_meta("fall")
	fence.visible = not (snapshot["obstacles"] as Dictionary).is_empty()
	fence.rotation.x = 0.0
	_chest_tone((snapshot["chests"] as Dictionary).is_empty())


func open_chest() -> void:
	_chest_tone(true)


func _chest_tone(open: bool) -> void:
	for node: Node in (props[CHEST][0] as Node3D).find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		for i: int in range(mi.mesh.get_surface_count()):
			(mi.get_surface_override_material(i) as ShaderMaterial).set_shader_parameter("tint", Color(0.42, 0.40, 0.44) if open else Color(1.0, 0.92, 0.84))


func break_barricade() -> void:
	var fence: Node3D = props[FENCE][0]
	var tw: Tween = fence.create_tween()
	fence.set_meta("fall", tw)
	tw.tween_property(fence, "rotation:x", deg_to_rad(86.0), 0.32).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_interval(0.10)
	tw.tween_property(fence, "visible", false, 0.0)


func set_see_through(spots: PackedVector4Array) -> void:
	spots.resize(4)
	Kit.set_all("peek", spots)


func _process(delta: float) -> void:
	var t: float = float(Time.get_ticks_msec()) * 0.001
	for i: int in range(fires.size()):
		fires[i].light_energy = float(fires[i].get_meta("base")) * (1.0 + 0.9 * _hour) * (0.95 + 0.05 * sin(t * 8.1 + float(i) * 2.1) + 0.04 * sin(t * 15.3 + float(i)))
	var live: bool = false
	for i: int in range(16):
		if _rings[i].z >= 0.0:
			_rings[i].z += delta
			live = true
			if _rings[i].z > 3.2:
				_rings[i].z = -1.0
	if live:
		_water.set_shader_parameter("rings", _rings)


func _follow() -> void:
	var c: Camera3D = eye.camera
	_mirror_cam.fov = c.fov
	_mirror_cam.near = c.near
	_mirror_cam.far = c.far
	var p: Vector3 = c.global_position
	_mirror_cam.global_position = Vector3(p.x, -p.y, p.z)
	_mirror_cam.global_rotation = Vector3(-c.global_rotation.x, c.global_rotation.y, 0.0)


## Everything that depends on the device and on what the player has set. A phone never gets multisampling (the resolve
## copies of Adreno's GLES3 driver), draws 2048 (light: 1024) of shadow map and mirrors at a third or not at all.
func _resize() -> void:
	var low: bool = Options.low
	var phone: bool = Options.mobile
	viewport.msaa_3d = Viewport.MSAA_DISABLED if phone or low else Viewport.MSAA_2X
	var s: Vector2i = viewport.size
	var cut: int = 3 if phone else (4 if low else 2)
	var mirror: bool = not (phone and low)
	_mirror_vp.size = Vector2i(maxi(2, s.x / cut), maxi(2, s.y / cut))
	_mirror_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if mirror else SubViewport.UPDATE_DISABLED
	_water.set_shader_parameter("use_mirror", 1.0 if mirror else 0.0)
	Kit.set_all("air_steps", (4 if low else 7) if phone else (6 if low else 14))
	RenderingServer.directional_shadow_atlas_set_size(1024 if low else 2048, true)
	for g: GeometryInstance3D in _far:
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if phone or low else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_dust.multimesh.visible_instance_count = 150 if low else -1
	eye.refresh()
	_follow()
