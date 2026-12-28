extends RefCounted
## 部品箱: hands out single pieces of the winter village for other maps, and builds snow and lake ice for them. kit_sample.gd is a whole
## small map made with nothing else. Every piece stands on y = 0 of its own node, 1 unit = 1 m, with light for open snow baked in.
##
##   Kit.open_elsewhere()                         once, before anything else (instead of Look.open())
##   Kit.sun_and_sky(world, sun, environment)     sky as Environment.BG_SKY, the sun with its shadow
##   Kit.part("spruce", Vector3(3, 0, 4))         a node, ready to be added; Kit.names() lists all pieces
##   Kit.snow(rect, step, height)                 雪原: snow as a mesh over any height function, slopes included
##   Kit.ice_lake(rect, level, shore)             凍湖: ice of any outline; Kit.bank() gives the snow its shore
##   Kit.reflect(node, mirror)                    lets the ice throw back a piece
##   Kit.fires("lantern_post", at)                where its lamps burn: hand these to snow() and ice_lake() and they glow below them
##   Kit.snowfall(count), Kit.aurora(...)         flakes round the camera, a faint curtain of northern light
##   Kit.warm(node, lamps)                        lamps shine on the pieces round them, not on the ground alone
##   Kit.peek(spots)                              opens crowns of trees round figures that stand behind them
##   Kit.dress(mesh, "matter", 0)                 any mesh of your own in one of the materials
##   Look.set_hour(0.0 .. 1.0), Kit.turn(sun)     clear day, blue dusk, starry night

const Look := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/look.gd")
const Cuts := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/cuts.gd")
const FAR: Vector4 = Vector4(1.0e6, 1.0e6, 1.0, 1.0)
const SNOW: Color = Color(0.905, 0.925, 0.965)
const WORLD_LAYER: int = 1
const OVER_LAYER: int = 2

static var _shelf: Dictionary = {}
static var _common: Dictionary = {}          ## materials that all pieces share, so that many pieces cost few changes
static var _count: int = 0


## Opens the textures of the kit for a map of its own: the painting and the light of the village board are put away.
static func open_elsewhere() -> void:
	Look.open()
	_common.clear()
	Look.set_all("floor_rect", FAR)
	Look.set_all("lake_rect", FAR)
	Look.set_all("mirror_on", 0.0)
	Look.set_all("probe_all", _dot(open_light()))
	Look.set_all("probe_side", _dot(Color(0.0, 0.0, 0.86, 0.92)))


## The baked light of a place, as the shaders want it: share of the sky 0..1, noon sun and evening sun that bounce up from the
## snow, light of lamps 0..5.
static func open_light(sky: float = 0.92, noon: float = 0.03, lamps: float = 0.0, dusk: float = 0.02) -> Color:
	var s: Array = Look.stage["scale"]
	return Color(sqrt(clampf(sky / float(s[0]), 0.0, 1.0)), sqrt(clampf(noon / float(s[1]), 0.0, 1.0)), sqrt(clampf(lamps / float(s[2]), 0.0, 1.0)), sqrt(clampf(dusk / float(s[3]), 0.0, 1.0)))


static func _dot(c: Color) -> ImageTexture:
	var img: Image = Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return ImageTexture.create_from_image(img)


# --- light ---------------------------------------------------------------------------------------------------------------------

static func sun_and_sky(parent: Node, sun: DirectionalLight3D, env: Environment) -> void:
	var sky: Sky = Sky.new()
	sky.sky_material = Look.make("sky")
	sky.radiance_size = Sky.RADIANCE_SIZE_32                     # nothing is lit by it, it is only looked at
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR            # the finishing pass does this
	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "Air"
	we.environment = env
	parent.add_child(we)
	sun.name = "SunAndMoon"
	sun.shadow_enabled = true
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.1
	sun.shadow_blur = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	parent.add_child(sun)


