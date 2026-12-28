extends Node
## 部品箱の見本: a second small map, a caravan's rest, made only with stage/kit.gd. Read this file to see how the pieces are used.
## Keys: 1 2 3 noon, dusk, night / H cut / L light mode / wheel and drag as in the main scene.

const Look := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/look.gd")
const Kit := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/kit.gd")
const Cuts := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/cuts.gd")
const Eye := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/eye.gd")
const Mirror := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/mirror.gd")
const Picture := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/picture.gd")
const Unit := preload("res://scenes/biome_05_zaharia_hd2d_duet/play/unit.gd")

const WATER: float = -0.3
## piece, x, z, degrees. All of them stand on the sand (y = 0) but for the ones on the step at the back (y = 1).
const PIECES: Array[Array] = [
	["palm_tall", 1.6, 3.4, 0], ["palm", 17.8, 16.4, 40], ["palm_young", 0.4, 6.4, 120], ["palm", 20.6, 13.2, 200], ["palm_tall", 22.6, 8.6, 90],
	["awning_teal", 5.6, 8.6, 0], ["carpet", 5.2, 8.6, 0], ["jars", 6.6, 7.9, 0], ["awning_red", 16.6, 9.4, 0], ["spice_stall", 16.2, 8.7, 0], ["cloth_rolls", 17.4, 9.9, 0], ["awning_gold", 19.6, 6.6, 0], ["crates", 19.2, 6.0, 0],
	["star_floor", 11.0, 9.0, 0], ["lamp_post", 8.4, 11.2, 0], ["lamp_post", 13.6, 11.2, 0], ["lamp_string", 11.0, 6.9, 0], ["cart", 3.0, 11.6, 25], ["fountain", 13.9, 7.6, 0],
	["papyrus", 6.4, 13.4, 0], ["reeds", 16.4, 14.0, 0], ["grass", 7.6, 12.3, 0], ["grass", 14.4, 12.6, 60], ["bush", 19.4, 13.0, 0], ["bush", 1.8, 9.2, 80],
	["house_mud", 1.4, -2.6, 0], ["house_dome", 24.4, 1.0, 0], ["beacon", 4.6, -6.0, 0], ["wind_tower", 22.4, -3.8, 0], ["house_white", 19.6, -3.4, 0],
]
const RAISED: Array[Array] = [["paving_4x4", 7.0, 2.0], ["paving_4x4", 11.0, 2.0], ["paving_4x4", 15.0, 2.0], ["gate", 11.0, 1.6], ["wall", 6.0, 1.6], ["wall", 16.0, 1.6]]

var low: bool = false
var hour: float = 0.0
var picture: Picture
var mirror: Mirror = Mirror.new()
var eye: Eye = Eye.new()
var cuts: Cuts = Cuts.new()
var sun: DirectionalLight3D = DirectionalLight3D.new()
var units: Array[Unit] = []
var _drag: bool = false


func _ready() -> void:
	Kit.open_elsewhere()                                             # 1. the textures
	mirror.setup()
	picture = Picture.new()                                          # 2. the picture: 3D lines, glow, colours, phone rules
	picture.phone = Picture.on_phone()
	add_child(picture)
	picture.setup(mirror)
	Kit.sun_and_sky(picture.world, sun, Environment.new())           # 3. sky and sun
	_ground()                                                        # 4. sand and water
	for p: Array in PIECES:                                          # 5. pieces, some of them mirrored by the pool
		var n: Node3D = Kit.part(p[0], Vector3(p[1], 0.0, p[2]), p[3], cuts)
		picture.world.add_child(n)
		if p[2] > 8.0:
			Kit.reflect(n, mirror)
	for p: Array in RAISED:
		picture.world.add_child(Kit.part(p[0], Vector3(p[1], 1.0, p[2]), 0.0, cuts))
	for x: float in [7.0, 15.0]:
		picture.world.add_child(Kit.part("step_wall", Vector3(x, 0.0, 4.0)))
	picture.world.add_child(Kit.part("stairs", Vector3(11.0, 0.0, 4.0)))
	for u: Array in [["elias", 11.5, 0.03, 9.5], ["guard_lapis", 7.5, 0.0, 10.5], ["enemy_soldier", 13.5, 1.03, 3.5], ["enemy_armor", 16.4, 1.03, 0.5]]:
		var f: Unit = Unit.new()                                     # 6. figures, one metre tall
		picture.world.add_child(f)
		f.setup(u[0], String(u[0]).begins_with("enemy"), u[1] > 11.0)
		mirror.add_child(f.twin)
		f.position = Vector3(u[1], u[2], u[3])
		units.append(f)
	picture.world.add_child(eye)
	get_window().size_changed.connect(_fit)
	_fit()
	set_hour(0.0)
	eye.look(Vector3(11.0, 1.0, 5.6), 60.0, true)


