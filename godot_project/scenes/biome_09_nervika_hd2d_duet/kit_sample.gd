extends Node
## 部品箱の見本: a second, different snow map, a woodcutters' camp at a mountain tarn, made only with stage/kit.gd. Read this file to see how
## the pieces, the snow and the ice are used; nothing of the village map is needed for it.
## Keys: 1 2 3 clear day, dusk, night / H cut / L light mode / wheel and drag as in the main scene.

const Look := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/look.gd")
const Kit := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/kit.gd")
const Cuts := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/cuts.gd")
const Eye := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/eye.gd")
const Mirror := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/mirror.gd")
const Picture := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/picture.gd")
const Unit := preload("res://scenes/biome_09_nervika_hd2d_duet/play/unit.gd")

const ICE: float = -0.22             ## the surface of the tarn, metres
const LEDGE: float = 1.0             ## the ledge behind the wall lies so high
## piece, x, z, degrees. Each of them is put on the snow where it stands: height(x, z) gives the level.
const PIECES: Array[Array] = [
	["house_wood", 4.4, 0.6, 0], ["stone_hut", 14.0, 0.8, 0], ["house_stone", 20.6, 1.6, 0], ["storehouse", 9.2, -4.6, 0],
	["firewood_rack", 1.7, 7.0, 0], ["log_pile", 3.6, 9.4, 20], ["chopping_block", 5.3, 7.7, 40], ["hearth", 7.2, 4.9, 0], ["bench", 8.6, 6.0, 15], ["small_sled", 5.0, 11.2, 25], ["barrels", 12.2, 4.7, 0], ["crates", 13.6, 4.8, 0],
	["freight_sledge", 12.6, 7.6, -14], ["supplies", 15.4, 5.4, 30], ["brazier", 10.0, 8.2, 0], ["banner", 7.9, 2.7, 0], ["banner", 11.9, 2.7, 0],
	["lantern_post", 6.2, 9.9, 0], ["lantern_post", 14.6, 9.6, 180], ["snow_lantern", 8.0, 4.5, 0], ["snow_lantern", 12.0, 4.5, 0], ["torch", 17.0, 3.2, 0],
	["road_marker", 17.0, 6.4, 0], ["road_marker", 20.4, 6.6, 0], ["road_marker", 17.1, 10.2, 0], ["road_marker", 20.6, 10.8, 0], ["fence", 0.8, 11.8, -12], ["fence", 22.6, 9.2, 80],
	["fish_rack", 6.6, 13.2, 10], ["boat", 3.6, 14.6, 30], ["rock_snow", 7.0, 15.8, 0], ["rock_snow", 18.2, 14.6, 140], ["reeds_dry", 8.6, 12.7, 0], ["reeds_dry", 16.9, 13.9, 50], ["reeds_dry", 7.6, 17.4, 90],
	["snow_drift", 0.6, 4.6, 30], ["snow_drift", 22.0, 4.4, -20], ["bush_snow", 2.4, 12.6, 0], ["bush_snow", 19.4, 13.2, 80], ["bush_snow", 15.9, 2.7, 0],
	["spruce_tall", -1.2, 1.6, 0], ["spruce_tall", 17.6, -2.4, 0], ["spruce_tall", 1.0, -4.0, 0], ["spruce_tall", 13.8, -5.4, 0], ["spruce_tall", 24.6, -1.4, 0], ["spruce", -1.6, 5.4, 0], ["spruce", 24.2, 5.8, 0], ["spruce", 5.2, -4.4, 0], ["spruce", 21.6, -4.0, 0], ["spruce", 23.6, 13.0, 0],
	["spruce_young", 0.2, 8.8, 0], ["spruce_young", 22.4, 7.4, 0], ["spruce_young", 20.9, 14.4, 0], ["birch", -0.6, 14.4, 0], ["birch", 24.8, 9.8, 0], ["birch", 11.6, -0.9, 0],
]
## What lies on the ice, and the masonry of the ledge: piece, x, height, z.
const ON_ICE: Array[Array] = [["ice_blocks", 13.6, ICE, 15.2, 20], ["jetty", 10.6, ICE, 12.2, 0]]
const WALLS: Array[Array] = [["step_wall", 5.9, 0.0, 4.0, 0], ["stairs", 10.0, 0.0, 3.98, 0], ["step_wall", 14.1, 0.0, 4.0, 0], ["step_wall", 2.0, 0.0, 4.0, 0]]