## Turns the light to where sun or moon stand at the hour that Look has now. Call it after Look.set_hour().
static func turn(sun: DirectionalLight3D) -> void:
	var d: Vector3 = Look.now["sun_dir"]
	sun.look_at_from_position(-d * 20.0, Vector3.ZERO, Vector3.UP)
	sun.visible = (Look.now["sun_light"] as Vector3).length() > 0.01


# --- pieces ----------------------------------------------------------------------------------------------------------------------

static func _open_shelf() -> void:
	if _shelf.is_empty():
		_shelf = (load(Look.HOME + "res/parts.res") as Resource).get_meta("parts")


static func names() -> PackedStringArray:
	_open_shelf()
	return PackedStringArray(_shelf.keys())


## Width, height and depth of a piece in metres.
static func size(id: String) -> Vector3:
	_open_shelf()
	return Look.vec(_shelf[id]["size"])


## One piece, turned by yaw degrees. Give it a Cuts object and store, hut and houses open a window wherever they hide a figure; give it a
## second one and the crowns of trees can be asked who stands behind them. Buildings are made for a camera that looks north: no back.
static func part(id: String, at: Vector3 = Vector3.ZERO, yaw: float = 0.0, cuts: Cuts = null, crowns: Cuts = null) -> Node3D:
	_open_shelf()
	var spec: Dictionary = _shelf[id]
	var root: Node3D = Node3D.new()
	root.name = id.to_pascal_case()
	root.position = at
	root.rotation_degrees.y = yaw
	var opened: Dictionary = {}
	var real: Dictionary = {}                                     # name of the building in the piece -> its name on this map
	for key: String in spec["bodies"]:
		if key == "leaf":
			if crowns != null:
				crowns.admit("leaf", spec["bodies"][key], root.transform)
		elif cuts != null:
			_count += 1
			real[key] = "%s_%d" % [key, _count]
			cuts.admit(real[key], spec["bodies"][key], root.transform)
	for rec: Dictionary in spec["meshes"]:
		var kind: String = rec["material"]
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = rec["mesh"]
		mi.name = String(rec["group"]).to_pascal_case()
		mi.layers = OVER_LAYER if kind in ["flame", "smoke"] else WORLD_LAYER
		mi.set_meta("kind", kind)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if rec["cast"] == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind == "shade":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			mi.material_override = _shadow_only()
		elif real.has(rec["cut"]) and kind in ["matter", "rime", "cloth"]:
			if not opened.has(kind):
				opened[kind] = Look.make("matter_cut" if kind == "matter" else kind)
				cuts.add(real[rec["cut"]], opened[kind])
			mi.material_override = opened[kind]
		else:
			mi.material_override = common(kind)
		root.add_child(mi)
	for l: Array in spec["lamps"]:
		root.add_child(halo(Look.vec(l), float(l[3]), float(l[4])))
	return root


## Where the lamps of a piece burn once it stands at `at`: [place, strength].
static func fires(id: String, at: Vector3, yaw: float = 0.0) -> Array:
	_open_shelf()
	var out: Array = []
	for l: Array in _shelf[id]["lamps"]:
		out.append([at + Look.vec(l).rotated(Vector3.UP, deg_to_rad(yaw)), float(l[3])])
	return out


## Lets lamps shine on a piece that stands near them: a small copy of its meshes with their light added. lamps = what fires() gave for the
## whole map. Do it once while the map loads, and only for pieces that need it; big buildings are left as they are.
static func warm(root: Node3D, lamps: Array, most: int = 9000) -> void:
	var near_: Array = lamps.filter(func(l: Array) -> bool: return (l[0] as Vector3).distance_to(root.position) < 6.0)
	if near_.is_empty():
		return
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not (mi.get_meta("kind", "") in ["matter", "rime", "cloth", "leaf", "snow"]) or mi.mesh.surface_get_array_len(0) > most:
			continue
		var a: Array = mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var g: PackedByteArray = a[Mesh.ARRAY_CUSTOM0]
		var t: Transform3D = root.transform * mi.transform
		var full: float = float(Look.stage["scale"][2])
		for i: int in range(v.size()):
			var b: float = _warmth(t * v[i], t.basis * n[i], near_)
			if b > 0.01:
				var had: float = float(g[i * 4 + 2]) / 255.0
				g[i * 4 + 2] = int(sqrt(clampf(had * had + b / full, 0.0, 1.0)) * 255.0)
		a[Mesh.ARRAY_CUSTOM0] = g
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mi.mesh = mesh


