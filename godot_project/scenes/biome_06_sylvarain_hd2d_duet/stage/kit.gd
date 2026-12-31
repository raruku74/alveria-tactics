extends RefCounted
## 部品箱: hands out single pieces of the forest realm for other maps, and builds land and water for them. kit_sample.gd is a whole small map made with
## nothing else. Every piece stands on y = 0 of its own node, 1 unit = 1 m, with light for open ground baked in.
##
##   Kit.open_elsewhere()                         once, before anything else (instead of Look.open())
##   Kit.sun_and_sky(world, sun, environment)     sky as Environment.BG_SKY, the sun with its shadow
##   Kit.part("crescent_hall", Vector3(3, 1, 4))     a node, ready to be added; Kit.names() lists all pieces
##   Kit.gear(node, 0.0 .. 1.0)                   lets ice grow, lifts the root bridge, lights the great lamp, clears a veil of mist
##   Kit.crack(node, 0.0 .. 1.0)                  cracks in a sheet of ice before it melts
##   Kit.land(rect, step, height, colour)         大地: moss, earth and the bed of a marsh as a mesh over any height function
##   Kit.sea(rect, level, height, posts, lamps, walls)   湿原と湖: clear water of any outline, shallow or deep, with reflections of white walls
##   Kit.fires("crystal_lamp", at)                 where its lamps burn: hand these to land() and sea() and they glow below them
##   Kit.warm(node, lamps)                        lamps shine on the pieces round them, not on the ground alone
##   Kit.motes(count), Kit.fireflies(count, mid, box)     dust in the light, light insects at night
##   Kit.beams([[place, width, length], ...])     木漏れ日: shafts of light between the crowns
##   Kit.canopy(rect, count)                      the shade of crowns high above the picture: spots of light on moss and stone
##   Kit.contact(size)                            the shade under a thing
##   Kit.peek(spots)                              opens crowns of trees round figures that stand behind them
##   Kit.dress(mesh, "matter", 0)                 any mesh of your own in one of the materials
##   Look.set_hour(0.0 .. 1.0), Kit.turn(sun)     morning mist, clear noon, moonlight and crystal lamps

const Look := preload("res://scenes/biome_06_sylvarain_hd2d_duet/stage/look.gd")
const Cuts := preload("res://scenes/biome_06_sylvarain_hd2d_duet/stage/cuts.gd")
const FAR: Vector4 = Vector4(1.0e6, 1.0e6, 1.0, 1.0)
const TURF: Color = Color(0.300, 0.400, 0.170)
const WORLD_LAYER: int = 1
const OVER_LAYER: int = 2

static var _shelf: Dictionary = {}
static var _common: Dictionary = {}          ## materials that all pieces share, so that many pieces cost few changes
static var _count: int = 0


## Opens the textures of the kit for a map of its own: the painting and the light of the sample map are put away.
static func open_elsewhere() -> void:
	Look.open()
	_common.clear()
	Look.set_all("floor_rect", FAR)
	Look.set_all("sea_rect", FAR)
	Look.set_all("glass_rect", FAR)
	Look.set_all("sea_tex", _dot(Color(1.0, 1.0, 1.0, 0.0)))
	Look.set_all("level", -100.0)
	Look.set_all("floorlight_tex", _dot(open_light()))
	Look.set_all("probe_all", _dot(open_light()))
	Look.set_all("probe_side", _dot(Color(0.0, 0.0, 0.86, 0.92)))


## The baked light of a place, as the shaders want it: share of the sky 0..1, noon sun and evening sun that bounce up from the
## ground, light of lamps 0..5.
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
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.1
	sun.shadow_blur = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	parent.add_child(sun)


## Turns the light to where the sun stands at the hour that Look has now. Call it after Look.set_hour().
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


