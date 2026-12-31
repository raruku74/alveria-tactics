extends Node
## 部品箱の見本「峠の関と石切り場」（仮題）: a second, different map, a pass above the clouds with a quarry on two terraces and a long bridge over a
## ravine, made only with stage/kit.gd. Read this file to see how the pieces, the land and the water are used; nothing of the sample map is needed for it.
## Keys: 1 2 3 morning, noon, dusk / R rocks / F lift / H cut / L light mode / wheel and drag to look round.

const Look := preload("res://scenes/biome_04_granfeld_hd2d_duet/stage/look.gd")
const Kit := preload("res://scenes/biome_04_granfeld_hd2d_duet/stage/kit.gd")
const Cuts := preload("res://scenes/biome_04_granfeld_hd2d_duet/stage/cuts.gd")
const Eye := preload("res://scenes/biome_04_granfeld_hd2d_duet/stage/eye.gd")
const Picture := preload("res://scenes/biome_04_granfeld_hd2d_duet/stage/picture.gd")
const Unit := preload("res://scenes/biome_04_granfeld_hd2d_duet/play/unit.gd")

const LEVEL: float = -5.0                              ## the torrent in the ravine
const CLOUDS: float = -8.5                             ## the sea of clouds
## piece, x, height, z, degrees. A height of -9 means: on the land as it lies there.
const PIECES: Array[Array] = [
	# the lower terrace, one metre up: a soldiers' quarter let into its wall, stairs, the lift
	["fort_wall_corner", 3.0, 1.0, 9.0, 0], ["barracks_long", 8.0, 0.0, 8.0, 0], ["stairs_2", 12.0, 0.0, 9.0, 0], ["fort_wall_breast", 15.0, 1.0, 9.0, 0], ["fort_wall", 19.0, 1.0, 9.0, 0], ["lift_low", 19.0, 0.0, 9.0, 0],
	["paving_4x4", 5.0, 1.0, 6.0, 0], ["paving_4x4", 9.0, 1.0, 6.0, 0], ["paving_4x4", 13.0, 1.0, 6.0, 0], ["paving_4x4", 17.0, 1.0, 6.0, 0],
	# the upper terrace, two metres up: tower and refuge, the rock gate in its wall
	["fort_wall_corner", 3.0, 2.0, 4.0, 0], ["fort_wall_breast", 7.0, 2.0, 4.0, 0], ["rock_gate", 10.0, 1.02, 4.0, 0], ["fort_wall_breast", 13.0, 2.0, 4.0, 0], ["stairs_2", 16.0, 1.0, 4.0, 0], ["fort_wall", 19.0, 2.0, 4.0, 0],
	["paving_4x4", 5.0, 2.0, 2.0, 0], ["paving_4x4", 9.0, 2.0, 2.0, 0], ["paving_4x4", 13.0, 2.0, 2.0, 0], ["paving_4x4", 17.0, 2.0, 2.0, 0],
	["watch_tower", 5.2, 2.02, 0.9, 0], ["refuge", 17.4, 2.02, 0.7, 0], ["banner_pole", 8.0, 2.02, 2.7, 0], ["ashlar_small", 13.4, 2.02, 0.4, 0], ["split_bench", 14.9, 2.02, 0.2, 0],
	# the hut on the meadow, the step in the rock and the open stairs
	["mountain_hut", 0.2, 1.0, 5.4, 0], ["rock_step", 1.0, 1.0, 9.0, 0], ["stairs_open", -2.5, 0.0, 9.0, 0], ["rock_step", -6.0, 1.0, 9.0, 0], ["rock_step", -10.0, 1.0, 9.0, 0], ["firewood", 15.55, 2.02, 1.55, 0], ["waymark", -0.6, 0.0, 10.6, 0],
	# the great bridge, the rope bridge, the ravine with its falls
	["viaduct_3", 25.5, 0.0, 11.5, 0], ["bridge_light", 20.7, 0.0, 10.15, 0], ["bridge_light", 20.7, 0.0, 12.85, 0], ["bridge_light", 30.3, 0.0, 10.15, 0], ["bridge_light", 30.3, 0.0, 12.85, 0], ["ibex_statue", 31.6, 0.0, 9.2, 0], ["rope_bridge_long", 25.5, 0.0, 15.4, 0],
	["waterfall", 25.2, 4.6, -0.9, 0], ["waterfall", 25.7, 0.7, 0.2, 0], ["waterfall", 25.3, -3.2, 1.4, 0], ["waterfall", 25.5, LEVEL + 0.02, 17.6, 0], ["boulder_great", 23.4, -5.6, 7.6, 0], ["boulders", 27.6, -5.4, 5.2, 40], ["boulders", 23.2, -5.3, 14.4, 200], ["boulder_great", 28.6, -4.2, 2.0, 60], ["scree", 27.4, -4.0, 2.9, 0], ["scree", 23.4, -3.8, 2.2, 90], ["boulders", 22.6, -3.4, 1.0, 120],
	["crag_corner", 30.0, 4.6, 3.0, 0], ["crag_high", 30.0, 4.6, -4.0, -90], ["crag", 36.0, 4.6, 3.0, 0], ["crag", 42.0, 4.6, 3.0, 0], ["crag_high", 30.0, 0.0, 2.2, -90], ["crag_high", 30.0, 0.0, 10.0, -90], ["crag_corner", 30.0, 0.0, 17.0, 0],
	# the rim over the clouds
	["crag_corner", 21.0, 0.0, 17.0, 0], ["crag_high", 17.4, 0.0, 17.0, 0], ["crag_high", 9.4, 0.0, 17.0, 0], ["crag_high", 1.4, 0.0, 17.0, 0], ["crag_high", -6.6, 0.0, 17.0, 0], ["crag_high", -14.6, 0.0, 17.0, 0], ["crag_high", 37.0, 0.0, 17.0, 0], ["road_rail", 18.8, 0.0, 16.6, 0], ["road_rail", 32.6, 0.0, 16.5, 0],
	# the mountain behind
	["crag_corner", 3.0, 6.5, -1.4, 0], ["crag_high", 10.0, 6.5, -1.4, 0], ["crag_high", 18.0, 6.5, -1.4, 0], ["crag_high", 26.0, 4.6, -1.4, 0], ["crag", 0.0, 4.2, -1.4, 0], ["crag", -6.0, 4.2, -1.4, 0], ["crag", -12.0, 4.2, -1.4, 0],
	# the quarry yard: everything in two blocks, the way between them stays free
	["bridge_truss", 15.0, 0.0, 14.3, 0], ["ashlar_stack", 14.6, 0.0, 15.5, 0], ["timber_pile", 12.0, 0.0, 15.2, 0], ["stone_sledge", 7.6, 0.0, 15.0, 188], ["ashlar_small", 4.4, 0.0, 15.4, 6], ["scree", 10.0, 0.0, 16.0, 0], ["pull_post", 21.4, 0.0, 10.0, 0],
	["boulders", 1.6, -9.0, 15.8, 0], ["boulders", -3.4, -9.0, 14.6, 80], ["boulders", 19.0, 0.0, 15.6, 150], ["boulders", 33.4, -9.0, 13.8, 20], ["boulder_great", 2.4, -9.0, 2.0, 0], ["dwarf_pine", 0.2, -9.0, 14.7, 0], ["dwarf_pine", -5.6, -9.0, 12.6, 60], ["dwarf_pine", 34.2, -9.0, 9.4, 120], ["dwarf_pine", 17.4, 0.0, 16.0, 30],
	["alpenrose", 2.7, -9.0, 14.8, 0], ["alpenrose", -4.2, -9.0, 9.6, 50], ["alpenrose", 32.4, -9.0, 14.8, 0], ["alpenrose", -2.4, -9.0, 5.2, 90],
	# trees
	["spruce_tall", 0.4, -9.0, -2.8, 0], ["spruce", -3.0, -9.0, -2.4, 60], ["larch", -4.6, -9.0, 2.2, 0], ["spruce_tall", -7.4, -9.0, -3.4, 120], ["spruce", -8.4, -9.0, 4.4, 200], ["spruce_young", -5.8, -9.0, 6.4, 0], ["larch_small", -9.6, -9.0, 11.6, 0], ["spruce", 6.4, -9.0, -3.0, 20], ["spruce_tall", 9.4, -9.0, -4.0, 80],
	["larch", 12.4, -9.0, -2.8, 40], ["spruce", 15.2, -9.0, -3.8, 140], ["spruce_tall", 18.6, -9.0, -3.2, 220], ["spruce_young", 20.6, -9.0, -2.4, 0], ["spruce", 22.8, -9.0, -3.6, 300], ["larch", 28.8, -9.0, -2.8, 90], ["spruce_tall", 31.6, -9.0, -3.6, 0], ["spruce", 34.4, -9.0, 1.8, 40], ["larch_small", 33.4, -9.0, 5.8, 0], ["spruce_tall", 37.6, -9.0, 4.6, 100], ["spruce", 38.6, -9.0, 10.4, 10],
	# what looks out of the clouds
	["summit", 36.0, -17.5, -47.0, 0], ["summit_low", -4.0, -14.0, -58.0, 0], ["summit", 86.0, -20.0, -60.0, 0], ["summit_low", 62.0, -14.5, -26.0, 0], ["rock_needle", 14.0, -11.0, -34.0, 0], ["rock_needle", 6.0, -13.4, 25.5, 0], ["spruce_tops", 12.0, -10.6, 21.6, 0], ["spruce_tops", 33.0, -10.8, 22.0, 0], ["spruce_tops", -2.0, -10.4, 21.8, 0],
]

