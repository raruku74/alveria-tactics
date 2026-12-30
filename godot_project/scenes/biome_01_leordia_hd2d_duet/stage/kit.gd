extends RefCounted
## 部品箱: hands out single pieces of the town for other maps, and builds land, river and wheat for them. kit_sample.gd is a whole small map
## made with nothing else. Every piece stands on y = 0 of its own node, 1 unit = 1 m, with light for open ground baked in.
##
##   Kit.open_elsewhere()                         once, before anything else (instead of Look.open())
##   Kit.sun_and_sky(world, sun, environment)     sky as Environment.BG_SKY, the sun with its shadow
##   Kit.part("linden", Vector3(3, 0, 4))         a node, ready to be added; Kit.names() lists all pieces
##   Kit.swing(node, 0.0 .. 1.0)                  opens the lid of a chest or the leaf of a door
##   Kit.unroof(node, 0.0 .. 1.0)                 opens the strongroom from above; until then its inside is not drawn
##   Kit.spin(node, delta, speed)                 turns the wheel of the mill, the sails of the windmill
##   Kit.land(rect, step, height, colour)         大地: grass, paths and fields as a mesh over any height function
##   Kit.river(rect, level, height, ...)          川: water of any outline with current, foam and mirror; Look.set_all("level", y) moves it
##   Kit.wheat(rect, height)                      麦畑: single stalks that sway, give way to people and can burn (stage/wheat.gd)
##   Kit.reflect(node, mirror)                    lets the river throw back a piece
##   Kit.fires("street_lamp", at)                 where its lamps burn: hand these to land() and river() and they glow below them
##   Kit.warm(node, lamps)                        lamps shine on the pieces round them, not on the ground alone
##   Kit.motes(count), Kit.contact(size)          pollen round the camera, the shade under a thing
##   Kit.peek(spots)                              opens crowns of trees round figures that stand behind them
##   Kit.dress(mesh, "matter", 0)                 any mesh of your own in one of the materials
##   Look.set_hour(0.0 .. 1.0), Kit.turn(sun)     misty morning, clear noon, honey-coloured evening

const Look := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/look.gd")
const Cuts := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/cuts.gd")
const Wheat := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/wheat.gd")
const FAR: Vector4 = Vector4(1.0e6, 1.0e6, 1.0, 1.0)
const TURF: Color = Color(0.494, 0.604, 0.290)
const WORLD_LAYER: int = 1
const OVER_LAYER: int = 2

static var _shelf: Dictionary = {}
static var _common: Dictionary = {}          ## materials that all pieces share, so that many pieces cost few changes
static var _count: int = 0


## Opens the textures of the kit for a map of its own: the painting and the light of the town's board are put away.
static func open_elsewhere() -> void:
	Look.open()
	_common.clear()
	Look.set_all("floor_rect", FAR)
	Look.set_all("river_rect", FAR)
	Look.set_all("river_tex", _dot(Color(1.0, 1.0, 1.0, 0.0)))
	Look.set_all("level", -100.0)
	Look.set_all("mirror_on", 0.0)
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


## One piece, turned by yaw degrees. Give it a Cuts object and towers, gates, mills and houses open a window wherever they hide a figure;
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
		if spec["moves"][key]["kind"] == "room":                     # what lies behind a locked door stays out of sight
			hook.visible = false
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
		elif rec["loose"] != "" and spec["moves"][rec["loose"]]["kind"] == "lid" and kind == "matter":
			if not opened.has("lid"):
				opened["lid"] = Look.make("matter_lid", {"lid": 100.0})
			mi.material_override = opened["lid"]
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


## Opens whatever has hinges on a piece: 0 shut .. 1 open (a little more is allowed, a lid may bounce).
static func swing(root: Node3D, k: float) -> void:
	var moves: Dictionary = root.get_meta("moves", {})
	for key: String in moves:
		if moves[key]["kind"] == "swing":
			(root.get_node(key.to_pascal_case()) as Node3D).basis = Basis(Look.vec(moves[key]["axis"]).normalized(), deg_to_rad(float(moves[key]["turn"]) * k))
	root.set_meta("open", k)


static func swung(root: Node3D) -> float:
	return float(root.get_meta("open", 0.0))


## The strongroom: 0 = shut, a whole building and nothing of its inside is drawn .. 1 = walls and roof have sunk to a low rim. Swing the
## locked_door in front of it at the same time.
static func unroof(root: Node3D, k: float) -> void:
	var moves: Dictionary = root.get_meta("moves", {})
	for key: String in moves:
		var hook: Node3D = root.get_node(key.to_pascal_case())
		if moves[key]["kind"] == "room":
			hook.visible = k > 0.0
		elif moves[key]["kind"] == "lid":
			for mi: MeshInstance3D in hook.get_children():
				if mi.material_override is ShaderMaterial:
					(mi.material_override as ShaderMaterial).set_shader_parameter("lid", 100.0 if k <= 0.0 else root.position.y + lerpf(4.6, float(moves[key]["stub"]), k))
				else:
					mi.visible = k < 0.5                                # the plain body that throws its shadow