## One piece, turned by yaw degrees. Give it a Cuts object and halls, towers, gates and root arches open a window wherever they hide a figure;
## give it a second one and the crowns of trees can be asked who stands behind them. Buildings are made for a camera that looks north and
## east: they show their south and west side and the roof, there is no back.
static func part(id: String, at: Vector3 = Vector3.ZERO, yaw: float = 0.0, cuts: Cuts = null, crowns: Cuts = null) -> Node3D:
	_open_shelf()
	var spec: Dictionary = _shelf[id]
	var root: Node3D = Node3D.new()
	root.name = id.to_pascal_case()
	root.position = at
	root.rotation_degrees.y = yaw
	root.set_meta("moves", spec.get("moves", {}))
	var hooks: Dictionary = {}
	for key: String in spec.get("moves", {}):                     # what turns on its own hangs on a node of its own
		var hook: Node3D = Node3D.new()
		hook.name = key.to_pascal_case()
		hook.position = Look.vec(spec["moves"][key]["pivot"])
		root.add_child(hook)
		hooks[key] = hook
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
		mi.layers = OVER_LAYER if kind in ["flame", "smoke", "jet", "mist"] else WORLD_LAYER
		mi.set_meta("kind", kind)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if rec["cast"] == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind == "shade":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			mi.material_override = _shadow_only()
		elif kind in ["ice", "mist"]:                                  # each sheet of ice, each veil has a state of its own
			var own: ShaderMaterial = Look.make(kind, {"grow": 0.0, "crack": 0.0, "seed_a": at, "seed_b": at} if kind == "ice" else {"thick": 1.0})
			own.render_priority = 7 if kind == "mist" else 0
			mi.material_override = own
			mi.visible = kind == "mist"
		elif real.has(rec["cut"]) and kind in ["matter", "cloth"]:
			if not opened.has(kind):
				opened[kind] = Look.make("matter_cut" if kind == "matter" else kind)
				cuts.add(real[rec["cut"]], opened[kind])
			mi.material_override = opened[kind]
		else:
			mi.material_override = common(kind)
		(hooks[rec["loose"]] if hooks.has(rec["loose"]) else root).add_child(mi)
	for l: Array in spec["lamps"]:
		root.add_child(halo(Look.vec(l), float(l[3]), float(l[4])))
	return root


## Moves whatever can be moved on a piece: 0 as it was built (water open, lamp dark, root down, mist closed) .. 1 the other way.
static func gear(root: Node3D, k: float) -> void:
	var moves: Dictionary = root.get_meta("moves", {})
	for key: String in moves:
		if moves[key]["kind"] in ["swing", "hang", "show", "hide"]:
			pose(root.get_node(key.to_pascal_case()), moves[key], k)
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.get_meta("kind", "") == "ice":
			(mi.material_override as ShaderMaterial).set_shader_parameter("grow", k)
			mi.visible = k > 0.001
		elif mi.get_meta("kind", "") == "mist":
			(mi.material_override as ShaderMaterial).set_shader_parameter("thick", 1.0 - smoothstep(0.1, 0.9, k))
			mi.visible = k < 0.999
	root.set_meta("geared", k)


## Cracks in a sheet of ice: 0 firm .. 1 about to melt.
static func crack(root: Node3D, k: float) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.get_meta("kind", "") == "ice":
			(mi.material_override as ShaderMaterial).set_shader_parameter("crack", k)


static func geared(root: Node3D) -> float:
	return float(root.get_meta("geared", 0.0))


## One loose thing at k: "swing" turns round its hinge from `start` to `turn`, "show" is only seen when it is moved, "hide" only when not, "hang" keeps its own upright and only travels with the end of the arm it hangs from.
static func pose(hook: Node3D, rec: Dictionary, k: float) -> void:
	var b: Basis = Basis(Look.vec(rec["axis"]).normalized(), deg_to_rad(lerpf(float(rec.get("start", 0.0)), float(rec.get("turn", 0.0)), k)))
	if rec["kind"] == "swing":
		hook.basis = b
	elif rec["kind"] in ["show", "hide"]:
		hook.visible = (k > 0.5) == (rec["kind"] == "show")
	elif rec["kind"] == "hang":
		var arm: Vector3 = Look.vec(rec["arm"])
		hook.position = Look.vec(rec["pivot"]) + b * arm - arm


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
		if not (mi.get_meta("kind", "") in ["matter", "cloth", "leaf"]) or mi.mesh.surface_get_array_len(0) > most:
			continue
		var a: Array = mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var g: PackedByteArray = a[Mesh.ARRAY_CUSTOM0]
		var t: Transform3D = root.transform * (mi.transform if mi.get_parent() == root else (mi.get_parent() as Node3D).transform * mi.transform)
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


