extends Node
## 部品箱の見本「森の古門の防衛路」（仮題）: a second, different map, a road below an old gate that is held against the marsh, made only with
## stage/kit.gd. Read this file to see how the pieces, the land and the water are used; nothing of the sample map is needed for it.
## Keys: 1 2 3 morning, noon, night / R ice / F lamp and root bridge / H cut / L light mode / wheel and drag to look round.

const Look := preload("res://scenes/biome_06_sylvarain_hd2d_duet/stage/look.gd")
const Kit := preload("res://scenes/biome_06_sylvarain_hd2d_duet/stage/kit.gd")
const Cuts := preload("res://scenes/biome_06_sylvarain_hd2d_duet/stage/cuts.gd")
const Eye := preload("res://scenes/biome_06_sylvarain_hd2d_duet/stage/eye.gd")
const Picture := preload("res://scenes/biome_06_sylvarain_hd2d_duet/stage/picture.gd")
const Unit := preload("res://scenes/biome_06_sylvarain_hd2d_duet/play/unit.gd")

const LEVEL: float = -0.06                             ## the water
const WALK: float = 0.06                               ## boardwalks lie so high
const TOP: float = 1.02                                ## paving of the terrace
## piece, x, height, z, degrees. A height of -9 means: on the land as it lies there.
const PIECES: Array[Array] = [
	# the terrace with its wall, the stairs and the old gate
	["terrace_wall", 10.5, 1.0, 6.0, 0], ["terrace_wall", 16.5, 1.0, 6.0, 0], ["terrace_corner", 6.5, 1.0, 6.0, 0], ["stairs_2", 13.5, 0.0, 6.0, 0], ["terrace_wall", 20.5, 1.0, 6.0, 0], ["old_gate", 13.5, TOP, 5.2, 0],
	["paving_4x4", 8.5, 1.0, 4.0, 0], ["paving_4x4", 12.5, 1.0, 4.0, 0], ["paving_4x4", 16.5, 1.0, 4.0, 0], ["paving_4x4", 12.5, 1.0, 0.0, 0], ["paving_4x4", 8.5, 1.0, 0.0, 0], ["paving_4x4", 16.5, 1.0, 0.0, 0], ["paving_4x4", 20.5, 1.0, 4.0, 0], ["paving_4x4", 20.5, 1.0, 0.0, 0],
	["elven_lodge", 18.6, TOP, 1.6, 0], ["moon_tower", 8.4, TOP, 1.3, 0], ["covered_walk", 13.2, TOP, -1.1, 0], ["moon_spring", 13.4, TOP, 1.5, 0],
	["crystal_lamp", 11.9, TOP, 5.5, 180], ["crystal_lamp", 15.1, TOP, 5.5, 0], ["crystal_lamp_double", 10.9, TOP, 0.6, 0], ["banner_pole", 7.1, TOP, 5.4, 0], ["banner_pole", 19.6, TOP, 5.4, 0], ["stone_bench", 16.6, TOP, 3.9, 0],
	# the road below: leaf shields towards the marsh, the archers' look-out at its west end
	["lookout", 2.6, 0.0, 6.4, 0], ["palisade", 9.6, 0.0, 10.6, 0], ["palisade", 12.8, 0.0, 10.9, 0], ["palisade", 16.6, 0.0, 10.5, 0], ["bow_rack", 8.2, 0.0, 6.9, 0], ["stele_group", 17.8, 0.0, 6.9, 0], ["root_fence", 4.4, -9.0, 11.2, 20],
	["crystals", 18.9, 0.0, 10.4, 0], ["moss_rocks", 7.0, -9.0, 7.0, 0], ["fallen_log", 1.2, -9.0, 10.6, 20],
	# the stream: a bow bridge on the road, the hidden root bridge up to the eastern bank
	["bow_bridge", 23.4, 0.0, 9.3, 0], ["root_bridge", 23.4, 0.0, 6.4, 0], ["fog_lamp", 21.35, 0.0, 7.5, 0], ["mist_veil", 23.4, 0.0, 5.6, 0], ["waterfall", 23.4, 0.0, 3.4, 0], ["lookout_tree", 27.6, 1.0, 3.4, 0], ["root_arch_low", 27.2, 1.0, 7.0, 0],
	["moss_rocks", 21.7, 0.0, 5.1, 30], ["moss_rocks", 25.3, 0.2, 7.9, 100], ["crystal_lamp", 25.5, 1.0, 5.4, 180],
	# the marsh: boardwalks, boats, the shallows that can be frozen
	["boardwalk_2x4", 6.0, WALK, 13.6, 0], ["boardwalk_4x2", 9.0, WALK, 14.6, 0], ["boardwalk_2x4", 18.6, WALK, 13.4, 0], ["lantern_post", 5.0, 0.0, 15.4, 0], ["lantern_post", 19.7, 0.0, 15.3, 180], ["ice_mark", 11.6, -9.0, 11.6, 8],
	["ice_sheet", 13.0, 0.0, 14.0, 0], ["ice_sheet", 15.7, 0.0, 13.9, 90], ["leaf_boat", 3.9, LEVEL - 0.02, 14.0, 80], ["leaf_boat", 20.6, LEVEL - 0.02, 14.2, 100],
	["reeds", 14.6, -9.0, 11.55, 0], ["reeds", 20.6, -0.08, 11.6, 10], ["reeds", 3.4, -0.08, 12.2, -20], ["reeds", 24.6, -0.08, 12.6, 30], ["reeds", 12.6, -0.08, 18.4, 0], ["reeds", 1.0, -0.08, 14.6, 0], ["reeds", 27.0, -0.08, 14.0, 0],
	["lilies", 3.0, LEVEL, 17.0, 0], ["lilies", 22.6, LEVEL, 13.4, 60], ["lilies", 15.4, LEVEL, 18.4, 120], ["lilies", 24.0, LEVEL, 16.6, 200], ["lilies", 7.6, LEVEL, 18.8, 260], ["lilies", -1.0, LEVEL, 18.4, 30],
	# the wood
	["ancient_grand", 12.8, 1.0, -6.4, 0], ["ancient_tree", 4.0, -9.0, -3.2, 40], ["ancient_leaning", 21.6, -9.0, -3.4, 0], ["ancient_tree", 28.6, -9.0, 0.4, 120], ["ancient_leaning", -3.4, -9.0, 2.0, 200], ["ancient_tree", 32.0, -9.0, 7.4, 220], ["ancient_leaning", -6.8, -9.0, 8.6, 80],
	["maple", 5.6, -9.0, 1.6, 0], ["maple_low", 20.4, 1.0, -0.2, 0], ["maple", 30.0, -9.0, 5.0, 90], ["maple_low", -0.4, -9.0, 8.8, 60], ["moon_trees", 24.6, 1.0, 0.6, 0], ["moon_tree", 0.4, -9.0, 3.4, 60], ["moon_tree", 17.0, 1.0, -4.0, 0], ["moon_trees", 30.6, -9.0, 8.4, 0],
	["mushrooms", 7.6, -9.0, 8.4, 0], ["stump", 1.6, -9.0, 9.6, 0],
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
var beams: MeshInstance3D
var flies: MultiMeshInstance3D
var frozen: bool = false
var lit: bool = false
var _ice: Array[Node3D] = []
var _way: Array[Node3D] = []             ## the great lamp, the roots it wakes, the mist it clears
var _boats: Array[Node3D] = []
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
	_ground()                                                        # 4. land and water
	for p: Array in PIECES:                                          # 5. pieces
		var n: Node3D = _put(p[0], _place(p), p[4])
		if p[0] == "ice_sheet":
			_ice.append(n)
		elif p[0] in ["fog_lamp", "root_bridge", "mist_veil"]:
			_way.append(n)
		elif p[0] == "leaf_boat":
			_boats.append(n)
	for i: int in range(46):                                         # the wood all round, sown by a rule
		var a: float = deg_to_rad(-100.0 + 200.0 * float(i) / 45.0)
		var far: float = [21.0, 27.0, 34.0][i % 3] + 2.5 * sin(float(i) * 2.1)
		var x: float = 13.0 + sin(a) * far
		var z: float = 5.0 - cos(a) * far * 0.9
		_put("ancient_far", Vector3(x, height(x, z) - 0.1, z), float(i) * 47.0)
	for i: int in range(150):                                        # ferns and shrubs in the wood, never on a way
		var x: float = -9.0 + 44.0 * fmod(float(i) * 0.6180, 1.0)
		var z: float = -9.0 + 20.0 * fmod(float(i) * 0.7548 + 0.3, 1.0)
		if height(x, z) < 0.12 or x > 5.0 and x < 29.0 and z > -2.4 or x > -0.6 and x < 5.0 and z > 3.6 and z < 10.0:
			continue
		_put("shrubs" if i % 4 == 0 else "ferns", Vector3(x, height(x, z), z), float(i) * 71.0)
	picture.world.add_child(Kit.canopy(Rect2(-14, 0, 40, 34), 1500))   # spots of sun and shade on stone and moss
	beams = Kit.beams([[Vector3(13.6, 1, 4.6), 0.6, 11.0], [Vector3(14.4, 1, 4.9), 0.3, 11.0], [Vector3(10.2, 0, 8.6), 0.5, 10.0], [Vector3(18.6, 0, 9.2), 0.5, 10.0], [Vector3(6.0, 0, 13.0), 0.5, 10.0], [Vector3(3.2, 0, 8.2), 0.4, 10.0], [Vector3(24.8, 1, 4.6), 0.5, 11.0]])
	picture.world.add_child(beams)
	for u: Array in [["elias", 13.6, 0.02, 8.6, false], ["guard_sylvarain", 9.5, 0.02, 9.6, false], ["guard_sylvarain", 16.4, 0.02, 9.5, false], ["knight_sylvarain", 11.5, 0.02, 8.5, false], ["guard_sylvarain", 2.6, 1.08, 6.0, false], ["guard_sylvarain", 23.4, 0.64, 9.4, false], ["guard_sylvarain", 9.5, 1.02, -0.7, false], ["enemy_soldier", 6.0, 0.08, 12.6, false], ["enemy_armor", 6.4, 0.08, 14.9, false], ["enemy_soldier", 18.4, 0.08, 12.5, true], ["enemy_boss", 18.8, 0.08, 14.6, true]]:
		var f: Unit = Unit.new()                                     # 6. figures, one metre tall
		picture.world.add_child(f)
		f.setup(u[0], String(u[0]).begins_with("enemy"), u[4])
		f.position = Vector3(u[1], float(u[2]) + 0.02, u[3])
		units.append(f)
	motes = Kit.motes(400)                                           # 7. dust in the light, light insects at night
	picture.world.add_child(motes)
	picture.world.add_child(eye)
	flies = Kit.fireflies(90, Vector3(13.0, 0.9, 12.0), Vector3(30.0, 1.8, 14.0))
	picture.world.add_child(flies)
	eye.limits = Rect2(3, 1, 24, 14)
	get_window().size_changed.connect(_fit)
	_fit()
	set_hour(0.5)
	eye.look(Vector3(13.6, 0.9, 7.2), 50.0, true)


func _place(p: Array) -> Vector3:
	return Vector3(p[1], height(p[1], p[3]) - 0.02 if float(p[2]) < -8.0 else p[2], p[3])


func _put(id: String, at: Vector3, yaw: float) -> Node3D:
	var n: Node3D = Kit.part(id, at, yaw, cuts, crowns)
	picture.world.add_child(n)
	Kit.warm(n, _lamps)
	return n


# --- the land ------------------------------------------------------------------------------------------------------------------

## Height of the ground, also below the water: the marsh in the south, the road, the terrace, a stream between two banks, the wood behind.
func height(x: float, z: float) -> float:
	var soft: float = 0.12 * sin(x * 0.9 + 1.4 * sin(z * 0.7)) * sin(z * 0.8 + 0.5)
	var up: float = 1.0
	if x < 6.6:                                                      # west of the wall the ground climbs slowly
		up = smoothstep(6.0, 0.6, z + soft * 3.0)
	elif x > 25.0:
		up = smoothstep(9.4, 7.6, z + soft * 3.0)
	elif z > 5.7:
		up = 0.0
	var wood: float = 0.9 * smoothstep(-2.0, -12.0, z) + 0.7 * smoothstep(29.0, 37.0, x) + 0.7 * smoothstep(0.0, -8.0, x) * smoothstep(9.0, 4.0, z)
	var y: float = up - 0.02 + wood
	if z < -2.2 or x < 4.6 or x > 28.0:
		y += soft
	if z < 11.0:                                                     # the road never dips under the water
		y = maxf(y, 0.02 + 0.3 * soft)
	var coast: float = 11.5 + 0.45 * sin(x * 0.55 + 0.6) + 0.25 * sin(x * 1.3) - 2.2 * smoothstep(24.5, 30.0, x) - 1.4 * smoothstep(1.0, -6.0, x)
	var shallow: float = 0.30 if x > 9.0 and x < 18.0 and z < 17.0 else 0.62      # the shallows between the boardwalks
	var out: float = z - coast
	y = minf(y, lerpf(y, -shallow, smoothstep(-0.25, 0.55, out)))
	y -= 0.40 * smoothstep(5.8, 8.0, out)
	var isle: float = Vector2((x - 1.4) / 2.4, (z - 19.4) / 1.3).length()
	y = maxf(y, 0.16 - 1.1 * smoothstep(0.5, 1.35, isle + soft))
	var bed: float = 23.4 + 0.25 * sin(z * 0.8)                       # the stream
	if z > -8.0 and z < 14.0:
		var fall: float = 0.72 if z < 3.4 else -0.42
		y = lerpf(minf(y, fall), y, smoothstep(1.05, 1.55, absf(x - bed)))
	return y


## What grows on a spot: alpha 1 = bare earth, silt or a trodden way, 0 = moss.
func ground(x: float, z: float) -> Color:
	var y: float = height(x, z)
	var soft: float = 0.5 + 0.5 * sin(x * 0.7 + 1.9 * sin(z * 0.5))
	if y < -0.04:
		return Color(0.56, 0.57, 0.415, 1.0)
	var way: float = smoothstep(1.35, 0.75, absf(z - 8.7 - 0.35 * sin(x * 0.42))) * smoothstep(-2.0, 1.0, x) * smoothstep(30.0, 27.0, x)
	way = maxf(way, smoothstep(1.3, 0.7, absf(x - 13.5)) * smoothstep(6.4, 7.4, z) * smoothstep(9.0, 8.0, z))
	for w: float in [6.0, 18.6]:                                      # down to the boardwalks
		way = maxf(way, smoothstep(1.2, 0.7, absf(x - w)) * smoothstep(8.4, 9.2, z))
	var moss: Color = Color(0.300, 0.400, 0.170).lerp(Color(0.250, 0.375, 0.185), soft)
	return Color(moss.lerp(Color(0.420, 0.385, 0.270), way * 0.85), way * 0.8)


func _ground() -> void:
	var near_: Rect2 = Rect2(-10, -10, 46, 34)
	picture.world.add_child(Kit.land(near_, 0.25, height, ground, Rect2(), _lamps))
	picture.world.add_child(Kit.land(Rect2(-60, -80, 150, 130), 2.0, height, ground, near_))
	var posts: Array = [Vector3(3.9, 14.0, 0.35), Vector3(20.6, 14.2, 0.35)]
	for q: Vector2 in [Vector2(5.1, 13.0), Vector2(5.1, 15.4), Vector2(6.9, 13.0), Vector2(6.9, 15.4), Vector2(8.2, 15.5), Vector2(10.8, 15.5), Vector2(17.7, 13.0), Vector2(17.7, 15.2), Vector2(19.5, 13.0), Vector2(19.5, 15.2)]:
		posts.append(Vector3(q.x, q.y, 0.07))
	var wall: Color = Color("#cfd4c6")
	var lime: Color = Color("#eceee4")
	picture.world.add_child(Kit.sea(Rect2(-14, -8, 52, 40), LEVEL, height, posts, _lamps, [      # plain blocks: what the water throws back
		[Rect2(6.5, 1, 15.6, 5), 0.0, 1.0, wall], [Rect2(16.0, -0.4, 5.6, 2.6), 1.0, 4.4, lime], [Rect2(7.2, 0.2, 2.4, 2.4), 1.0, 6.4, lime], [Rect2(12.3, 5.0, 2.4, 0.5), 1.0, 4.0, lime],
		[Rect2(-12, -12, 50, 4), 1.0, 14.0, Color("#33502c")], [Rect2(1.2, 3.0, 2.0, 2.0), 0.0, 10.0, Color("#3c5230")]]))


# --- what the keys do ----------------------------------------------------------------------------------------------------------

func set_hour(h: float) -> void:
	hour = h
	Look.set_hour(h)                                                 # 8. the hour: one call for every material
	Look.set_all("lamp_light", (Look.now["lamp"] as Vector3) * float(Look.now["lamp_power"]))
	Kit.turn(sun)
	(motes.material_override as ShaderMaterial).set_shader_parameter("amount", Look.now["mote_amount"])
	flies.visible = float(Look.now["fly_k"]) > 0.01
	picture.grade(Look.now)
	for u: Unit in units:
		u.face_sun(Look.now["sun_dir"])


## 湿原の氷結: the shallows between the boardwalks. Nobody stands on them in this small map; the sample map shows who has to leave when it melts.
func freeze(on: bool, seconds: float = 1.6) -> void:
	frozen = on
	_move(_ice, on, seconds)


## 霧払いの結晶灯: the great lamp, the roots that lift themselves and the mist follow one number.
func light(on: bool, seconds: float = 2.2) -> void:
	lit = on
	_move(_way, on, seconds)


func _move(what: Array[Node3D], on: bool, seconds: float) -> void:
	var show: Callable = func(k: float) -> void:
		for n: Node3D in what:
			Kit.gear(n, k)
	if seconds <= 0.0:
		show.call(1.0 if on else 0.0)
	else:
		create_tween().tween_method(show, Kit.geared(what[0]), 1.0 if on else 0.0, seconds).set_trans(Tween.TRANS_SINE)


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
	var t: float = float(Time.get_ticks_msec()) * 0.001
	for b: Node3D in _boats:                                         # boats rock a little
		b.position.y = LEVEL - 0.02 + 0.010 * sin(t * 0.9 + b.position.x * 1.7)
		b.rotation.z = 0.010 * sin(t * 0.7 + b.position.x)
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
			KEY_R: freeze(not frozen)
			KEY_F: light(not lit)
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