var low: bool = false
var hour: float = 0.0
var picture: Picture
var mirror: Mirror = Mirror.new()
var eye: Eye = Eye.new()
var cuts: Cuts = Cuts.new()              ## buildings that open a window
var crowns: Cuts = Cuts.new()            ## trees: only asked
var sun: DirectionalLight3D = DirectionalLight3D.new()
var flakes: MultiMeshInstance3D
var curtain: MeshInstance3D
var units: Array[Unit] = []
var _drag: bool = false
var _lamps: Array = []                   ## every flame of the map: [place, strength]


func _ready() -> void:
	Kit.open_elsewhere()                                             # 1. the textures
	mirror.setup()
	picture = Picture.new()                                          # 2. the picture: 3D lines, glow, colours, phone rules
	picture.phone = Picture.on_phone()
	add_child(picture)
	picture.setup(mirror)
	Kit.sun_and_sky(picture.world, sun, Environment.new())           # 3. sky and sun
	_ground()                                                        # 4. snow and ice
	for p: Array in PIECES:                                          # 5. pieces, those near the tarn mirrored by its ice
		_put(p[0], Vector3(p[1], height(p[1], p[2]) - 0.03, p[2]), p[3])
	for p: Array in ON_ICE + WALLS:
		_put(p[0], Vector3(p[1], p[2], p[3]), p[4])
	for i: int in range(26):                                         # a wood behind the camp, sown by a rule
		var x: float = -9.0 + 1.75 * float(i) + 0.9 * sin(float(i) * 2.4)
		var z: float = -9.6 - 2.6 * absf(sin(float(i) * 1.9)) - 0.16 * float(i % 5)
		_put("spruce_tall" if i % 3 else "spruce", Vector3(x, height(x, z) - 0.05, z), float(i) * 47.0)
	for u: Array in [["elias", 10.4, 9.4, false], ["guard_lapis", 18.6, 6.5, false], ["enemy_soldier", 13.9, -1.6, true], ["enemy_armor", 12.8, 10.6, true]]:
		var f: Unit = Unit.new()                                     # 6. figures, one metre tall
		picture.world.add_child(f)
		f.setup(u[0], String(u[0]).begins_with("enemy"), u[3])
		mirror.add_child(f.twin)
		f.position = Vector3(u[1], height(u[1], u[2]) + 0.02, u[2])
		units.append(f)
	flakes = Kit.snowfall(900)                                       # 7. falling snow, northern lights
	picture.world.add_child(flakes)
	curtain = Kit.aurora(Vector3(60.0, 60.0, -600.0), 500.0, 220.0, 1.3)
	picture.world.add_child(curtain)
	picture.world.add_child(eye)
	get_window().size_changed.connect(_fit)
	_fit()
	set_hour(0.0)
	eye.look(Vector3(11.0, 1.2, 5.6), 58.0, true)


func _put(id: String, at: Vector3, yaw: float) -> void:
	var n: Node3D = Kit.part(id, at, yaw, cuts, crowns)
	picture.world.add_child(n)
	Kit.warm(n, _lamps)
	if at.z > 7.0:
		Kit.reflect(n, mirror)


## Metres to the edge of the tarn, negative on the ice: a long bean with a crooked rim.
func shore(x: float, z: float) -> float:
	var p: Vector2 = Vector2((x - 12.4) * 0.62, z - 16.2 + 0.10 * (x - 12.4))
	return p.length() - 3.3 - 0.45 * sin(p.angle() * 3.0 + 0.6) - 0.20 * sin(p.angle() * 7.0)