static func _shadow_only() -> Material:
	if not _common.has("shade"):
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_common["shade"] = m
	return _common["shade"]


## The one material of a kind that all pieces share: matter, cloth, leaf, ground, flame, smoke, pool, jet.
static func common(kind: String) -> ShaderMaterial:
	if not _common.has(kind):
		_common[kind] = Look.make(kind)
		if kind in ["flame", "smoke", "jet"]:
			(_common[kind] as ShaderMaterial).render_priority = {"flame": 9, "smoke": 20, "jet": 1}[kind]
	return _common[kind]


## Opens the crowns of the pieces round up to six places: x, y, z = the figure's chest, w = 0 closed .. 1 open. Ask a second Cuts object
## (the last argument of part()) with behind() who stands under a tree.
static func peek(spots: PackedVector4Array) -> void:
	spots.resize(6)
	common("leaf").set_shader_parameter("peek", spots)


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


## The soft shade under a thing that stands on the ground, as people have it.
static func contact(size_: Vector2) -> MeshInstance3D:
	var ground: PlaneMesh = PlaneMesh.new()
	ground.size = size_
	var m: ShaderMaterial = common("contact")
	m.render_priority = -5
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Contact"
	mi.mesh = ground
	mi.material_override = m
	mi.layers = OVER_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.02
	return mi


# --- land and sea --------------------------------------------------------------------------------------------------------

## Any mesh in a material of the kit. shader: "matter" (kind 0..22) or "cloth", the numbers stand at the top of the shader file. The uv of
## the mesh must be in metres; uv_scale stretches it if it is not. tint is the colour, light what open_light() gives.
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


## The lamps that reach each square of seven metres, so that a large sheet need not ask all of them for every corner.
static func _by_place(lamps: Array) -> Dictionary:
	var out: Dictionary = {}
	for l: Array in lamps:
		var c: Vector2i = Vector2i(floori(l[0].x / 7.0), floori(l[0].z / 7.0))
		for i: int in range(-1, 2):
			for j: int in range(-1, 2):
				out.get_or_add(c + Vector2i(i, j), []).append(l)
	return out


static func _near(grid: Dictionary, x: float, z: float) -> Array:
	return grid.get(Vector2i(floori(x / 7.0), floori(z / 7.0)), [])


## 大地: a sheet over height(x, z) -> metres. step = width of the grid, colour(x, z) -> Color: what grows there (alpha 1 = bare rock, sand
## or a street, 0 = scrub), hole = part that another, finer sheet covers, lamps = what fires() gave.
static func land(rect: Rect2, step: float, height: Callable, colour: Callable = Callable(), hole: Rect2 = Rect2(), lamps: Array = []) -> MeshInstance3D:
	var nx: int = roundi(rect.size.x / step) + 1
	var nz: int = roundi(rect.size.y / step) + 1
	var v: PackedVector3Array = PackedVector3Array()
	var nor: PackedVector3Array = PackedVector3Array()
	var tint: PackedColorArray = PackedColorArray()
	var index: PackedInt32Array = PackedInt32Array()
	var h: PackedFloat32Array = PackedFloat32Array()              # heights once, one row and column more on every side for the slopes
	for j: int in range(-1, nz + 1):
		for i: int in range(-1, nx + 1):
			h.append(height.call(rect.position.x + float(i) * step, rect.position.y + float(j) * step))
	var w: int = nx + 2
	for j: int in range(nz):
		for i: int in range(nx):
			var x: float = rect.position.x + float(i) * step
			var z: float = rect.position.y + float(j) * step
			var q: int = (j + 1) * w + i + 1
			var sink: float = 0.5 if hole.has_area() and hole.grow(-0.01).has_point(Vector2(x, z)) else 0.0      # it runs on a little below the finer sheet
			v.append(Vector3(x, h[q] - sink, z))
			nor.append(Vector3(h[q - 1] - h[q + 1], 2.0 * step, h[q - w] - h[q + w]).normalized())
			tint.append(colour.call(x, z) if colour.is_valid() else Color(TURF, 0.0))
	for j: int in range(nz - 1):
		for i: int in range(nx - 1):
			var k: int = j * nx + i
			if hole.has_area() and hole.grow(-step).encloses(Rect2(v[k].x, v[k].z, step, step)):
				continue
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
	a = _lit(a, v.size(), TURF, open_light())
	a[Mesh.ARRAY_COLOR] = tint
	if not lamps.is_empty():
		var g: PackedByteArray = a[Mesh.ARRAY_CUSTOM0]
		var grid: Dictionary = _by_place(lamps)
		for i: int in range(v.size()):
			var few: Array = _near(grid, v[i].x, v[i].z)
			if not few.is_empty():
				g[i * 4 + 2] = open_light(0.0, 0.0, _warmth(v[i], nor[i], few)).b8
		a[Mesh.ARRAY_CUSTOM0] = g
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Land"
	mi.mesh = mesh
	mi.material_override = common("ground")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## 海と運河: water inside rect, open sea all round it. height(x, z) -> metres of the ground, the same function that land() got: shores and
