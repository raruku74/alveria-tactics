extends Node
## 部品箱の見本「風車の丘の渡し場」: a second, different map, a hamlet at a river crossing, made only with stage/kit.gd. Read this file to see
## how the pieces, the land, the river and the wheat are used; nothing of the town's map is needed for it.
## Keys: 1 2 3 morning, noon, evening / R river / F wheat fire / O strongroom and chest / H cut / L light mode / wheel and drag to look round.

const Look := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/look.gd")
const Kit := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/kit.gd")
const Cuts := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/cuts.gd")
const Eye := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/eye.gd")
const Mirror := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/mirror.gd")
const Picture := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/picture.gd")
const Wheat := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/wheat.gd")
const Unit := preload("res://scenes/biome_01_leordia_hd2d_duet/play/unit.gd")

const LEVELS: Array[float] = [-0.35, 0.16, -0.72]      ## mean water, flood, low water: metres
const FLOWS: Array[float] = [1.0, 1.9, 0.45]
const BANK: float = 1.0                                ## the banks lie so high, as the ends of the bridge pieces want it
const HILL: Vector2 = Vector2(24.5, -4.5)              ## the windmill stands there
const FIELD: Rect2 = Rect2(-3, 12.2, 9, 8)
## piece, x, z, degrees. Each of them is put on the land where it stands: height(x, z) gives the level.
const PIECES: Array[Array] = [
	["barn", 1.0, 3.4, 0], ["house_gable", 6.0, 1.2, 0], ["house_timber", 22.4, 3.6, 0], ["house_tall", 5.2, -5.0, 0], ["windmill", 24.5, -4.5, 0], ["watermill", 16.9, 3.0, 0],
	["cobble_road_4x4", 4.0, 9.0, 0], ["cobble_road_4x4", 0.0, 9.0, 0], ["cobble_road_4x4", -4.0, 9.0, 0], ["cobble_road_4x4", 22.0, 9.0, 0], ["cobble_road_4x4", 26.0, 9.0, 0],
	["stone_gate", -5.4, 9.0, 90], ["well", 8.4, 5.4, 0], ["hay_wagon", 3.9, 6.4, 8], ["haystack", -2.8, 5.6, 0], ["haystack", -4.6, 3.8, 0], ["bench", 19.4, 6.4, 0], ["visit_sign", 22.9, 5.32, 0],
	["street_lamp", 7.0, 7.4, 0], ["street_lamp", 19.6, 11.0, 180], ["street_lamp_double", 0.4, 6.9, 0], ["fire_basket", 5.6, 11.0, 0], ["banner_pole", 6.1, 7.2, 0], ["banner_pole", 20.4, 7.2, 0],
	["wattle_fence", -1.4, 11.7, 0], ["wattle_fence", 1.7, 11.7, 0], ["field_gate", 4.2, 11.7, 0], ["rail_fence", 25.4, 6.4, 0], ["rail_fence", 21.6, 11.6, 0], ["low_wall", 9.6, 0.4, 0],
	["linden", 9.2, -2.6, 0], ["linden_great", -3.4, -1.6, 0], ["linden", 27.6, 2.2, 90], ["linden_young", 17.9, 13.2, 0], ["linden_young", 7.4, 15.0, 60], ["poplar", -6.4, 6.0, 0], ["poplar", -8.8, 6.4, 0], ["poplar", -11.2, 6.9, 0], ["poplar", 0.6, -7.0, 0],
	["hedge", 20.2, 1.2, 80], ["flower_shrub", 8.2, 11.4, 0], ["flower_shrub", 25.4, 5.2, 40], ["flower_shrub", 3.2, 5.4, 90], ["meadow_tuft", 7.6, 13.0, 0], ["meadow_tuft", 19.0, 13.0, 30], ["meadow_tuft", 23.8, 13.4, 80], ["meadow_tuft", 9.0, 3.2, 20],
	["linden_great", 36.0, -9.0, 0], ["linden", 39.5, -7.6, 140], ["linden", 33.2, 6.4, 200], ["poplar", 41.0, 2.0, 0], ["poplar", 43.4, 1.2, 0], ["poplar", 45.8, 0.4, 0], ["haystack", 33.0, -3.6, 30], ["haystack", 35.4, -2.2, 0],   # the slope behind
	["hedge", 30.4, -3.0, 70], ["hedge", 31.2, -5.0, 66], ["hedge", 32.1, -7.0, 66], ["hedge", 32.0, 9.4, 90], ["hedge", 32.0, 7.2, 90], ["hedge", 32.1, 11.6, 88],
	["reeds", 9.9, 12.8, 20], ["reeds", 15.9, 14.6, -40], ["river_rocks", 10.4, 14.6, 0], ["river_rocks", 15.9, 11.9, 120], ["stubble_2x2", 25.0, 13.4, 0], ["stubble_2x2", 27.0, 13.4, 0], ["stubble_2x2", 25.0, 15.4, 0], ["stubble_2x2", 27.0, 15.4, 0],
]
## Masonry and boats that do not follow the land: piece, x, height, z, degrees. Three pieces make the bridge: a ramp, a span, a ramp.
const BUILT: Array[Array] = [
	["bridge_ramp_west", 9.0, 0.0, 9.0, 0], ["bridge_span", 13.0, 0.0, 9.0, 0], ["bridge_ramp_east", 17.0, 0.0, 9.0, 0],
	["quay_wall", 15.38, 1.0, 3.0, -90], ["quay_wall", 15.38, 1.0, 6.4, -90], ["jetty", 10.2, 0.0, 12.9, -72], ["rowboat", 11.6, -0.38, 14.2, 70], ["stepping_stones", 13.4, -0.30, 17.2, 8],
]
const STORE: Vector3 = Vector3(21.4, 1.0, 15.6)       ## 石蔵, with its door and a chest behind it

