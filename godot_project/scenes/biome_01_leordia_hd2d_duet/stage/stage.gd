extends Node3D
## The town as a picture: land, river, buildings, trees, wheat, sun, lamps, fire, the room behind the locked door. It shows states, it never
## decides them: play/board.gd and play/events.gd own the rules, the main scene passes the state on.

const Look := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/look.gd")
const Mirror := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/mirror.gd")
const Kit := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/kit.gd")
const Cuts := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/cuts.gd")
const Wheat := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/wheat.gd")
const L_WORLD: int = 1
const L_OVERLAY: int = 2
const SHADOW_MAP: int = 2048         ## normal; light mode halves it
const MOTES: int = 500
const SHELL_TOP: float = 5.2         ## metres: higher than the roof of any locked room

var sun: DirectionalLight3D = DirectionalLight3D.new()
var hour: float = 0.0
var level: float = -0.35             ## the surface of the river, metres; it moves
var mirror: Mirror
var cuts: Cuts = Cuts.new()          ## buildings: windows round hidden figures
var crowns: Cuts = Cuts.new()        ## trees: asked only who stands behind them
var wheat: Wheat = Wheat.new()
var phone: bool = false
var water: Dictionary = {"level_m": -0.35, "flow": 1.0, "murk": 0.0}      ## what the river shows now
var pieces: Dictionary = {}          ## id of an event -> its chest or door (a node of the kit)

var _env: Environment = Environment.new()
var _motes: MultiMeshInstance3D
var _spare: Array[MeshInstance3D] = []       ## small litter that light mode leaves out
var _outer: Array[MeshInstance3D] = []       ## shadows of the houses round the board: off on phones and in light mode
var _near: Array[ShaderMaterial] = []        ## everything that may come close to the camera fades there
var _crowns: Array[ShaderMaterial] = []      ## foliage opens round a hidden figure
var _loose: Dictionary = {}          ## name -> the node that turns, vanishes or appears
var _shells: Dictionary = {}         ## name of a room -> {"mats", "shade", "room", "stub", "open"}
var _low: bool = false
var _run: float = 0.0
var _flood: Tween
var _doors: Dictionary = {}          ## name -> tween


func build(m: Mirror) -> void:
	mirror = m
	level = float(Look.stage["level"])
	Kit.sun_and_sky(self, sun, _env)
	_solids()
	add_child(Kit.river_plane(level, mirror))
	add_child(wheat)
	wheat.setup((load(Look.HOME + "res/wheat.res") as Resource).get_meta("spots"), Look.map.get("wheat_rule", {}))
	_near.append(wheat.stalks.material_override)
	_lamps()
	_motes = Kit.motes(MOTES)
	add_child(_motes)
	_show_water(water)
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
	var below: Dictionary = {}
	for id: String in ["matter", "cloth", "ground", "leaf", "flame", "smoke"]:
		whole[id] = Look.make(id)
		if id in ["matter", "cloth", "leaf"]:
			below[id] = Look.make(id + "_below")
	(whole["flame"] as ShaderMaterial).render_priority = 9
	(whole["smoke"] as ShaderMaterial).render_priority = 20
	below["flame"] = whole["flame"]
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
		if moves[id]["kind"] == "lid":
			_shells[id.trim_suffix("_shell")] = {"mats": [], "shade": [], "room": null, "stub": float(moves[id]["stub"]), "open": 0.0}
	for id: String in moves:
		if moves[id]["kind"] == "room":
			_shells[id.trim_suffix("_room")]["room"] = _loose[id]
			(_loose[id] as Node3D).visible = false                  # nobody sees what lies behind a locked door
	var bodies: Dictionary = pack.get_meta("bodies")
	for id: String in bodies:
		if id == "leaf":
			crowns.admit("leaf", bodies[id])
		else:
			cuts.admit(id, bodies[id])
	var opened: Dictionary = {}
	for rec: Dictionary in pack.get_meta("meshes"):
		var mesh: Mesh = rec["mesh"]
		var kind: String = rec["material"]
		var loose: String = rec["loose"]
		var under: Node3D = home if loose == "" else _loose[loose]
		var shell: Dictionary = _shells.get(loose.trim_suffix("_shell"), {}) if loose.ends_with("_shell") else {}
		if kind == "shade" and rec["group"] == "shadefar" and loose != "":
			continue                                                 # sails of a far mill throw no shadow on the board
		if kind == "shade":                                          # plain bodies that only throw shadows
			var s: MeshInstance3D = _mesh(mesh, plain, under, true)
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			s.name = String(rec["name"])
			if rec["group"] == "shadefar":
				_outer.append(s)
			if not shell.is_empty():
				shell["shade"].append(s)
			continue
		var mat: ShaderMaterial = whole.get(kind)
		if not shell.is_empty():
			mat = Look.make("matter_lid", {"lid": SHELL_TOP}) if kind == "matter" else mat
			shell["mats"].append(mat)
			_near.append(mat)
		elif rec["cut"] != "" and kind in ["matter", "cloth"]:
			var key: String = rec["cut"] + "/" + kind
			if not opened.has(key):
				opened[key] = Look.make("matter_cut" if kind == "matter" else kind)
				cuts.add(rec["cut"], opened[key])
				_near.append(opened[key])
			mat = opened[key]
		elif rec["group"] == "world" and loose == "" and (mesh.get_aabb().end.z > 12.0 or mesh.get_aabb().position.x < 2.0):
			mat = edge
		var over: bool = kind in ["flame", "smoke"]
		var mi: MeshInstance3D = _mesh(mesh, mat, under, rec["cast"] == 1, L_OVERLAY if over else L_WORLD)
		mi.name = String(rec["name"])
		if kind == "smoke":
			mi.extra_cull_margin = 1.0
		if rec["spare"] == 1:
			_spare.append(mi)
		if below.has(kind) and (rec["mirror"] == 1 or kind == "flame"):
			var twin: MeshInstance3D = mirror.copy(mesh, below[kind], Transform3D(Basis.IDENTITY, under.position))
			if loose != "" and moves[loose]["kind"] in ["spin", "float"]:
				under.set_meta("twins", under.get_meta("twins", []) + [twin])


