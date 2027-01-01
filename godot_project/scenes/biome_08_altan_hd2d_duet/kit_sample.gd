extends Node
## 部品箱の見本「夏営地の水場と車陣」（仮題）: a second, different map, a summer camp on two terraces behind a ring of carts, a river with a watering place and a ford
## east of it, made only with stage/kit.gd. Read this file to see how the pieces, the land, the river, the tall grass, the fire and the herd are used;
## nothing of the sample map is needed for it.
## Keys: 1 2 3 morning, noon, dusk / R fire in the grass / F herd / G wind / H cut / L light mode / wheel and drag to look round.

const Look := preload("res://scenes/biome_08_altan_hd2d_duet/stage/look.gd")
const Kit := preload("res://scenes/biome_08_altan_hd2d_duet/stage/kit.gd")
const Cuts := preload("res://scenes/biome_08_altan_hd2d_duet/stage/cuts.gd")
const Eye := preload("res://scenes/biome_08_altan_hd2d_duet/stage/eye.gd")
const Picture := preload("res://scenes/biome_08_altan_hd2d_duet/stage/picture.gd")
const Wind := preload("res://scenes/biome_08_altan_hd2d_duet/stage/wind.gd")
const Burn := preload("res://scenes/biome_08_altan_hd2d_duet/stage/burn.gd")
const Herd := preload("res://scenes/biome_08_altan_hd2d_duet/stage/herd.gd")
const Unit := preload("res://scenes/biome_08_altan_hd2d_duet/play/unit.gd")

