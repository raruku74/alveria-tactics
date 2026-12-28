extends RefCounted
## 部品箱: hands out single pieces of the oasis for other maps, and builds sand and water for them. kit_sample.gd is a whole small map
## made with nothing else. Every piece stands on y = 0 of its own node, 1 unit = 1 m, and comes with light for open sand baked in.
##
##   Kit.open_elsewhere()                         once, before anything else (instead of Look.open())
##   Kit.sun_and_sky(world, sun, environment)     sky as Environment.BG_SKY, the sun with its shadow
##   Kit.part("palm_tall", Vector3(3, 0, 4))      a node, ready to be added; Kit.names() lists all pieces
##   Kit.dunes(rect, step, height)                sand as a mesh over any height function
##   Kit.pool(rect, level, shore)                 water over any shape
##   Kit.reflect(node, mirror)                    lets the pool mirror a piece
##   Kit.fires("lamp_post", at)                   where its lamps burn: hand these to dunes() and the sand glows below them at night
##   Kit.dress(mesh, "tile", 1)                   any mesh of your own in one of the materials
##   Look.set_hour(0.0 .. 1.0), Kit.turn(sun)     noon, dusk, night

const Look := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/look.gd")
const Cuts := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/cuts.gd")
const FAR: Vector4 = Vector4(1.0e6, 1.0e6, 1.0, 1.0)
const SAND: Color = Color("dfba80")
const DEEP_SAND: Color = Color("cf9f62")
const BED: Color = Color("b9a878")
const WORLD_LAYER: int = 1
const OVER_LAYER: int = 2

static var _shelf: Dictionary = {}
static var _common: Dictionary = {}          ## materials that all pieces share, so that many pieces cost few changes
static var _count: int = 0


## Opens the textures of the kit for a map of its own: the painting and the light of the oasis board are put away.
static func open_elsewhere() -> void:
	Look.open()
	_common.clear()
	Look.set_all("floor_rect", FAR)
	Look.set_all("pool_rect", FAR)
	Look.set_all("mirror_on", 0.0)
	Look.set_all("probe_all", _dot(open_light()))
	Look.set_all("probe_side", _dot(Color(0.0, 0.0, 0.84, 0.90)))


## The baked light of a place, as the shaders want it: share of the sky 0..1, noon sun and evening sun that bounce up from the
## ground, light of lamps 0..5.
static func open_light(sky: float = 0.92, noon: float = 0.05, lamps: float = 0.0, dusk: float = 0.03) -> Color:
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


## One piece, turned by yaw degrees. Give it a Cuts object and gate, wall and awnings open when somebody stands behind them (yaw 0 only).
## Houses, gate and walls are built for a camera that looks north: they have no back.
static func part(id: String, at: Vector3 = Vector3.ZERO, yaw: float = 0.0, cuts: Cuts = null) -> Node3D:
	_open_shelf()
	var spec: Dictionary = _shelf[id]
	var root: Node3D = Node3D.new()
	root.name = id.to_pascal_case()
	root.position = at
	root.rotation_degrees.y = yaw
	var opened: Dictionary = {}
	var real: Dictionary = {}                                     # name of the cut in the piece -> its name on this map
	if cuts != null:
		for key: String in spec["cuts"]:
			var c: Dictionary = spec["cuts"][key]
			var boxes: Array[AABB] = []
			for b: Array in spec["boxes"]:
				if b[0] == key:
					boxes.append(AABB(Vector3(b[1], b[2], b[3]) + at, Vector3(b[4] - b[1], b[5] - b[2], b[6] - b[3])))
			_count += 1
			real[key] = "%s_%d" % [key, _count]
			cuts.admit(real[key], {"y": null if c["y"] == null else float(c["y"]) + at.y, "floor": float(c["floor"]) + at.y}, boxes)
	for rec: Dictionary in spec["meshes"]:
		var kind: String = rec["material"]
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = rec["mesh"]
		mi.name = String(rec["group"]).to_pascal_case()
		mi.layers = OVER_LAYER if kind == "spring" else WORLD_LAYER
		mi.set_meta("kind", kind)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if rec["cast"] == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind == "shade":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			mi.material_override = _shadow_only()
		elif real.has(rec["cut"]):
			if not opened.has(kind):
				opened[kind] = Look.make(kind if kind in ["cap", "cloth"] else kind + "_cut")
				cuts.add(real[rec["cut"]], opened[kind])
			mi.material_override = opened[kind]
		elif kind == "cap":
			mi.free()
			continue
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


## Copies a piece that is already in the tree into the small world that the pool mirrors (stage/mirror.gd).
static func reflect(root: Node3D, mirror: SubViewport) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var kind: String = mi.get_meta("kind", "")
		if kind in ["matter", "tile", "cloth", "leaf"]:
			mirror.copy(mi.mesh, common(kind + "_below"), mi.global_transform)


static func _shadow_only() -> Material:
	if not _common.has("shade"):
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_common["shade"] = m
	return _common["shade"]


