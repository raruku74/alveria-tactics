extends Node3D
## The fortress as a picture: masonry, sun, moat, smoke, the drawbridge and the molten iron. It shows states, it never decides them:
## board.gd owns the rules, the main scene passes the state on.

const Look := preload("res://scenes/biome_02_valgant_duet/stage/look.gd")
const L_WORLD: int = 1
const L_OVERLAY: int = 2

var sun: DirectionalLight3D = DirectionalLight3D.new()
var hour: float = 0.0
var raised: float = 0.0              ## 0 = bridge down, 1 = up against the gate
var flow_front: float = 0.0          ## metres of runner the iron has covered
var flow_tail: float = 0.0           ## metres the tap has already let run dry
var warn: float = 0.0                ## 0..1, the runner announces the pour
var slots: Dictionary = {}           ## "tripo_slot_*" -> Node3D
var flow_length: float = 0.0

var _matter: ShaderMaterial
var _bridge: Node3D
var _bridge_mat: ShaderMaterial
var _winch: Node3D
var _wheel: Node3D
var _melt: ShaderMaterial
var _water: ShaderMaterial
var _chains: MultiMeshInstance3D
var _detail: Array[MeshInstance3D] = []
var _sparks: MultiMeshInstance3D
var _halos: Array[MeshInstance3D] = []
var _ink: MeshInstance3D
var _solid: Array[ShaderMaterial] = []   ## everything that may stand in front of a figure
var _steam: MultiMeshInstance3D
var _env: Environment = Environment.new()


func build() -> void:
	_light()
	_masonry()
	_moat()
	_runner()
	_fires()
	_smoke()
	_outline()
	set_hour(0.0)
	set_raised(0.0)


func _light() -> void:
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color.BLACK
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	_env.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
	_env.tonemap_white = 4.0
	_env.tonemap_exposure = 1.9
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 0.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 62.0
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