var low: bool = false
var hour: float = 0.5
var picture: Picture
var mirror: Mirror = Mirror.new()
var eye: Eye = Eye.new()
var cuts: Cuts = Cuts.new()              ## buildings that open a window
var crowns: Cuts = Cuts.new()            ## trees: only asked
var sun: DirectionalLight3D = DirectionalLight3D.new()
var motes: MultiMeshInstance3D
var field: Wheat
var units: Array[Unit] = []
var river_state: int = 0
var opened: bool = false
var _turning: Array[Node3D] = []         ## wheels and sails
var _store: Array[Node3D] = []           ## strongroom, door, chest
var _boat: Node3D                        ## rides on the river
var _drag: bool = false
var _run: float = 0.0
var _level: float = LEVELS[0]
var _flow: float = FLOWS[0]
var _lamps: Array = []                   ## every flame of the map: [place, strength]


func _ready() -> void:
	Kit.open_elsewhere()                                             # 1. the textures
	mirror.setup()
	picture = Picture.new()                                          # 2. the picture: 3D lines, glow, colours, phone rules
	picture.phone = Picture.on_phone()
	add_child(picture)
	picture.setup(mirror)
	Kit.sun_and_sky(picture.world, sun, Environment.new())           # 3. sky and sun
	for p: Array in PIECES:
		_lamps.append_array(Kit.fires(p[0], Vector3(p[1], height(p[1], p[2]), p[2]), p[3]))
	_ground()                                                        # 4. land, river, wheat
	for p: Array in PIECES:                                          # 5. pieces; those near the river are mirrored by it
		_put(p[0], Vector3(p[1], height(p[1], p[2]) - (-0.05 if "road" in p[0] else 0.03), p[2]), p[3])
	for p: Array in BUILT:
		var n: Node3D = _put(p[0], Vector3(p[1], p[2], p[3]), p[4])
		if p[0] == "rowboat":
			_boat = n
	_store = [_put("strongroom", STORE, 0.0), _put("locked_door", STORE + Vector3(0.0, 0.0, 2.0), 0.0), _put("chest", STORE + Vector3(-1.0, 0.02, -0.9), 8.0)]
	_store[2].visible = false
	for i: int in range(20):                                         # a wood behind the hamlet, sown by a rule
		var x: float = -12.0 + 2.5 * float(i) + 0.9 * sin(float(i) * 2.4)
		var z: float = -13.0 - 3.6 * absf(sin(float(i) * 1.9)) - 0.2 * float(i % 5)
		if absf(x - stream(z)) > 6.0:
			_put("linden_great" if i % 3 == 0 else ("linden" if i % 3 == 1 else "poplar"), Vector3(x, height(x, z) - 0.05, z), float(i) * 47.0)
	for i: int in range(26):                                         # hedgerow trees between the far fields
		var x: float = -46.0 + 5.1 * float(i) + 2.0 * sin(float(i) * 3.7)
		var z: float = -24.0 - 26.0 * absf(sin(float(i) * 2.3))
		if absf(x - stream(z)) > 7.0:
			_put("linden" if i % 2 == 0 else "linden_great", Vector3(x, height(x, z) - 0.05, z), float(i) * 71.0)
	for u: Array in [["elias", 9.2, 9.4, false], ["guard_linden", 1.0, 13.6, false], ["guard_linden", 13.0, 8.6, false], ["enemy_soldier", 21.6, 9.2, true], ["enemy_armor", 18.4, 0.4, true]]:
		var f: Unit = Unit.new()                                     # 6. figures, one metre tall
		picture.world.add_child(f)
		f.setup(u[0], String(u[0]).begins_with("enemy"), u[3])
		mirror.add_child(f.twin)
		f.position = Vector3(u[1], 2.04 if u[1] == 13.0 else (deck(u[1]) if u[1] == 9.2 else height(u[1], u[2])) + 0.02, u[2])
		units.append(f)
	motes = Kit.motes(400)                                           # 7. pollen in the light
	picture.world.add_child(motes)
	picture.world.add_child(eye)
	get_window().size_changed.connect(_fit)
	_fit()
	set_hour(0.5)
	eye.look(Vector3(12.0, 1.3, 6.6), 50.0, true)