const LEVEL: float = -0.30                             ## the river
const WIDE: int = 34                                   ## the part of the plain that people fight on
const DEEP: int = 19
## The river, from north to south: x, z, half its width.
const COURSE: Array[Array] = [[58, -300, 6.0], [88, -220, 5.5], [86, -170, 5.0], [72, -126, 4.5], [60, -92, 4.0], [51, -64, 3.4], [43, -42, 3.0], [36, -26, 2.8], [31, -14, 2.6], [28.4, -6, 2.5], [27.2, 0, 2.4], [26.6, 5, 2.4], [26.1, 9, 2.6], [25.8, 12, 2.8], [26.4, 16, 2.6], [28.2, 21, 2.6], [31.5, 28, 3.0], [38, 40, 3.5], [48, 58, 4.0]]
## Fields of tall grass. The one that burns is BURNS.
const FIELDS: Array[Rect2] = [Rect2(4.0, 13.5, 6.0, 3.5), Rect2(13.0, 13.0, 7.0, 4.0), Rect2(29.6, 5.6, 4.4, 2.6), Rect2(-9.0, 1.0, 5.5, 6.0), Rect2(-8.0, 14.5, 7.5, 6.0), Rect2(30.5, 14.0, 8.0, 5.5), Rect2(3.0, 20.0, 9.0, 5.0), Rect2(15.5, 20.5, 7.5, 5.0), Rect2(-9.0, -9.5, 9.0, 6.0), Rect2(36.0, 4.0, 6.0, 6.0)]
const BURNS: Rect2i = Rect2i(13, 13, 7, 4)
const FENCES: Array[String] = ["palisade_4"]
## piece, x, height, z, degrees. A height of -9 means: on the land as it lies there.
const PIECES: Array[Array] = [
	# the lower terrace, one metre up, with the way up between its banks
	["bank_corner", 5.0, 1.0, 7.0, 0], ["bank", 9.0, 1.0, 7.0, 0], ["bank", 16.0, 1.0, 7.0, 0], ["bank", 20.0, 1.0, 7.0, 0], ["bank", 5.0, 1.0, 3.0, -90], ["bank", 5.0, 1.0, -1.0, -90],
	# the upper terrace, of dry rock
	["rock_step_corner", 8.0, 2.0, 3.0, 0], ["rock_step", 12.0, 2.0, 3.0, 0], ["rock_step", 19.0, 2.0, 3.0, 0], ["rock_step", 8.0, 2.0, -1.0, -90],
	# the camp
	["ger_camp", 13.9, 2.0, -1.0, 0], ["ger_plain", 20.3, -9.0, -2.4, 0], ["ger_small", 6.5, 1.0, 1.0, 0], ["ger_russet", 24.0, -9.0, -6.6, 0], ["ger_blue", 7.4, -9.0, -6.4, 0],
	["horsehair_standards", 10.0, 2.0, 1.75, 0], ["flag_great", 18.2, 2.0, 2.4, 0], ["streamers", 19.9, 2.0, 1.3, 0], ["flag_great", 13.0, -9.0, -6.6, 0],
	# 車陣: carts and palisades behind the edge of the lower terrace
	["ger_cart", 9.3, 1.0, 5.0, 0], ["palisade_4", 16.0, 1.0, 6.72, 0], ["palisade_4", 20.0, 1.0, 6.72, 0], ["steppe_cart", 21.2, 1.0, 5.0, 176], ["hearth", 18.3, 1.0, 5.0, 0], ["watchtower", 22.3, -9.0, 1.6, 0],
	["flag_horse", 5.5, 1.0, 6.45, 0], ["flag_sun", 11.1, 1.0, 6.5, 0], ["flag_feather", 13.9, 1.0, 6.5, 0], ["flag_wind", 22.3, -9.0, 6.4, 0],
	# at the foot of the terrace: awning, racks, the second cart
	["awning", 7.0, 0.0, 8.9, 0], ["hide_frame", 9.3, 0.0, 7.75, 0], ["meat_rack", 17.0, 0.0, 8.0, 0], ["steppe_cart_empty", 20.0, 0.0, 8.6, 8],
	# the watering place and the pens on both sides of the ford
	["hitch_rail", 22.4, -9.0, 8.1, 0], ["reeds", 24.0, -0.28, 6.4, 0], ["reeds", 23.9, -0.28, 14.6, 90], ["reeds", 29.0, -0.28, 3.4, 30], ["river_stones", 25.4, -0.36, 14.9, 0], ["river_stones", 27.0, -0.36, 7.2, 60], ["boulders", 29.6, -9.0, 8.9, 20], ["horse_pen", 1.5, 0.0, 11.0, 0], ["horse_pen", 31.5, 0.0, 11.0, 180],
	["campfire_watch", 12.1, 0.0, 15.0, 0], ["campfire_pot", 21.0, 0.0, 12.6, 0], ["stakes", 5.3, 0.0, 9.6, 90], ["stakes", 22.9, -9.0, 10.0, 90],
	# the rocks beyond the river, with a beacon on their shoulder
	["tor_great", 33.4, -0.1, 2.0, 0], ["beacon_lit", 34.75, 1.76, 2.7, 0], ["flag_horse", 31.7, 3.45, 1.3, 0], ["boulder_great", 30.0, -9.0, 3.6, 0], ["scree", 31.6, -9.0, 4.4, 0], ["tor", 40.0, -9.0, -3.0, 0], ["tor", -7.0, -9.0, 9.6, 60], ["boulders", -4.2, -9.0, 9.0, 0], ["boulder_great", 3.4, -9.0, 4.2, 40], ["scree", 3.9, -9.0, 6.0, 90],
	["cairn", -2.2, -9.0, 14.2, 0], ["windbreak", -2.6, -9.0, 7.0, 0], ["rail_fence_long", 27.0, -9.0, -10.5, 0],
	# trees and shrubs at the water, in the north
	["willow", 24.2, -9.0, -2.0, 0], ["willow_small", 30.8, -9.0, -3.6, 80], ["willow", 32.0, -9.0, -8.6, 160], ["willow_small", 27.6, -9.0, -13.6, 0], ["willow", 38.8, -9.0, -18.0, 40], ["willow", 33.4, -9.0, -25.0, 200], ["willow_small", 2.0, -9.0, -2.4, 30], ["willow", -2.6, -9.0, -4.0, 90],
	["shrubs", 2.6, -9.0, 0.6, 0], ["shrub", 23.6, -9.0, 4.2, 0], ["shrub_small", 11.3, -9.0, 7.6, 0], ["shrub", 29.9, -9.0, 13.2, 0], ["shrubs", -4.0, -9.0, 12.0, 90], ["shrub_small", 22.0, -9.0, 15.4, 0], ["shrub", 35.4, -9.0, 8.8, 0], ["herbs", 3.6, -9.0, 9.0, 0], ["herbs", 11.6, -9.0, 12.4, 90], ["herbs", 28.6, -9.0, 15.4, 0],
	# other camps, groves and mountains at the end of the plain
	["ger_far", -9.0, -9.0, -28.0, 0], ["ger_far", 30.0, -9.0, -40.0, 0], ["ger_far", 6.0, -9.0, -70.0, 0], ["ger_far", 62.0, -9.0, -62.0, 0], ["grove_far", 49.0, -9.0, -52.0, 0], ["grove_far", 38.0, -9.0, -36.0, 0], ["grove_far", -20.0, -9.0, -48.0, 0], ["grove_far", 66.0, -9.0, -90.0, 0],
	["summit", 260.0, -14.0, -560.0, 0], ["summit_low", 120.0, -14.0, -600.0, 0], ["summit_low", 420.0, -14.0, -470.0, 0], ["summit", -60.0, -14.0, -640.0, 0], ["summit_low", 560.0, -14.0, -330.0, 0],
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
var wind: Wind = Wind.new()
var burn: Burn = Burn.new()
var herd: Herd = Herd.new()
var burning: bool = false                ## somebody has set the grass alight
var away: bool = false                   ## the herd is in the eastern pen
var _fire_at: float = 0.0
var _drag: bool = false
var _pens: Array[Node3D] = []
var _walls: Array[Node3D] = []           ## palisades
var _grass: Array[ShaderMaterial] = []   ## what parts round people
var _lamps: Array = []                   ## every flame of the map: [place, strength]


func _ready() -> void:
	Kit.open_elsewhere()                                             # 1. the textures, the wind, the picture of what burns
	wind.turn(Vector2.RIGHT, 0.0)
	burn.setup(Vector2i(WIDE, DEEP))
	picture = Picture.new()                                          # 2. the picture: 3D lines, glow, colours, phone rules
	picture.phone = Picture.on_phone()
	add_child(picture)
	picture.setup()
	Kit.sun_and_sky(picture.world, sun, Environment.new())           # 3. sky and sun
	for p: Array in PIECES:
		_lamps.append_array(Kit.fires(p[0], _place(p), p[4]))
	_ground()                                                        # 4. land and river
	for p: Array in PIECES:                                          # 5. pieces
		var n: Node3D = _put(p[0], _place(p), p[4])
		if p[0] == "horse_pen":
			_pens.append(n)
		elif p[0] in FENCES:
			_walls.append(n)
	_growth()                                                        # 6. tall grass, its fire, flowers
	_animals()                                                       # 7. horses and sheep
	for u: Array in [["elias", 15.4, 11.4, false], ["guard_altan", 12.4, 8.6, false], ["knight_altan", 15.6, 5.6, false], ["guard_altan", 15.6, 2.2, false], ["guard_altan", 12.5, 5.5, false], ["guard_altan", 16.5, 14.5, false], ["guard_altan", 11.0, -5.0, false], ["knight_altan", 23.4, 11.2, false], ["enemy_soldier", 6.5, 11.5, false], ["enemy_armor", 8.5, 12.4, false], ["enemy_soldier", 6.5, 14.5, false], ["enemy_boss", 4.5, 11.0, false], ["enemy_soldier", 26.2, 10.6, true]]:
		var f: Unit = Unit.new()                                     # 8. figures, one metre tall
		picture.world.add_child(f)
		f.setup(u[0], String(u[0]).begins_with("enemy"), u[3])
		f.position = Vector3(u[1], maxf(height(u[1], u[2]), LEVEL - 0.16) + 0.02, u[2])
		units.append(f)
	motes = Kit.motes(400)                                           # 9. seeds in the wind
	picture.world.add_child(motes)
	picture.world.add_child(eye)
	eye.limits = Rect2(1, 1, 32, 16)
	get_window().size_changed.connect(_fit)
	_fit()
	set_hour(0.5)
	eye.look(Vector3(15.4, 0.9, 7.8), 50.0, true)


func _place(p: Array) -> Vector3:
	return Vector3(p[1], height(p[1], p[3]) - 0.02 if float(p[2]) == -9.0 else float(p[2]), p[3])


func _put(id: String, at: Vector3, yaw: float) -> Node3D:
	var n: Node3D = Kit.part(id, at, yaw, cuts, crowns)
	picture.world.add_child(n)
	Kit.warm(n, _lamps)
	return n


# --- the land ------------------------------------------------------------------------------------------------------------------

## The middle of the river at this z, and half its width.
func stream(z: float) -> Vector2:
	for i: int in range(1, COURSE.size()):
		if z < COURSE[i][1] or i == COURSE.size() - 1:
			var a: Array = COURSE[i - 1]
			var b: Array = COURSE[i]
			var t: float = clampf((z - a[1]) / (b[1] - a[1]), 0.0, 1.0)
			var before: float = (b[0] - COURSE[maxi(i - 2, 0)][0]) / (b[1] - COURSE[maxi(i - 2, 0)][1]) * (b[1] - a[1])
			var after: float = (COURSE[mini(i + 1, COURSE.size() - 1)][0] - a[0]) / (COURSE[mini(i + 1, COURSE.size() - 1)][1] - a[1]) * (b[1] - a[1])
			return Vector2(cubic_interpolate(a[0], b[0], b[0] - before, a[0] + after, t) if i > 1 and i < COURSE.size() - 1 else lerpf(a[0], b[0], t), lerpf(a[2], b[2], t))
	return Vector2.ZERO


## Where the ford is: 1 in its middle.
func ford(z: float) -> float:
	return smoothstep(8.4, 9.6, z) * smoothstep(13.6, 12.4, z)


## Height of the ground: a plain with slow swells, two terraces in the north, a river in the east.
func height(x: float, z: float) -> float:
	var out: float = maxf(maxf(maxf(-x, x - float(WIDE)), z - float(DEEP)), maxf(-3.0 - z, 0.0))      # metres outside the part where people fight
	var wild: float = smoothstep(0.0, 6.0, out)
	var y: float = wild * (0.22 * sin(x * 0.31 + 1.7 * sin(z * 0.13)) + 0.16 * sin(z * 0.43 + x * 0.17))
	y += smoothstep(10.0, 90.0, out) * (1.6 * sin(x * 0.037 + 1.0) * sin(z * 0.045) + 1.3 * sin(x * 0.019 - z * 0.027 + 2.0)) + 7.0 * smoothstep(200.0, 250.0, -z) * smoothstep(330.0, 270.0, -z) + smoothstep(120.0, 420.0, out) * (5.0 + 4.0 * sin(x * 0.011 + z * 0.006))
	var away_: float = smoothstep(-2.0, -9.0, z)                      # behind the camp the terraces run out into soft slopes
	var one: float = smoothstep(5.2 - 5.0 * away_, 5.3 + 2.0 * away_, x) * smoothstep(23.9, 21.9, x) * (1.0 if z < 6.75 else 0.0) * smoothstep(-26.0, -10.0, z)
	var two: float = smoothstep(8.2 - 5.0 * away_, 8.3 + 2.0 * away_, x) * smoothstep(22.6, 20.9, x) * (1.0 if z < 2.75 else 0.0) * smoothstep(-22.0, -8.0, z)
	y = y * (1.0 - one) + one * (0.98 + 0.5 * y) + two * 0.99
	if z >= 6.75 and z < 9.8:                                         # the grassy ways up
		y = maxf(y, lerpf(0.98, 0.0, clampf((z - 6.9) / 2.6, 0.0, 1.0)) - 2.4 * maxf(absf(x - 12.5) - 1.25, 0.0))
	if z >= 2.75 and z < 5.8:
		y = maxf(y, lerpf(1.97, 0.97, clampf((z - 2.9) / 2.6, 0.0, 1.0)) - 2.4 * maxf(absf(x - 15.5) - 1.25, 0.0))
	var s: Vector2 = stream(z)
	var d: float = absf(x - s.x) - s.y + 0.16 * sin(z * 1.9 + x * 0.6)      # metres from the water's edge
	if d < 30.0:
		y = maxf(y, LEVEL + 0.14)                                     # no hollow beside the river lies below its water
	if d < 9.0 and z > -232.0:
		var gentle: float = maxf(ford(z), 0.55 if x < s.x and z > 4.0 else 0.0)
		var bank: float = lerpf(0.9, 2.6, gentle)
		y = lerpf(LEVEL + 0.02, y, smoothstep(0.0, bank, d)) if y > LEVEL else y
		if d < 0.0:
			y = LEVEL - lerpf(1.05, 0.14, ford(z)) * smoothstep(0.0, lerpf(1.5, 0.7, ford(z)), -d) - 0.03
	return y


## What grows on a spot: alpha 1 = gravel and trodden earth, 0 = turf.
func ground(x: float, z: float) -> Color:
	var s: Vector2 = stream(z)
	var d: float = absf(x - s.x) - s.y
	var soft: float = 0.5 + 0.5 * sin(x * 0.7 + 1.9 * sin(z * 0.5))
	if d < 0.35:
		return Color(0.50, 0.47, 0.41, 1.0)
	var way: float = 0.0
	if x > -12.0 and x < 46.0:                                        # the cart road through the ford, the ways up to the tents
		way = smoothstep(1.35, 0.55, absf(z - 11.0 - 0.45 * sin(x * 0.33))) * (1.0 - 0.45 * soft)
	way = maxf(way, smoothstep(1.15, 0.50, absf(x - 12.5 - 0.25 * sin(z))) * smoothstep(4.4, 5.2, z) * smoothstep(11.4, 10.6, z))
	way = maxf(way, smoothstep(1.15, 0.50, absf(x - 15.5 - 0.20 * sin(z * 1.3))) * smoothstep(0.6, 1.6, z) * smoothstep(6.4, 5.4, z))
	way = maxf(way, smoothstep(0.9, 0.4, absf(z - 5.7)) * smoothstep(12.0, 13.0, x) * smoothstep(16.4, 15.4, x))
	way = maxf(way, smoothstep(1.0, 0.0, d) * 0.85)
	var turf: Color = Kit.TURF.lerp(Color(0.430, 0.455, 0.190), soft * smoothstep(9.0, 2.0, d)).lerp(Color(0.560, 0.500, 0.235), 0.5 * soft)
	return Color(turf.lerp(Color(0.560, 0.475, 0.330) * (0.94 + 0.12 * soft), way), lerpf(0.34, 0.80, way))


func _ground() -> void:
	var near_: Rect2 = Rect2(-9, -7, 54, 52)
	var mid: Rect2 = Rect2(-81, -277, 220, 337.5)
	picture.world.add_child(Kit.land(near_, 0.25, height, ground, Rect2(), _lamps))
	picture.world.add_child(Kit.land(mid, 2.5, height, ground, near_))
	picture.world.add_child(Kit.land(Rect2(-561, -727, 1200, 1000), 20.0, height, ground, mid))
	var course: Array = []                                             # a point every metre or so near the board, fewer far away
	var z: float = COURSE[0][1]
	while z < COURSE[-1][1]:
		var s: Vector2 = stream(z)
		course.append([s.x, z, s.y])
		z += 0.8 if z > -16.0 and z < 46.0 else 3.0
	var stones: Array = [Vector3(25.0, 14.95, 0.28), Vector3(25.6, 14.6, 0.22), Vector3(27.2, 6.8, 0.26), Vector3(26.8, 7.5, 0.2)]
	picture.world.add_child(Kit.river(course, LEVEL, height, Rect2(20, -7, 25, 52), stones, _lamps))


func _growth() -> void:
	for n: MeshInstance3D in Kit.tall_grass(FIELDS, height):
		picture.world.add_child(n)
		_grass.append(n.material_override)
	var fuel: Array[Vector2i] = []
	for x: int in range(BURNS.position.x, BURNS.end.x):
		for z: int in range(BURNS.position.y, BURNS.end.y):
			fuel.append(Vector2i(x, z))
	for n: MultiMeshInstance3D in Kit.wildfire(fuel, height):
		picture.world.add_child(n)
	for i: int in range(150):                                         # flowers and grass, sown by a rule, never on a way
		var x: float = -9.0 + 50.0 * fmod(float(i) * 0.6180, 1.0)
		var z: float = -6.0 + 29.0 * fmod(float(i) * 0.7548 + 0.3, 1.0)
		var s: Vector2 = stream(z)
		if ground(x, z).a > 0.44 or absf(x - s.x) < s.y + 0.8 or (x > 5.0 and x < 24.0 and z > -5.0 and z < 9.5) or FIELDS.any(func(r: Rect2) -> bool: return r.grow(0.6).has_point(Vector2(x, z))):
			continue
		_put("meadow" if i % 3 == 0 else "grass", Vector3(x, height(x, z), z), float(i) * 71.0)


func _animals() -> void:
	picture.world.add_child(herd)
	herd.course(Kit.beast("horse"), Rect2(0, 9.5, 3, 3), Rect2(30, 9.5, 3, 3), Vector2(10.2, 11.8), func(x: float, z: float) -> float: return maxf(height(x, z), LEVEL - 0.14), func(x: float, z: float) -> bool: return height(x, z) < LEVEL)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4
	for f: Array in [["sheep", -5.0, 11.8, 9, 1.5], ["sheep", 37.0, 12.5, 12, 1.9], ["sheep", 1.0, -12.0, 18, 3.5], ["horse", 35.6, -6.0, 4, 2.2], ["horse", 22.6, 9.1, 0, 0.1], ["horse_far", 14.0, -24.0, 18, 5.0], ["horse_far", 44.0, -26.0, 16, 5.0], ["horse_far", -22.0, -16.0, 16, 5.0]]:
		var list: Array = []
		for i: int in range(f[3]):
			var x: float = f[1] + rng.randfn(0.0, f[4])
			var z: float = f[2] + rng.randfn(0.0, float(f[4]) * 0.7)
			if absf(x - stream(z).x) > stream(z).y + 1.2:
				list.append([x, height(x, z), z, rng.randf_range(-60.0, 110.0), 0.9 if rng.randf() < 0.7 else 0.0, rng.randf(), rng.randf_range(0.80, 0.90)])
		if not list.is_empty():
			picture.world.add_child(Kit.animals(f[0], list))
	picture.world.add_child(Kit.animals("horse", [[21.6, 0.0, 9.0, 96.0, 0.0, 0.1, 0.82], [22.7, height(22.7, 9.0), 9.0, 84.0, 0.0, 0.7, 0.82]]))      # at the hitching rail


# --- what the keys do ----------------------------------------------------------------------------------------------------------

func set_hour(h: float) -> void:
	hour = h
	Look.set_hour(h)                                                 # 10. the hour: one call for every material
	Look.set_all("lamp_light", (Look.now["lamp"] as Vector3) * float(Look.now["lamp_power"]))
	Kit.turn(sun)
	(motes.material_override as ShaderMaterial).set_shader_parameter("amount", Look.now["mote_amount"])
	picture.grade(Look.now)
	for u: Unit in units:
		u.face_sun(Look.now["sun_dir"])


## 穂草の野火: whoever calls this sets the near side of the field alight; the wind carries the fire from tile to tile, a second and a half each.
func kindle(on: bool, seconds_gone: float = 0.0) -> void:
	burning = on
	_fire_at = seconds_gone
	if on:
		for u: Unit in units:                                         # nobody stays in burning grass
			if Rect2(BURNS).has_point(Vector2(u.position.x, u.position.z)):
				var to: Vector3 = Vector3(u.position.x, height(u.position.x, float(BURNS.position.y) - 0.5) + 0.02, float(BURNS.position.y) - 0.5)
				create_tween().tween_property(u, "position", to, 0.6 if seconds_gone <= 0.0 else 0.01)
	_show_fire(true)


func _show_fire(at_once: bool = false) -> void:
	for x: int in range(BURNS.position.x, BURNS.end.x):
		for z: int in range(BURNS.position.y, BURNS.end.y):
			var ahead: Vector2 = wind.dir()                            # how late the fire gets here: metres down the wind from the edge where it begins
			var c: Vector2 = Vector2(x, z) + Vector2(0.5, 0.5) - Rect2(BURNS).get_center()
			var late: float = c.dot(ahead) + (absf(ahead.x) * BURNS.size.x + absf(ahead.y) * BURNS.size.y) * 0.5 + 0.3 * sin(float(x * 7 + z * 13))
			var gone: float = _fire_at - late * 1.5
			burn.show(Vector2i(x, z), "" if not burning or gone < 0.0 else ("burning" if gone < 3.2 else "burnt"), at_once and not burning)


## 白馬の早駆け: the herd runs through the ford to the other pen. The poles of both pens open for it.
func gallop(on: bool, seconds: float = 5.0) -> void:
	away = on
	if seconds <= 0.0:
		_run(1.0 if on else 0.0, 0.0)
	else:
		create_tween().tween_method(func(k: float) -> void: _run(k, get_process_delta_time()), herd.k, 1.0 if on else 0.0, seconds * absf((1.0 if on else 0.0) - herd.k))


func _run(k: float, dt: float) -> void:
	herd.show_at(k, dt)
	Kit.gear(_pens[0], smoothstep(0.0, 0.06, k))
	Kit.gear(_pens[1], smoothstep(1.0, 0.94, k))


## 風向き: fire, smoke, flags and grass all follow.
func blow(to: Vector2, seconds: float = 2.6) -> void:
	wind.turn(to, seconds)


## A palisade that the fire has eaten: 0 stands .. 1 stumps.
func fell(k: float) -> void:
	for w: Node3D in _walls:
		Kit.gear(w, k)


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
	wind.step(delta)
	if burning and _fire_at < 40.0:
		_fire_at += delta
		_show_fire()
	burn.step(delta)
	var reach: float = Eye.reach(eye.ppm)
	sun.directional_shadow_max_distance = clampf(reach * 1.25 + 15.0, 24.0, 62.0)
	Look.set_all("haze_from", lerpf(reach + 6.0, 24.0, eye.raise))
	Kit.motes_round(motes, eye.at, reach)
	var figures: Dictionary = {}                                     # 12. whatever really hides a figure opens a window there
	var under: PackedVector4Array = PackedVector4Array()
	var eye_at: Vector3 = eye.camera.global_position
	for u: Unit in units:
		figures[u] = u.position
		if crowns.behind(u.position, eye_at) != "" and under.size() < 6:
			under.append(Vector4(u.position.x, u.position.y + 0.55, u.position.z, 0.95))
	cuts.run(figures, eye_at, delta, eye.raise < 0.5)
	var feet: PackedVector4Array = PackedVector4Array()                # 11. tall grass parts round people
	for u: Unit in units:
		if feet.size() < 16:
			feet.append(Vector4(u.position.x, u.position.z, 0.62, 1.0))
	var many: int = feet.size()
	feet.resize(16)
	for m: ShaderMaterial in _grass:
		m.set_shader_parameter("press", feet)
		m.set_shader_parameter("press_n", many)
	Kit.peek(under, eye_at)
	for u: Unit in units:
		u.hidden_by(cuts.covered.get(u, false))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: set_hour(0.0)
			KEY_2: set_hour(0.5)
			KEY_3: set_hour(1.0)
			KEY_R: kindle(not burning)
			KEY_F: gallop(not away)
			KEY_G: blow(wind.dir().rotated(PI * 0.5))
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
