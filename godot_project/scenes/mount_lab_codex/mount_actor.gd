extends Node3D
## Origin is the projection on the board. The two cards share one camera basis,
## one pitch pivot and one pixel-space saddle. No scene or simulation dependencies.
const ROOT := "res://assets/sprites/"
const MOUNTS := ROOT + "mounts/"
const HUMAN := 1.0 / 55.0
const IDS := ["mount_01_warhorse", "mount_02_pegasus", "mount_03_imperial_wyvern",
	"mount_04_armored_warhorse", "mount_05_dark_pegasus", "mount_06_revenant_dragon"]
const LABELS := ["軍馬", "白天馬", "帝国飛竜", "重装軍馬", "黒天馬", "レヴナント魔竜"]
const RIDERS := ["celia", "celia", "bern", "bern", "celia", "bern"]
const NAMES := {"celia": "セリア", "bern": "ベルン", "elias": "エリアス", "lutz": "ルッツ"}
const WAISTS := {"celia": [32, 29, 26, 32], "bern": [31, 29, 31, 31], "elias": [31, 28, 28, 31]}

var pivot := Node3D.new()
var saddle := Node3D.new()
var body: MeshInstance3D
var rider: MeshInstance3D
var shadow: MeshInstance3D
var index: int
var hero: String
var heavy: bool
var flies: bool
var pixel_size: float
var motions: Dictionary
var foot: int
var count: int
var cell: Vector2
var motion: String
var frame: int
var hero_frame: int
var seat_pixel: Vector2
var flip_h: bool
var altitude: float
var _sheets: Dictionary[String, Texture2D] = {}
var _person: bool
var _person_frames: int
var _person_fps: float
var _tint := Color.WHITE


static func read_meta() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(MOUNTS + "mounts_anim_meta.json"))


static func sheet(path: String) -> Texture2D:
	if ResourceLoader.exists(path) and FileAccess.file_exists(path + ".import"):
		return load(path) as Texture2D
	# The deployed strips may not have been imported in the editor yet.
	var bitmap := Image.new()
	var err := bitmap.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
	assert(err == OK, path)
	return ImageTexture.create_from_image(bitmap)


func _card(parent: Node3D, extent: Vector2, wings: bool = false) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = extent
	if wings:
		quad.subdivide_width = 35
		quad.subdivide_depth = 23
	var face := MeshInstance3D.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("card.gdshader")
	face.mesh = quad
	face.material_override = mat
	face.extra_cull_margin = 0.4
	face.layers = 2
	parent.add_child(face)
	return face


func _init() -> void:
	add_child(pivot)
	pivot.add_child(saddle)
	shadow = MeshInstance3D.new()
	var disk := PlaneMesh.new()
	disk.size = Vector2.ONE
	shadow.mesh = disk
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.position.y = 0.012
	var shade := ShaderMaterial.new()
	shade.shader = preload("shadow.gdshader")
	shadow.material_override = shade
	add_child(shadow)


func mount(meta: Dictionary, number: int, who: String) -> void:
	index = number
	hero = who
	flies = index % 3 != 0
	heavy = index % 3 == 2
	cell = Vector2(meta.cell_width, meta.cell_height)
	count = int(meta.frames_per_strip)
	foot = int(meta.foot_y)
	motions = meta.mounts[IDS[index]].motions
	pixel_size = 0.0148 if heavy else 0.0135
	for key: String in motions:
		_sheets[key] = sheet(MOUNTS + motions[key].file)
	for key: String in ["idle", "attack"]:
		_sheets["hero_" + key] = sheet(ROOT + "%s/%s_%s_se_4f.png" % [hero, hero, key])
	body = _card(pivot, cell * pixel_size, flies)
	body.position.y = (foot + 1 - cell.y * 0.5) * pixel_size
	body.material_override.set_shader_parameter("far_wing", index in [1, 5])
	rider = _card(saddle, Vector2.ONE * 64.0 * HUMAN)
	rider.material_override.set_shader_parameter("seat", true)
	rider.material_override.set_shader_parameter("boots", _sheets.hero_idle)
	tint(_tint)


func infantry(who: String) -> void:
	_person = true
	hero = who
	var enemy := hero == "enemy_soldier"
	var width := 128 if enemy else 64
	_person_frames = 14 if enemy else 4
	_person_fps = 9.0 if enemy else 4.0
	body = _card(pivot, Vector2(width, 64) * HUMAN)
	body.position.y = 29.0 * HUMAN
	var folder := ROOT + ("enemies/" if enemy else "") + hero + "/"
	body.material_override.set_shader_parameter("atlas", sheet(folder + "%s_idle_se_%df.png" % [hero, _person_frames]))
	tint(_tint)