func _put(id: String, at: Vector3, yaw: float) -> Node3D:
	var n: Node3D = Kit.part(id, at, yaw, cuts, crowns)
	picture.world.add_child(n)
	Kit.warm(n, _lamps)
	if absf(at.x - stream(at.z)) < 6.5 and at.z > -4.0 and not "road" in id:
		Kit.reflect(n, mirror)
	if id in ["windmill", "watermill"]:
		_turning.append(n)
	return n


# --- the land ------------------------------------------------------------------------------------------------------------------

## Where the middle of the river runs.
func stream(z: float) -> float:
	return 12.6 + 1.1 * sin(z * 0.11) - 0.0045 * minf(z, 0.0) * z


## Height of the ground: banks at 1 m, the bed of the river, a hill for the windmill, higher land far away.
func height(x: float, z: float) -> float:
	var d: float = absf(x - stream(z))
	var out: float = Vector2(maxf(maxf(-6.0 - x, x - 30.0), 0.0), maxf(maxf(-9.0 - z, z - 24.0), 0.0)).length()
	var soft: float = 0.05 * sin(x * 1.3 + 1.7 * sin(z * 0.8)) * sin(z * 1.1 + 0.6) * smoothstep(2.2, 3.2, absf(z - 9.0)) * smoothstep(2.6, 3.6, Vector2(x - STORE.x, z - STORE.z).length())
	var y: float = BANK + soft + 1.7 * smoothstep(6.5, 2.4, Vector2(x, z).distance_to(HILL)) + (2.2 * sin(x * 0.10 + 0.8 * sin(z * 0.09)) * sin(z * 0.08 + 1.0) + 2.3) * smoothstep(2.0, 30.0, out)
	y = lerpf(y, minf(y, 0.8 + 0.20 * maxf(d - 2.5, 0.0)), smoothstep(1.0, 12.0, out))                  # hills keep their distance from the river
	var quay: float = smoothstep(9.0, 8.4, z) * smoothstep(0.4, 1.0, z) * float(x > stream(z))       # a wall holds the bank there
	if z < -78.0:
		d += 30.0 * smoothstep(-78.0, -84.0, z)                       # out of sight the river is not drawn, so its bed ends there too
	var bed: float = -0.62 - 0.42 * smoothstep(2.6, 0.6, d) + 0.42 * smoothstep(1.6, 0.6, absf(z - 17.2))              # the ford lies at z = 17
	var bank: float = lerpf(bed, y, smoothstep(2.5, 4.9 + 4.0 * smoothstep(1.0, 16.0, out), d))         # a wide valley further off
	return lerpf(bank, y if d > 2.7 else bed, quay)


## The back of the bridge along the road.
func deck(x: float) -> float:
	return 1.02 + smoothstep(6.4, 9.2, x) - smoothstep(16.8, 19.6, x)