## Copies a piece that is already in the tree into the small world that the ice mirrors (stage/mirror.gd).
static func reflect(root: Node3D, mirror: SubViewport) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var kind: String = mi.get_meta("kind", "")
		if kind in ["matter", "cloth", "leaf"]:
			mirror.copy(mi.mesh, common(kind + "_below"), mi.global_transform)


static func _shadow_only() -> Material:
	if not _common.has("shade"):
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_common["shade"] = m
	return _common["shade"]


## The one material of a kind that all pieces share: matter, cloth, leaf, snow, field, rime, flame, smoke.
static func common(kind: String) -> ShaderMaterial:
	if not _common.has(kind):
		_common[kind] = Look.make(kind)
		if kind in ["flame", "smoke"]:
			(_common[kind] as ShaderMaterial).render_priority = 9 if kind == "flame" else 20
	return _common[kind]


## Opens the crowns of the pieces round up to six places: x, y, z = the figure's chest, w = 0 closed .. 1 open. Ask a second Cuts object
## (the last argument of part()) with behind() who stands under a tree.
static func peek(spots: PackedVector4Array) -> void:
	spots.resize(6)
	for kind: String in ["leaf", "snow"]:
		common(kind).set_shader_parameter("peek", spots)


## The glow round a lamp.
static func halo(at: Vector3, strength: float = 1.0, glass: float = 0.07) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * (1.3 + 7.0 * glass)
	var m: ShaderMaterial = Look.make("halo", {"strength": 0.105 * strength})
	m.render_priority = 30
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Halo"
	mi.mesh = quad
	mi.material_override = m
	mi.layers = OVER_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	return mi


# --- snow and ice ------------------------------------------------------------------------------------------------------------

## Any mesh in a material of the kit. shader: "matter" (kind 0..19), "rime" (0..2) or "cloth" (0..4), the numbers stand at the top
## of each shader file. The uv of the mesh must be in metres; uv_scale stretches it if it is not. tint is the colour, light what
## open_light() gives.
static func dress(from: Mesh, shader: String, kind: int, tint: Color = Color.WHITE, uv_scale: Vector2 = Vector2.ONE, light: Color = open_light()) -> ArrayMesh:
	var out: ArrayMesh = ArrayMesh.new()
	for s: int in range(from.get_surface_count()):
		var a: Array = from.surface_get_arrays(s)
		var n: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		uv.resize(n)
		for i: int in range(n):
			uv[i] = uv[i] * uv_scale + Vector2(float(kind) * 64.0 + 1.0, 1.0)
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _lit(a, n, Color(tint, 0.0), light), [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		out.surface_set_material(s, common(shader))
	return out


static func _lit(a: Array, n: int, tint: Color, light: Color) -> Array:
	var col: PackedColorArray = PackedColorArray()
	col.resize(n)
	col.fill(tint)
	var g: PackedByteArray = PackedByteArray()
	g.resize(n * 4)
	for i: int in range(n):
		g[i * 4] = light.r8
		g[i * 4 + 1] = light.g8
		g[i * 4 + 2] = light.b8
		g[i * 4 + 3] = light.a8
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_CUSTOM0] = g
	return a


## How much light the given lamps throw on a spot with this normal; lamps = what fires() gave.
static func _warmth(p: Vector3, n: Vector3, lamps: Array) -> float:
	var warm: float = 0.0
	for l: Array in lamps:
		var to: Vector3 = l[0] - p
		var far: float = to.length()
		if far < 7.0:
			warm += float(l[1]) * maxf(n.dot(to / far), 0.0) / (far * far + 0.4) * smoothstep(7.0, 2.5, far)
	return warm


