extends Node3D
## The fortress as a picture: masonry, sun, moat, gorge, smoke, the drawbridge and the molten iron. It shows states, it never
## decides them: board.gd owns the rules, the main scene passes the state on.

const Look := preload("res://scenes/biome_02_valgant_hd2d_claude/stage/look.gd")
const L_WORLD: int = 1
const L_OVERLAY: int = 2
const FULL: float = 40.0             ## a cut height above every roof: nothing is left out
const OPEN_FROM: float = 14.0

var sun: DirectionalLight3D = DirectionalLight3D.new()
var hour: float = 0.0
var raised: float = 0.0              ## 0 = bridge down, 1 = up against the gate
var flow_front: float = 0.0          ## metres of runner the iron has covered
var flow_tail: float = 0.0           ## metres the tap has already let run dry
var warn: float = 0.0                ## 0..1, the runner announces the pour
var slots: Dictionary = {}           ## "tripo_slot_*" -> Node3D
var flow_length: float = 0.0
var low: bool = false

var _matter: ShaderMaterial
var _wave: ShaderMaterial
var _props: ShaderMaterial
var _gate: ShaderMaterial
var _gate_cloth: ShaderMaterial
var _furn: ShaderMaterial
var _guests: Dictionary = {"gate": [], "furn": []}
var _caps: Dictionary = {"gate": [], "furn": []}
var _cut: Dictionary = {"gate": 0.0, "furn": 0.0}
var _cut_goal: Dictionary = {"gate": 0.0, "furn": 0.0}
var _bridge: Node3D
var _winch: Node3D
var _wheel: Node3D
var _melt: ShaderMaterial
var _water: ShaderMaterial
var _smoke_mat: ShaderMaterial
var _furn_fx: Array[ShaderMaterial] = []
var _chains: MultiMeshInstance3D
var _halos: Array[MeshInstance3D] = []
var _steam: MultiMeshInstance3D
var _far: MeshInstance3D
var _sky: MeshInstance3D
var _sky_bg: Sky
var _grass: Array[MeshInstance3D] = []
var _env: Environment = Environment.new()


static func _is_mobile() -> bool:
	return OS.has_feature("mobile") or bool(Engine.get_meta("alveria_force_mobile", false))


func build() -> void:
	_light()
	_masonry()
	_waters()
	_runner()
	_fires()
	_smoke()
	_distance()
	set_hour(0.0)
	set_raised(0.0)


func _light() -> void:
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	_env.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
	_env.tonemap_white = 3.2
	_env.tonemap_exposure = 1.12
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0
	sun.shadow_blur = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)


## The shadow map covers what the camera sees and no more, so shadows stay sharp near by and complete from afar.
func fit_shadow(distance: float, up: float) -> void:
	sun.directional_shadow_max_distance = lerpf(distance * 1.45 + 9.0, 70.0, up)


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
	_matter = Look.make("matter")
	_wave = Look.make("matter_wave")
	_props = Look.make("props")
	_gate = Look.make("matter_cut")
	_gate_cloth = Look.make("matter_wave_cut")
	_furn = Look.make("matter_cut")
	var pivots: Dictionary = Look.stage["pivots"]
	var home: Node3D = Node3D.new()
	home.name = "Fortress"
	add_child(home)
	for key: String in groups:
		var parent: Node3D = home
		var mat: ShaderMaterial = {"cloth": _wave, "grass": _wave, "props": _props, "gatecloth": _gate_cloth, "gate": _gate, "furn": _furn}.get(key, _matter)
		if key in ["bridge", "winch", "flywheel"]:
			parent = Node3D.new()
			parent.name = key.capitalize()
			parent.position = Look.vec(pivots[key])
			add_child(parent)
			match key:
				"bridge":
					_bridge = parent
				"winch":
					_winch = parent
				"flywheel":
					_wheel = parent
		for m: Mesh in groups[key]:
			var mi: MeshInstance3D = _mesh(m, mat, parent, not key in ["far", "grass", "gatecap", "furncap"])
			mi.name = key + "_" + str(parent.get_child_count())
			match key:
				"grass":
					_grass.append(mi)
				"cloth", "gatecloth":
					mi.extra_cull_margin = 0.5
				"gatecap":
					_caps["gate"].append(mi)
				"furncap":
					_caps["furn"].append(mi)
	_link_chains()