## What grows on a spot: alpha 1 = trodden earth or a tilled field, 0 = grass.
func ground(x: float, z: float) -> Color:
	var p: Vector2 = Vector2(x, z)
	if FIELD.grow(0.3).has_point(p) or Rect2(24, 12.4, 4.2, 4.2).has_point(p):
		return Color(0.55, 0.44, 0.28, 1.0)
	var out: float = Vector2(maxf(maxf(-14.0 - x, x - 34.0), 0.0), maxf(-15.0 - z, 0.0)).length()
	if out > 0.5:                                                     # beyond the hamlet: a patchwork of fields
		var q: Vector2 = Vector2(x * 0.90 + z * 0.42 + 5.0 * sin(z * 0.045), z * 0.90 - x * 0.42 + 5.0 * sin(x * 0.05))
		var cell: Vector2 = Vector2(floorf(q.x / 27.0), floorf(q.y / 17.0))
		var pick: float = fposmod(sin(cell.x * 12.9 + cell.y * 78.2) * 43758.5, 1.0)
		var rim: float = minf(minf(fposmod(q.x, 27.0), 27.0 - fposmod(q.x, 27.0)), minf(fposmod(q.y, 17.0), 17.0 - fposmod(q.y, 17.0)))
		if rim > 1.2 and pick < 0.80 and absf(x - stream(z)) > 7.0:
			return [Color(0.72, 0.64, 0.36, 1.0), Color(0.60, 0.54, 0.34, 1.0), Color(0.50, 0.58, 0.30, 1.0)][int(pick * 7.5) % 3]
		return Color(Kit.TURF, 0.0)
	var d: float = 99.0
	for w: Array in [[Vector2(4.2, 9), Vector2(4.4, 13)], [Vector2(1, 5.4), Vector2(2, 9)], [Vector2(6, 3.4), Vector2(6.4, 9)], [Vector2(22.4, 5.6), Vector2(22, 9)], [Vector2(22, 6), Vector2(24.5, -2.4)], [Vector2(10.6, -5), Vector2(7.2, 7)], [Vector2(18.4, 9), Vector2(16.6, 17)], [Vector2(9.4, 17.4), Vector2(6.6, 9)]]:
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, w[0], w[1])))
	var worn: float = smoothstep(0.75, 0.30, d + 0.14 * sin(x * 2.3 + sin(z * 3.1)))
	var stony: float = smoothstep(0.30, 0.02, height(x, z))
	return Color(Kit.TURF.lerp(Color(0.52, 0.42, 0.29), worn).lerp(Color(0.60, 0.56, 0.47), stony), maxf(worn, stony))


func _ground() -> void:
	var near_: Rect2 = Rect2(-10, -12, 44, 38)
	picture.world.add_child(Kit.land(near_, 0.25, height, ground, Rect2(), _lamps))
	picture.world.add_child(Kit.land(Rect2(-130, -192, 290, 260), 2.0, height, ground, near_))
	var way: Callable = func(_x: float, z: float) -> Vector2: return Vector2(stream(z + 0.5) - stream(z - 0.5), 1.0).normalized()
	var posts: Array = [Vector3(11, 8.4, 0.34), Vector3(11, 9.0, 0.34), Vector3(11, 9.8, 0.34), Vector3(15, 8.4, 0.34), Vector3(15, 9.0, 0.34), Vector3(15, 9.8, 0.34), Vector3(11.6, 14.2, 0.45)]
	picture.world.add_child(Kit.river(Rect2(-24, -84, 58, 116), LEVELS[0], height, way, posts, _lamps, mirror))
	field = Kit.wheat(FIELD, height, {"burn_turns": 2, "seconds_per_turn_in_sample": 0.8})
	picture.world.add_child(field)


# --- what the keys do ----------------------------------------------------------------------------------------------------------

func set_hour(h: float) -> void:
	hour = h
	Look.set_hour(h)                                                 # 8. the hour: one call for every material
	Look.set_all("lamp_light", (Look.now["lamp"] as Vector3) * float(Look.now["lamp_power"]))
	Kit.turn(sun)
	(motes.material_override as ShaderMaterial).set_shader_parameter("amount", Look.now["mote_amount"])
	picture.grade(Look.now)
	for u: Unit in units:
		u.face_sun(Look.now["sun_dir"])


