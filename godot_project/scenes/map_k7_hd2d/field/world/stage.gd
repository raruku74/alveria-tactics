extends Node3D
## Builds the mountain fort: baked masonry, gorge and stream, trees in the wind, fires, sun. Game rules never look in here; the battle only
## tells it what has changed (settle, open_chest, break_barricade).

const Kit := preload("res://scenes/map_k7_hd2d/field/world/kit.gd")
const Options := preload("res://scenes/map_k7_hd2d/kit/options.gd")
const Eye := preload("res://scenes/map_k7_hd2d/field/world/eye.gd")
const Cuts := preload("res://scenes/map_k7_hd2d/field/world/cuts.gd")
const DIR: String = "res://scenes/map_k7_hd2d/field/shaders/"
const MATTER: Shader = preload("res://scenes/map_k7_hd2d/field/shaders/matter.gdshader")
const MATTER_CUT: Shader = preload("res://scenes/map_k7_hd2d/field/shaders/matter_cut.gdshader")
const CLOTH: Shader = preload("res://scenes/map_k7_hd2d/field/shaders/cloth.gdshader")
const PROPS: Shader = preload("res://scenes/map_k7_hd2d/field/shaders/props.gdshader")
const LEAF: Shader = preload("res://scenes/map_k7_hd2d/field/shaders/leaf.gdshader")
const WATER: Shader = preload("res://scenes/map_k7_hd2d/field/shaders/water.gdshader")
const FALL: Shader = preload("res://scenes/map_k7_hd2d/field/shaders/fall.gdshader")
const SKY: Shader = preload("res://scenes/map_k7_hd2d/field/shaders/sky.gdshader")
const FLAME: Shader = preload("res://scenes/map_k7_hd2d/field/shaders/flame.gdshader")
const HALO: Shader = preload("res://scenes/map_k7_hd2d/field/shaders/halo.gdshader")
const SMOKE: Shader = preload("res://scenes/map_k7_hd2d/field/shaders/smoke.gdshader")
const DRIFT: Shader = preload("res://scenes/map_k7_hd2d/field/shaders/drift.gdshader")

const L_WORLD: int = 1
const L_OVERLAY: int = 2
const L_ACTOR: int = 4
const SHADED: Rect2 = Rect2(-3.0, -7.0, 24.0, 28.0)     ## x, z of everything whose shadow can be seen
const BOARD: Rect2 = Rect2(0.0, -0.6, 18.0, 16.0)
const NEAR: Rect2 = Rect2(-7.0, -1.0, 25.0, 26.0)
const LEAVES: int = 110

var viewport: SubViewport
var post: HD2DPostProcessor
var eye: Eye
var sun: DirectionalLight3D
var env: Environment
var fires: Array[OmniLight3D] = []           ## they light the figures; the stones carry their light baked in
var props: Dictionary = {}                   ## "fence", "chest" -> MeshInstance3D
var spell_light: OmniLight3D
var cuts: Cuts = Cuts.new()                  ## masonry: round windows
var crowns: Cuts = Cuts.new()                ## trees: asked only who stands behind them

var _water: ShaderMaterial
var _leaf: ShaderMaterial
var _prop_mats: Dictionary = {}
var _halos: Array[ShaderMaterial] = []
var _far: Array[GeometryInstance3D] = []     ## things off the board whose shadow a phone does not draw
var _spare: Array[GeometryInstance3D] = []   ## small growth that light mode leaves out
var _rings: PackedVector4Array = PackedVector4Array()
var _next_ring: int = 0
var _drift: MultiMeshInstance3D
var _smoke: MultiMeshInstance3D
var _hour: float = 0.0
var _clock: Tween
var _asked: Dictionary = {}                  ## what uncover was asked last, and since when nothing has changed
var _calm: float = 0.0


func build(vp: SubViewport, processor: HD2DPostProcessor) -> void:
	viewport = vp
	post = processor
	Kit.open()
	_rings.resize(16)
	_rings.fill(Vector4(0.0, 0.0, -1.0, 0.0))
	eye = Eye.new()
	eye.name = "Eye"
	add_child(eye)
	eye.setup(post, viewport)
	eye.camera.cull_mask = L_WORLD | L_OVERLAY | L_ACTOR
	_light()
	_solids()
	_stream()
	_fires()
	_air()
	_bodies()
	_shine(0.0)
	get_window().size_changed.connect(_resize)
	post.quality_changed.connect(_resize)
	_resize()


func _light() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = Kit.make(SKY)
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.44, 0.56)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.2
	env.tonemap_exposure = 1.0
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 46.0
	add_child(sun)
	sun.look_at_from_position(-Kit.vec(Kit.stage["sun_dir"]) * 20.0, Vector3.ZERO, Vector3.UP)