## Takes over the replaceable parts of the scene file. Whatever stands below a tripo_slot_* node besides its "placeholder"
## replaces it; imported materials are turned into ones that follow the light of the stage.
func take_slots(holder: Node3D) -> void:
	holder.reparent(self, false)
	for s: Node3D in holder.get_children():
		slots[String(s.name)] = s
		var part: String = "gate" if String(s.name).contains("gate_door") or String(s.name).contains("gate_crest") else ("furn" if String(s.name).contains("furnace") else "")
		var stand_in: MeshInstance3D = s.get_node_or_null("placeholder")
		var guests: Array = s.find_children("*", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return n != stand_in)
		if stand_in != null:
			stand_in.visible = guests.is_empty() and stand_in.visible
			stand_in.material_override = {"gate": _gate, "furn": _furn}.get(part, _matter)
			stand_in.layers = L_WORLD
		for g: MeshInstance3D in guests:
			g.layers = L_WORLD
			for i: int in range(g.mesh.get_surface_count() if g.mesh != null else 0):
				g.set_surface_override_material(i, _guest(g.get_active_material(i), part))


func _guest(from: Material, part: String) -> Material:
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
	if part != "":
		_guests[part].append(m)
	return m


## Two chains between the gate towers and the free end of the bridge; the links are placed again whenever the bridge moves.
func _link_chains() -> void:
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.030
	ring.outer_radius = 0.066
	ring.rings = 10
	ring.ring_segments = 6
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ring
	mm.instance_count = 128
	_chains = MultiMeshInstance3D.new()
	_chains.name = "Chains"
	_chains.multimesh = mm
	_chains.material_override = Look.make("chain")
	_chains.custom_aabb = AABB(Vector3(8, -1, 17), Vector3(4, 8, 5))
	add_child(_chains)


func _hang_chains() -> void:
	var tops: Array = Look.stage["pivots"]["chain_top"]
	var lows: Array = Look.stage["pivots"]["chain_low"]
	var n: int = _chains.multimesh.instance_count / 2
	for c: int in range(2):
		var a: Vector3 = Look.vec(tops[c])
		var b: Vector3 = _bridge.transform * (Look.vec(lows[c]) - _bridge.position)
		var span: float = a.distance_to(b)
		var links: int = clampi(int(span / 0.092), 3, n)
		var sag: float = 0.10 + 0.25 * raised
		var d: Vector3 = (b - a).normalized()
		for i: int in range(n):
			var t: float = (float(i) + 0.5) / float(links)
			if t > 1.0 or (_cut["gate"] > 0.5 and a.lerp(b, t).y > float(Look.stage["cut"])):
				_chains.multimesh.set_instance_transform(c * n + i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), b))
				continue
			var side: Vector3 = d.cross(Vector3.RIGHT).normalized() if i % 2 == 0 else Vector3.RIGHT
			_chains.multimesh.set_instance_transform(c * n + i, Transform3D(Basis(d * 1.30, side, d.cross(side) * 0.80), a.lerp(b, t) - Vector3(0.0, sin(PI * t) * sag, 0.0)))


# --- water ------------------------------------------------------------------------------------------------------------------

func _waters() -> void:
	var lip: Vector3 = Look.vec(Look.stage["pivots"]["lip"])
	var level: float = float(Look.stage["water"])
	var water_shader: String = "moat_mobile" if _is_mobile() else "moat"
	_water = Look.make(water_shader, {"lip": Vector3(lip.x, lip.z + 0.40, 0.0)})
	_water.render_priority = -40
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(66.0, 6.0)
	plane.subdivide_width = 12
	_mesh(plane, _water, self, false, L_OVERLAY).position = Vector3(31.0, level, 19.0)
	var river: ShaderMaterial = Look.make(water_shader, {"river": 1.0})
	river.render_priority = -41
	var bed: PlaneMesh = PlaneMesh.new()
	bed.size = Vector2(22.0, 124.0)
	bed.subdivide_depth = 24
	_mesh(bed, river, self, false, L_OVERLAY).position = Vector3(-9.0, float(Look.stage["deep"]) - 0.12, 0.0)
	# the weir: the moat spills into the gorge between bastion and bank
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = 18
	var cols: int = 8
	for i: int in range(rows + 1):
		var t: float = float(i) / float(rows)
		var fall: float = t * t * 11.6
		for k: int in range(cols + 1):
			var u: float = float(k) / float(cols)
			st.set_uv(Vector2(u * 2.6, fall))
			st.set_color(Color(smoothstep(0.0, 0.12, u) * smoothstep(1.0, 0.88, u), 0, 0))
			st.add_vertex(Vector3(-1.85 - 1.9 * t - 0.12 * sin(u * 9.0), level + 0.03 - fall, 18.35 + u * 2.5 + (u - 0.5) * t * 0.7))
	for i: int in range(rows):
		for k: int in range(cols):
			var a: int = i * (cols + 1) + k
			for j: int in [a, a + 1, a + cols + 2, a, a + cols + 2, a + cols + 1]:
				st.add_index(j)
	var fm: ShaderMaterial = Look.make("fall")
	fm.render_priority = -39
	_mesh(st.commit(), fm, self, false, L_OVERLAY).name = "Weir"


