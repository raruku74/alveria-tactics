extends RefCounted
## 部品箱: hands out single pieces of the steppe for other maps, and builds land, rivers, tall grass and flags for them. kit_sample.gd is a whole small map made
## with nothing else. Every piece stands on y = 0 of its own node, 1 unit = 1 m, with light for open ground baked in.
##
##   Kit.open_elsewhere()                         once, before anything else (instead of Look.open())
##   Kit.sun_and_sky(world, sun, environment)     sky with thunderheads as Environment.BG_SKY, the sun with its shadow
##   Kit.part("ger_great", Vector3(3, 1, 4))      a node, ready to be added; Kit.names() lists all pieces
##   Kit.gear(node, 0.0 .. 1.0)                   opens a gate, lets a palisade burn down
##   Kit.land(rect, step, height, colour)         大地: turf, gravel, sand and the bed of a river as a mesh over any height function
##   Kit.river(course, level, height, stones, lamps)     草原の川: a river that follows the points of its course, with white water behind stones and over fords
##   Kit.tall_grass(rects, height)                背の高い穂草: cushion and plumes over any ground; it bows with the wind, parts round people, burns
##   Kit.flags([[x, y, z, length, height, r, g, b, design, phase, tails, seam], ..])      部族旗・吹き流し in one draw
##   Kit.wildfire(tiles)                          flames and smoke over these tiles wherever stage/burn.gd says that they burn
##   Kit.animals("sheep", [[x, y, z, heading, head down, coat, size], ..])      horses and sheep that graze
##   stage/wind.gd, stage/burn.gd, stage/herd.gd  the wind for all of this, burnt and trodden ground, a herd that gallops from pen to pen
##   Kit.fires("campfire", at)                    where its lamps burn: hand these to land() and river() and they glow below them
##   Kit.warm(node, lamps)                        lamps shine on the pieces round them, not on the ground alone
##   Kit.motes(count)                             seeds in the wind
##   Kit.contact(size)                            the shade under a thing
##   Kit.peek(spots, eye)                         opens crowns of trees round figures that stand behind them
##   Kit.dress(mesh, "matter", 0)                 any mesh of your own in one of the materials
##   Look.set_hour(0.0 .. 1.0), Kit.turn(sun)     morning wind, white noon, golden and crimson dusk

const Look := preload("res://scenes/biome_08_altan_hd2d_duet/stage/look.gd")
const Cuts := preload("res://scenes/biome_08_altan_hd2d_duet/stage/cuts.gd")
const FAR: Vector4 = Vector4(1.0e6, 1.0e6, 1.0, 1.0)
const TURF: Color = Color(0.520, 0.500, 0.235)
const WORLD_LAYER: int = 1
const OVER_LAYER: int = 2

static var _shelf: Dictionary = {}
static var _common: Dictionary = {}          ## materials that all pieces share, so that many pieces cost few changes
static var _count: int = 0
static var _tops: Array[MeshInstance3D] = []          ## crowns of trees: the few that must open wear another material for that time


## Opens the textures of the kit for a map of its own: the painting and the light of the sample map are put away.
static func open_elsewhere() -> void:
	Look.open()
	_common.clear()
	_tops.clear()
	Look.set_all("floor_rect", FAR)
	Look.set_all("sea_rect", FAR)
	Look.set_all("glass_rect", FAR)
	Look.set_all("sea_tex", _dot(Color(1.0, 1.0, 1.0, 0.0)))
	Look.set_all("level", -1000.0)
	Look.set_all("burn_rect", FAR)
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


## One piece, turned by yaw degrees. Give it a Cuts object and tents and towers open a window wherever they hide a figure;
## give it a second one and the crowns of trees can be asked who stands behind them. Buildings are made for a camera that looks north and
## east: they show their south and west side and the roof, there is no back. Loose flags of a piece come with it.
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
		mi.layers = OVER_LAYER if kind in ["smoke", "flame"] else WORLD_LAYER
		mi.set_meta("kind", kind)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if rec["cast"] == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind == "shade":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			mi.material_override = _shadow_only()
		elif real.has(rec["cut"]) and kind == "matter":
			var house: String = rec["cut"]                                # each tent of a camp opens for itself
			if not opened.has(house):
				opened[house] = Look.make("matter_cut")
				cuts.add(real[house], opened[house])
			cuts.skin(mi, real[house], opened[house], common("matter"), root.transform * (rec["mesh"] as Mesh).get_aabb())      # the plain material as long as nobody stands behind it
		else:
			mi.material_override = common(kind)
			if kind == "crown":
				_tops.append(mi)
		(hooks[rec["loose"]] if hooks.has(rec["loose"]) else root).add_child(mi)
	gear(root, 0.0)
	if not (spec.get("flags", []) as Array).is_empty():
		root.add_child(flags(spec["flags"]))
	for l: Array in spec["lamps"]:
		root.add_child(halo(Look.vec(l), float(l[3]), float(l[4])))
	return root