var low: bool = false
var hour: float = 0.5
var picture: Picture
var eye: Eye = Eye.new()
var cuts: Cuts = Cuts.new()              ## buildings that open a window
var crowns: Cuts = Cuts.new()            ## trees: only asked
var sun: DirectionalLight3D = DirectionalLight3D.new()
var motes: MultiMeshInstance3D
var units: Array[Unit] = []
var fallen: bool = false                 ## the rocks lie on the lower terrace
var raised: bool = false                 ## the lift is up
var _gate: Node3D
var _lift: Node3D
var _rider: Unit                         ## stands on the lift
var _drag: bool = false
var _lamps: Array = []                   ## every flame of the map: [place, strength]


func _ready() -> void:
	Kit.open_elsewhere()                                             # 1. the textures
	Look.set_all("cloud_top", CLOUDS)
	picture = Picture.new()                                          # 2. the picture: 3D lines, glow, colours, phone rules
	picture.phone = Picture.on_phone()
	add_child(picture)
	picture.setup()
	Kit.sun_and_sky(picture.world, sun, Environment.new())           # 3. sky and sun
	for p: Array in PIECES:
		_lamps.append_array(Kit.fires(p[0], _place(p), p[4]))
	_ground()                                                        # 4. land, torrent and clouds
	for p: Array in PIECES:                                          # 5. pieces
		var n: Node3D = _put(p[0], _place(p), p[4])
		if p[0] == "rock_gate":
			_gate = n
		elif p[0] == "lift_low":
			_lift = n
	for i: int in range(70):                                         # the wood on the heights, sown by a rule
		var x: float = -26.0 + 76.0 * fmod(float(i) * 0.6180, 1.0)
		var z: float = -4.6 - 6.0 * fmod(float(i) * 0.7548 + 0.3, 1.0)
		if height(x, z) > 3.0 and height(x, z - 1.2) > 3.0 and absf(x - 19.0) > 4.0:      # a gap: there one sees the summits
			_put("spruce_far", Vector3(x, height(x, z) - 0.1, z), float(i) * 47.0)
	for i: int in range(120):                                        # flowers and heath on the meadows, never on a way
		var x: float = -12.0 + 50.0 * fmod(float(i) * 0.6180, 1.0)
		var z: float = -4.0 + 20.6 * fmod(float(i) * 0.7548 + 0.3, 1.0)
		if (x > 2.0 and x < 31.0 and z > -2.0 and z < 14.6) or ground(x, z).a > 0.3 or height(x, z) < -0.2:
			continue
		_put("meadow", Vector3(x, height(x, z), z), float(i) * 71.0)
	for u: Array in [["elias", 12.2, 0.02, 11.6, false], ["guard_granfeld", 15.4, 1.04, 7.6, false], ["knight_granfeld", 13.4, 1.04, 5.6, false], ["guard_granfeld", 8.9, 2.04, 2.2, false], ["guard_granfeld", 25.6, 0.06, 11.5, false], ["knight_granfeld", -2.4, 1.02, 7.4, false], ["enemy_soldier", 6.4, 0.02, 11.4, false], ["enemy_armor", 4.4, 0.02, 13.0, false], ["enemy_soldier", 9.4, 0.02, 12.9, false], ["enemy_boss", 2.2, 0.02, 11.8, false], ["guard_granfeld", 19.5, 0.09, 9.5, false], ["guard_granfeld", 18.2, 2.04, -0.7, false]]:
		var f: Unit = Unit.new()                                     # 6. figures, one metre tall
		picture.world.add_child(f)
		f.setup(u[0], String(u[0]).begins_with("enemy"), u[4])
		f.position = Vector3(u[1], float(u[2]) + 0.02, u[3])
		units.append(f)
	_rider = units[10]
	motes = Kit.motes(400)                                           # 7. dust in the light
	picture.world.add_child(motes)
	picture.world.add_child(eye)
	eye.limits = Rect2(1, 1, 31, 15)
	get_window().size_changed.connect(_fit)
	_fit()
	set_hour(0.5)
	eye.look(Vector3(14.6, 0.9, 7.6), 50.0, true)