func _masonry() -> void:
	var groups: Dictionary = (load(Look.HOME + "res/fortress.res") as Resource).get_meta("groups")
	var surfaces: Dictionary = {"paint_tex": load(Look.HOME + "res/floor.res"), "floorlight_tex": load(Look.HOME + "res/floorlight.res")}
	_matter = Look.make("matter", surfaces)
	_bridge_mat = Look.make("matter", surfaces)
	_solid = [_matter, _bridge_mat]
	var pivots: Dictionary = Look.stage["pivots"]
	var home: Node3D = Node3D.new()
	home.name = "Fortress"
	add_child(home)
	for key: String in groups:
		if key == "shade":                       # plain bodies that only throw shadows, a seventh of the drawn triangles
			var plain: StandardMaterial3D = StandardMaterial3D.new()
			plain.cull_mode = BaseMaterial3D.CULL_DISABLED
			for m: Mesh in groups[key]:
				_mesh(m, plain, home, true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			continue
		var parent: Node3D = home
		var mat: ShaderMaterial = _matter
		if key in ["bridge", "winch", "flywheel"]:
			parent = Node3D.new()
			parent.name = key.capitalize()
			parent.position = Look.vec(pivots[key])
			add_child(parent)
			match key:
				"bridge":
					_bridge = parent
					mat = _bridge_mat
				"winch":
					_winch = parent
				"flywheel":
					_wheel = parent
		for m: Mesh in groups[key]:
			var mi: MeshInstance3D = _mesh(m, mat, parent, not key in ["world", "far", "detail"])
			mi.name = key + "_" + str(parent.get_child_count())
			if key == "detail":
				_detail.append(mi)
			if key == "cloth":
				mi.extra_cull_margin = 0.5
	_link_chains()


## Takes over the replaceable props of the scene file. Whatever stands below a tripo_slot_* node besides its "placeholder"
## replaces it; imported materials are turned into ones that follow the light of the stage.
func take_slots(holder: Node3D) -> void:
	holder.reparent(self, false)
	for s: Node3D in holder.get_children():
		slots[String(s.name)] = s
		var stand_in: MeshInstance3D = s.get_node_or_null("placeholder")
		var guests: Array = s.find_children("*", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return n != stand_in)
		if stand_in != null:
			stand_in.visible = guests.is_empty() and stand_in.visible
			stand_in.material_override = _matter
			stand_in.layers = L_WORLD
		for g: MeshInstance3D in guests:
			g.layers = L_WORLD
			for i: int in range(g.mesh.get_surface_count() if g.mesh != null else 0):
				g.set_surface_override_material(i, _guest(g.get_active_material(i)))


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
	return m


## Two chains between the gate towers and the free end of the bridge; the links are placed again whenever the bridge moves.
func _link_chains() -> void:
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.028
	ring.outer_radius = 0.072
	ring.rings = 7
	ring.ring_segments = 4
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ring
	mm.instance_count = 72
	_chains = MultiMeshInstance3D.new()
	_chains.name = "Chains"
	_chains.multimesh = mm
	var m: ShaderMaterial = Look.make("chain")
	_chains.material_override = m
	_chains.custom_aabb = AABB(Vector3(8, -1, 17), Vector3(4, 5, 5))
	add_child(_chains)


func _hang_chains() -> void:
	var tops: Array = Look.stage["pivots"]["chain_top"]
	var lows: Array = Look.stage["pivots"]["chain_low"]
	var n: int = _chains.multimesh.instance_count / 2
	for c: int in range(2):
		var a: Vector3 = Look.vec(tops[c])
		var b: Vector3 = _bridge.to_global(Look.vec(lows[c]) - _bridge.position) if _bridge.is_inside_tree() else Look.vec(lows[c])
		b = global_transform.affine_inverse() * b if is_inside_tree() else b
		var span: float = a.distance_to(b)
		var links: int = clampi(int(span / 0.105), 3, n)
		var sag: float = 0.05 + 0.16 * raised
		for i: int in range(n):
			var t: float = (float(i) + 0.5) / float(links)
			if t > 1.0:
				_chains.multimesh.set_instance_transform(c * n + i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), a))
				continue
			var p: Vector3 = a.lerp(b, t) - Vector3(0.0, sin(PI * t) * sag, 0.0)
			var d: Vector3 = (b - a).normalized()
			var side: Vector3 = d.cross(Vector3.RIGHT).normalized() if i % 2 == 0 else Vector3.RIGHT
			_chains.multimesh.set_instance_transform(c * n + i, Transform3D(Basis(d * 1.25, side, d.cross(side) * 0.8), p))


# --- water ------------------------------------------------------------------------------------------------------------------

func _moat() -> void:
	var lip: Vector3 = Look.vec(Look.stage["pivots"]["lip"])
	_water = Look.make("moat", {"lip": Vector3(lip.x, lip.z + 0.46, 0.0)})
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(90.0, 90.0)
	plane.subdivide_width = 1
	var mi: MeshInstance3D = _mesh(plane, _water, self, false, L_OVERLAY)
	mi.name = "Moat"
	mi.position = Vector3(10.0, float(Look.stage["water"]), 10.0)
	_water.render_priority = -40


# --- molten iron -----------------------------------------------------------------------------------------------------------