## Moves whatever can be moved on a piece: 0 as it was built .. 1 the other way.
static func gear(root: Node3D, k: float) -> void:
	var moves: Dictionary = root.get_meta("moves", {})
	for key: String in moves:
		pose(root.get_node(key.to_pascal_case()), moves[key], k)
	root.set_meta("geared", k)


static func geared(root: Node3D) -> float:
	return float(root.get_meta("geared", 0.0))


## One loose thing at k (0 .. 1 of the way of its gear). rec["span"] = the part of that way in which it moves. Kinds:
##   swing          turns round its axis from `start` to `turn` degrees (a gate)
##   show, hide     seen only beyond / before `at`
static func pose(hook: Node3D, rec: Dictionary, k: float) -> void:
	var span: Array = rec.get("span", [0.0, 1.0])
	var t: float = clampf((k - float(span[0])) / maxf(float(span[1]) - float(span[0]), 0.001), 0.0, 1.0)
	var angle: float = deg_to_rad(lerpf(float(rec.get("start", 0.0)), float(rec.get("turn", 0.0)), t))
	match String(rec["kind"]):
		"swing":
			hook.basis = Basis(Look.vec(rec["axis"]).normalized(), angle)
		"show", "hide":
			hook.visible = (k > float(rec.get("at", 0.5))) == (rec["kind"] == "show")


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
		if not (mi.get_meta("kind", "") in ["matter", "leaf"]) or mi.mesh.surface_get_array_len(0) > most:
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


## The one material of a kind that all pieces share: matter, leaf, crown, crown_cut, ground, sward, smoke, flame.
static func common(kind: String) -> ShaderMaterial:
	if not _common.has(kind):
		_common[kind] = Look.make(kind)
		if kind in ["smoke", "flame"]:
			(_common[kind] as ShaderMaterial).render_priority = {"smoke": 20, "flame": 21}[kind]
	return _common[kind]


## Opens the crowns of the pieces round up to six places: x, y, z = the figure's chest, w = 0 closed .. 1 open. eye = where the camera is. Ask a second
## Cuts object (the last argument of part()) with behind() who stands under a tree. Only crowns that lie in the line of sight get the skin that can open.
static func peek(spots: PackedVector4Array, eye: Vector3) -> void:
	var n: int = mini(spots.size(), 6)
	var list: PackedVector4Array = spots.duplicate()
	list.resize(6)
	for id: String in ["leaf", "crown_cut"]:
		common(id).set_shader_parameter("peek", list)
		common(id).set_shader_parameter("peek_n", n)
	var close: float = float(common("crown_cut").get_shader_parameter("close_by")) * 1.25 if common("crown_cut").get_shader_parameter("close_by") != null else 5.0
	for m: MeshInstance3D in _tops:
		if not is_instance_valid(m) or not m.is_inside_tree():
			continue
		var box: AABB = m.global_transform * m.mesh.get_aabb()
		var need: bool = box.grow(close).has_point(eye)
		for i: int in range(n):
			need = need or spots[i].w > 0.0 and box.grow(1.3).intersects_segment(Vector3(spots[i].x, spots[i].y, spots[i].z), eye) != null
		m.material_override = common("crown_cut" if need else "crown")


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


# --- land and river --------------------------------------------------------------------------------------------------------

## Any mesh in a material of the kit. shader: "matter" (kind 0..22), the numbers stand at the top of the shader file. The uv of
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


