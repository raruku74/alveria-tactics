extends Node
## 部品箱の見本「塩田と小桟橋の入り江」（仮題）: a second, different map, a cove with salt pans, made only with stage/kit.gd. Read this file to see how
## the pieces, the land and the sea are used; nothing of the harbour's map is needed for it.
## Keys: 1 2 3 morning, noon, evening / R drawbridge / H cut / L light mode / wheel and drag to look round.

const Look := preload("res://scenes/biome_03_riverna_hd2d_duet/stage/look.gd")
const Kit := preload("res://scenes/biome_03_riverna_hd2d_duet/stage/kit.gd")
const Cuts := preload("res://scenes/biome_03_riverna_hd2d_duet/stage/cuts.gd")
const Eye := preload("res://scenes/biome_03_riverna_hd2d_duet/stage/eye.gd")
const Picture := preload("res://scenes/biome_03_riverna_hd2d_duet/stage/picture.gd")
const Unit := preload("res://scenes/biome_03_riverna_hd2d_duet/play/unit.gd")

const LEVEL: float = -0.30                             ## the sea
const QUAY: float = 1.0                                ## the quay and the salt pans lie so high, the terrace one level more
const TOWN: float = 2.0
## piece, x, height, z, degrees. A height of -9 means: on the land as it lies there.
const PIECES: Array[Array] = [
	# the terrace: connected houses round a paved yard, its wall and the stairs
	["merchant_house", 10.6, 2.0, 2.6, 0], ["townhouse_row", 16.8, 2.0, 1.2, 0], ["paving_4x4", 14.0, 1.985, 4.0, 0], ["paving_4x4", 10.0, 1.98, 4.0, 0], ["paving_4x4", 18.0, 1.98, 4.0, 0],
	["step_wall", 10.9, 1.0, 6.0, 0], ["step_wall", 19.1, 1.0, 6.0, 0], ["stairs", 14.0, 1.0, 6.0, 0], ["lemon_pot", 12.6, 2.0, 3.9, 0], ["bench", 18.8, 2.0, 3.3, 0], ["street_lamp", 12.5, 2.0, 5.5, 180], ["banner_wall", 11.75, 3.95, 3.62, 0],
	["bougainvillea", 9.18, 2.0, 3.62, 0], ["pergola", 20.9, 2.0, 3.4, 90], ["olive", 20.6, 2.0, 0.2, 60],
	# the quay
	["quay_wall", 11.0, 1.0, 10.0, 0], ["quay_wall", 15.0, 1.0, 10.0, 0], ["quay_wall", 19.0, 1.0, 10.0, 0], ["quay_wall", 9.0, 1.0, 8.0, -90], ["paving_4x4", 11.0, 1.0, 8.0, 0], ["paving_4x4", 15.0, 1.0, 8.0, 0], ["paving_4x4", 19.0, 1.0, 8.0, 0],
	["stall_fish", 9.95, 1.0, 6.56, 0], ["stall_jars", 11.9, 1.0, 6.56, 0], ["arcade_4", 17.15, 1.0, 6.56, 0], ["cargo_covered", 20.0, 1.0, 9.0, 0], ["street_lamp", 16.4, 1.0, 9.7, 180], ["street_lamp", 9.3, 1.0, 9.7, 180],
	["bollard", 13.2, 1.0, 9.7, 0], ["bollard", 15.0, 1.0, 9.7, 40], ["bollard", 17.9, 1.0, 9.7, 80], ["amphorae", 19.6, 1.0, 6.5, 0],
	# the little pier and the boats
	["quay_steps", 11.6, 1.0, 10.0, 0], ["pier_2x3", 11.6, 0.02, 12.5, 0], ["pier_4x1", 14.6, 0.02, 13.5, 0], ["mooring_post", 17.2, 0.0, 13.4, 0],
	# the channel of the salt works and its bridge
	["bridge_pier", 21.0, 1.0, 8.0, 0], ["drawbridge", 24.0, 1.0, 8.0, 0], ["bridge_winch", 24.7, 1.0, 9.75, 0], ["quay_wall", 24.0, 1.0, 10.0, -90], ["quay_wall", 24.0, 1.0, 6.0, -90], ["quay_wall", 24.0, 1.0, 2.0, -90], ["quay_corner", 24.0, 1.0, 14.0, 0], ["quay_wall", 28.0, 1.0, 14.0, 0], ["quay_wall", 32.0, 1.0, 14.0, 0], ["quay_wall", 36.0, 1.0, 14.0, 0],
	["paving_4x4", 26.0, 1.0, 8.0, 0], ["paving_4x4", 26.0, 1.0, 12.0, 0], ["paving_4x4", 26.0, 1.0, 4.0, 0], ["warehouse_3x3", 26.2, 1.0, 3.0, 0], ["salt_pan_4x4", 30.2, 1.0, 4.2, 0], ["salt_pan_4x4", 34.4, 1.0, 4.2, 0], ["salt_pan_4x4", 30.2, 1.0, 8.4, 0], ["salt_pan_4x4", 34.4, 1.0, 8.4, 0],
	["salt_mill", 33.4, 1.0, 0.6, 0], ["salt_pile", 29.4, 1.0, 12.2, 0], ["salt_pile", 31.4, 1.0, 12.4, 50], ["salt_pile", 33.3, 1.0, 12.1, 110], ["harbour_crane", 36.2, 1.0, 12.4, 0], ["street_lamp", 24.5, 1.0, 13.4, 180], ["banner_pole", 24.6, 1.0, 5.4, 0], ["cargo_open", 26.8, 1.0, 12.6, 0],
	# the headland with the light, the beach
	["lighthouse", 1.6, 2.1, 1.6, 0], ["cottage", 6.2, -9.0, 2.4, 0], ["boat_on_stocks", 3.6, -9.0, 7.6, 14], ["rowboat", 6.6, -9.0, 9.6, 24], ["net_rack", 0.4, -9.0, 6.4, 10], ["big_anchor", 6.9, -9.0, 5.2, 0], ["rope_coil", 7.5, -9.0, 5.9, 0], ["olive", 7.9, -9.0, -0.4, 0], ["olive_old", -1.6, -9.0, 3.6, 80], ["cypress", 3.7, -9.0, -0.6, 0], ["cypress_young", 2.9, -9.0, -1.2, 0], ["fire_basket", 8.2, -9.0, 8.4, 0],
	["white_rocks", -3.4, 0.6, 5.0, 0], ["white_rocks", -4.6, 0.0, 2.6, 120], ["white_rocks", -2.0, 0.1, 6.8, 40], ["white_rocks", -5.0, 0.0, -0.4, 200], ["white_rocks", 7.0, -0.5, 13.0, 60], ["white_rocks", -1.6, -0.5, 10.8, 200], ["white_rocks", 38.9, -0.1, 13.7, 20], ["white_rocks", 40.9, 0.2, 13.4, 100], ["white_rocks", 43.0, 0.2, 13.6, 230], ["white_rocks", 1.0, 1.0, 5.3, 10], ["white_rocks", -1.1, 0.9, 5.7, 150], ["white_rocks", 3.0, 1.0, 5.1, 260],
	["scrub", 4.2, -9.0, 4.4, 0], ["scrub", -0.4, -9.0, 4.4, 70], ["scrub", 8.0, -9.0, 4.0, 30], ["scrub", 2.6, -9.0, 4.6, 140], ["scrub", -2.4, -9.0, 1.6, 200],
	# the hill behind: near houses whole, those further up as plain rows
	["townhouse_row", 9.8, -9.0, -4.0, 0], ["townhouse_far", 19.0, -9.0, -4.8, 0], ["townhouse_far", 29.8, -9.0, -5.4, 0], ["townhouse_far", 13.0, -9.0, -10.2, 0], ["bell_tower", 21.0, -9.0, -10.6, 0], ["townhouse_far", 28.4, -9.0, -11.8, 0], ["townhouse_far", 40.6, -9.0, -7.0, 0], ["townhouse_far", 1.6, -9.0, -9.2, 0], ["townhouse_far", 40.0, -9.0, -14.0, 0], ["townhouse_far", 17.6, -9.0, -16.4, 0], ["townhouse_far", 5.6, -9.0, -16.0, 0], ["townhouse_far", 29.0, -9.0, -18.6, 0],
	["cottage", 41.0, -9.0, -1.0, 0], ["merchant_house", 42.4, -9.0, 5.6, 0], ["townhouse_far", 50.0, -9.0, 1.0, 0], ["townhouse_far", 52.0, -9.0, -6.0, 0],
]
const BOATS: Array[Array] = [["sail_boat", 15.2, 14.9, 4], ["rowboat", 14.6, 12.4, 8], ["rowboat", 22.6, 12.8, 82], ["buoy", 5.4, 15.6, 0], ["buoy", 21.0, 17.4, 0], ["sail_boat", -7.5, 13.5, 200]]