## Turns what turns for ever: call it every frame. speed 1 = as built, 0 = still water or no wind.
static func spin(root: Node3D, delta: float, speed: float = 1.0) -> void:
	var moves: Dictionary = root.get_meta("moves", {})
	for key: String in moves:
		if moves[key]["kind"] == "spin":
			(root.get_node(key.to_pascal_case()) as Node3D).rotate(Look.vec(moves[key]["axis"]).normalized(), float(moves[key]["speed"]) * delta * speed)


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


## Copies a piece that is already in the tree into the small world that the river mirrors (stage/mirror.gd).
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


## The one material of a kind that all pieces share: matter, cloth, leaf, ground, flame, smoke.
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


# --- land, river, wheat --------------------------------------------------------------------------------------------------------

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


## 大地: a sheet over height(x, z) -> metres. step = width of the grid, colour(x, z) -> Color: what grows there (alpha 1 = a tilled field or a
## trodden path, 0 = grass), hole = part that another, finer sheet covers, lamps = what fires() gave.
static func land(rect: Rect2, step: float, height: Callable, colour: Callable = Callable(), hole: Rect2 = Rect2(), lamps: Array = []) -> MeshInstance3D:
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
			var sink: float = 0.5 if hole.has_area() and hole.grow(-0.01).has_point(Vector2(x, z)) else 0.0      # it runs on a little below the finer sheet
			v.append(Vector3(x, float(height.call(x, z)) - sink, z))
			nor.append(Vector3(float(height.call(x - 0.15, z)) - float(height.call(x + 0.15, z)), 0.3, float(height.call(x, z - 0.15)) - float(height.call(x, z + 0.15))).normalized())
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
		for i: int in range(v.size()):
			g[i * 4 + 2] = open_light(0.0, 0.0, _warmth(v[i], nor[i], lamps)).b8
		a[Mesh.ARRAY_CUSTOM0] = g
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Land"
	mi.mesh = mesh
	mi.material_override = common("ground")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## 川: water inside rect. height(x, z) -> metres of the ground, the same function that land() got: shores follow from it, also when the level
## moves later (Look.set_all("level", y)). way(x, z) -> Vector2: where it flows, its length = how fast (1 = mean). posts = [Vector3(x, z,
## radius)]: piers and stones, for foam and wakes. One river for each map. mirror = a stage/mirror.gd that follows the camera, or null.
static func river(rect: Rect2, level: float, height: Callable, way: Callable = Callable(), posts: Array = [], lamps: Array = [], mirror: SubViewport = null) -> MeshInstance3D:
	const PX: int = 3
	var w: int = int(rect.size.x) * PX
	var h: int = int(rect.size.y) * PX
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBAH)
	var flow: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var plain: Color = open_light()
	for j: int in range(h):
		for i: int in range(w):
			var x: float = rect.position.x + (float(i) + 0.5) / PX
			var z: float = rect.position.y + (float(j) + 0.5) / PX
			var y: float = height.call(x, z)
			var post: float = 4.0
			for p: Vector3 in posts:
				post = minf(post, Vector2(x - p.x, z - p.y).length() - p.z)
			var warm: float = _warmth(Vector3(x, maxf(level, y), z), Vector3.UP, lamps) if not lamps.is_empty() else 0.0
			var f: Vector2 = way.call(x, z) if way.is_valid() else Vector2(0.0, 1.0)
			var d: Vector2 = f.normalized() * 0.5 + Vector2(0.5, 0.5)
			img.set_pixel(i, j, Color(clampf(y / 4.0 + 0.5, 0.0, 1.0), clampf(post / 4.0, 0.0, 1.0), clampf((y - level) * 3.0 / 16.0 + 0.5, 0.0, 1.0), open_light(0.0, 0.0, warm).b))
			flow.set_pixel(i, j, Color(d.x, d.y, clampf(f.length() * 0.5 * clampf(post / 0.55, 0.25, 1.0), 0.0, 1.0), plain.r))
	Look.set_all("river_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	Look.set_all("river_tex", ImageTexture.create_from_image(img))
	Look.set_all("flow_tex", ImageTexture.create_from_image(flow))
	return river_plane(level, mirror)


## The sheet of water alone; Look knows the river it belongs to.
static func river_plane(level: float, mirror: SubViewport = null) -> MeshInstance3D:
	Look.set_all("level", level)
	Look.set_all("mirror_on", 0.0 if mirror == null else 1.0)
	var m: ShaderMaterial = Look.make("river", {} if mirror == null else {"mirror_tex": mirror.get_texture()})
	m.render_priority = -20
	var r: Vector4 = Look._shared["river_rect"]
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(r.z, r.w)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "River"
	mi.mesh = plane
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(r.x + r.z * 0.5, 0.0, r.y + r.w * 0.5)      # its height is the uniform `level`
	mi.extra_cull_margin = 4.0
	return mi


## 麦畑: a field of single stalks on rect. Add it to the map, then ignite(), heal() and part() work as on the big board.
static func wheat(rect: Rect2, height: Callable, rule: Dictionary = {}, dense: float = 11.0) -> Wheat:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var spots: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(int(rect.get_area() * dense)):
		var x: float = rect.position.x + rng.randf() * rect.size.x
		var z: float = rect.position.y + rng.randf() * rect.size.y
		spots.append_array([x, height.call(x, z), z, rng.randf_range(0.86, 1.10), 0.0, float(rng.randi_range(0, 4)), rng.randf_range(-0.6, 0.6)])
	var out: Wheat = Wheat.new()
	out.setup(spots, rule)
	return out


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