## 草原の川: water along a course. course = [[x, z, half its width], ...], the way it runs, a point every half metre to two metres. height(x, z) -> metres of
## the ground, the same function that land() got: banks, fords and colours follow from it inside rect; beyond it the course alone tells. stones =
## [Vector3(x, z, radius)] for white water. One river for each map; "calm" 1.0 and "foam_k" 0.0 (Look.set_all) make a still pond of it.
static func river(course: Array, level: float, height: Callable, rect: Rect2, stones: Array = [], lamps: Array = []) -> MeshInstance3D:
	const PX: int = 4
	var w: int = int(rect.size.x) * PX
	var h: int = int(rect.size.y) * PX
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBAH)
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
			for p: Vector3 in stones:
				post = minf(post, Vector2(x - p.x, z - p.y).length() - p.z)
			var warm: float = _warmth(Vector3(x, maxf(level, y), z), Vector3.UP, _near(grid, x, z))
			img.set_pixel(i, j, Color(clampf((y + 4.0) / 16.0 + 0.5, 0.0, 1.0), clampf(post / 4.0, 0.0, 1.0), clampf(shore[j * w + i] / 16.0 + 0.5, 0.0, 1.0), open_light(0.0, 0.0, warm).b))
	Look.set_all("sea_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	Look.set_all("sea_tex", ImageTexture.create_from_image(img))
	Look.set_all("sky_tex", _dot(Color(open_light().r, 0.0, 0.0)))
	return ribbon(course, level)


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


## The sheet of water alone, a ribbon a little wider than the river: the shader takes away what lies on dry land.
static func ribbon(course: Array, level: float) -> MeshInstance3D:
	Look.set_all("level", level)
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var uv2: PackedVector2Array = PackedVector2Array()
	var index: PackedInt32Array = PackedInt32Array()
	var run: float = 0.0
	var steps: Array[float] = [-1.0, -0.5, 0.0, 0.5, 1.0]
	for i: int in range(course.size()):
		var p: Vector2 = Vector2(course[i][0], course[i][1])
		var a: Array = course[maxi(i - 1, 0)]
		var b: Array = course[mini(i + 1, course.size() - 1)]
		var way: Vector2 = (Vector2(b[0], b[1]) - Vector2(a[0], a[1])).normalized()
		if i > 0:
			run += p.distance_to(Vector2(course[i - 1][0], course[i - 1][1]))
		var half: float = float(course[i][2])
		for s: float in steps:
			var off: float = s * (half * 1.12 + 0.9)
			var q: Vector2 = p + Vector2(-way.y, way.x) * off
			v.append(Vector3(q.x, level, q.y))
			n.append(Vector3(way.x, 0.0, way.y))
			uv.append(Vector2(off, run))
			uv2.append(Vector2(half, 0.0))
		if i > 0:
			for k: int in range(steps.size() - 1):
				var c: int = i * steps.size() + k
				index.append_array([c, c + 1, c - steps.size(), c + 1, c + 1 - steps.size(), c - steps.size()])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m: ShaderMaterial = Look.make("river")
	m.render_priority = -10
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# --- grass, flags, fire ------------------------------------------------------------------------------------------------------------

static func _many(id: String, mesh: Mesh, shader: String, count: int, colours: bool = false, params: Dictionary = {}) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = colours or shader == "flag"
	mm.mesh = mesh
	mm.instance_count = count
	var out: MultiMeshInstance3D = MultiMeshInstance3D.new()
	out.name = id
	out.multimesh = mm
	out.material_override = Look.make(shader, params)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


## Plumes of tall grass: seven numbers each, x, y, z, height, turn, drawing, 1 = far from the board.
static func plumes(list: PackedFloat32Array) -> MultiMeshInstance3D:
	var card: ArrayMesh = ArrayMesh.new()                              # three rows, so that a plume can bow
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(-0.5, 0.5, 0), Vector3(0.5, 0.5, 0), Vector3(-0.5, 1, 0), Vector3(0.5, 1, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(0, 0.5), Vector2(1, 0.5), Vector2(0, 0), Vector2(1, 0)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 1, 2, 3, 2, 4, 3, 3, 4, 5])
	card.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var out: MultiMeshInstance3D = _many("Plumes", card, "plume", list.size() / 7)
	var box: AABB = AABB(Vector3(list[0], list[1], list[2]), Vector3.ZERO)
	for i: int in range(list.size() / 7):
		var q: int = i * 7
		var p: Vector3 = Vector3(list[q], list[q + 1], list[q + 2])
		box = box.expand(p)
		out.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * list[q + 3]), p))
		out.multimesh.set_instance_custom_data(i, Color(list[q + 4], list[q + 5], list[q + 6], fposmod(p.x * 0.731 + p.z * 1.317, 1.0)))
	out.custom_aabb = box.grow(1.5)
	return out