# --- molten iron -----------------------------------------------------------------------------------------------------------

func _runner() -> void:
	var line: PackedVector3Array = PackedVector3Array()
	for p: Array in Look.stage["pour"]:
		line.append(Look.vec(p))
	var path: PackedVector3Array = PackedVector3Array()
	for i: int in range(line.size() - 1):
		var n: int = maxi(1, int(line[i].distance_to(line[i + 1]) / 0.10))
		for k: int in range(n):
			path.append(line[i].lerp(line[i + 1], float(k) / float(n)))
	path.append(line[line.size() - 1])
	for pass_no: int in range(3):                 # rounded bends
		for i: int in range(1, path.size() - 1):
			path[i] = path[i].lerp((path[i - 1] + path[i + 1]) * 0.5, 0.7)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run: float = 0.0
	var last: Array = []
	for i: int in range(path.size()):
		var d: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if i > 0:
			run += path[i].distance_to(path[i - 1])
		var s: Vector3 = Vector3(-d.z, 0.0, d.x).normalized()
		var half: float = 0.27 if path[i].z < 16.0 else 0.23
		var row: Array = []
		for k: int in range(7):
			var u: float = float(k) / 3.0 - 1.0
			row.append([path[i] + s * u * half, Vector2(run, u)])
		if i > 0:
			for k: int in range(6):
				_quad(st, last[k], last[k + 1], row[k + 1], row[k], 0.0)
		last = row
	var lip: Vector3 = line[line.size() - 1]
	var water: float = float(Look.stage["water"])
	last = []
	for i: int in range(26):                      # over the lip and down into the moat
		var f: float = float(i) / 25.0
		var p: Vector3 = lip + Vector3(0.0, 0.03 - (lip.y - water + 0.05) * f * f, 0.40 * f)
		var w: float = lerpf(0.22, 0.12, sqrt(f))
		if i > 0:
			run += p.distance_to(last[0][2])
		var row: Array = []
		for k: int in range(7):
			var u: float = float(k) / 3.0 - 1.0
			row.append([p + Vector3(u * w, 0.0, 0.10 * (1.0 - u * u) * f), Vector2(run, u), p])
		if i > 0:
			for k: int in range(6):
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
		m.render_priority = 8
		var mi: MeshInstance3D = _mesh(quad, m, self, false, L_OVERLAY)
		mi.position = p
		mi.custom_aabb = AABB(Vector3(-1.5, -1, -1.5), Vector3(3, 5, 3))
		mi.name = "Flame"
		var h: ShaderMaterial = _halo(p + Vector3(0.0, size.y * 0.35, 0.0), 0.9 + size.x * 3.4, 0.085)
		if p.x > 14.5 and p.x < 19.5 and p.z > 12.0 and p.z < 15.5:
			_furn_fx.append(m)
			_furn_fx.append(h)
	_halo(Vector3(14.8, 1.5, 13.5), 4.4, 0.10)


func _halo(p: Vector3, size: float, strength: float) -> ShaderMaterial:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * size
	var m: ShaderMaterial = Look.make("halo", {"strength": strength})
	m.render_priority = 30
	var mi: MeshInstance3D = _mesh(quad, m, self, false, L_OVERLAY)
	mi.position = p
	mi.name = "Halo"
	_halos.append(mi)
	return m