var low: bool = false
var hour: float = 0.5
var picture: Picture
var eye: Eye = Eye.new()
var cuts: Cuts = Cuts.new()              ## buildings that open a window
var crowns: Cuts = Cuts.new()            ## trees: only asked
var sun: DirectionalLight3D = DirectionalLight3D.new()
var motes: MultiMeshInstance3D
var units: Array[Unit] = []
var raised: bool = false
var _bridge: Array[Node3D] = []          ## the leaf with its beams, and the winch that works it
var _boats: Array[Node3D] = []
var _mill: Node3D
var _drag: bool = false
var _lamps: Array = []                   ## every flame of the map: [place, strength]


func _ready() -> void:
	Kit.open_elsewhere()                                             # 1. the textures
	picture = Picture.new()                                          # 2. the picture: 3D lines, glow, colours, phone rules
	picture.phone = Picture.on_phone()
	add_child(picture)
	picture.setup()
	Kit.sun_and_sky(picture.world, sun, Environment.new())           # 3. sky and sun
	for p: Array in PIECES:
		_lamps.append_array(Kit.fires(p[0], _place(p), p[4]))
	_ground()                                                        # 4. land and sea
	for p: Array in PIECES:                                          # 5. pieces
		var n: Node3D = _put(p[0], _place(p), p[4])
		if p[0] in ["drawbridge", "bridge_winch"]:
			_bridge.append(n)
		elif p[0] == "salt_mill":
			_mill = n
	for b: Array in BOATS:
		_boats.append(_put(b[0], Vector3(b[1], LEVEL - (0.05 if b[0] != "buoy" else 0.0), b[2]), b[3]))
	for i: int in range(54):                                         # cypresses and olives round the houses, sown by a rule
		var x: float = -1.0 + 1.10 * float(i) + 1.1 * sin(float(i) * 2.4)
		var z: float = [-2.0, -7.6, -13.4, -21.0][i % 4] - 1.6 * absf(sin(float(i) * 1.9))
		if x > 9.0 and x < 37.0 and z > -3.0:
			z -= 5.0
		_put(["olive", "olive_old", "cypress", "cypress_young", "olive_old"][i % 5], Vector3(x, height(x, z) - 0.05, z), float(i) * 47.0)
	for i: int in range(20):                                         # scrub on open ground
		var x: float = 37.8 + 13.0 * absf(sin(float(i) * 1.7)) if i % 2 == 0 else 1.0 + 2.0 * float(i)
		var z: float = 11.0 - 0.84 * float(i) if i % 2 == 0 else -6.4 - 6.0 * absf(sin(float(i) * 2.9))
		_put("scrub", Vector3(x, height(x, z), z), float(i) * 71.0)
	for u: Array in [["elias", 15.4, 1.0, 8.5, false], ["guard_riverna", 22.4, 1.02, 7.6, false], ["guard_riverna", 11.6, 0.02, 12.2, false], ["knight_riverna", 13.4, 1.0, 8.4, false], ["enemy_soldier", 27.4, 1.0, 8.4, true], ["enemy_soldier", 17.4, 2.0, 4.5, true], ["enemy_armor", 27.0, 1.0, 0.6, true]]:
		var f: Unit = Unit.new()                                     # 6. figures, one metre tall
		picture.world.add_child(f)
		f.setup(u[0], String(u[0]).begins_with("enemy"), u[4])
		f.position = Vector3(u[1], float(u[2]) + 0.02, u[3])
		units.append(f)
	motes = Kit.motes(400)                                           # 7. dust in the light
	picture.world.add_child(motes)
	picture.world.add_child(eye)
	eye.limits = Rect2(3, 2, 31, 13)
	get_window().size_changed.connect(_fit)
	_fit()
	set_hour(0.5)
	eye.look(Vector3(17.0, 1.2, 7.4), 47.0, true)