func omni(at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.2
	l.light_cull_mask = L_ACTOR
	l.position = at
	add_child(l)
	return l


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

func _solids() -> void:
	var groups: Dictionary = (load(Kit.HOME + "res/fort.res") as Resource).get_meta("groups")
	var stone: ShaderMaterial = Kit.make(MATTER)
	var open: ShaderMaterial = Kit.make(MATTER_CUT)
	var cloth: ShaderMaterial = Kit.make(CLOTH)
	var things: ShaderMaterial = Kit.make(PROPS)
	_leaf = Kit.make(LEAF)
	_prop_mats = {"fence": Kit.make(PROPS), "chest": Kit.make(PROPS)}
	cuts.admit("fort", PackedVector3Array())
	for m: ShaderMaterial in [open, cloth, things, _prop_mats["fence"], _prop_mats["chest"]]:
		cuts.add("fort", m)
	var plain: StandardMaterial3D = StandardMaterial3D.new()
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	for id: String in groups:
		for mesh: ArrayMesh in groups[id]:
			var box: AABB = mesh.get_aabb()
			var near: bool = SHADED.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
			var on_board: bool = BOARD.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
			var mi: MeshInstance3D
			match id:
				"fort":                                  # shadows stay whole, because separate plain bodies throw them
					mi = _put(mesh, open, Vector3.ZERO, L_WORLD, false)
					var dark: MeshInstance3D = _put(mesh.shadow_mesh, plain, Vector3.ZERO, L_WORLD, true)
					dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				"cloth":
					mi = _put(mesh, cloth, Vector3.ZERO, L_WORLD, true)
				"props":
					mi = _put(mesh, things, Vector3.ZERO, L_WORLD, near)
				"fence", "chest":
					mi = _put(mesh, _prop_mats[id], Kit.vec(Kit.stage["pivots"][id]), L_WORLD, true)
					props[id] = mi
				"leaf", "sprig", "farleaf":
					mi = _put(mesh, _leaf, Vector3.ZERO, L_WORLD, id == "leaf" and near)
					mi.extra_cull_margin = 0.5
					if id == "sprig":
						_spare.append(mi)
				_:
					mi = _put(mesh, stone, Vector3.ZERO, L_WORLD, near and id != "far")
			mi.name = "%s_%d" % [id, get_child_count()]
			if near and not on_board:
				_far.append(mi)


## Plain bodies that can hide somebody: the boxes of the gate, the walls and the columns, and a rough ball for every crown.
func _bodies() -> void:
	for b: Array in Kit.stage["bodies"]:
		cuts.admit(b[0], _box(Vector3(b[1], b[3], b[5]), Vector3(b[2], b[4], b[6])))
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 8
	ball.rings = 4
	var faces: PackedVector3Array = ball.get_faces()
	for c: Array in Kit.stage["crowns"]:
		if not NEAR.has_point(Vector2(c[0], c[2])):       # too far off to hide anybody on the board
			continue
		crowns.admit("leaf", Transform3D(Basis.from_scale(Vector3(c[3], c[4], c[5])), Vector3(c[0], c[1], c[2])) * faces)


static func _box(lo: Vector3, hi: Vector3) -> PackedVector3Array:
	var b: BoxMesh = BoxMesh.new()
	b.size = hi - lo
	return Transform3D(Basis.IDENTITY, (lo + hi) * 0.5) * b.get_faces()


# --- Stream, fires and air ------------------------------------------------------------------------------------

func _stream() -> void:
	_water = Kit.make(WATER, {"rings": _rings})
	var level: float = float(Kit.stage["water"])
	var rim: Array = Kit.stage["rim"]                   # z -> x of the edge over which it falls
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for r: Array in rim:
		st.add_vertex(Vector3(float(r[1]) + 0.1, level, r[0]))
		st.add_vertex(Vector3(34.0, level, r[0]))
	_put(st.commit(), _water, Vector3.ZERO, L_WORLD, false)
	var fall: SurfaceTool = SurfaceTool.new()
	fall.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 14
	for i: int in range(rim.size()):
		var run: float = 0.0
		var last: Vector3 = Vector3(float(rim[i][1]) + 0.1, level, rim[i][0])
		for k: int in range(n + 1):
			var t: float = float(k) / float(n)
			var p: Vector3 = Vector3(float(rim[i][1]) + 0.1 - 3.6 * sqrt(t) - 0.4 * t, level - 14.0 * t, lerpf(rim[i][0], 10.0, -0.10 * t))
			run += p.distance_to(last)
			last = p
			fall.set_uv(Vector2(float(i) / float(rim.size() - 1), run))
			fall.add_vertex(p)
	for i: int in range(rim.size() - 1):
		for k: int in range(n):
			var a: int = i * (n + 1) + k
			for q: int in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				fall.add_index(q)
	_put(fall.commit(), Kit.make(FALL), Vector3.ZERO, L_WORLD, false)


func _fires() -> void:
	var quad: QuadMesh = QuadMesh.new()
	var i: int = 0
	for f: Dictionary in Kit.stage["flames"]:
		i += 1
		var mi: MeshInstance3D = _put(quad, Kit.make(FLAME, {"size": Vector2(f["w"], f["h"]), "seed": float(i) * 0.37}), Kit.vec(f["pos"]), L_OVERLAY, false)
		mi.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 3, 2))
		(mi.material_override as ShaderMaterial).render_priority = 9
	for f: Dictionary in Kit.stage["fires"]:
		var p: Vector3 = Kit.vec(f["pos"])
		if BOARD.grow(1.0).has_point(Vector2(p.x, p.z)):
			var o: OmniLight3D = omni(p, Color(1.0, 0.55, 0.25), float(f["energy"]) * 1.1, float(f["reach"]) * 0.62)
			o.set_meta("base", float(f["energy"]) * 1.1)
			fires.append(o)
		var big: float = clampf(float(f["energy"]), 0.5, 2.4)
		var q: QuadMesh = QuadMesh.new()
		q.size = Vector2.ONE * (1.3 + big * 0.9)
		var m: ShaderMaterial = Kit.make(HALO, {"strength": 0.10 + big * 0.045})
		m.render_priority = 8
		_halos.append(m)
		_put(q, m, p, L_OVERLAY, false)
	spell_light = omni(Vector3.ZERO, Color.WHITE, 0.0, 5.0)


