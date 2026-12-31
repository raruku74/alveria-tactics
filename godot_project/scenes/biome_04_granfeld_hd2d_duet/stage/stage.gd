extends Node3D
## The mountain as a picture: gorge and torrent, the stone bridge, the fort, conifers, the sea of clouds and the summits in it, the rocks behind their gate,
## the lift. It shows states, it never decides them: play/board.gd and play/gear.gd own the rules, the main scene passes the state on.

const Look := preload("res://scenes/biome_04_granfeld_hd2d_duet/stage/look.gd")
const Kit := preload("res://scenes/biome_04_granfeld_hd2d_duet/stage/kit.gd")
const Cuts := preload("res://scenes/biome_04_granfeld_hd2d_duet/stage/cuts.gd")
const L_WORLD: int = 1
const L_OVERLAY: int = 2
const SHADOW_MAP: int = 2048         ## normal; light mode halves it
const MOTES: int = 360
signal floor_moved                   ## the floor of the lift has another height now: whoever stands on it goes along in the same frame

const LIFT: String = "lift"          ## the gear whose floor carries people
const RIDES: String = "U"            ## the tiles of that floor in the map JSON

var sun: DirectionalLight3D = DirectionalLight3D.new()
var hour: float = 0.0
var cuts: Cuts = Cuts.new()          ## buildings: windows round hidden figures
var crowns: Cuts = Cuts.new()        ## trees: asked only who stands behind them
var phone: bool = false
var gears: Dictionary = {}           ## "rocks", "lift" -> 0 as the map starts .. 1 moved

var _env: Environment = Environment.new()
var _motes: MultiMeshInstance3D
var _spare: Array[MeshInstance3D] = []       ## small litter that light mode leaves out
var _outer: Array[MeshInstance3D] = []       ## shadows far round the board: off on phones and in light mode
var _near: Array[ShaderMaterial] = []        ## everything that may come close to the camera fades there
var _sprays: ShaderMaterial                  ## cards of needles, grass, herbs: they open round a hidden figure
var _skin: ShaderMaterial                    ## closed crowns, as they are drawn nearly always
var _skin_cut: ShaderMaterial                ## and the few that must open now
var _tops: Array[MeshInstance3D] = []        ## the chunks of crowns that switch between the two
var _spots: PackedVector4Array = PackedVector4Array()
var _loose: Dictionary = {}          ## name -> the node that turns, rolls, rises, vanishes or appears
var _low: bool = false
var _turns: Dictionary = {}          ## gear -> tween
var _climb: float = 0.0              ## metres the floor of the lift travels


func build() -> void:
	Kit.sun_and_sky(self, sun, _env)
	_solids()
	add_child(Kit.sea_plane(float(Look.stage["level"]), Look.stage["sheet"]))
	add_child(Kit.clouds(float(Look.stage["cloud_top"]), Vector3(12.0, 0.0, 9.0)))
	for l: Array in Look.stage["lamps"]:               # position, strength, radius of the glass
		add_child(Kit.halo(Look.vec(l), float(l[3]), float(l[4])))
	_motes = Kit.motes(MOTES)
	add_child(_motes)
	for id: String in gears:
		_show_gear(id, 0.0)
	set_hour(0.5)


