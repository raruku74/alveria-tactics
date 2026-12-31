extends Node3D
## Builds the harbour: baked houses and quays, the canal and the sea, boats that ride on it, thin mist over the water, the low sun of an early
## morning. Game rules never look in here; the battle only tells it whether the drawbridge is down.

const Kit := preload("res://scenes/map_v8_hd2d/field/world/kit.gd")
const Options := preload("res://scenes/map_v8_hd2d/kit/options.gd")
const Eye := preload("res://scenes/map_v8_hd2d/field/world/eye.gd")
const Cuts := preload("res://scenes/map_v8_hd2d/field/world/cuts.gd")
const Roofs := preload("res://scenes/map_v8_hd2d/field/world/roofs.gd")
const DIR: String = "res://scenes/map_v8_hd2d/field/shaders/"
const MATTER: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/matter.gdshader")
const MATTER_CUT: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/matter_cut.gdshader")
const CLOTH: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/cloth.gdshader")
const PROPS: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/props.gdshader")
const FILM: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/roof_film.gdshader")
const FILM_DEPTH: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/roof_depth.gdshader")
const LEAF: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/leaf.gdshader")
const WATER: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/water.gdshader")
const SKY: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/sky.gdshader")
const MIST: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/mist.gdshader")
const SMOKE: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/smoke.gdshader")
const DRIFT: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/drift.gdshader")

const L_WORLD: int = 1
const L_OVERLAY: int = 2
const L_ACTOR: int = 4
const SHADED: Rect2 = Rect2(-7.0, -6.0, 36.0, 26.0)     ## x, z of everything whose shadow can be seen
const BOARD: Rect2 = Rect2(0.0, -0.4, 28.0, 16.0)
const NEAR: Rect2 = Rect2(-8.0, -1.0, 36.0, 26.0)
const MOTES: int = 90
const LEVEL: float = -0.80                              ## the sea, below the edge of the quays
const STACKS: Array[Vector2] = [Vector2(4.3, 0.6), Vector2(2.5, 3.7), Vector2(7.5, 3.6), Vector2(15.5, 3.8), Vector2(1.6, 10.5), Vector2(6.5, 10.6), Vector2.INF, Vector2(16.5, 10.6)]   ## the chimneys of the eight houses (tools/world.py)
const RAISED: float = deg_to_rad(80.0)                  ## how far the two leaves of the bridge stand up
const HAND: float = deg_to_rad(-50.0)                   ## the lever goes over from left to right
const CART: Array[String] = ["wagon_body", "wagon_cover", "wagon_wheel"]     ## parts for play/wagon.gd, not of the town

var viewport: SubViewport
var post: HD2DPostProcessor
var eye: Eye
var sun: DirectionalLight3D
var env: Environment
var movers: Dictionary = {}                 ## "span_w", "span_e", "lever", "boat_a".. -> their meshes
var down: bool = false                       ## the bridge as it is shown
var cart: Dictionary = {}                    ## part of a wagon -> its meshes
var spell_light: OmniLight3D
var cuts: Cuts = Cuts.new()                  ## masonry: round windows
var roofs: Roofs = Roofs.new()               ## houses that open for whoever stands behind them
var crowns: Cuts = Cuts.new()                ## trees: asked only who stands behind them

var _water: ShaderMaterial
var _leaf: ShaderMaterial
var _mist: ShaderMaterial
var _swing: float = 1.0                      ## 1 = both leaves stand up, 0 = the way is open
var _turn: Tween
var _time: float = 0.0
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
	_waters()
	_lift(1.0)
	spell_light = omni(Vector3.ZERO, Color.WHITE, 0.0, 5.0)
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
	env.ambient_light_color = Color(0.46, 0.52, 0.62)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
	env.tonemap_white = 2.4
	env.tonemap_exposure = 0.90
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
	var groups: Dictionary = (load(Kit.HOME + "res/village.res") as Resource).get_meta("groups")
	var stone: ShaderMaterial = Kit.make(MATTER)
	var open: ShaderMaterial = Kit.make(MATTER_CUT)
	var cloth: ShaderMaterial = Kit.make(CLOTH)
	var things: ShaderMaterial = Kit.make(PROPS)
	_leaf = Kit.make(LEAF)
	cuts.admit("house", PackedVector3Array())
	for m: ShaderMaterial in [open, cloth, things]:
		cuts.add("house", m)
	for m: ShaderMaterial in [open, cloth, _leaf]:
		roofs.add(m)
	var film: ShaderMaterial = Kit.make(FILM)
	var under: ShaderMaterial = Kit.make(FILM_DEPTH)
	under.render_priority = 10                              # after every figure, every coloured shape and every light
	film.render_priority = 11
	roofs.add(film)
	roofs.add(under)
	var plain: StandardMaterial3D = StandardMaterial3D.new()
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	for id: String in groups:
		for mesh: ArrayMesh in groups[id]:
			var box: AABB = mesh.get_aabb()
			var near: bool = SHADED.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
			var on_board: bool = BOARD.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
			var mi: MeshInstance3D
			match id:
				"wagon_body", "wagon_cover", "wagon_wheel":
					cart.get_or_add(id, []).append(mesh)
					continue
				"house", "wood":                                # shadows stay whole, because separate plain bodies throw them
					mi = _put(mesh, open, Vector3.ZERO, L_WORLD, false)
					var dark: MeshInstance3D = _put(mesh.shadow_mesh, plain, Vector3.ZERO, L_WORLD, true)
					dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
					if id == "house" and on_board:
						for m: ShaderMaterial in [under, film]:
							var veil: MeshInstance3D = _put(mesh, m, Vector3.ZERO, L_OVERLAY, false)
							veil.visible = false
							roofs.films.append([veil, box])
				"cloth":
					mi = _put(mesh, cloth, Vector3.ZERO, L_WORLD, true)
				"props":
					mi = _put(mesh, things, Vector3.ZERO, L_WORLD, near)
				"span_w", "span_e", "lever", "boat_a", "boat_b", "boat_c", "boat_d", "boat_e", "boat_f":
					mi = _put(mesh, stone, Kit.vec(Kit.stage["pivots"][id]), L_WORLD, true)
					mi.extra_cull_margin = 0.5
					if not movers.has(id):
						movers[id] = []
					(movers[id] as Array).append(mi)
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