func _place(p: Array) -> Vector3:
	return Vector3(p[1], height(p[1], p[3]) - 0.02 if float(p[2]) < -8.0 else p[2], p[3])


func _put(id: String, at: Vector3, yaw: float) -> Node3D:
	var n: Node3D = Kit.part(id, at, yaw, cuts, crowns)
	picture.world.add_child(n)
	Kit.warm(n, _lamps)
	return n


# --- the land ------------------------------------------------------------------------------------------------------------------

## Height of the ground, also below the water: a quay, a terrace, the channel, a beach, a headland of white rock, hills behind.
func height(x: float, z: float) -> float:
	var hill: float = 1.35 * smoothstep(-1.0, -9.0, z) + 2.2 * smoothstep(-6.0, -20.0, z) + 5.0 * smoothstep(-18.0, -70.0, z) + 1.3 * smoothstep(37.0, 46.0, x) + 4.0 * smoothstep(44.0, 90.0, x)
	var bed: float = -1.45 - 0.05 * clampf(z - 10.0, 0.0, 40.0)
	if x > 20.9 and x <= 24.1 and z > -1.2:                           # the channel of the salt works: walls on both sides
		return bed
	if x > 24.1:                                                     # the salt works
		return QUAY - 0.05 + maxf(hill, 0.0) * smoothstep(1.5, -2.0, z) + 1.3 * smoothstep(37.4, 46.0, x) if z < 13.9 else bed
	if x >= 9.1:                                                     # the quay and the terrace above it
		if z > 9.9:
			return bed
		return QUAY - 0.05 if z > 5.8 else TOWN - 0.05 + hill
	# the beach and the headland
	var rough: float = 0.10 * sin(x * 1.7 + 1.3 * sin(z * 1.1)) * sin(z * 1.5 + 0.7)
	var sand: float = clampf(1.0 - 0.24 * (z - 6.0) + 0.5 * rough, bed, 1.0)
	var away: float = Vector2((x - 1.5) * 0.92, z - 1.2).length()
	var rock: float = lerpf(-1.8, 2.2, smoothstep(8.2, 4.4, away + 0.9 * sin(x * 0.9 + z * 0.7) + rough * 3.0))
	var back: float = lerpf(bed, TOWN + hill, smoothstep(-6.0, 0.0, x - 2.5 * sin(z * 0.13)))
	var y: float = maxf(sand if x > 0.0 else lerpf(sand, bed, smoothstep(0.0, -5.0, x)), rock)
	if z < 6.0:
		y = maxf(y, lerpf(minf(y, 1.0), TOWN + 0.6 * rough, smoothstep(6.0, 3.6, z)) if x > 0.0 else y)
	return lerpf(y, back, smoothstep(-0.5, -4.0, z))