func _mesh(mesh: Mesh, mat: Material, parent: Node3D, shadow: bool, layer: int = L_WORLD) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = layer
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _solids() -> void:
	var home: Node3D = Node3D.new()
	home.name = "Mountain"
	add_child(home)
	var pack: Resource = load(Look.HOME + "res/town.res")
	var plain: StandardMaterial3D = StandardMaterial3D.new()
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	var whole: Dictionary = {}
	for id: String in ["matter", "cloth", "ground", "leaf", "crown", "smoke", "pool", "jet"]:
		whole[id] = Look.make(id)
	(whole["smoke"] as ShaderMaterial).render_priority = 20
	(whole["jet"] as ShaderMaterial).render_priority = 1
	_sprays = whole["leaf"]
	_skin = whole["crown"]
	_skin_cut = Look.make("crown_cut")
	var edge: ShaderMaterial = Look.make("matter_cut")             # things at the near rim that may stand before the camera
	_near.append_array([edge, _sprays, _skin_cut, whole["cloth"]])
	var moves: Dictionary = Look.stage["moves"]
	for id: String in moves:
		var hook: Node3D = Node3D.new()
		hook.name = id.to_pascal_case()
		hook.position = Look.vec(moves[id]["pivot"])
		home.add_child(hook)
		_loose[id] = hook
		if moves[id].has("gear"):
			gears[moves[id]["gear"]] = 0.0
			if moves[id]["gear"] == LIFT and moves[id]["kind"] == "rise":
				_climb = maxf(_climb, float(moves[id]["by"][1]))
	var bodies: Dictionary = pack.get_meta("bodies")
	for id: String in bodies:
		if id == "leaf":
			crowns.admit("leaf", bodies[id])
		else:
			cuts.admit(id, bodies[id])
	var opened: Dictionary = {}                                    # a thing that can hide nobody needs no window
	for rec: Dictionary in pack.get_meta("meshes"):
		var mesh: Mesh = rec["mesh"]
		var kind: String = rec["material"]
		var loose: String = rec["loose"]
		var under: Node3D = home if loose == "" else _loose[loose]
		if kind == "shade":                                          # plain bodies that only throw shadows
			var s: MeshInstance3D = _mesh(mesh, plain, under, true)
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			s.name = String(rec["name"])
			if rec["group"] == "shadefar":
				_outer.append(s)
			continue
		var mat: ShaderMaterial = whole.get(kind)
		if kind == "dust":                                           # every cloud of dust has its own thickness
			mat = Look.make("dust")
			mat.render_priority = 22
			(under as Node3D).set_meta("dust", mat)
		elif cuts.names.has(rec["cut"]) and kind in ["matter", "cloth"]:
			var key: String = rec["cut"] + "/" + kind
			if not opened.has(key):
				opened[key] = Look.make("matter_cut" if kind == "matter" else kind)
				cuts.add(rec["cut"], opened[key])
				_near.append(opened[key])
			mat = opened[key]
		elif rec["group"] == "world" and loose == "" and (mesh.get_aabb().end.z > 13.0 or mesh.get_aabb().position.x < 0.0):
			mat = edge
		var over: bool = kind in ["smoke", "jet", "dust"]
		var can_cut: bool = kind == "matter" and mat != whole["matter"]
		var mi: MeshInstance3D = _mesh(mesh, mat, under, rec["cast"] == 1, L_OVERLAY if over else L_WORLD)
		mi.name = String(rec["name"])
		if can_cut:
			cuts.skin(mi, rec["cut"] if cuts.names.has(rec["cut"]) else "", mat, whole["matter"], mesh.get_aabb())
		if over:
			mi.extra_cull_margin = 1.0
		if rec["group"] == "crown":
			_tops.append(mi)
		if rec["spare"] == 1:
			_spare.append(mi)



## Models dropped below the node "Guests" get materials that follow light and air of the stage.
func take_guests(holder: Node3D) -> void:
	holder.reparent(self, false)
	for g: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		if g.mesh == null:
			continue
		for i: int in range(g.mesh.get_surface_count()):
			var from: Material = g.get_active_material(i)
			if from is ShaderMaterial:
				continue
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
			_near.append(m)
			g.set_surface_override_material(i, m)


# --- where feet go ---------------------------------------------------------------------------------------------------------------

func stand(t: Vector2i) -> Vector3:
	var p: Vector3 = Look.vec(Look.stage["stands"].get("%d,%d" % [t.x, t.y], [float(t.x) + 0.5, 0.0, float(t.y) + 0.5]))
	if rides(t):
		p.y += floor_now()
	return p


## True on the floor of the lift.
func rides(t: Vector2i) -> bool:
	var rows: Array = Look.map["grid_rows"]
	return t.y >= 0 and t.y < rows.size() and t.x >= 0 and t.x < str(rows[t.y]).length() and str(rows[t.y])[t.x] == RIDES


## How far the floor of the lift has risen by now, metres.
func floor_now() -> float:
	return _climb * float(gears.get(LIFT, 0.0))


## The plane of a tile pane: height in the middle, slope along x, slope along z.
func seat(t: Vector2i) -> Vector3:
	return Look.vec(Look.stage["seats"].get("%d,%d" % [t.x, t.y], [0.0, 0.0, 0.0])) + Vector3(floor_now() if rides(t) else 0.0, 0.0, 0.0)