func _place(p: Array) -> Vector3:
	return Vector3(p[1], height(p[1], p[3]) - 0.02 if float(p[2]) < -8.0 else p[2], p[3])


func _put(id: String, at: Vector3, yaw: float) -> Node3D:
	var n: Node3D = Kit.part(id, at, yaw, cuts, crowns)
	picture.world.add_child(n)
	Kit.warm(n, _lamps)
	return n


# --- the land ------------------------------------------------------------------------------------------------------------------

## Height of the ground: a yard on the rim, two terraces, a meadow in the west, the mountain in the north, a ravine in the east.
func height(x: float, z: float) -> float:
	var soft: float = 0.10 * sin(x * 0.9 + 1.4 * sin(z * 0.7)) * sin(z * 0.8 + 0.5)
	var wild: float = smoothstep(2.6, 1.0, x) + smoothstep(31.0, 34.0, x)      # 0 where people level the ground
	if z > 16.75 + 0.1 * sin(x * 1.3):
		return -14.0
	if x > 21.0 and x < 30.0 and z > -1.5:                               # the ravine: a bed that falls from north to south
		var side: float = absf(x - 25.5 - 0.5 * sin(z * 0.6))
		return -5.75 + 0.9 * smoothstep(2.4, 4.4, side) + soft * 1.5 + (3.4 * smoothstep(2.6, 0.2, z))
	if z < -1.55:                                                    # above the faces of rock
		var top: float = 6.5 if x > 3.1 and x < 22.0 else (4.2 if x < 12.0 else 4.6)
		if z < -10.5 + 2.0 * sin(x * 0.31) + 0.8 * sin(x * 0.9) or x > 43.0 + sin(z * 0.7) or x < -20.0 + sin(z * 0.6):      # there it falls away to the clouds
			return -14.0
		return top - 0.02 + soft * 2.0 + 0.10 * maxf(-z - 4.0, 0.0)
	if x > 43.0 + sin(z * 0.7) or x < -20.0 + sin(z * 0.6):
		return -14.0
	if x >= 30.0:
		return (4.58 if z < 2.85 else -0.02) + soft * wild + 0.30 * maxf(x - 34.0, 0.0) * smoothstep(16.0, 10.0, z) * smoothstep(2.0, 5.0, z)
	if x < 3.0:
		return (0.98 if z < 8.85 else -0.02) + soft * wild + 1.4 * smoothstep(3.0, -1.4, z)
	return 1.97 if z < 3.75 else (0.97 if z < 8.75 else -0.02)