## Models dropped below the node "Guests" get materials that follow light, cut and mirror of the stage.
func take_guests(holder: Node3D) -> void:
	holder.reparent(self, false)
	for g: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		if g.mesh == null:
			continue
		var twin: MeshInstance3D = mirror.copy(g.mesh, null, g.global_transform)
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
			twin.set_surface_override_material(i, Look.make("guest_below", p))


# --- where feet go ---------------------------------------------------------------------------------------------------------------

func stand(t: Vector2i) -> Vector3:
	return Look.vec(Look.stage["stands"].get("%d,%d" % [t.x, t.y], [float(t.x) + 0.5, 0.0, float(t.y) + 0.5]))


## The plane of a tile pane: height in the middle, slope along x, slope along z.
func seat(t: Vector2i) -> Vector3:
	return Look.vec(Look.stage["seats"].get("%d,%d" % [t.x, t.y], [0.0, 0.0, 0.0]))


# --- lamps -----------------------------------------------------------------------------------------------------------------------------

func _lamps() -> void:
	for l: Array in Look.stage["lamps"]:               # position, strength, radius of the glass, name of the room it hangs in
		var room: String = str(l[5]) if l.size() > 5 else ""
		var mi: MeshInstance3D = Kit.halo(Look.vec(l), float(l[3]), float(l[4]))
		if room != "":
			(_shells[room]["room"] as Node3D).add_child(mi)
			mi.position -= (_shells[room]["room"] as Node3D).position
			continue
		add_child(mi)
		if mi.position.z > -9.0 and mi.position.y < 9.0:
			mirror.copy(mi.mesh, mi.material_override, Transform3D(Basis.IDENTITY, mi.position))


# --- chests, doors, rooms ------------------------------------------------------------------------------------------------------------

## Puts the chests and doors of the map on their tiles. Every one is a piece of the kit, so a map JSON is all it takes to move them.
func furnish(objects: Array) -> void:
	for o: Dictionary in objects:
		var t: Vector2i = Vector2i(int(o["tile"][0]), int(o["tile"][1]))
		var piece: Node3D = null
		if o["type"] == "chest":
			piece = Kit.part("chest_locked" if o.has("needs") else "chest", stand(t), -20.0 + float(o.get("yaw", 0.0)))
			piece.add_child(Kit.contact(Vector2(0.98, 0.76)))
		elif o["type"] == "door":
			piece = Kit.part("locked_door", Vector3(float(t.x) + 0.5, seat(t).x, float(t.y) + 0.5), float(o.get("yaw", 0.0)))
		if piece == null:
			continue
		piece.name = str(o["id"]).to_pascal_case()
		add_child(piece)
		Kit.warm(piece, _burning_near(piece.position))
		if o.has("room"):
			piece.visible = false
		pieces[o["id"]] = piece


func _burning_near(at: Vector3) -> Array:
	var out: Array = []
	for l: Array in Look.stage["lamps"]:
		if Look.vec(l).distance_to(at) < 6.0:
			out.append([Look.vec(l), float(l[3])])
	return out