# --- rocks and lift -----------------------------------------------------------------------------------------------------------------

## Moves a gear: k 0 = as the map starts (rocks held, lift down) .. 1 = the other way. Everything that carries its name follows that one number.
func set_gear(id: String, k: float, seconds: float = 2.4) -> void:
	if _turns.has(id):
		(_turns[id] as Tween).kill()
		_turns.erase(id)
	if seconds <= 0.0:
		_show_gear(id, k)
		return
	var tw: Tween = create_tween()
	_turns[id] = tw
	tw.tween_method(func(v: float) -> void: _show_gear(id, v), float(gears[id]), k, seconds * absf(k - float(gears[id]))).set_trans(Tween.TRANS_SINE if id == LIFT else Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)


func moving(id: String) -> bool:
	return _turns.has(id) and (_turns[id] as Tween).is_running()


func _show_gear(id: String, k: float) -> void:
	gears[id] = k
	var moves: Dictionary = Look.stage["moves"]
	for key: String in moves:
		if moves[key].get("gear", "") == id:
			Kit.pose(_loose[key], moves[key], k)
	if id == LIFT:
		floor_moved.emit()


# --- states --------------------------------------------------------------------------------------------------------------------

## Everything that depends on where the camera stands: sharp shadows, the air, the motes round it, what fades close by.
func follow(at: Vector3, reach: float, raise: float) -> void:
	sun.directional_shadow_max_distance = clampf(reach * 1.25 + 15.0, 24.0, 62.0)
	Look.set_all("haze_from", lerpf(reach + 6.0, 24.0, raise))
	Kit.motes_round(_motes, at, reach)
	cuts.close = lerpf(maxf(1.4, reach * 0.36), 3.4, raise) * 1.25
	for n: ShaderMaterial in _near:
		n.set_shader_parameter("close_by", lerpf(maxf(1.4, reach * 0.36), 3.4, raise))
	_swap()


func set_hour(h: float) -> void:
	hour = h
	Look.set_hour(h)
	Kit.turn(sun)
	(_motes.material_override as ShaderMaterial).set_shader_parameter("amount", Look.now["mote_amount"])


## Light mode: a shadow map of 1024, no small litter, no shadows of the trees far round the board, fewer motes.
func set_low(on: bool) -> void:
	_low = on
	for m: MeshInstance3D in _spare:
		m.visible = not on
	for m: MeshInstance3D in _outer:
		m.visible = not on and not phone
	_motes.multimesh.visible_instance_count = MOTES / 3 if on else (MOTES * 2 / 3 if phone else MOTES)
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_MAP / 2 if on else SHADOW_MAP, true)


## Up to six places round which the crowns open: xyz = chest of the figure, w = radius.
func set_peek(spots: PackedVector4Array) -> void:
	if spots == _spots:
		return
	_spots = spots.duplicate()
	var n: int = mini(spots.size(), 6)
	spots.resize(6)
	for m: ShaderMaterial in [_sprays, _skin_cut]:
		m.set_shader_parameter("peek", spots)
		m.set_shader_parameter("peek_n", n)
	_swap()


## A crown that opens has to ask at every pixel, and the depth test can no longer throw hidden pixels away early. So only the chunks between a hidden
## figure and the camera, and those right before the camera, wear the skin that can open; all others keep the closed one.
func _swap() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var eye: Vector3 = cam.global_position
	var close: float = float(_skin_cut.get_shader_parameter("close_by")) * 1.25
	for m: MeshInstance3D in _tops:
		var box: AABB = m.mesh.get_aabb()
		var need: bool = box.grow(close).has_point(eye)
		for s: Vector4 in _spots:
			var chest: Vector3 = Vector3(s.x, s.y, s.z)
			need = need or box.grow(s.w * 1.3).intersects_segment(chest, eye) != null
		m.material_override = _skin_cut if need else _skin


func _process(_delta: float) -> void:
	var t: float = float(Time.get_ticks_msec()) * 0.001
	Look.set_all("lamp_light", (Look.now["lamp"] as Vector3) * float(Look.now["lamp_power"]) * (0.97 + 0.018 * sin(t * 6.1) + 0.012 * sin(t * 13.7)))          # oil lamps behind glass
