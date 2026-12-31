extends RefCounted
## Materials of the harbour. Every one is registered here, so staging (dusk, spell light, windows in walls) can reach the whole set at once
## without project-wide shader globals. The light of the morning stands in one place: HOURS. Light values are linear.

const HOME: String = "res://scenes/map_v8_hd2d/"
const NOISE: Texture2D = preload("res://assets/terrain/noise_fbm_256.png")

## 0 = the sun has just come up behind thin haze, after a night of rain; 1 = an hour later, whiter. The direction never changes, because shadows
## and bounce light are laid out for it.
const HOURS: Array[Dictionary] = [
	{"sun": Vector3(1.0, 0.80, 0.56), "sun_energy": 2.25, "sky": Vector3(1.12, 1.30, 1.56), "evening": Vector3(1.0, 1.0, 1.0), "fire": 0.0,
		"haze_color": Vector3(0.66, 0.68, 0.68), "haze_glow": Vector3(0.26, 0.15, 0.05), "mist_color": Vector3(0.74, 0.75, 0.74), "sky_top": Vector3(0.20, 0.38, 0.58), "sky_edge": Vector3(0.84, 0.76, 0.66)},
	{"sun": Vector3(1.0, 0.88, 0.72), "sun_energy": 2.35, "sky": Vector3(1.20, 1.36, 1.60), "evening": Vector3(1.0, 1.0, 1.0), "fire": 0.0,
		"haze_color": Vector3(0.66, 0.71, 0.73), "haze_glow": Vector3(0.16, 0.10, 0.04), "mist_color": Vector3(0.74, 0.78, 0.79), "sky_top": Vector3(0.15, 0.36, 0.64), "sky_edge": Vector3(0.78, 0.80, 0.78)},
]

static var stage: Dictionary = {}
static var now: Dictionary = {}
static var mats: Array[ShaderMaterial] = []
static var _shared: Dictionary = {}


static func open() -> void:
	mats.clear()
	stage = (load(HOME + "res/stage.res") as Resource).get_meta("stage")
	var skins: Resource = load(HOME + "res/skins.res")
	var k: Array = stage["scale"]
	_shared = {
		"skin_a": _stack(skins.get_meta("a")), "skin_b": _stack(skins.get_meta("b")), "prop_tex": _stack(skins.get_meta("prop")),
		"leaf_tex": load(HOME + "res/leaf.res"), "soft_tex": _cloud(), "noise_tex": NOISE, "light_scale": Vector4(k[0], k[1], k[2], k[3]),
		"sun_dir": vec(stage["sun_dir"]), "dusk": Vector3.ONE, "pool": Vector4.ZERO, "pool_size": Vector2(0.0, 2.4), "cast_light": Vector4.ZERO, "cast_color": Vector3.ZERO,
	}


static func close() -> void:
	mats.clear()
	_shared.clear()


## The materials travel as WebP bytes and are opened here on the calling thread (avoids WorkerThreadPool deadlock in exported packs).
static func _stack(files: Array) -> Texture2DArray:
	var images: Array[Image] = []
	images.resize(files.size())
	for i: int in range(files.size()):
		var img: Image = Image.new()
		img.load_webp_from_buffer(files[i])
		img.generate_mipmaps()
		images[i] = img
	for img: Image in images:                      # a lossless picture without transparency may come back as RGB
		if img.get_format() != images[0].get_format():
			img.convert(images[0].get_format())
	var t: Texture2DArray = Texture2DArray.new()
	t.create_from_images(images)
	return t


static func _cloud() -> ImageTexture:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = 7
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.018
	n.fractal_octaves = 4
	var img: Image = n.get_seamless_image(256, 256)
	img.convert(Image.FORMAT_R8)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func rgb(a: Array) -> Color:
	return Color(a[0], a[1], a[2])


static func make(shader: Shader, params: Dictionary = {}) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = shader
	for key: String in _shared:
		m.set_shader_parameter(key, _shared[key])
	for key: String in params:
		m.set_shader_parameter(key, params[key])
	mats.append(m)
	return m


static func forget(m: ShaderMaterial) -> void:
	mats.erase(m)


static func set_all(param: StringName, value: Variant) -> void:
	_shared[String(param)] = value
	for m: ShaderMaterial in mats:
		m.set_shader_parameter(param, value)


static func shared(param: String) -> Variant:
	return _shared.get(param)


static func set_hour(h: float) -> void:
	for key: String in HOURS[0]:
		now[key] = lerp(HOURS[0][key], HOURS[1][key], clampf(h, 0.0, 1.0))
	for key: String in ["evening", "haze_color", "haze_glow", "mist_color", "sky_top", "sky_edge"]:
		set_all(key, now[key])
	set_all("hour", h)