## Plain bodies that can hide somebody: a box for every house (all of them share the materials with the windows), a rough ball for every crown.
func _bodies() -> void:
	for b: Array in Kit.stage["bodies"]:
		cuts.admit("house", _box(Vector3(b[1], b[3], b[5]), Vector3(b[2], b[4], b[6])))
	for r: Array in Kit.stage["prisms"]:
		cuts.admit("house", _prism(r))
	for i: int in range((Kit.stage["bodies"] as Array).size()):      # walls and roof of one house in one body
		var b: Array = Kit.stage["bodies"][i]
		var r: Array = Kit.stage["prisms"][i]
		var all: PackedVector3Array = _box(Vector3(b[1], b[3], b[5]), Vector3(b[2], b[4], b[6])) + _prism(r)
		if STACKS[i] != Vector2.INF:
			var up: float = lerpf(b[4], r[5], 0.6)
			all += _box(Vector3(STACKS[i].x - 0.15, up - 0.3, STACKS[i].y - 0.15), Vector3(STACKS[i].x + 0.15, up + 0.6, STACKS[i].y + 0.15))
		roofs.admit(Rect2(r[0], r[2], r[1] - r[0], r[3] - r[2]), all)
	roofs.ready()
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


## A roof: x0, x1, z0, z1, eave, ridge, way of the ridge.
static func _prism(r: Array) -> PackedVector3Array:
	var lo: float = r[4]
	var hi: float = r[5]
	var a: PackedVector3Array = [Vector3(r[0], lo, r[2]), Vector3(r[1], lo, r[2]), Vector3(r[1], lo, r[3]), Vector3(r[0], lo, r[3])]
	var p: Vector3 = Vector3(r[0], hi, (float(r[2]) + float(r[3])) * 0.5)
	var q: Vector3 = Vector3(r[1], hi, p.z)
	if str(r[6]) == "z":
		p = Vector3((float(r[0]) + float(r[1])) * 0.5, hi, r[2])
		q = Vector3(p.x, hi, r[3])
		return [a[0], a[3], q, a[0], q, p, a[1], a[2], q, a[1], q, p, a[0], a[1], p, a[3], a[2], q]
	return [a[0], a[1], q, a[0], q, p, a[3], a[2], q, a[3], q, p, a[0], a[3], p, a[1], a[2], q]


# --- Water and air ----------------------------------------------------------------------------------------------

## One level for the canal and the sea. Thin mist lies in two sheets close over the open water and nowhere else.
func _waters() -> void:
	_water = Kit.make(WATER, {"rings": _rings})
	_water.render_priority = -10
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: Rect2 in [Rect2(10, 3, 2, 11), Rect2(10, -6.4, 2, 6.3), Rect2(20, -26, 15, 40), Rect2(-60, 14, 95, 80)]:
		_sheet(st, r, LEVEL)
	var mi: MeshInstance3D = _put(st.commit(), _water, Vector3.ZERO, L_WORLD, false)
	mi.name = "Water"
	_mist = Kit.make(MIST)
	_mist.render_priority = -6
	for y: float in [-0.52, -0.22, 0.16]:
		var sm: SurfaceTool = SurfaceTool.new()
		sm.begin(Mesh.PRIMITIVE_TRIANGLES)
		for r: Rect2 in [Rect2(20, -26, 15, 40), Rect2(-60, 14, 95, 60)]:
			_sheet(sm, r, y)
		var fog: MeshInstance3D = _put(sm.commit(), _mist, Vector3.ZERO, L_WORLD, false)
		fog.name = "Mist_%d" % get_child_count()