func _air() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var hearths: Array = Kit.stage["flames"]
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = LEAVES + hearths.size() * 12
	for i: int in range(mm.instance_count):
		var spark: bool = i >= LEAVES
		var at: Vector3 = Vector3(rng.randf_range(-6.0, 17.0), rng.randf_range(4.0, 8.0), rng.randf_range(0.0, 17.0))
		if spark:
			at = Kit.vec(hearths[(i - LEAVES) / 12]["pos"]) + Vector3(rng.randf_range(-0.12, 0.12), 0.1, rng.randf_range(-0.12, 0.12))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		mm.set_instance_custom_data(i, Color(rng.randf(), 1.0 if spark else 0.0, rng.randf_range(0.7, 1.4), rng.randf()))
	_drift = MultiMeshInstance3D.new()
	_drift.multimesh = mm
	_drift.material_override = Kit.make(DRIFT)
	var fumes: Array = Kit.stage["smokes"]
	var ms: MultiMesh = MultiMesh.new()
	ms.transform_format = MultiMesh.TRANSFORM_3D
	ms.use_custom_data = true
	ms.mesh = quad
	ms.instance_count = fumes.size() * 11
	for i: int in range(ms.instance_count):
		var s: Dictionary = fumes[i / 11]
		ms.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * float(s["size"])), Kit.vec(s["pos"])))
		ms.set_instance_custom_data(i, Color(float(i % 11) / 11.0, rng.randf(), s["strength"], 0.0))
	_smoke = MultiMeshInstance3D.new()
	_smoke.multimesh = ms
	_smoke.material_override = Kit.make(SMOKE)
	(_smoke.material_override as ShaderMaterial).render_priority = -5
	for m: MultiMeshInstance3D in [_drift, _smoke]:
		m.layers = L_OVERLAY
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB(Vector3(-12, -4, -12), Vector3(44, 34, 38))
		add_child(m)


# --- The hour ---------------------------------------------------------------------------------------------------

## The evening goes on while the battle lasts. 0 = golden, 1 = the sun touches the hills.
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
	Kit.set_hour(h)
	var c: Vector3 = Kit.now["sun"]
	sun.light_color = Color(c.x, c.y, c.z).linear_to_srgb()
	sun.light_energy = Kit.now["sun_energy"]
	Kit.set_all("sky_light", Vector3(0.94, 1.05, 1.40))
	Kit.set_all("bounce_light", c * float(Kit.now["sun_energy"]) * 2.2)


# --- What the battle tells the stage ------------------------------------------------------------------------------

## Drops a ring on the stream at a world position.
func ripple(at: Vector3, strength: float = 1.0) -> void:
	_rings[_next_ring] = Vector4(at.x, at.z, 0.0, strength)
	_next_ring = (_next_ring + 1) % 16


