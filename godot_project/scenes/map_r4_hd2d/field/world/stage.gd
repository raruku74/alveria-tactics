extends Node3D
## Builds the irrigation village: baked houses and ground, channels with moving water, palms in the wind, morning sun. Game rules never look in
## here; the battle only tells it which tile is which now (settle), and water, wet beds, sluice boards and lever follow that.

const Kit := preload("res://scenes/map_r4_hd2d/field/world/kit.gd")
const Options := preload("res://scenes/map_r4_hd2d/kit/options.gd")
const Eye := preload("res://scenes/map_r4_hd2d/field/world/eye.gd")
const Cuts := preload("res://scenes/map_r4_hd2d/field/world/cuts.gd")
const DIR: String = "res://scenes/map_r4_hd2d/field/shaders/"
const MATTER: Shader = preload("res://scenes/map_r4_hd2d/field/shaders/matter.gdshader")
const MATTER_CUT: Shader = preload("res://scenes/map_r4_hd2d/field/shaders/matter_cut.gdshader")
const CLOTH: Shader = preload("res://scenes/map_r4_hd2d/field/shaders/cloth.gdshader")
const PROPS: Shader = preload("res://scenes/map_r4_hd2d/field/shaders/props.gdshader")
const LEAF: Shader = preload("res://scenes/map_r4_hd2d/field/shaders/leaf.gdshader")
const WATER: Shader = preload("res://scenes/map_r4_hd2d/field/shaders/water.gdshader")
const SKY: Shader = preload("res://scenes/map_r4_hd2d/field/shaders/sky.gdshader")
const SMOKE: Shader = preload("res://scenes/map_r4_hd2d/field/shaders/smoke.gdshader")
const DRIFT: Shader = preload("res://scenes/map_r4_hd2d/field/shaders/drift.gdshader")

const L_WORLD: int = 1
const L_OVERLAY: int = 2
const L_ACTOR: int = 4
const SHADED: Rect2 = Rect2(-4.0, -6.0, 31.0, 27.0)     ## x, z of everything whose shadow can be seen
const BOARD: Rect2 = Rect2(0.0, -0.4, 21.6, 17.0)
const NEAR: Rect2 = Rect2(-8.0, -1.0, 32.0, 26.0)
const MOTES: int = 90
const W: int = 21
const H: int = 15
const DEEP: String = "~+b"                              ## under a bridge the water is deep as well
const NORTH: Array[Vector2i] = [Vector2i(5, 4), Vector2i(6, 4)]
const SOUTH: Array[Vector2i] = [Vector2i(9, 10), Vector2i(10, 10)]
const BOARD_UP: float = 0.27                              ## how far an open sluice board is lifted

var viewport: SubViewport
var post: HD2DPostProcessor
var eye: Eye
var sun: DirectionalLight3D
var env: Environment
var movers: Dictionary = {}                 ## "gate_n", "gate_s", "lever" -> their meshes
var spell_light: OmniLight3D
var cuts: Cuts = Cuts.new()                  ## masonry: round windows
var crowns: Cuts = Cuts.new()                ## trees: asked only who stands behind them

var _water: ShaderMaterial
var _leaf: ShaderMaterial
var _state: PackedFloat32Array = PackedFloat32Array()   ## per tile: how full, how deep, how wet
var _goal: PackedFloat32Array = PackedFloat32Array()
var _state_map: ImageTexture
var _flow: Tween
var _boards: Vector2 = Vector2(0.0, 1.0)     ## sluice boards north and south: 0 shut, 1 lifted
var _symbols: PackedStringArray = PackedStringArray()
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
	_state.resize(W * H * 4)
	_state_map = ImageTexture.create_from_image(_picture())
	Kit.set_all("state_tex", _state_map)
	_light()
	_solids()
	_waters()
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
	var plain: StandardMaterial3D = StandardMaterial3D.new()
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	for id: String in groups:
		for mesh: ArrayMesh in groups[id]:
			var box: AABB = mesh.get_aabb()
			var near: bool = SHADED.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
			var on_board: bool = BOARD.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
			var mi: MeshInstance3D
			match id:
				"house", "wood":                                # shadows stay whole, because separate plain bodies throw them
					mi = _put(mesh, open, Vector3.ZERO, L_WORLD, false)
					var dark: MeshInstance3D = _put(mesh.shadow_mesh, plain, Vector3.ZERO, L_WORLD, true)
					dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				"cloth":
					mi = _put(mesh, cloth, Vector3.ZERO, L_WORLD, true)
				"props":
					mi = _put(mesh, things, Vector3.ZERO, L_WORLD, near)
				"gate_n", "gate_s", "lever":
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


# --- Water and air ----------------------------------------------------------------------------------------------