## 雪原: snow over height(x, z) -> metres; slopes and slides are simply part of that function. step = width of the grid, hole = part that
## another, finer sheet covers, lamps = what fires() gave, trodden(x, z) -> 0..1 = where feet have packed the snow.
static func snow(rect: Rect2, step: float, height: Callable, hole: Rect2 = Rect2(), lamps: Array = [], trodden: Callable = Callable()) -> MeshInstance3D:
	var nx: int = roundi(rect.size.x / step) + 1
	var nz: int = roundi(rect.size.y / step) + 1
	var v: PackedVector3Array = PackedVector3Array()
	var nor: PackedVector3Array = PackedVector3Array()
	var tint: PackedColorArray = PackedColorArray()
	var index: PackedInt32Array = PackedInt32Array()
	var gap: Array[Array] = []
	for j: int in range(nz):
		for i: int in range(nx):
			var x: float = rect.position.x + float(i) * step
			var z: float = rect.position.y + float(j) * step
			v.append(Vector3(x, height.call(x, z), z))
			nor.append(Vector3(float(height.call(x - 0.15, z)) - float(height.call(x + 0.15, z)), 0.3, float(height.call(x, z - 0.15)) - float(height.call(x, z + 0.15))).normalized())
			var feet: float = clampf(float(trodden.call(x, z)), 0.0, 1.0) if trodden.is_valid() else 0.0
			tint.append(SNOW.lerp(Color(0.76, 0.80, 0.88), feet * 0.85))
	for j: int in range(nz - 1):
		for i: int in range(nx - 1):
			var k: int = j * nx + i
			if hole.has_area() and hole.encloses(Rect2(v[k].x, v[k].z, step, step)):
				continue
			for e: Array in [[k, k + 1, Vector2(0, -1)], [k + nx, k + nx + 1, Vector2(0, 1)], [k, k + nx, Vector2(-1, 0)], [k + 1, k + nx + 1, Vector2(1, 0)]] if hole.has_area() else []:
				if hole.encloses(Rect2(Vector2(v[k].x, v[k].z) + (e[2] as Vector2) * step, Vector2(step, step))):
					gap.append([e[0], e[1]])
			index.append_array([k, k + 1, k + nx + 1, k, k + nx + 1, k + nx])
	# a skirt round the edge, so that a coarser sheet may join without a crack
	var rim: Array[int] = []
	for i: int in range(nx):
		rim.append(i)
	for j: int in range(1, nz):
		rim.append(j * nx + nx - 1)
	for i: int in range(nx - 2, -1, -1):
		rim.append((nz - 1) * nx + i)
	for j: int in range(nz - 2, -1, -1):
		rim.append(j * nx)
	for e: Array in gap:                                          # and one round the hole
		var low_: int = v.size()
		for k: int in e:
			v.append(v[k] - Vector3(0.0, 0.8, 0.0))
			nor.append(nor[k])
			tint.append(tint[k])
		index.append_array([e[0], e[1], low_, e[1], low_ + 1, low_, e[1], e[0], low_, low_ + 1, e[1], low_])
	var first: int = v.size()
	for k: int in rim:
		v.append(v[k] - Vector3(0.0, 0.8, 0.0))
		nor.append(nor[k])
		tint.append(tint[k])
	for i: int in range(rim.size() - 1):
		index.append_array([rim[i], rim[i + 1], first + i, rim[i + 1], first + i + 1, first + i])
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nor
	a[Mesh.ARRAY_INDEX] = index
	a = _lit(a, v.size(), SNOW, open_light())
	a[Mesh.ARRAY_COLOR] = tint
	if not lamps.is_empty():
		var g: PackedByteArray = a[Mesh.ARRAY_CUSTOM0]
		for i: int in range(v.size()):
			g[i * 4 + 2] = open_light(0.0, 0.0, _warmth(v[i], nor[i], lamps)).b8
		a[Mesh.ARRAY_CUSTOM0] = g
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Snow"
	mi.mesh = mesh
	mi.material_override = common("field")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## How high the snow lies d metres from the shore (d is negative on the ice): for the height function of snow().