## What grows on a spot: alpha 1 = gravel and rock, 0 = turf.
func ground(x: float, z: float) -> Color:
	var y: float = height(x, z)
	var soft: float = 0.5 + 0.5 * sin(x * 0.7 + 1.9 * sin(z * 0.5))
	if y < -0.3:
		return Color(0.52, 0.53, 0.55, 1.0)
	var way: float = smoothstep(1.7, 0.9, absf(z - 11.6 - 0.30 * sin(x * 0.42)))
	if x > 3.0 and x < 21.4:                                           # the yard between wall and rim
		way = maxf(way, smoothstep(16.0, 14.6, z + 0.5 * soft))
	way = maxf(way, smoothstep(1.7, 1.1, absf(x + 2.5)) * smoothstep(3.6, 5.0, z) * smoothstep(12.0, 11.0, z))
	way = maxf(way, smoothstep(1.2, 0.7, absf(z - 7.7)) * smoothstep(-3.0, -2.0, x) * smoothstep(3.2, 2.6, x))
	way = maxf(way, smoothstep(1.1, 0.6, absf(z - 15.4)) * (smoothstep(18.0, 19.5, x) * smoothstep(21.6, 21.0, x) + smoothstep(29.4, 30.0, x) * smoothstep(33.0, 31.6, x)))
	var turf: Color = Kit.TURF.lerp(Color(0.370, 0.345, 0.160), 0.7 * soft)
	return Color(turf.lerp(Color(0.585, 0.565, 0.520) * (0.94 + 0.12 * soft), way), way * 0.92)