## Metres to the edge of the pool, negative inside: a flattened circle with a crooked rim.
func shore(x: float, z: float) -> float:
	var p: Vector2 = Vector2((x - 11.0) * 0.62, z - 15.4)
	return p.length() - 2.9 - 0.35 * sin(p.angle() * 3.0 + 1.0)


func height(x: float, z: float) -> float:
	var out: float = maxf(maxf(-1.0 - x, x - 23.0), maxf(-0.5 - z, z - 17.0))      # metres from the camp, where the dunes begin
	var hill: float = 2.6 * sin(x * 0.13 + 0.8 * sin(z * 0.11)) * sin(z * 0.09 + 1.0) + 2.2
	var y: float = hill * smoothstep(2.0, 22.0, out) - 14.0 * smoothstep(40.0, 120.0, out)
	var d: float = shore(x, z)
	return y + (Kit.basin(d, WATER) if d < 1.2 else 0.0)


func _ground() -> void:
	var lamps: Array = []
	for p: Array in PIECES:
		lamps.append_array(Kit.fires(p[0], Vector3(p[1], 0.0, p[2]), p[3]))
	picture.world.add_child(Kit.dunes(Rect2(-6, -6, 34, 28), 0.25, height, Rect2(), lamps))
	picture.world.add_child(Kit.dunes(Rect2(-130, -190, 290, 260), 2.0, height, Rect2(-6, -6, 34, 28)))
	picture.world.add_child(Kit.pool(Rect2(4, 10, 14, 10), WATER, shore, 1.1, mirror))


func _fit() -> void:
	picture.fit(get_window().size)
	mirror.size = picture.world.size / Mirror.SHARE
	eye.aspect = float(get_window().size.x) / float(get_window().size.y)


func set_hour(h: float) -> void:
	hour = h
	Look.set_hour(h)                                                 # 7. the hour: one call for every material
	Look.set_all("lamp_light", (Look.now["lamp"] as Vector3) * float(Look.now["lamp_power"]))
	Kit.turn(sun)
	picture.grade(Look.now)
	for u: Unit in units:
		u.face_sun(Look.now["sun_dir"])


func set_low(on: bool) -> void:
	low = on
	picture.set_low(on)
	mirror.set_on(not on)
	RenderingServer.directional_shadow_atlas_set_size(1024 if on else 2048, true)
	_fit()


func _process(delta: float) -> void:
	mirror.follow(eye.camera, WATER)
	sun.directional_shadow_max_distance = clampf(Eye.reach(eye.ppm) * 1.25 + 15.0, 24.0, 62.0)
	Look.set_all("haze_from", Eye.reach(eye.ppm) + 12.0)
	var wanted: Dictionary = {}                                      # 8. whatever hides a figure opens
	for u: Unit in units:
		wanted.merge(cuts.between(u.position + Vector3(0.0, 0.55, 0.0), eye.camera.global_basis.z))
	cuts.run(wanted, delta)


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