## 背の高い穂草 for a map of its own: cushions over rects, and plumes on them. Gives both nodes; their materials know `press` and `press_n` (people in the grass).
static func tall_grass(rects: Array[Rect2], height: Callable, seed_: int = 1, thick: float = 9.0) -> Array[MeshInstance3D]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var col: PackedColorArray = PackedColorArray()
	var index: PackedInt32Array = PackedInt32Array()
	var list: PackedFloat32Array = PackedFloat32Array()
	const STEP: float = 0.25
	for r: Rect2 in rects:
		var nx: int = roundi(r.size.x / STEP) + 1
		var nz: int = roundi(r.size.y / STEP) + 1
		var first: int = v.size()
		for j: int in range(nz):
			for i: int in range(nx):
				var x: float = r.position.x + float(i) * STEP
				var z: float = r.position.y + float(j) * STEP
				var rim: bool = i == 0 or j == 0 or i == nx - 1 or j == nz - 1
				if not rim:
					x += rng.randf_range(-0.08, 0.08)
					z += rng.randf_range(-0.08, 0.08)
				var up: float = 0.0 if rim else rng.randf_range(0.62, 1.0)
				var g: Vector2 = _worn(Vector2(x, z), r)
				var p: Vector3 = Vector3(g.x, height.call(g.x, g.y) + (-0.10 if rim else 0.55 * up - 0.03), g.y)
				v.append(p)
				n.append(Vector3(-0.18 + rng.randf_range(-0.2, 0.2), 0.8, 0.3 + rng.randf_range(-0.2, 0.2)).normalized())
				uv.append(Vector2(p.x * 0.866 + p.z * 0.5, (-0.5 * p.x + 0.866 * p.z) * 0.42 - p.y * 0.9))
				col.append(Color(0.74, 0.72, 0.68, up))
				if i > 0 and j > 0:
					var q: int = first + j * nx + i
					index.append_array([q - nx - 1, q - nx, q, q - nx - 1, q, q - 1])
		for i: int in range(int(r.get_area() * thick)):
			var at: Vector2 = _worn(r.position + Vector2(rng.randf_range(0.04, r.size.x - 0.04), rng.randf_range(0.04, r.size.y - 0.04)), r)
			list.append_array([at.x, height.call(at.x, at.y), at.y, rng.randf_range(0.60, 0.92), rng.randf_range(-0.35, 0.35), float(rng.randi() % 6), 0.0])
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = index
	a = _lit(a, v.size(), TURF, open_light())
	a[Mesh.ARRAY_COLOR] = col
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "TallGrass"
	mi.mesh = mesh
	mi.material_override = common("sward")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var out: Array[MeshInstance3D] = [mi]
	mi.add_child(plumes(list))
	return out


## A field is no rectangle: its corners are round, its edge wanders by a hand's breadth or two.
static func _worn(p: Vector2, r: Rect2) -> Vector2:
	var mid: Vector2 = r.get_center()
	var u: Vector2 = (p - mid) / (r.size * 0.5)
	var big: float = maxf(absf(u.x), absf(u.y))
	if big < 0.001:
		return p
	var a: float = u.angle()
	var wander: float = 0.16 * sin(a * 5.0 + mid.x) + 0.13 * sin(a * 9.0 + mid.y * 2.0) + 0.09 * sin(a * 17.0 + mid.x * 3.0)
	var round_: float = big / pow(pow(absf(u.x), 5.0) + pow(absf(u.y), 5.0), 0.2)
	return mid + (p - mid) * lerpf(1.0, round_, big) * (1.0 + big * big * (wander - 0.06) / minf(r.size.x, r.size.y) * 1.6)