## The one material of a kind that all pieces share: matter, tile, cloth, leaf, dune, spring.
static func common(kind: String) -> ShaderMaterial:
	if not _common.has(kind):
		_common[kind] = Look.make(kind)
		if kind == "spring":
			(_common[kind] as ShaderMaterial).render_priority = 8
	return _common[kind]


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


# --- ground and water ------------------------------------------------------------------------------------------------------------

## Any mesh in a material of the kit. shader: "matter" (kind 0..16), "tile" (sheet 0..4) or "cloth" (0..4), the numbers stand at the top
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


## Sand over height(x, z) -> metres. step = width of the grid; hole = part that another, finer sheet covers; lamps = what fires() gave.
static func dunes(rect: Rect2, step: float, height: Callable, hole: Rect2 = Rect2(), lamps: Array = []) -> MeshInstance3D:
	var level: float = Look._shared.get("level", -0.3)
	var nx: int = roundi(rect.size.x / step) + 1
	var nz: int = roundi(rect.size.y / step) + 1
	var v: PackedVector3Array = PackedVector3Array()
	var nor: PackedVector3Array = PackedVector3Array()
	var tint: PackedColorArray = PackedColorArray()
	var index: PackedInt32Array = PackedInt32Array()
	for j: int in range(nz):
		for i: int in range(nx):
			var x: float = rect.position.x + float(i) * step
			var z: float = rect.position.y + float(j) * step
			var y: float = height.call(x, z)
			v.append(Vector3(x, y, z))
			nor.append(Vector3(float(height.call(x - 0.15, z)) - float(height.call(x + 0.15, z)), 0.3, float(height.call(x, z - 0.15)) - float(height.call(x, z + 0.15))).normalized())
			tint.append(SAND.lerp(DEEP_SAND, 0.5 + 0.5 * sin(x * 0.21 + 1.7 * sin(z * 0.13))).lerp(BED, clampf((level - y) * 1.6, 0.0, 1.0)) * lerpf(1.0, 0.66, smoothstep(level * 0.35, level * 0.85, y) if y < 0.0 else 0.0))        # damp towards the water
	for j: int in range(nz - 1):
		for i: int in range(nx - 1):
			var k: int = j * nx + i
			if hole.has_area() and hole.encloses(Rect2(v[k].x, v[k].z, step, step)):
				continue
			index.append_array([k, k + 1, k + nx + 1, k, k + nx + 1, k + nx])
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nor
	a[Mesh.ARRAY_INDEX] = index
	a = _lit(a, v.size(), SAND, open_light())
	a[Mesh.ARRAY_COLOR] = tint
	if not lamps.is_empty():
		var g: PackedByteArray = a[Mesh.ARRAY_CUSTOM0]
		for i: int in range(v.size()):
			var warm: float = 0.0
			for l: Array in lamps:
				var to: Vector3 = l[0] - v[i]
				var far: float = to.length()
				if far < 6.0:
					warm += float(l[1]) * maxf(nor[i].dot(to / far), 0.0) / (far * far + 0.4) * smoothstep(6.0, 2.5, far)
			g[i * 4 + 2] = open_light(0.0, 0.0, warm).b8
		a[Mesh.ARRAY_CUSTOM0] = g
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Dunes"
	mi.mesh = mesh
	mi.material_override = common("dune")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## How deep the ground lies d metres from the shore (d is negative in the water): for the height function of dunes().
static func basin(d: float, level: float, deep: float = 1.1) -> float:
	return level - minf(-d * 0.55, deep) if d < 0.0 else level + minf(d * 0.30, -level)


## Water inside rect. shore(x, z) -> metres to the edge of the water, negative inside. One pool for each map, for the material of
## everything below the water needs to know where it lies. mirror = a stage/mirror.gd that follows the camera, or null.
static func pool(rect: Rect2, level: float, shore: Callable, deep: float = 1.1, mirror: SubViewport = null) -> MeshInstance3D:
	const PX: int = 8
	var w: int = int(rect.size.x) * PX
	var h: int = int(rect.size.y) * PX
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBAH)
	for j: int in range(h):
		for i: int in range(w):
			var d: float = shore.call(rect.position.x + (float(i) + 0.5) / PX, rect.position.y + (float(j) + 0.5) / PX)
			var under: float = basin(d, level, deep) - level           # height of the bed, distance to posts (none), to the shore, lamps
			img.set_pixel(i, j, Color(clampf(under * 0.5 + 0.75, 0.0, 1.0), 1.0, clampf(d * 0.25 + 0.5, 0.0, 1.0), 0.0))
	Look.set_all("pool_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	Look.set_all("level", level)
	Look.set_all("mirror_on", 0.0 if mirror == null else 1.0)
	var params: Dictionary = {"pool_tex": ImageTexture.create_from_image(img), "chute": Vector2(1.0e5, 1.0e5)}
	if mirror != null:
		params["mirror_tex"] = mirror.get_texture()
	var m: ShaderMaterial = Look.make("pool", params)
	m.render_priority = -40
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = rect.size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Pool"
	mi.mesh = plane
	mi.material_override = m
	mi.layers = OVER_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(rect.get_center().x, level, rect.get_center().y)
	return mi