## One flat piece for every tile of channel on the board, long strips outside it. How full, deep and wet a tile is stands in a small picture
## (state_tex) that water, beds and banks read alike, so they can never disagree.
func _waters() -> void:
	_water = Kit.make(WATER, {"rings": _rings})
	_water.render_priority = -10
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var level: float = float(Kit.stage["water"])
	for z: int in range(H):
		for x: int in range(W):
			if (z == 4 or z == 10) or x == 10:
				_sheet(st, Rect2(x, z, 1, 1), level)
	for r: Rect2 in [Rect2(-14, 4, 14, 1), Rect2(-14, 10, 14, 1), Rect2(21, 4, 14, 1), Rect2(21, 10, 14, 1), Rect2(10, -14, 1, 14), Rect2(10, 15, 1, 14)]:
		_sheet(st, r, level)
	var mi: MeshInstance3D = _put(st.commit(), _water, Vector3.ZERO, L_WORLD, false)
	mi.name = "Water"


func _sheet(st: SurfaceTool, r: Rect2, y: float) -> void:
	var mid: Vector2 = r.get_center().clamp(Vector2(0.5, 0.5), Vector2(W - 0.5, H - 0.5))
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		st.set_uv(mid)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(r.position.x + c.x * r.size.x, y, r.position.y + c.y * r.size.y))


func _picture() -> Image:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(_state.size())
	for i: int in range(_state.size()):
		bytes[i] = int(clampf(_state[i], 0.0, 1.0) * 255.0 + 0.5)
	return Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, bytes)


## Which symbol lies on every tile now (rows of the map with the changes of the battle). seconds = 0: at once (loading, rewinding).
func settle(rows: PackedStringArray, seconds: float = 0.0) -> void:
	if rows == _symbols:
		return
	_symbols = rows
	_goal = _wanted(rows)
	var boards: Vector2 = Vector2(1.0 if _wet_symbol(rows[4][5]) else 0.0, 1.0 if _wet_symbol(rows[10][10]) else 0.0)
	if _flow != null:
		_flow.kill()
	if seconds <= 0.0:
		_mix(_goal, _goal, 1.0)
		_lift(boards)
		return
	var from: PackedFloat32Array = _state.duplicate()
	_flow = create_tween()
	_flow.tween_method(_lift, _boards, boards, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flow.tween_method(func(k: float) -> void: _mix(from, _goal, k), 0.0, 1.0, maxf(seconds - 0.55, 0.2)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## For the checks: how full, how deep, how wet a tile is shown.
func shown(tile: Vector2i) -> Vector3:
	var i: int = (tile.y * W + tile.x) * 4
	return Vector3(_state[i], _state[i + 1], _state[i + 2])


static func _wet_symbol(s: String) -> bool:
	return s in "~+sb"


func _wanted(rows: PackedStringArray) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(W * H * 4)
	for z: int in range(H):
		for x: int in range(W):
			var s: String = rows[z][x]
			var i: int = (z * W + x) * 4
			var at: Vector2i = Vector2i(x, z)
			out[i + 3] = 1.0
			if _wet_symbol(s):
				out[i] = 1.0
				out[i + 1] = 0.0 if s == "s" or at == Vector2i(10, 7) else 1.0
				out[i + 2] = 1.0
			elif at in SOUTH:                             # a drained bed stays damp, the northern one has been dry for weeks
				out[i + 2] = 0.42
	var deep: PackedFloat32Array = out.duplicate()     # land takes the depth of the water beside it, so that no edge of the picture shows
	for z: int in range(H):
		for x: int in range(W):
			if (z == 4 or z == 10) or x == 10:
				continue
			var sum: float = 0.0
			var n: int = 0
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var q: Vector2i = Vector2i(x, z) + d
				if q.x >= 0 and q.y >= 0 and q.x < W and q.y < H and (q.y == 4 or q.y == 10 or q.x == 10):
					sum += out[(q.y * W + q.x) * 4 + 1]
					n += 1
			if n > 0:
				deep[(z * W + x) * 4 + 1] = sum / float(n)
	return deep


func _mix(a: PackedFloat32Array, b: PackedFloat32Array, k: float) -> void:
	for i: int in range(b.size()):
		_state[i] = lerpf(a[i], b[i], k)
	_state_map.update(_picture())


func _lift(b: Vector2) -> void:
	_boards = b
	for id: String in movers:
		for m: MeshInstance3D in movers[id]:
			match id:
				"gate_n":
					m.position.y = b.x * BOARD_UP
				"gate_s":
					m.position.y = b.y * BOARD_UP


## The lever goes over at once; the boards answer a turn later.
func pull(on: bool, instant: bool = false) -> void:
	for m: MeshInstance3D in movers.get("lever", []):
		var to: float = deg_to_rad(-77.0) if on else 0.0
		if instant:
			m.rotation.z = to
		else:
			create_tween().tween_property(m, "rotation:z", to, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## While someone who cannot swim chooses a tile, the deep reaches wear thin bars.
func bar_deep(on: bool) -> void:
	_water.set_shader_parameter("barred", 1.0 if on else 0.0)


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
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf_range(-3.0, 24.0), rng.randf_range(0.3, 2.6), rng.randf_range(-2.0, 17.0))))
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
	Kit.set_all("sky_light", Vector3(1.30, 1.44, 1.72))
	Kit.set_all("bounce_light", c * Vector3(1.0, 0.86, 0.68) * float(Kit.now["sun_energy"]) * 2.2)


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