## The land: a ledge behind the wall, a slope for sledges at its right end, drifts, hills all round, the bed of the tarn.
func height(x: float, z: float) -> float:
	var ledge: float = LEDGE * smoothstep(3.98, 3.72, z) * smoothstep(-3.0, 0.2, x) * (1.0 - smoothstep(16.0, 16.4, x))
	var slide: float = LEDGE * clampf((9.6 - z) / 6.4, 0.0, 1.0) * smoothstep(16.0, 16.4, x) * (1.0 - smoothstep(20.8, 24.0, x))      # 雪滑り坂
	var out: float = Vector2(maxf(maxf(-1.0 - x, x - 24.0), 0.0), maxf(maxf(-1.0 - z, z - 21.0), 0.0)).length()      # metres from the camp, where the hills begin
	var hill: float = (2.4 * sin(x * 0.12 + 0.8 * sin(z * 0.10)) * sin(z * 0.09 + 1.0) + 2.4) * smoothstep(1.0, 20.0, out)
	var soft: float = 0.05 * sin(x * 1.3 + 1.7 * sin(z * 0.8)) * sin(z * 1.1 + 0.6)
	var y: float = maxf(ledge, slide) + maxf(hill, LEDGE * smoothstep(0.0, 5.0, -1.0 - z)) + soft
	var d: float = shore(x, z)
	return minf(y, 0.0) + Kit.bank(d, ICE, -ICE + 0.10) if d < 0.0 else lerpf(Kit.bank(d, ICE, -ICE + 0.10), y, smoothstep(0.0, 2.2, d))


## Where people and sledges have packed the snow, 0..1.
func trodden(x: float, z: float) -> float:
	var p: Vector2 = Vector2(x, z)
	var d: float = 99.0
	for w: Array in [[Vector2(10, 3), Vector2(10, 11)], [Vector2(10, 8), Vector2(18.6, 11)], [Vector2(18.6, 2.6), Vector2(18.6, 11)], [Vector2(10, 7), Vector2(3, 8)], [Vector2(3, 2.9), Vector2(17, 2.9)]]:
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, w[0], w[1])))
	return smoothstep(1.15, 0.45, d + 0.22 * sin(x * 2.3 + sin(z * 3.1)))


func _ground() -> void:
	for p: Array in PIECES:
		_lamps.append_array(Kit.fires(p[0], Vector3(p[1], height(p[1], p[2]), p[2]), p[3]))
	picture.world.add_child(Kit.snow(Rect2(-6, -8, 34, 32), 0.2, height, Rect2(), _lamps, trodden))
	picture.world.add_child(Kit.snow(Rect2(-130, -190, 290, 260), 2.0, height, Rect2(-6, -8, 34, 32)))
	picture.world.add_child(Kit.ice_lake(Rect2(3, 9, 19, 14), ICE, shore, _lamps, mirror))


func _fit() -> void:
	picture.fit(get_window().size)
	mirror.size = picture.world.size / Mirror.SHARE
	eye.aspect = float(get_window().size.x) / float(get_window().size.y)


func set_hour(h: float) -> void:
	hour = h
	Look.set_hour(h)                                                 # 8. the hour: one call for every material
	Look.set_all("lamp_light", (Look.now["lamp"] as Vector3) * float(Look.now["lamp_power"]))
	Kit.turn(sun)
	(flakes.material_override as ShaderMaterial).set_shader_parameter("amount", Look.now["flake_amount"])
	curtain.visible = (Look.now["aurora"] as Vector3).y > 0.004
	picture.grade(Look.now)
	for u: Unit in units:
		u.face_sun(Look.now["sun_dir"])


func set_low(on: bool) -> void:
	low = on
	picture.set_low(on)
	mirror.set_on(not on)
	flakes.multimesh.visible_instance_count = 300 if on else -1
	RenderingServer.directional_shadow_atlas_set_size(1024 if on else 2048, true)
	_fit()


func _process(delta: float) -> void:
	mirror.follow(eye.camera, ICE)
	var reach: float = Eye.reach(eye.ppm)
	sun.directional_shadow_max_distance = clampf(reach * 1.25 + 15.0, 24.0, 62.0)
	Look.set_all("haze_from", reach + 12.0)
	Kit.snow_round(flakes, eye.at, reach)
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