## 1 = normal light, lower = the stage steps back behind the fighters.
func set_dusk(v: Vector3) -> void:
	Kit.set_all("dusk", v)


## The patch of ground that keeps its light while the rest goes dark.
func set_pool(a: Vector3, b: Vector3) -> void:
	Kit.set_all("pool", Vector4(a.x, a.z, b.x, b.z))


func set_pool_strength(k: float) -> void:
	Kit.set_all("pool_size", Vector2(k, 2.4))


## Chest and barricade follow the rules snapshot; nothing here is remembered elsewhere.
func settle(snapshot: Dictionary) -> void:
	var fence: Node3D = props["fence"]
	if fence.has_meta("fall"):
		(fence.get_meta("fall") as Tween).kill()
		fence.remove_meta("fall")
	fence.visible = not (snapshot["obstacles"] as Dictionary).is_empty()
	fence.rotation = Vector3.ZERO
	fence.position = Kit.vec(Kit.stage["pivots"]["fence"])
	(_prop_mats["fence"] as ShaderMaterial).set_shader_parameter("gone", 0.0)
	_chest_tone((snapshot["chests"] as Dictionary).is_empty())


func open_chest() -> void:
	_chest_tone(true)


func chest_open() -> bool:
	return (_prop_mats["chest"] as ShaderMaterial).get_shader_parameter("tone") != Vector3.ONE


func _chest_tone(open: bool) -> void:
	(_prop_mats["chest"] as ShaderMaterial).set_shader_parameter("tone", Vector3(0.62, 0.60, 0.66) if open else Vector3.ONE)


func break_barricade() -> void:
	var fence: Node3D = props["fence"]
	var mat: ShaderMaterial = _prop_mats["fence"]
	var tw: Tween = fence.create_tween()
	fence.set_meta("fall", tw)
	tw.tween_property(fence, "rotation:z", deg_to_rad(-84.0), 0.32).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(func(k: float) -> void: mat.set_shader_parameter("gone", k), 0.0, 1.0, 0.30)
	tw.tween_property(fence, "visible", false, 0.0)


## Windows for everyone in figures (anything -> place of the feet) whom masonry or a crown hides.
func uncover(figures: Dictionary, delta: float, look: bool) -> void:
	var at: Vector3 = eye.camera.global_position
	var now: Dictionary = {"who": figures, "eye": at, "look": look, "auto": cuts.auto}
	_calm = _calm + delta if now == _asked else 0.0
	_asked = now
	if _calm > 1.0:                                       # nobody moves: every window has long found its place
		return
	cuts.run(figures, at, delta, look)
	crowns.auto = cuts.auto
	crowns.run(figures, at, delta, look)
	var spots: PackedVector4Array = PackedVector4Array()
	for v: Array in crowns._open.values():
		if spots.size() < 6 and float(v[0]) > 0.0:
			spots.append(Vector4(v[1].x, v[1].y, v[1].z, 0.78 * smoothstep(0.0, 1.0, float(v[0]))))
	spots.resize(6)
	if _leaf.get_shader_parameter("peek") != spots:
		_leaf.set_shader_parameter("peek", spots)


func _process(delta: float) -> void:
	var t: float = float(Time.get_ticks_msec()) * 0.001
	var power: float = float(Kit.now["fire"])
	Kit.set_all("fire_light", Vector3(1.0, 0.40, 0.12) * power * (0.96 + 0.03 * sin(t * 7.3) + 0.03 * sin(t * 12.1 + 1.0)))
	for i: int in range(fires.size()):
		fires[i].light_energy = float(fires[i].get_meta("base")) * power * (0.95 + 0.05 * sin(t * 8.1 + float(i) * 2.1) + 0.04 * sin(t * 15.3 + float(i)))
	var live: bool = false
	for i: int in range(16):
		if _rings[i].z >= 0.0:
			_rings[i].z += delta
			live = true
			if _rings[i].z > 1.6:
				_rings[i].z = -1.0
	if live:
		_water.set_shader_parameter("rings", _rings)


## Everything that depends on the device and on what the player has set. A phone never gets multisampling (the resolve
## copies of Adreno's GLES3 driver) and draws 2048 (light: 1024) of shadow map.
func _resize() -> void:
	var low: bool = Options.low
	var phone: bool = Options.mobile
	viewport.msaa_3d = Viewport.MSAA_DISABLED if phone or low else Viewport.MSAA_2X
	RenderingServer.directional_shadow_atlas_set_size(1024 if low else 2048, true)
	for g: GeometryInstance3D in _far:
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if phone or low else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for g: GeometryInstance3D in _spare:
		g.visible = not low
	_drift.multimesh.visible_instance_count = LEAVES / 2 if low else -1
	eye.refresh()