## What lies on a spot: alpha 1 = bare rock, sand or a street, 0 = scrub.
func ground(x: float, z: float) -> Color:
	var y: float = height(x, z)
	var slope: float = absf(height(x + 0.4, z) - y) + absf(height(x, z + 0.4) - y)
	var sand: Color = Color(0.80, 0.72, 0.55, 1.0)
	if x < 9.2 and z > 5.0 and slope < 0.32 or y < -0.2:
		return sand
	if x >= 9.0 and z > -0.4 and z < 14.0 and x < 37.6:
		return Color(0.74, 0.68, 0.55, 1.0)
	var dry: Color = Color(0.60, 0.55, 0.36).lerp(Color(0.47, 0.49, 0.29), 0.5 + 0.5 * sin(x * 0.31 + 1.7 * sin(z * 0.23)))      # straw and herbs of a hot slope
	return Color(dry.lerp(Color(0.80, 0.77, 0.69), smoothstep(0.22, 0.42, slope)), smoothstep(0.22, 0.42, slope))


func _ground() -> void:
	var near_: Rect2 = Rect2(-9, -12, 56, 32)
	picture.world.add_child(Kit.land(near_, 0.25, height, ground, Rect2(), _lamps))
	picture.world.add_child(Kit.land(Rect2(-60, -130, 190, 170), 2.0, height, ground, near_))
	var posts: Array = [Vector3(10.8, 13.9, 0.12), Vector3(12.4, 13.9, 0.12), Vector3(10.8, 12.5, 0.12), Vector3(12.4, 12.5, 0.12), Vector3(14.0, 13.9, 0.12), Vector3(15.4, 13.9, 0.12), Vector3(16.5, 13.9, 0.12), Vector3(17.2, 13.4, 0.12), Vector3(7.0, 13.0, 0.8), Vector3(-1.6, 10.8, 0.8)]
	for b: Array in BOATS:
		if b[0] != "buoy":
			posts.append(Vector3(b[1], b[2], 0.45))
	var lime: Color = Color("#f3eee2")
	var stone: Color = Color("#c8bfa8")
	picture.world.add_child(Kit.sea(Rect2(-20, -6, 64, 38), LEVEL, height, posts, _lamps, [      # plain blocks: what the water throws back
		[Rect2(9, 6, 12, 4), -2.0, 1.0, stone], [Rect2(9, -1, 12, 7), 1.0, 2.0, stone], [Rect2(24, -1, 14, 15), -2.0, 1.0, stone], [Rect2(9.1, 1.6, 3, 2), 2.0, 5.6, lime], [Rect2(13.5, -0.2, 6.6, 2.8), 2.0, 6.2, lime],
		[Rect2(15.1, 6.0, 4, 1), 1.0, 3.2, lime], [Rect2(24.7, 1.5, 3, 3), 1.0, 3.8, lime], [Rect2(0.7, 0.7, 1.8, 1.8), 2.0, 8.6, lime], [Rect2(13, -8, 14, 3), 3.0, 8.5, lime], [Rect2(11.0, 6.1, 1.8, 0.9), 1.0, 2.9, Color("#d79a3c")], [Rect2(9.0, 6.1, 1.8, 0.9), 1.0, 2.9, Color("#4f93b4")]]))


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