func tint(color: Color) -> void:
	_tint = color
	body.material_override.set_shader_parameter("tint", color)
	if rider:
		rider.material_override.set_shader_parameter("tint", color)


func _place(view: Basis, height: float, left: bool, pitch: float) -> void:
	flip_h = left
	altitude = height
	pivot.basis = view * Basis(Vector3.BACK, -pitch if left else pitch)
	pivot.position = Vector3.UP * height
	if not _person:
		pivot.position += (view.y - pivot.basis.y) * 0.64
		if not flies:
			# Rear around the hind hooves.
			pivot.position += view.y * (maxf(0.0, sin(pitch)) * 0.44)
	body.material_override.set_shader_parameter("mirrored", left)
	var span := Vector2(0.55, 0.36) if _person else (Vector2(1.88, 1.16) if heavy else Vector2(1.43, 0.76))
	span *= 1.0 / (1.0 + height * 0.29)
	shadow.scale = Vector3(span.x, 1, span.y)
	shadow.material_override.set_shader_parameter("altitude", height)


func stand(view: Basis, time: float, left: bool, flash: float = 0.0, lift: float = 0.0) -> void:
	_place(view, lift, left, 0.0)
	body.material_override.set_shader_parameter("strip", Vector2(int(time * _person_fps) % _person_frames, _person_frames))
	body.material_override.set_shader_parameter("flash", flash)


func pose(view: Basis, key: String, seconds: float, clock: float, left: bool,
		height: float, pitch: float, assist: bool) -> void:
	_place(view, height, left, pitch)
	motion = key
	var strip: Dictionary = motions[key]
	var tick := floori(seconds * float(strip.fps) + 0.00001)
	frame = posmod(tick, count) if strip.loop else clampi(tick, 0, count - 1)
	var shift: Array = strip.saddle_offsets[frame]
	var anchor: Array = strip.saddle_anchor
	seat_pixel = Vector2(int(anchor[0]) + int(shift[0]), int(anchor[1]) + int(shift[1]))
	body.material_override.set_shader_parameter("saddle", seat_pixel)
	if left:
		seat_pixel.x = cell.x - 1.0 - seat_pixel.x
	# Pixel centres, with the bottom edge of foot_y touching the board.
	saddle.position = Vector3(seat_pixel.x + 0.5 - cell.x * 0.5, foot + 0.5 - seat_pixel.y, 0) * pixel_size
	var mat := body.material_override as ShaderMaterial
	mat.set_shader_parameter("atlas", _sheets[key])
	mat.set_shader_parameter("strip", Vector2(frame, count))
	var flap := sin(clock * (7.6 if heavy else 10.8)) * (0.195 if heavy else 0.168)
	mat.set_shader_parameter("flap", flap if flies and assist else 0.0)
	var strike := key == "attack"
	hero_frame = int(clock * 4.0) % 4
	if strike:
		var diff := frame - int(strip.hit_frame)
		hero_frame = 0 if diff < -4 else (1 if diff < 0 else (2 if diff < 3 else 3))
	var waist: int = WAISTS[hero][hero_frame] if strike else 32
	var dir := -1.0 if left else 1.0
	rider.rotation.z = dir * (-0.13 if strike and hero_frame == 2 else -0.035)
	rider.position = rider.basis * Vector3((31.5 - waist) * dir, 5.5, 0.0) * HUMAN + Vector3.BACK * 0.003
	var coat := rider.material_override as ShaderMaterial
	coat.set_shader_parameter("mirrored", left)
	coat.set_shader_parameter("strip", Vector2(hero_frame, 4))
	coat.set_shader_parameter("waist", float(waist))
	coat.set_shader_parameter("axe_release", strike and hero == "bern" and hero_frame == 1
		and seconds >= float(strip.hit_frame)/float(strip.fps) - 0.15)
	coat.set_shader_parameter("thrust", strike and hero == "celia" and hero_frame == 2)
	coat.set_shader_parameter("atlas", _sheets.hero_attack if strike else _sheets.hero_idle)


func grip() -> Vector3:
	return saddle.to_global(Vector3(-0.19 if flip_h else 0.19, 0.145, 0.015))