static func bank(d: float, level: float, rise: float = 0.16) -> float:
	return level + (maxf(d * 0.6, -0.9) if d < 0.0 else rise * (1.0 - exp(-d * 2.2)))


## 凍湖: ice inside rect. shore(x, z) -> metres to the edge of the lake, negative on it: any outline will do, and near the edge the ice turns
## pale and shallow. One lake for each map. lamps = what fires() gave; mirror = a stage/mirror.gd that follows the camera, or null.
static func ice_lake(rect: Rect2, level: float, shore: Callable, lamps: Array = [], mirror: SubViewport = null) -> MeshInstance3D:
	const PX: int = 3
	var w: int = int(rect.size.x) * PX
	var h: int = int(rect.size.y) * PX
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBAH)
	var plain: Color = open_light()
	for j: int in range(h):
		for i: int in range(w):
			var x: float = rect.position.x + (float(i) + 0.5) / PX
			var z: float = rect.position.y + (float(j) + 0.5) / PX
			var warm: float = _warmth(Vector3(x, level, z), Vector3.UP, lamps) if not lamps.is_empty() else 0.0
			img.set_pixel(i, j, Color(clampf(float(shore.call(x, z)) / 24.0 + 0.75, 0.0, 1.0), plain.r, open_light(0.0, 0.0, warm).b, plain.g))
	Look.set_all("lake_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	Look.set_all("lake_tex", ImageTexture.create_from_image(img))
	return ice_plane(rect, level, mirror)


## The sheet of ice alone; Look knows the lake it belongs to.
static func ice_plane(rect: Rect2, level: float, mirror: SubViewport = null) -> MeshInstance3D:
	Look.set_all("level", level)
	Look.set_all("mirror_on", 0.0 if mirror == null else 1.0)
	var m: ShaderMaterial = Look.make("ice", {} if mirror == null else {"mirror_tex": mirror.get_texture()})
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = rect.size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Ice"
	mi.mesh = plane
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(rect.get_center().x, level, rect.get_center().y)
	return mi


# --- the air ---------------------------------------------------------------------------------------------------------------------

## 雪粒子: one draw for all flakes. Set "amount" (0..1) with the hour and call snow_round() when the camera moves.
static func snowfall(count: int = 1200) -> MultiMeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = count
	for i: int in range(count):
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var out: MultiMeshInstance3D = MultiMeshInstance3D.new()
	out.name = "Snowfall"
	out.multimesh = mm
	var m: ShaderMaterial = Look.make("flakes")
	m.render_priority = 25
	out.material_override = m
	out.layers = OVER_LAYER
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.custom_aabb = AABB(Vector3(-500, -20, -500), Vector3(1000, 80, 1000))
	return out


## Keeps the box of flakes round the place the camera looks at. reach = metres from there to the camera.
static func snow_round(flakes: MultiMeshInstance3D, at: Vector3, reach: float) -> void:
	var m: ShaderMaterial = flakes.material_override
	m.set_shader_parameter("box_mid", at + Vector3(0.0, 3.4, 0.0))
	m.set_shader_parameter("box_size", Vector3(clampf(reach * 1.15, 16.0, 36.0), 9.0, clampf(reach * 1.05, 14.0, 32.0)))


## オーロラの気配: an upright ribbon, wide and tall in metres, middle of its foot at `at`, facing the camera's fixed heading.
static func aurora(at: Vector3, wide: float, tall: float, seed_: float = 0.0) -> MeshInstance3D:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N: int = 24
	for i: int in range(N + 1):
		var t: float = float(i) / N
		var bend: float = sin(t * 5.0 + seed_) * wide * 0.06
		for y: float in [0.0, 1.0]:
			st.set_uv(Vector2(t * 4.0, y))
			st.add_vertex(Vector3((t - 0.5) * wide, y * tall, bend))
	for i: int in range(N):
		for k: int in [0, 1, 3, 0, 3, 2]:
			st.add_index(i * 2 + k)
	var m: ShaderMaterial = Look.make("aurora", {"seed": seed_})
	m.render_priority = -60
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Aurora"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = OVER_LAYER
	mi.position = at
	return mi