## 部族旗・吹き流し: every cloth is [x, y, z of the corner where it is tied, length, height, red, green, blue, design (0 horse, 1 sun, 2 feather, 3 wind, 4 ring, -1 none),
## phase 0..1, how deep the end is cut in, 1 = golden seam].
static func flags(list: Array) -> MultiMeshInstance3D:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var index: PackedInt32Array = PackedInt32Array()
	for j: int in range(5):
		for i: int in range(11):
			var q: Vector2 = Vector2(float(i) / 10.0, float(j) / 4.0)
			v.append(Vector3(q.x, -q.y, 0.0))
			n.append(Vector3.BACK)
			uv.append(q)
			if i > 0 and j > 0:
				var c: int = j * 11 + i
				index.append_array([c - 12, c - 11, c, c - 12, c, c - 1])
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = index
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var out: MultiMeshInstance3D = _many("Flags", mesh, "flag", list.size(), true)
	for i: int in range(list.size()):
		var f: Array = list[i]
		out.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(f[3], f[4], 1.0)), Look.vec(f)))
		out.multimesh.set_instance_color(i, Color(f[5], f[6], f[7]))
		out.multimesh.set_instance_custom_data(i, Color(f[8], f[9], f[10], f[11]))
	out.extra_cull_margin = 2.0
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return out


## 野火: flames and smoke that stand ready over these tiles and show only where the tile burns (stage/burn.gd). ground(x, z) -> metres, 0 when left out.
static func wildfire(tiles: Array[Vector2i], ground: Callable = Callable()) -> Array[MultiMeshInstance3D]:
	const FLAMES: int = 7
	const BALLS: int = 5
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 12
	var flat_: QuadMesh = QuadMesh.new()
	var fire: MultiMeshInstance3D = _many("Wildfire", flat_, "flame", tiles.size() * FLAMES, false, {"wild": true})
	(fire.material_override as ShaderMaterial).render_priority = 21
	var smoke: MultiMeshInstance3D = _many("FireSmoke", flat_, "puff", tiles.size() * BALLS, false, {"kind": 0})
	(smoke.material_override as ShaderMaterial).render_priority = 23
	var order: Array[Vector2i] = tiles.duplicate()
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return -0.5 * a.x + 0.866 * a.y < -0.5 * b.x + 0.866 * b.y)
	for i: int in range(order.size()):
		for k: int in range(FLAMES):
			var x: float = float(order[i].x) + rng.randf_range(0.08, 0.92)
			var z: float = float(order[i].y) + (float(k) + rng.randf_range(0.1, 0.9)) / float(FLAMES)
			fire.multimesh.set_instance_transform(i * FLAMES + k, Transform3D(Basis.IDENTITY, Vector3(x, (ground.call(x, z) if ground.is_valid() else 0.0) - 0.03, z)))
			fire.multimesh.set_instance_custom_data(i * FLAMES + k, Color(rng.randf(), rng.randf(), 0.0, 0.0))
		for k: int in range(BALLS):
			var x: float = float(order[i].x) + rng.randf_range(0.2, 0.8)
			var z: float = float(order[i].y) + rng.randf_range(0.2, 0.8)
			smoke.multimesh.set_instance_transform(i * BALLS + k, Transform3D(Basis.IDENTITY, Vector3(x, ground.call(x, z) if ground.is_valid() else 0.0, z)))
			smoke.multimesh.set_instance_custom_data(i * BALLS + k, Color((float(k) + rng.randf()) / float(BALLS), rng.randf(), 0.0, 0.0))
	for n: MultiMeshInstance3D in [fire, smoke]:
		n.layers = OVER_LAYER
		n.extra_cull_margin = 6.0
	return [fire, smoke]


# --- animals -------------------------------------------------------------------------------------------------------------------------

## Horses ("horse"), simple ones for the distance ("horse_far") or sheep ("sheep") that stand and graze. list = [[x, y, z, heading in degrees, head down 0 .. 1,
## coat 0 .. 1, size], ..]; 0.82 is the size that suits figures of one metre. For a herd that gallops from pen to pen see stage/herd.gd, course().
static func animals(kind: String, list: Array) -> Node3D:
	var out: Node3D = (load(Look.HOME + "stage/herd.gd") as GDScript).new()
	out.name = kind.to_pascal_case()
	out.call("setup", beast(kind), list, kind == "horse", kind == "sheep")
	return out


static func beast(kind: String) -> Mesh:
	return (load(Look.HOME + "res/beasts.res") as Resource).get_meta("beasts")[kind]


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
