extends Node3D
## The forest as a picture: marsh, terraces, ancient trees, the hall, the ring of stones, sun and moon, lamps, ice, mist, the root that is a
## bridge. It shows states, it never decides them: play/board.gd and play/gear.gd own the rules, the main scene passes the state on.

const Look := preload("res://scenes/biome_06_sylvarain_hd2d_duet/stage/look.gd")
const Kit := preload("res://scenes/biome_06_sylvarain_hd2d_duet/stage/kit.gd")
const Cuts := preload("res://scenes/biome_06_sylvarain_hd2d_duet/stage/cuts.gd")
const L_WORLD: int = 1
const L_OVERLAY: int = 2
const SHADOW_MAP: int = 2048         ## normal; light mode halves it
const MOTES: int = 500
const FLIES: int = 170               ## 蛍火: at night only

var sun: DirectionalLight3D = DirectionalLight3D.new()
var hour: float = 0.0
var level: float = -0.06             ## the surface of the marsh, metres
var cuts: Cuts = Cuts.new()          ## buildings: windows round hidden figures
var crowns: Cuts = Cuts.new()        ## trees: asked only who stands behind them
var phone: bool = false
const ICE_Y: float = 0.014
var icy: bool = false                 ## the marsh is frozen: people stand on the ice, not on its bed
var gears: Dictionary = {}           ## "ice", "lamp" -> 0 as the map starts .. 1 moved

var _env: Environment = Environment.new()
var _motes: MultiMeshInstance3D
var _spare: Array[MeshInstance3D] = []       ## small litter that light mode leaves out
var _outer: Array[MeshInstance3D] = []       ## shadows of the houses round the board: off on phones and in light mode
var _near: Array[ShaderMaterial] = []        ## everything that may come close to the camera fades there
var _crowns: Array[ShaderMaterial] = []      ## foliage opens round a hidden figure
var _loose: Dictionary = {}          ## name -> the node that turns, vanishes or appears
var _low: bool = false
var _turns: Dictionary = {}          ## gear -> tween
var _sea: ShaderMaterial
var _flies: MultiMeshInstance3D
var _glow: Dictionary = {}            ## gear -> halos that burn only while it is moved
var _ice: ShaderMaterial
var _mist: ShaderMaterial
var _crack: float = 0.0
var _cracking: Tween


func build() -> void:
	level = float(Look.stage["level"])
	Kit.sun_and_sky(self, sun, _env)
	_solids()
	var sheet: MeshInstance3D = Kit.sea_plane(level)
	_sea = sheet.material_override
	add_child(sheet)
	for l: Array in Look.stage["lamps"]:               # position, strength, radius of the glass
		add_child(Kit.halo(Look.vec(l), float(l[3]), float(l[4])))
	_motes = Kit.motes(MOTES)
	add_child(_motes)
	_flies = Kit.fireflies(FLIES, Vector3(11.0, 0.95, 11.5), Vector3(34.0, 2.3, 24.0))
	add_child(_flies)
	_flies.name = "Fireflies"
	for id: String in Look.stage["moves"]:                          # a lamp that can be lit has its glow only then
		var m: Dictionary = Look.stage["moves"][id]
		if m["kind"] == "show":
			var h: MeshInstance3D = Kit.halo(Look.vec(m["pivot"]), 2.6, 0.17)
			h.visible = false
			add_child(h)
			_glow.get_or_add(m["gear"], []).append(h)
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
	home.name = "Town"
	add_child(home)
	var pack: Resource = load(Look.HOME + "res/town.res")
	var plain: StandardMaterial3D = StandardMaterial3D.new()
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	var whole: Dictionary = {}
	for id: String in ["matter", "cloth", "ground", "leaf", "flame", "smoke", "pool", "jet", "beam", "mist", "ice"]:
		whole[id] = Look.make(id)
	(whole["flame"] as ShaderMaterial).render_priority = 9
	(whole["smoke"] as ShaderMaterial).render_priority = 20
	(whole["jet"] as ShaderMaterial).render_priority = 1
	(whole["beam"] as ShaderMaterial).render_priority = 21
	(whole["mist"] as ShaderMaterial).render_priority = 7
	_ice = whole["ice"]
	_mist = whole["mist"]
	var edge: ShaderMaterial = Look.make("matter_cut")             # things at the near rim that may stand before the camera
	_near.append_array([edge, whole["leaf"], whole["cloth"]])
	_crowns.append(whole["leaf"])
	var moves: Dictionary = Look.stage["moves"]
	for id: String in moves:
		var hook: Node3D = Node3D.new()
		hook.name = id.to_pascal_case()
		hook.position = Look.vec(moves[id]["pivot"])
		home.add_child(hook)
		_loose[id] = hook
		if moves[id].has("gear"):
			gears[moves[id]["gear"]] = 0.0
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
		if cuts.names.has(rec["cut"]) and kind in ["matter", "cloth"]:
			var key: String = rec["cut"] + "/" + kind
			if not opened.has(key):
				opened[key] = Look.make("matter_cut" if kind == "matter" else kind)
				cuts.add(rec["cut"], opened[key])
				_near.append(opened[key])
			mat = opened[key]
		elif rec["group"] == "world" and loose == "" and (mesh.get_aabb().end.z > 13.0 or mesh.get_aabb().position.x < 0.0):
			mat = edge
		var over: bool = kind in ["flame", "smoke", "jet", "beam", "mist"]
		var mi: MeshInstance3D = _mesh(mesh, mat, under, rec["cast"] == 1, L_OVERLAY if over else L_WORLD)
		mi.name = String(rec["name"])
		if kind in ["smoke", "beam", "mist"]:
			mi.extra_cull_margin = 14.0 if kind == "beam" else 1.0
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
	if icy and _marshy(t):
		p.y = ICE_Y
	return p