## Lid of a chest, leaf of a door: 0 shut .. 1 open.
func swing(id: String, open: bool, seconds: float = 0.7) -> void:
	if not pieces.has(id):
		return
	var piece: Node3D = pieces[id]
	if _doors.has(id):
		(_doors[id] as Tween).kill()
	if seconds <= 0.0:
		Kit.swing(piece, 1.0 if open else 0.0)
		return
	var tw: Tween = create_tween()
	_doors[id] = tw
	tw.tween_method(func(k: float) -> void: Kit.swing(piece, k), Kit.swung(piece), 1.0 if open else 0.0, seconds).set_trans(Tween.TRANS_BACK if open else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## The shell of a locked room sinks away and shows what is inside, or closes over it again.
func open_room(id: String, open: bool, seconds: float = 0.9) -> void:
	var s: Dictionary = _shells.get(id, {})
	if s.is_empty():
		return
	var key: String = "room/" + id
	if _doors.has(key):
		(_doors[key] as Tween).kill()
	if open:
		(s["room"] as Node3D).visible = true
	if seconds <= 0.0:
		_shell(s, 1.0 if open else 0.0)
		return
	var tw: Tween = create_tween()
	_doors[key] = tw
	tw.tween_method(func(k: float) -> void: _shell(s, k), float(s["open"]), 1.0 if open else 0.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _shell(s: Dictionary, k: float) -> void:
	s["open"] = k
	for m: ShaderMaterial in s["mats"]:
		m.set_shader_parameter("lid", 100.0 if k <= 0.0 else lerpf(SHELL_TOP, float(s["stub"]), k))
	for b: MeshInstance3D in s["shade"]:
		b.visible = k < 0.5
	(s["room"] as Node3D).visible = k > 0.0


func room_open(id: String) -> float:
	return float(_shells[id]["open"]) if _shells.has(id) else 1.0


# --- the river -------------------------------------------------------------------------------------------------------------------------

## to: {"level_m", "flow"} from the map JSON. The colour of the flood follows the height.
func set_water(to: Dictionary, seconds: float = 3.0) -> void:
	var want: Dictionary = {"level_m": float(to["level_m"]), "flow": float(to["flow"]), "murk": clampf((float(to["flow"]) - 1.0) / 0.9, 0.0, 1.0)}
	if _flood != null:
		_flood.kill()
	if seconds <= 0.0:
		_show_water(want)
		return
	var from: Dictionary = water.duplicate()
	_flood = create_tween()
	_flood.tween_method(func(k: float) -> void:
		var w: Dictionary = {}
		for key: String in want:
			w[key] = lerpf(from[key], want[key], k)
		_show_water(w), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _show_water(w: Dictionary) -> void:
	water = w
	level = float(w["level_m"])
	Look.set_all("level", level)
	Look.set_all("murk", float(w["murk"]))
	Look.set_all("current", float(w["flow"]))
	Look.set_all("wheel", Vector4(14.53, 4.5, 0.45, _wheel_speed()))
	var moves: Dictionary = Look.stage["moves"]
	for id: String in moves:                                         # boats ride on the river
		var m: Dictionary = moves[id]
		if m["kind"] == "float":
			var boat: Node3D = _loose[id]
			boat.position.y = float(m["pivot"][1]) + maxf(level - float(m["base"]), float(m["least"]))
			for twin: MeshInstance3D in boat.get_meta("twins", []):
				twin.transform = boat.transform


## A wheel only turns when the river reaches its boards.
func _wheel_speed() -> float:
	return clampf((level + 0.60) / 0.22, 0.0, 1.0) * sqrt(float(water["flow"]))


# --- states --------------------------------------------------------------------------------------------------------------------

## Everything that depends on where the camera stands: sharp shadows, the air, the motes round it, what fades close by.
func follow(at: Vector3, reach: float, raise: float) -> void:
	sun.directional_shadow_max_distance = clampf(reach * 1.25 + 15.0, 24.0, 62.0)
	Look.set_all("haze_from", lerpf(reach + 12.0, 26.0, raise))
	Kit.motes_round(_motes, at, reach)
	for n: ShaderMaterial in _near:
		n.set_shader_parameter("close_by", lerpf(maxf(1.4, reach * 0.36), 3.4, raise))


func set_hour(h: float) -> void:
	hour = h
	Look.set_hour(h)
	Kit.turn(sun)
	(_motes.material_override as ShaderMaterial).set_shader_parameter("amount", Look.now["mote_amount"])


## Light mode: a shadow map of 1024, no small litter, no mirror picture (the river keeps sky, current and foam), fewer motes.
func set_low(on: bool) -> void:
	_low = on
	for m: MeshInstance3D in _spare:
		m.visible = not on
	for m: MeshInstance3D in _outer:
		m.visible = not on and not phone
	_motes.multimesh.visible_instance_count = MOTES / 3 if on else (MOTES * 2 / 3 if phone else MOTES)
	mirror.set_on(not on)
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_MAP / 2 if on else SHADOW_MAP, true)


func set_peek(spots: PackedVector4Array) -> void:
	spots.resize(6)
	for m: ShaderMaterial in _crowns:
		m.set_shader_parameter("peek", spots)


func _process(delta: float) -> void:
	var t: float = float(Time.get_ticks_msec()) * 0.001
	Look.set_all("lamp_light", (Look.now["lamp"] as Vector3) * float(Look.now["lamp_power"]) * (0.97 + 0.03 * sin(t * 2.3) + 0.015 * sin(t * 7.1)))
	_run = fposmod(_run + delta * float(water["flow"]), 6250.0)
	Look.set_all("run", _run)
	var moves: Dictionary = Look.stage["moves"]
	for id: String in moves:
		var m: Dictionary = moves[id]
		if m["kind"] != "spin":
			continue
		var node: Node3D = _loose[id]
		var speed: float = float(m["speed"]) * (_wheel_speed() if m.get("water", false) else 0.85 + 0.25 * sin(t * 0.21 + node.position.x))
		node.rotate(Look.vec(m["axis"]), speed * delta)
		for w: MeshInstance3D in node.get_meta("twins", []):
			w.transform = node.transform