## colours follow from it. posts = [Vector3(x, z, radius)]: piles, hulls and rocks, for foam. walls = [[Rect2 (x, z), foot, top, Color]]: plain
## blocks of the buildings at the water; they are mirrored once while the map loads (about a tenth of a second), for a camera that looks
## north-north-east like the one here. One sea for each map; Look.set_all("level", y) moves it.
static func sea(rect: Rect2, level: float, height: Callable, posts: Array = [], lamps: Array = [], walls: Array = []) -> MeshInstance3D:
	const PX: int = 3
	var w: int = int(rect.size.x) * PX
	var h: int = int(rect.size.y) * PX
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBAH)
	var open_: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var ground: PackedFloat32Array = PackedFloat32Array()
	for j: int in range(h):
		for i: int in range(w):
			ground.append(height.call(rect.position.x + (float(i) + 0.5) / PX, rect.position.y + (float(j) + 0.5) / PX))
	var shore: PackedFloat32Array = _metres_to_edge(ground, w, h, level, 1.0 / PX)
	var grid: Dictionary = _by_place(lamps)
	for j: int in range(h):
		for i: int in range(w):
			var x: float = rect.position.x + (float(i) + 0.5) / PX
			var z: float = rect.position.y + (float(j) + 0.5) / PX
			var y: float = ground[j * w + i]
			var post: float = 4.0
			for p: Vector3 in posts:
				post = minf(post, Vector2(x - p.x, z - p.y).length() - p.z)
			var warm: float = _warmth(Vector3(x, maxf(level, y), z), Vector3.UP, _near(grid, x, z))
			img.set_pixel(i, j, Color(clampf(y / 8.0 + 0.5, 0.0, 1.0), clampf(post / 4.0, 0.0, 1.0), clampf(shore[j * w + i] / 16.0 + 0.5, 0.0, 1.0), open_light(0.0, 0.0, warm).b))
			open_.set_pixel(i, j, Color(open_light().r, 0.0, 0.0))
	Look.set_all("sea_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	Look.set_all("sea_tex", ImageTexture.create_from_image(img))
	Look.set_all("sky_tex", ImageTexture.create_from_image(open_))
	if not walls.is_empty():
		_glass(rect, level, walls)
	return sea_plane(level)


## Metres from every spot to the shore, negative in the water: two sweeps over the grid.
static func _metres_to_edge(ground: PackedFloat32Array, w: int, h: int, level: float, cell: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(w * h)
	for side: int in [0, 1]:
		var d: PackedFloat32Array = PackedFloat32Array()
		d.resize(w * h)
		for k: int in range(w * h):
			d[k] = 0.0 if (ground[k] > level) == (side == 0) else 99.0
		for turn_: int in range(2):
			for n: int in range(w * h):
				var k: int = n if turn_ == 0 else w * h - 1 - n
				var x: int = k % w
				var y: int = k / w
				var s: int = -1 if turn_ == 0 else 1
				if x + s >= 0 and x + s < w:
					d[k] = minf(d[k], d[k + s] + cell)
				if y + s >= 0 and y + s < h:
					d[k] = minf(d[k], d[k + s * w] + cell)
					if x + s >= 0 and x + s < w:
						d[k] = minf(d[k], d[k + s * w + s] + cell * 1.414)
					if x - s >= 0 and x - s < w:
						d[k] = minf(d[k], d[k + s * w - s] + cell * 1.414)
		for k: int in range(w * h):
			out[k] += -d[k] if side == 0 else d[k]
	return out


## What plain blocks throw back into the water, for each of the three hours: the mirrored line of sight is followed until it meets one.
static func _glass(rect: Rect2, level: float, walls: Array) -> void:
	const PX: int = 2
	var w: int = int(rect.size.x) * PX
	var h: int = int(rect.size.y) * PX
	var ray: Vector3 = Vector3(0.5 * cos(deg_to_rad(25.0)), sin(deg_to_rad(25.0)), -0.866 * cos(deg_to_rad(25.0)))
	var list: Array[Image] = []
	for hour: int in range(3):
		list.append(Image.create(w, h, false, Image.FORMAT_RGBA8))
	var shades: Array = []                                        # colour of each block on its south and its west side, for each hour
	for wall: Array in walls:
		var c: Color = (wall[3] as Color).srgb_to_linear()
		var row: Array = []
		for hour: int in range(3):
			var now: Dictionary = Look.at(float(hour) * 0.5)
			for n: Vector3 in [Vector3(0, 0, 1), Vector3(-1, 0, 0)]:
				var l: Vector3 = (now["sky_light"] as Vector3) * 0.55 + (now["sun_light"] as Vector3) * maxf(-(now["sun_dir"] as Vector3).dot(n), 0.0) + (now["bounce_light"] as Vector3) * 0.05 + (now["dusk_light"] as Vector3) * 0.05
				row.append(Color(sqrt(clampf(c.r * l.x / 4.0, 0.0, 1.0)), sqrt(clampf(c.g * l.y / 4.0, 0.0, 1.0)), sqrt(clampf(c.b * l.z / 4.0, 0.0, 1.0)), 0.80))
		shades.append(row)
	for j: int in range(h):
		for i: int in range(w):
			var x: float = rect.position.x + (float(i) + 0.5) / PX
			var z: float = rect.position.y + (float(j) + 0.5) / PX
			var near_: float = 60.0
			for k: int in range(walls.size()):
				var r: Rect2 = walls[k][0]
				var tz: float = (r.end.y - z) / ray.z              # the south side
				var tx: float = (r.position.x - x) / ray.x           # the west side
				for q: Array in [[tz, 0], [tx, 1]]:
					var t: float = q[0]
					if t <= 0.0 or t >= near_:
						continue
					var p: Vector3 = Vector3(x, level, z) + ray * t
					if p.y < float(walls[k][1]) or p.y > float(walls[k][2]) or p.x < r.position.x - 0.01 or p.x > r.end.x + 0.01 or p.z < r.position.y - 0.01 or p.z > r.end.y + 0.01:
						continue
					near_ = t
					for hour: int in range(3):
						list[hour].set_pixel(i, j, shades[k][hour * 2 + int(q[1])])
	for img: Image in list:                                       # soft edges: the sea is never quite still
		img.resize(w / 2, h / 2, Image.INTERPOLATE_BILINEAR)
	var tex: Texture2DArray = Texture2DArray.new()
	tex.create_from_images(list)
	Look.set_all("glass_tex", tex)
	Look.set_all("glass_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))


## The sheet of water alone, out to the horizon; Look knows the coast it belongs to.
static func sea_plane(level: float) -> MeshInstance3D:
	Look.set_all("level", level)
	var m: ShaderMaterial = Look.make("sea")
	m.render_priority = -20
	var r: Vector4 = Look._shared["sea_rect"]
	var mid: Vector2 = Vector2(r.x + r.z * 0.5, r.y + r.w * 0.5)
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(2400.0, 2400.0)
	plane.subdivide_width = 7
	plane.subdivide_depth = 7
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Sea"
	mi.mesh = plane
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(mid.x, 0.0, mid.y)                       # its height is the uniform `level`
	mi.extra_cull_margin = 4.0
	return mi


# --- the air ---------------------------------------------------------------------------------------------------------------------

## 舞う光の粒: one draw for all of them. Set "amount" (0..1) with the hour and call motes_round() when the camera moves.
static func motes(count: int = 500) -> MultiMeshInstance3D:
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
	out.name = "Motes"
	out.multimesh = mm
	var m: ShaderMaterial = Look.make("motes")
	m.render_priority = 25
	out.material_override = m
	out.layers = OVER_LAYER
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.custom_aabb = AABB(Vector3(-500, -20, -500), Vector3(1000, 80, 1000))
	return out


## Keeps the box of motes round the place the camera looks at. reach = metres from there to the camera.
static func motes_round(what: MultiMeshInstance3D, at: Vector3, reach: float) -> void:
	var m: ShaderMaterial = what.material_override
	m.set_shader_parameter("box_mid", at + Vector3(0.0, 2.4, 0.0))
	m.set_shader_parameter("box_size", Vector3(clampf(reach * 1.15, 16.0, 36.0), 7.0, clampf(reach * 1.05, 14.0, 32.0)))


## 蛍火: light insects over reeds and water, one draw for all of them. They come out as the hour asks for (fly_k in stage/look.gd).
static func fireflies(count: int, mid: Vector3, box: Vector3) -> MultiMeshInstance3D:
	var out: MultiMeshInstance3D = motes(count)
	var m: ShaderMaterial = Look.make("firefly", {"box_mid": mid, "box_size": box})
	m.render_priority = 26
	out.material_override = m
	return out


## 木漏れ日: shafts of light. list = [[place where one meets the ground, width, length], ...] in metres. They follow the sun of the hour by
## themselves.
static func beams(list: Array) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Beams"
	mi.set_meta("list", list)
	mi.material_override = Look.make("beam")
	mi.material_override.render_priority = 8
	mi.layers = OVER_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 20.0
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var col: PackedColorArray = PackedColorArray()
	var index: PackedInt32Array = PackedInt32Array()
	var up: Vector3 = -Vector3(0.34, -0.72, -0.60).normalized()        # shaders/beam.gdshader turns the ribbons from here to the sun of the hour
	var side: Vector3 = up.cross(Vector3(-0.44, 0.47, 0.762).normalized()).normalized()
	for i: int in range(list.size()):
		var at: Vector3 = list[i][0]
		var w: float = list[i][1]
		var l: float = list[i][2]
		for q: Vector2 in [Vector2(-w * 0.5, 0.0), Vector2(w * 0.5, 0.0), Vector2(w * 0.5, l), Vector2(-w * 0.5, l)]:
			v.append(at + side * q.x + up * q.y)
			n.append(Vector3.UP)
			uv.append(q)
			col.append(Color(fmod(float(i) * 0.37, 1.0), w / 4.0, l / 16.0, 1.0))
		index.append_array([i * 4, i * 4 + 1, i * 4 + 2, i * 4, i * 4 + 2, i * 4 + 3])
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = index
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mi.mesh = mesh
	return mi


## What the crowns high above the picture do to the sun: patches of shade over rect, about a third of the ground. Seen by nobody, only its
## shadow counts.
static func canopy(rect: Rect2, count: int = 500, height: float = 13.0) -> MeshInstance3D:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 17
	var v: PackedVector3Array = PackedVector3Array()
	for i: int in range(count):
		var mid: Vector3 = Vector3(rect.position.x + rng.randf() * rect.size.x, height + rng.randf_range(-0.6, 0.6), rect.position.y + rng.randf() * rect.size.y)
		if sin(mid.x * 0.55 + 1.6 * sin(mid.z * 0.4)) * sin(mid.z * 0.62 + 0.8) < -0.05:      # whole patches stay open to the sun
			continue
		var ring: PackedVector3Array = PackedVector3Array()
		var r: float = rng.randf_range(0.28, 0.80)
		for k: int in range(6):
			var a: float = float(k) * TAU / 6.0
			var q: float = r * rng.randf_range(0.45, 1.15)
			ring.append(mid + Vector3(cos(a) * q, 0.0, sin(a) * q))
		for k: int in range(1, 5):
			v.append_array([ring[0], ring[k], ring[k + 1]])
	var a_: Array = []
	a_.resize(Mesh.ARRAY_MAX)
	a_[Mesh.ARRAY_VERTEX] = v
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a_)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Canopy"
	mi.mesh = mesh
	mi.material_override = _shadow_only()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return mi