func _marshy(t: Vector2i) -> bool:
	var rows: Array = Look.map["grid_rows"]
	return t.y >= 0 and t.y < rows.size() and t.x >= 0 and t.x < str(rows[t.y]).length() and str(rows[t.y])[t.x] in "fi"


## The plane of a tile pane: height in the middle, slope along x, slope along z.
func seat(t: Vector2i) -> Vector3:
	if _marshy(t):                                                   # high enough for the ice that may lie there
		return Vector3(ICE_Y, 0.0, 0.0)
	return Look.vec(Look.stage["seats"].get("%d,%d" % [t.x, t.y], [0.0, 0.0, 0.0]))


# --- ice, lamp and root -----------------------------------------------------------------------------------------------------------------

## Moves a gear: k 0 = as the map starts (open water, dark lamp) .. 1 = the other way. Everything that carries its name follows that one number.
func set_gear(id: String, k: float, seconds: float = 2.4) -> void:
	if _turns.has(id):
		(_turns[id] as Tween).kill()
		_turns.erase(id)
	if seconds <= 0.0:
		_show_gear(id, k)
		return
	var tw: Tween = create_tween()
	_turns[id] = tw
	tw.tween_method(func(v: float) -> void: _show_gear(id, v), float(gears[id]), k, seconds * absf(k - float(gears[id]))).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func moving(id: String) -> bool:
	return _turns.has(id) and (_turns[id] as Tween).is_running()


func _show_gear(id: String, k: float) -> void:
	gears[id] = k
	var moves: Dictionary = Look.stage["moves"]
	for key: String in moves:
		if moves[key].get("gear", "") == id:
			Kit.pose(_loose[key], moves[key], k)
	for h: MeshInstance3D in _glow.get(id, []):
		h.visible = k > 0.5
	if id == "ice":
		_ice.set_shader_parameter("grow", k)
		(_loose["ice"] as Node3D).visible = k > 0.001
	elif id == "lamp":
		_mist.set_shader_parameter("thick", 1.0 - smoothstep(0.1, 0.9, k))
		(_loose["mist"] as Node3D).visible = k < 0.999


## Cracks run through the ice before it melts: 0 firm .. 1 about to break.
func set_crack(k: float, seconds: float = 0.8) -> void:
	if _cracking != null:
		_cracking.kill()
	if seconds <= 0.0:
		_split(k)
		return
	_cracking = create_tween()
	_cracking.tween_method(_split, _crack, k, seconds)


func _split(k: float) -> void:
	_crack = k
	_ice.set_shader_parameter("crack", k)


# --- states --------------------------------------------------------------------------------------------------------------------

## Everything that depends on where the camera stands: sharp shadows, the air, the motes round it, what fades close by.
func follow(at: Vector3, reach: float, raise: float) -> void:
	sun.directional_shadow_max_distance = clampf(reach * 1.25 + 15.0, 24.0, 62.0)
	Look.set_all("haze_from", lerpf(reach + 1.5, 24.0, raise))
	Kit.motes_round(_motes, at, reach)
	for n: ShaderMaterial in _near:
		n.set_shader_parameter("close_by", lerpf(maxf(1.4, reach * 0.36), 3.4, raise))


func set_hour(h: float) -> void:
	hour = h
	Look.set_hour(h)
	Kit.turn(sun)
	(_motes.material_override as ShaderMaterial).set_shader_parameter("amount", Look.now["mote_amount"])
	_flies.visible = float(Look.now["fly_k"]) > 0.02


## Light mode: a shadow map of 1024, no small litter, no shadows of the trees far round the board, fewer motes. The marsh keeps its reflections:
## they are baked and cost one look-up.
func set_low(on: bool) -> void:
	_low = on
	for m: MeshInstance3D in _spare:
		m.visible = not on
	for m: MeshInstance3D in _outer:
		m.visible = not on and not phone
	_motes.multimesh.visible_instance_count = MOTES / 3 if on else (MOTES * 2 / 3 if phone else MOTES)
	_flies.multimesh.visible_instance_count = FLIES / 2 if on else FLIES
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_MAP / 2 if on else SHADOW_MAP, true)


func set_peek(spots: PackedVector4Array) -> void:
	spots.resize(6)
	for m: ShaderMaterial in _crowns:
		m.set_shader_parameter("peek", spots)


func _process(_delta: float) -> void:
	var t: float = float(Time.get_ticks_msec()) * 0.001
	Look.set_all("lamp_light", (Look.now["lamp"] as Vector3) * float(Look.now["lamp_power"]) * (0.985 + 0.015 * sin(t * 1.3)))          # crystals: no flicker
	var swell: float = 1.0 - 0.7 * float(Look.now["calm"])
	for id: String in Look.stage["moves"]:                             # boats ride on the water
		var m: Dictionary = Look.stage["moves"][id]
		if m["kind"] == "float":
			var boat: Node3D = _loose[id]
			var x: float = boat.position.x * 1.7
			boat.position.y = float(m["pivot"][1]) + swell * (0.020 * sin(t * 0.9 + x) + 0.010 * sin(t * 1.7 + x * 2.3))
			boat.rotation = Vector3(0.022 * sin(t * 0.8 + x), 0.0, 0.018 * sin(t * 0.63 + x * 1.9)) * swell