func _smoke() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var list: Array = Look.stage["smokes"]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var per: int = 18
	var mm: MultiMesh = _cloud(quad, list.size() * per)
	for i: int in range(mm.instance_count):
		var s: Dictionary = list[i / per]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(s["size"])), Look.vec(s["pos"])))
		mm.set_instance_custom_data(i, Color((float(i % per) + rng.randf() * 0.5) / float(per), rng.randf(), float(s["strength"]), 0.0))
	_smoke_mat = Look.make("smoke")
	_smoke_mat.render_priority = 12
	_multi(mm, _smoke_mat, "Smoke", AABB(Vector3(-30, -2, -60), Vector3(130, 70, 100)))
	var lip: Vector3 = Look.vec(Look.stage["pivots"]["lip"])
	mm = _cloud(quad, 22)
	for i: int in range(22):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.6), Vector3(lip.x, float(Look.stage["water"]) + 0.05, lip.z + 0.40)))
		mm.set_instance_custom_data(i, Color(float(i) / 22.0, rng.randf(), 1.0, 1.0))
	var steam: ShaderMaterial = Look.make("smoke")
	steam.render_priority = 13
	_steam = _multi(mm, steam, "Steam", AABB(Vector3(8, -2, 16), Vector3(8, 8, 8)))
	var spots: Array = [[Vector3(16.15, 8.6, 14.0), 60, 0.5, 0.8, 0.0], [Vector3(14.95, 1.4, 13.5), 40, 0.3, 0.8, 0.0], [Vector3(14.6, 1.05, 13.5), 60, 0.4, 1.0, 1.0], [Vector3(11.5, 1.05, 15.9), 40, 0.25, 0.9, 1.0], [Vector3(lip.x, -0.9, lip.z + 0.4), 60, 0.2, 0.8, 1.0], [Vector3(30.2, 10.2, 14.6), 50, 0.7, 0.7, 0.0]]
	for f: Dictionary in Look.stage["flames"]:
		spots.append([Look.vec(f["pos"]) + Vector3(0, 0.15, 0), 9, 0.10, 0.7, 0.0])
	var total: int = 0
	for s: Array in spots:
		total += int(s[1])
	mm = _cloud(quad, total + 260)
	var at: int = 0
	for s: Array in spots:
		for k: int in range(int(s[1])):
			mm.set_instance_transform(at, Transform3D(Basis.IDENTITY, (s[0] as Vector3) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 0.2), rng.randf_range(-1, 1)) * float(s[2])))
			mm.set_instance_custom_data(at, Color(rng.randf(), rng.randf(), float(s[3]), 1.0 + float(s[4])))
			at += 1
	while at < mm.instance_count:                 # ash that never stops falling here
		mm.set_instance_transform(at, Transform3D(Basis.IDENTITY, Vector3(rng.randf_range(-6, 28), 1.0, rng.randf_range(-4, 30))))
		mm.set_instance_custom_data(at, Color(rng.randf(), rng.randf(), rng.randf_range(0.6, 1.3), 0.0))
		at += 1
	var sparks: ShaderMaterial = Look.make("spark")
	sparks.render_priority = 25
	_multi(mm, sparks, "Sparks", AABB(Vector3(-14, -2, -10), Vector3(60, 28, 50)))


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


func _distance() -> void:
	var dome: SphereMesh = SphereMesh.new()
	dome.radius = 1.0
	dome.height = 2.0
	_sky = _mesh(dome, Look.make("sky"), self, false)
	_sky.name = "Sky"
	_sky.extra_cull_margin = 16384.0
	_sky.visible = false
	if _is_mobile():
		_sky_bg = Sky.new()
		_sky_bg.sky_material = Look.make("sky_bg")
		_sky_bg.process_mode = Sky.PROCESS_MODE_REALTIME
		_env.sky = _sky_bg
	var m: ShaderMaterial = Look.make("far")
	m.render_priority = -60
	_far = _mesh(QuadMesh.new(), m, self, false, L_OVERLAY)
	_far.name = "FarBlur"
	_far.extra_cull_margin = 16384.0
	if _is_mobile():
		_far.visible = false


# --- states --------------------------------------------------------------------------------------------------------------------

func set_hour(h: float) -> void:
	hour = h
	Look.set_hour(h)
	var s: Vector3 = Look.now["sun"]
	sun.light_color = Color(s.x, s.y, s.z).linear_to_srgb()
	sun.light_energy = float(Look.now["sun_energy"])
	sun.look_at_from_position(-(Look.now["sun_dir"] as Vector3) * 20.0, Vector3.ZERO, Vector3.UP)
	var c: Vector3 = Look.now["haze_color"]
	_env.background_color = Color(c.x, c.y, c.z).linear_to_srgb()


func set_raised(k: float) -> void:
	raised = k
	_bridge.rotation.x = -k * deg_to_rad(86.0)
	_winch.rotation.x = k * 26.0
	_water.set_shader_parameter("bridge", 1.0 - k)
	_hang_chains()


func set_flow(front: float, tail: float, warning: float) -> void:
	flow_front = front
	flow_tail = tail
	warn = warning