func _runner() -> void:
	var line: PackedVector3Array = PackedVector3Array()
	for p: Array in Look.stage["pour"]:
		line.append(Look.vec(p))
	var path: PackedVector3Array = PackedVector3Array()
	for i: int in range(line.size() - 1):
		var n: int = maxi(1, int(line[i].distance_to(line[i + 1]) / 0.12))
		for k: int in range(n):
			path.append(line[i].lerp(line[i + 1], float(k) / float(n)))
	path.append(line[line.size() - 1])
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run: float = 0.0
	var rows: Array = []
	for i: int in range(path.size()):
		var d: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if i > 0:
			run += path[i].distance_to(path[i - 1])
		var s: Vector3 = Vector3(-d.z, 0.0, d.x)
		var row: Array = []
		for k: int in range(5):
			var u: float = float(k) / 2.0 - 1.0
			row.append([path[i] + s * u * 0.31, Vector2(run, u)])
		rows.append(row)
	for i: int in range(rows.size() - 1):
		for k: int in range(4):
			_quad(st, rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k], 0.0)
	var pool: Vector3 = line[line.size() - 1]
	for i: int in range(6):                       # the basin in the wall
		for k: int in range(6):
			var c: Array = []
			for q: Vector2 in [Vector2(k, i), Vector2(k + 1, i), Vector2(k + 1, i + 1), Vector2(k, i + 1)]:
				var o: Vector2 = q / 6.0
				c.append([pool + Vector3((o.x - 0.5) * 0.66, 0.0, o.y * 0.88), Vector2(run + o.y * 0.6, o.x * 2.0 - 1.0)])
			_quad(st, c[0], c[1], c[2], c[3], 1.0)
	run += 0.6
	var lip: Vector3 = Look.vec(Look.stage["pivots"]["lip"])
	var water: float = float(Look.stage["water"])
	var last: Array = []
	for i: int in range(22):                      # through the notch, over the lip and down into the moat
		var s: float = float(i) / 21.0
		var p: Vector3
		var w: float = 0.24
		if s < 0.4:
			p = (pool + Vector3(0.0, -0.02, 0.86)).lerp(lip + Vector3(0.0, 0.03, 0.0), s / 0.4)
		else:
			var f: float = (s - 0.4) / 0.6
			p = lip + Vector3(0.0, 0.03 - (lip.y - water) * f * f, 0.46 * f)
			w = lerpf(0.23, 0.15, sqrt(f))
		if i > 0:
			run += p.distance_to(last[0][2])
		var row: Array = []
		for k: int in range(4):
			var u: float = float(k) / 1.5 - 1.0
			row.append([p + Vector3(u * w, 0.0, 0.06 * (1.0 - u * u) if s > 0.4 else 0.0), Vector2(run, u), p])
		if i > 0:
			for k: int in range(3):
				_quad(st, last[k], last[k + 1], row[k + 1], row[k], 2.0)
		last = row
	flow_length = run
	_melt = Look.make("melt")
	var mi: MeshInstance3D = _mesh(st.commit(), _melt, self, false)
	mi.name = "Runner"
	mi.extra_cull_margin = 0.5


func _quad(st: SurfaceTool, a: Array, b: Array, c: Array, d: Array, kind: float) -> void:
	for v: Array in [a, b, c, a, c, d]:
		st.set_uv(v[1])
		st.set_uv2(Vector2(kind, 0.0))
		st.set_normal(Vector3.UP)
		st.add_vertex(v[0])


# --- fire, smoke, sparks -----------------------------------------------------------------------------------------------------

func _fires() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	for f: Dictionary in Look.stage["flames"]:
		var p: Vector3 = Look.vec(f["pos"])
		var size: Vector2 = Vector2(float(f["w"]), float(f["h"]))
		var m: ShaderMaterial = Look.make("flame", {"size": size, "seed": p.x * 1.7 + p.z * 0.9})
		var mi: MeshInstance3D = _mesh(quad, m, self, false, L_OVERLAY)
		mi.position = p
		mi.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 3, 2))
		mi.name = "Flame"
		_halo(p + Vector3(0.0, size.y * 0.35, 0.0), 0.9 + size.x * 2.6, 0.16)
	_halo(Vector3(14.7, 1.5, 13.5), 4.6, 0.20)
	_halo(Vector3(14.9, 1.4, 13.5), 1.9, 0.30)


func _halo(p: Vector3, size: float, strength: float, pour: float = 0.0) -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * size
	var m: ShaderMaterial = Look.make("halo", {"strength": strength, "pour_share": pour})
	m.render_priority = 30
	var mi: MeshInstance3D = _mesh(quad, m, self, false, L_OVERLAY)
	mi.position = p
	mi.name = "Halo"
	_halos.append(mi)