## 跳ね橋: the winch and the leaf follow one number.
func raise(up: bool, seconds: float = 2.4) -> void:
	raised = up
	var show: Callable = func(k: float) -> void:
		for n: Node3D in _bridge:
			Kit.gear(n, k)
	if seconds <= 0.0:
		show.call(1.0 if up else 0.0)
	else:
		create_tween().tween_method(show, Kit.geared(_bridge[0]), 1.0 if up else 0.0, seconds).set_trans(Tween.TRANS_SINE)
	var guard: Unit = units[1]                                       # who stands on the leaf walks to the nearer bank first
	if up:
		guard.go(Vector3(20.6, QUAY + 0.04, 7.6), 0.5)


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
	Look.set_all("haze_from", reach + 12.0)
	Kit.motes_round(motes, eye.at, reach)
	Kit.spin(_mill, delta, 1.0 - 0.6 * float(Look.now["calm"]))
	var t: float = float(Time.get_ticks_msec()) * 0.001
	for b: Node3D in _boats:                                         # boats ride on the swell
		b.position.y = LEVEL - 0.05 + 0.022 * sin(t * 0.9 + b.position.x * 1.7)
		b.rotation.z = 0.018 * sin(t * 0.7 + b.position.x)
	var figures: Dictionary = {}                                     # 9. whatever really hides a figure opens a window there
	var under: PackedVector4Array = PackedVector4Array()
	var eye_at: Vector3 = eye.camera.global_position
	for u: Unit in units:
		figures[u] = u.position
		if crowns.behind(u.position, eye_at) != "" and under.size() < 6:
			under.append(Vector4(u.position.x, u.position.y + 0.55, u.position.z, 0.95))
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
			KEY_R: raise(not raised)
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