func _ground() -> void:
	var near_: Rect2 = Rect2(-14, -8, 56, 26)
	picture.world.add_child(Kit.land(near_, 0.25, height, ground, Rect2(), _lamps))
	picture.world.add_child(Kit.land(Rect2(-60, -40, 140, 40), 2.0, height, ground, near_))
	Look.set_all("flow", Vector2(0.0, 1.5))
	var posts: Array = [Vector3(24.0, 11.5, 0.8), Vector3(27.0, 11.5, 0.8), Vector3(23.4, 7.6, 0.9), Vector3(27.6, 5.2, 0.6), Vector3(23.2, 14.4, 0.6)]
	var wall: Color = Color("#8f949b")
	picture.world.add_child(Kit.sea(Rect2(20.6, 1.0, 10.0, 16.7), LEVEL, height, posts, _lamps, [      # plain blocks: what the water throws back
		[Rect2(21, 10.5, 9, 2), -2.0, 0.4, wall], [Rect2(30, -1, 4, 18), -6.0, 0.0, Color("#6d7178")], [Rect2(21, -3, 9, 1.5), -6.0, 4.6, Color("#6d7178")]]))
	picture.world.add_child(Kit.clouds(CLOUDS, Vector3(14.0, 0.0, 8.0)))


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


## 落石止め: gate, ropes, rocks and dust follow one number.
func drop(on: bool, seconds: float = 2.4) -> void:
	fallen = on
	_move(_gate, on, seconds)


## 踏み車の昇降台: whoever stands on it rides along.
func hoist(on: bool, seconds: float = 3.0) -> void:
	raised = on
	_move(_lift, on, seconds)


func _move(what: Node3D, on: bool, seconds: float) -> void:
	var show: Callable = func(k: float) -> void:
		Kit.gear(what, k)
		if what == _lift:
			_rider.position.y = 0.11 + Kit.lifted(_lift, k)
	if seconds <= 0.0:
		show.call(1.0 if on else 0.0)
	else:
		create_tween().tween_method(show, Kit.geared(what), 1.0 if on else 0.0, seconds).set_trans(Tween.TRANS_SINE)


func set_low(on: bool) -> void:
	low = on
	picture.set_low(on)
	motes.multimesh.visible_instance_count = 140 if on else -1
	RenderingServer.directional_shadow_atlas_set_size(1024 if on else 2048, true)
	_fit()


func _fit() -> void:
	picture.fit(get_window().size)
	eye.aspect = float(get_window().size.x) / float(get_window().size.y)


func _process(delta: float) -> void:
	var reach: float = Eye.reach(eye.ppm)
	sun.directional_shadow_max_distance = clampf(reach * 1.25 + 15.0, 24.0, 62.0)
	Look.set_all("haze_from", reach + 1.5)
	Kit.motes_round(motes, eye.at, reach)
	var figures: Dictionary = {}                                     # 9. whatever really hides a figure opens a window there
	var under: PackedVector4Array = PackedVector4Array()
	var eye_at: Vector3 = eye.camera.global_position
	for u: Unit in units:
		figures[u] = u.position
		if crowns.behind(u.position, eye_at) != "" and under.size() < 6:
			under.append(Vector4(u.position.x, u.position.y + 0.55, u.position.z, 0.95))
	cuts.run(figures, eye_at, delta, eye.raise < 0.5)
	Kit.peek(under, eye_at)
	for u: Unit in units:
		u.hidden_by(cuts.covered.get(u, false))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: set_hour(0.0)
			KEY_2: set_hour(0.5)
			KEY_3: set_hour(1.0)
			KEY_R: drop(not fallen)
			KEY_F: hoist(not raised)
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