func _smoke() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var list: Array = Look.stage["smokes"]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var per: int = 13
	var mm: MultiMesh = _cloud(quad, list.size() * per)
	for i: int in range(mm.instance_count):
		var s: Dictionary = list[i / per]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(s["size"])), Look.vec(s["pos"])))
		mm.set_instance_custom_data(i, Color((float(i % per) + rng.randf() * 0.5) / float(per), rng.randf(), float(s["strength"]), 0.0))
	var puffs: MultiMeshInstance3D = _multi(mm, Look.make("smoke"), "Smoke", AABB(Vector3(-20, -2, -30), Vector3(80, 40, 70)))
	puffs.material_override.set("render_priority", 12)
	var lip: Vector3 = Look.vec(Look.stage["pivots"]["lip"])
	mm = _cloud(quad, 16)
	for i: int in range(16):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.55), Vector3(lip.x, float(Look.stage["water"]) + 0.05, lip.z + 0.46)))
		mm.set_instance_custom_data(i, Color(float(i) / 16.0, rng.randf(), 1.0, 1.0))
	_steam = _multi(mm, Look.make("smoke"), "Steam", AABB(Vector3(8, -2, 16), Vector3(8, 8, 8)))
	_steam.material_override.set("render_priority", 13)
	var spots: Array = [[Vector3(16.05, 4.8, 13.99), 70, 0.45, 1.0, 0.0], [Vector3(14.9, 1.35, 13.5), 46, 0.35, 0.8, 0.0], [Vector3(14.6, 1.1, 13.5), 60, 0.5, 1.0, 1.0], [Vector3(11.5, 1.25, 16.4), 50, 0.35, 0.9, 1.0], [Vector3(lip.x, -0.7, lip.z + 0.46), 46, 0.25, 0.8, 1.0]]
	for f: Dictionary in Look.stage["flames"]:
		spots.append([Look.vec(f["pos"]) + Vector3(0, 0.15, 0), 9, 0.12, 0.7, 0.0])
	var total: int = 0
	for s: Array in spots:
		total += int(s[1])
	mm = _cloud(quad, total + 160)
	var at: int = 0
	for s: Array in spots:
		for k: int in range(int(s[1])):
			mm.set_instance_transform(at, Transform3D(Basis.IDENTITY, (s[0] as Vector3) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 0.2), rng.randf_range(-1, 1)) * float(s[2])))
			mm.set_instance_custom_data(at, Color(rng.randf(), rng.randf(), float(s[3]), 1.0 + float(s[4])))
			at += 1
	while at < mm.instance_count:                 # ash that never stops falling here
		mm.set_instance_transform(at, Transform3D(Basis.IDENTITY, Vector3(rng.randf_range(-3, 24), rng.randf_range(0.5, 7.0), rng.randf_range(-1, 27))))
		mm.set_instance_custom_data(at, Color(rng.randf(), rng.randf(), rng.randf_range(0.6, 1.3), 0.0))
		at += 1
	_sparks = _multi(mm, Look.make("spark"), "Sparks", AABB(Vector3(-10, -2, -6), Vector3(44, 24, 40)))
	_sparks.material_override.set("render_priority", 25)


func _cloud(mesh: Mesh, count: int) -> MultiMesh:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	return mm


func _multi(mm: MultiMesh, mat: ShaderMaterial, id: String, box: AABB) -> MultiMeshInstance3D:
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = id
	mi.multimesh = mm
	mi.material_override = mat
	mi.layers = L_OVERLAY
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = box
	add_child(mi)
	return mi


func _outline() -> void:
	var quad: QuadMesh = QuadMesh.new()
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(Look.HOME + "shaders/ink.gdshader")
	m.render_priority = -20
	_ink = _mesh(quad, m, self, false, L_OVERLAY)
	_ink.name = "Ink"
	_ink.extra_cull_margin = 16384.0