## How much molten iron is in sight, 0..1.
func flow_amount() -> float:
	return clampf((minf(flow_front, 9.0) - flow_tail) / 7.0, 0.0, 1.0)


## Light mode: half the smoke and sparks, plain water, no far blur, fewer glows, a smaller shadow map, no grass.
func set_low(on: bool) -> void:
	low = on
	_far.visible = (not on) and (not _is_mobile())
	Look.set_all("low", 1.0 if on else 0.0)
	var shadow_sz: int = (1024 if on else 2048) if _is_mobile() else (2048 if on else 4096)
	RenderingServer.directional_shadow_atlas_set_size(shadow_sz, true)
	for h: MeshInstance3D in _halos:
		h.visible = not on or h.mesh.size.x > 2.4
	for g: MeshInstance3D in _grass:
		g.visible = not on


## The camera tells how far things are: only what lies well behind the battlefield is softened, and the sky is drawn when needed.
func set_eye(distance: float, up: float) -> void:
	(_far.material_override as ShaderMaterial).set_shader_parameter("reach", distance + 24.0)
	if _is_mobile():
		_sky.visible = false
		_env.background_mode = Environment.BG_SKY if up > 0.02 else Environment.BG_COLOR
	else:
		_sky.visible = up > 0.02
	fit_shadow(distance, up)


## Opens a tall building at the height of its ground floor (true) or closes it again.
func open(part: String, on: bool) -> void:
	_cut_goal[part] = 1.0 if on else 0.0


func is_open(part: String) -> bool:
	return _cut_goal[part] > 0.5


func settle_cuts() -> void:
	for part: String in _cut:
		_cut[part] = _cut_goal[part]
		_apply_cut(part)


func _apply_cut(part: String) -> void:
	var k: float = _cut[part]
	var to: float = float(Look.stage["cut" if part == "gate" else "cut_f"])
	var y: float = FULL if k <= 0.0 else lerpf(OPEN_FROM, to, 1.0 - pow(1.0 - k, 2.0))
	var list: Array = [_gate if part == "gate" else _furn] + _guests[part]
	if part == "gate":
		list.append(_gate_cloth)
	else:
		list += _furn_fx + [_smoke_mat]
	for m: ShaderMaterial in list:
		m.set_shader_parameter("cut_y", y)
	for c: MeshInstance3D in _caps[part]:
		c.visible = k >= 0.999
	if part == "gate":
		_hang_chains()


## Does this part of the fortress stand between a point and the camera?
func covered(p: Vector3, to_eye: Vector3, part: String) -> bool:
	for b: Array in Look.stage["boxes"]:
		if b[0] == part and AABB(Vector3(b[1], b[2], b[3]), Vector3(b[4] - b[1], b[5] - b[2], b[6] - b[3])).intersects_segment(p, p + to_eye * 30.0) != null:
			return true
	return false


func _process(delta: float) -> void:
	for part: String in _cut:
		if _cut[part] != _cut_goal[part]:
			_cut[part] = move_toward(_cut[part], _cut_goal[part], delta * 2.6)
			_apply_cut(part)
	var t: float = float(Time.get_ticks_msec()) * 0.001
	var k: float = float(Look.now["fire_k"]) * (0.93 + 0.05 * sin(t * 7.3) + 0.03 * sin(t * 13.1 + 1.0) + 0.02 * sin(t * 23.0))
	var amount: float = flow_amount()
	Look.set_all("fire_light", (Look.now["fire"] as Vector3) * k)
	var swell: float = 0.90 + 0.06 * sin(t * 2.1) + 0.05 * sin(t * 5.7)
	var beat: float = warn * (0.35 + 0.30 * sin(t * 9.0))
	var base: float = 0.70 + 0.55 * float(Look.now["fire_k"])
	Look.set_all("pour_light", Vector3(1.0, 0.33, 0.07) * base * (amount * swell * 1.5 + maxf(beat, 0.0) * 0.22))
	Look.set_all("heat", clampf(amount + warn * 0.5, 0.0, 1.0))
	_melt.set_shader_parameter("front", flow_front)
	_melt.set_shader_parameter("tail", flow_tail)
	_melt.set_shader_parameter("warn", warn)
	Look.set_all("spill", clampf((flow_front - flow_length + 0.4) * 2.0, 0.0, 1.0) * (1.0 - clampf((flow_tail - flow_length + 1.8) * 1.0, 0.0, 1.0)))
	_steam.visible = flow_front > flow_length - 0.4
	_wheel.rotation.z = -t * (0.8 + 1.6 * amount)