## 川の水位: the sheet, its shores and its foam follow the uniform "level".
func set_water(state: int, seconds: float = 2.5) -> void:
	river_state = state
	if seconds <= 0.0:
		_show_water(LEVELS[state], FLOWS[state])
		return
	var from: Vector2 = Vector2(_level, _flow)
	create_tween().tween_method(func(k: float) -> void: _show_water(lerpf(from.x, LEVELS[state], k), lerpf(from.y, FLOWS[state], k)), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE)


func _show_water(level: float, flow: float) -> void:
	_level = level
	_flow = flow
	Look.set_all("level", level)
	Look.set_all("current", flow)
	Look.set_all("murk", clampf((flow - 1.0) / 0.9, 0.0, 1.0))
	_boat.position.y = maxf(level - 0.03, height(_boat.position.x, _boat.position.z) + 0.02)


func set_fire(on: bool) -> void:
	if on:
		var from: Array[Vector2i] = [Vector2i(4, 15)]
		field.ignite(from)
	else:
		field.heal()


## The door turns, walls and roof of the strongroom sink, the lid of the chest opens.
func open_store(on: bool, seconds: float = 0.9) -> void:
	opened = on
	var show: Callable = func(k: float) -> void:
		Kit.swing(_store[1], k)
		Kit.unroof(_store[0], k)
		_store[2].visible = k > 0.0
		Kit.swing(_store[2], clampf(k * 2.0 - 1.0, 0.0, 1.0))
	if seconds <= 0.0:
		show.call(1.0 if on else 0.0)
	else:
		create_tween().tween_method(show, 0.0 if on else 1.0, 1.0 if on else 0.0, seconds).set_trans(Tween.TRANS_SINE)


func set_low(on: bool) -> void:
	low = on
	picture.set_low(on)
	mirror.set_on(not on)
	motes.multimesh.visible_instance_count = 140 if on else -1
	RenderingServer.directional_shadow_atlas_set_size(1024 if on else 2048, true)
	_fit()


func _fit() -> void:
	picture.fit(get_window().size)
	mirror.size = picture.world.size / Mirror.SHARE
	eye.aspect = float(get_window().size.x) / float(get_window().size.y)


func _process(delta: float) -> void:
	mirror.follow(eye.camera, _level)
	var reach: float = Eye.reach(eye.ppm)
	sun.directional_shadow_max_distance = clampf(reach * 1.25 + 15.0, 24.0, 62.0)
	Look.set_all("haze_from", reach + 12.0)
	Kit.motes_round(motes, eye.at, reach)
	_run = fposmod(_run + delta * _flow, 6250.0)
	Look.set_all("run", _run)
	for n: Node3D in _turning:
		Kit.spin(n, delta, 1.0 if n.name.begins_with("Windmill") else clampf((_level + 0.60) / 0.22, 0.0, 1.0) * sqrt(_flow))
	var figures: Dictionary = {}                                     # 9. whatever really hides a figure opens a window there
	var under: PackedVector4Array = PackedVector4Array()
	var feet: Array[Vector3] = []
	var eye_at: Vector3 = eye.camera.global_position
	for u: Unit in units:
		figures[u] = u.position
		u.wade(FIELD.has_point(Vector2(u.position.x, u.position.z)))
		if FIELD.has_point(Vector2(u.position.x, u.position.z)):
			feet.append(u.position)
		if crowns.behind(u.position, eye_at) != "" and under.size() < 6:
			under.append(Vector4(u.position.x, u.position.y + 0.55, u.position.z, 0.95))
	field.part(feet)
	cuts.run(figures, eye_at, delta, eye.raise < 0.5)
	Kit.peek(under)
	for u: Unit in units:
		u.hidden_by(cuts.covered.get(u, false))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: set_hour(0.0)
			KEY_2: set_hour(0.5)
			KEY_3: set_hour(1.0)
			KEY_R: set_water((river_state + 1) % 3)
			KEY_F: set_fire(not field.alight)
			KEY_O: open_store(not opened)
			KEY_H: cuts.auto = not cuts.auto
			KEY_L: set_low(not low)
	elif event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
			eye.zoom_by(1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12, Vector2.ZERO)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_drag = event.pressed
	elif event is InputEventMouseMotion and _drag:
		var half: float = float(get_window().size.y) * 0.5
		eye.drag(Vector2.ZERO, (event as InputEventMouseMotion).relative / half)


func _exit_tree() -> void:
	Look.close()