# --- states --------------------------------------------------------------------------------------------------------------------

func set_hour(h: float) -> void:
	hour = h
	Look.set_hour(h)
	sun.light_color = Look.now["sun"]
	sun.light_energy = float(Look.now["sun_energy"])
	var c: Vector3 = Look.now["haze_color"]
	_env.background_color = Color(c.x, c.y, c.z).linear_to_srgb()


func set_raised(k: float) -> void:
	raised = k
	_bridge.rotation.x = -k * deg_to_rad(85.5)          # it leans a little, so it closes in front of the crest
	_winch.rotation.x = k * 26.0
	_bridge_mat.set_shader_parameter("raised", k)
	_water.set_shader_parameter("bridge", 1.0 - k)
	_hang_chains()


func set_flow(front: float, tail: float, warning: float) -> void:
	flow_front = front
	flow_tail = tail
	warn = warning


## How much molten iron is in sight, 0..1.
func flow_amount() -> float:
	return clampf((minf(flow_front, 9.0) - flow_tail) / 7.0, 0.0, 1.0)


## Light mode: no small litter, no outlines, half the smoke and sparks, plain water, a smaller shadow map, fewer glows.
func set_low(on: bool) -> void:
	for m: MeshInstance3D in _detail:
		m.visible = not on
	_ink.visible = not on
	Look.set_all("low", 1.0 if on else 0.0)
	RenderingServer.directional_shadow_atlas_set_size(2048 if on else 4096, true)
	for h: MeshInstance3D in _halos:
		h.visible = not on or h.mesh.size.x > 1.8


## Does a tall part of the fortress stand between this point and the camera?
func covered(p: Vector3, to_eye: Vector3) -> bool:
	for b: Array in Look.stage["boxes"]:
		var box: AABB = AABB(Vector3(b[0], b[1], b[2]), Vector3(b[3] - b[0], b[4] - b[1], b[5] - b[2]))
		if box.intersects_segment(p, p + to_eye * 12.0) != null:
			return true
	return raised > 0.6 and AABB(Vector3(9.0, 0.0, 17.95), Vector3(2.0, 3.0, 0.4)).intersects_segment(p, p + to_eye * 12.0) != null


func set_peek(spots: PackedVector4Array) -> void:
	spots.resize(4)
	for m: ShaderMaterial in _solid:
		m.set_shader_parameter("peek", spots)


func _process(_delta: float) -> void:
	var t: float = float(Time.get_ticks_msec()) * 0.001
	var k: float = float(Look.now["fire_k"]) * (0.93 + 0.05 * sin(t * 7.3) + 0.03 * sin(t * 13.1 + 1.0) + 0.02 * sin(t * 23.0))
	var amount: float = flow_amount()
	Look.set_all("fire_light", (Look.now["fire"] as Vector3) * k)
	var swell: float = 0.90 + 0.06 * sin(t * 2.1) + 0.05 * sin(t * 5.7)
	var beat: float = warn * (0.35 + 0.30 * sin(t * 9.0))
	var base: float = 0.55 + 0.45 * float(Look.now["fire_k"])
	Look.set_all("pour_light", Vector3(1.0, 0.36, 0.085) * base * (amount * swell * 1.5 + maxf(beat, 0.0) * 0.22))
	Look.set_all("heat", clampf(amount + warn * 0.5, 0.0, 1.0))
	_melt.set_shader_parameter("front", flow_front)
	_melt.set_shader_parameter("tail", flow_tail)
	_melt.set_shader_parameter("warn", warn)
	Look.set_all("spill", clampf((flow_front - flow_length + 0.4) * 2.0, 0.0, 1.0) * (1.0 - clampf((flow_tail - flow_length + 1.8) * 1.0, 0.0, 1.0)))
	_steam.visible = flow_front > flow_length - 0.4
	_wheel.rotation.z = -t * (0.8 + 1.6 * amount)