func _sheet(st: SurfaceTool, r: Rect2, y: float) -> void:
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		st.set_uv(c)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(r.position.x + c.x * r.size.x, y, r.position.y + c.y * r.size.y))


# --- The drawbridge ----------------------------------------------------------------------------------------------

## Lowers or raises both leaves. seconds = 0: at once (loading, rewinding).
func bridge(on: bool, seconds: float = 0.0) -> void:
	down = on
	if _turn != null:
		_turn.kill()
	var to: float = 0.0 if on else 1.0
	if seconds <= 0.0:
		_lift(to)
		return
	_turn = create_tween()
	if on:                                                 # it falls the last hand and rebounds once
		_turn.tween_method(_lift, _swing, 0.0, seconds * 0.82).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_turn.tween_method(_lift, 0.0, 0.035, seconds * 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_turn.tween_method(_lift, 0.035, 0.0, seconds * 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	else:
		_turn.tween_method(_lift, _swing, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## For the checks: 0 = the way is open, 1 = both leaves stand up.
func raised() -> float:
	return _swing


func _lift(k: float) -> void:
	_swing = k
	for m: MeshInstance3D in movers.get("span_w", []):
		m.rotation.z = k * RAISED
	for m: MeshInstance3D in movers.get("span_e", []):
		m.rotation.z = -k * RAISED


## The lever goes over at once; the leaves answer.
func pull(on: bool, instant: bool = false) -> void:
	for m: MeshInstance3D in movers.get("lever", []):
		var to: float = HAND if on else 0.0
		if instant:
			m.rotation.z = to
		else:
			create_tween().tween_property(m, "rotation:z", to, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The boats ride on the swell, every one in its own time.
func _ride(delta: float) -> void:
	_time += delta
	var i: int = 0
	for id: String in movers:
		if id.begins_with("boat"):
			i += 1
			var t: float = _time * (0.9 + 0.07 * i) + i * 1.7
			for m: MeshInstance3D in movers[id]:
				m.position.y = LEVEL + 0.018 * sin(t)
				m.rotation = Vector3(0.028 * sin(t * 0.83 + 1.0), 0.012 * sin(t * 0.31), 0.018 * sin(t * 1.13))


func _air() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = MOTES
	for i: int in range(MOTES):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf_range(-3.0, 27.0), rng.randf_range(0.3, 2.6), rng.randf_range(-2.0, 17.0))))
		mm.set_instance_custom_data(i, Color(rng.randf(), 0.0, rng.randf_range(0.7, 1.4), rng.randf()))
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

## The morning goes on while the battle lasts. 0 = early, 1 = the sun stands higher and whiter.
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
	Kit.set_all("sky_light", Kit.now["sky"])
	Kit.set_all("bounce_light", c * Vector3(1.0, 0.84, 0.64) * float(Kit.now["sun_energy"]) * 2.2)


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


## Crowns give way to everyone in figures (anything -> place of the feet); a round window opens in the masonry before every place in spots.
func uncover(figures: Dictionary, spots_: Dictionary, delta: float, look: bool) -> void:
	var at: Vector3 = eye.camera.global_position
	var now: Dictionary = {"who": figures, "spots": spots_, "eye": at, "look": look, "auto": cuts.auto}
	_calm = _calm + delta if now == _asked else 0.0
	_asked = now
	if _calm > 1.0:                                       # nobody moves: every window has long found its place
		return
	cuts.run(spots_, at, delta, look)
	crowns.auto = cuts.auto
	crowns.run(figures, at, delta, look)
	var spots: PackedVector4Array = PackedVector4Array()
	var open: Dictionary = cuts._open.duplicate()          # creepers on a wall give way together with the wall
	for who: Variant in crowns._open:
		if float(crowns._open[who][0]) >= float(open.get(who, [0.0])[0]):
			open[who] = crowns._open[who]
	var near: Array = open.values()
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[1].distance_squared_to(at) < b[1].distance_squared_to(at))
	for v: Array in near:
		if spots.size() < 6 and float(v[0]) > 0.0:
			spots.append(Vector4(v[1].x, v[1].y, v[1].z, 0.78 * smoothstep(0.0, 1.0, float(v[0]))))
	spots.resize(6)
	if _leaf.get_shader_parameter("peek") != spots:
		_leaf.set_shader_parameter("peek", spots)


func _process(delta: float) -> void:
	_ride(delta)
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
	_drift.multimesh.visible_instance_count = MOTES / 2 if low else -1
	eye.refresh()
