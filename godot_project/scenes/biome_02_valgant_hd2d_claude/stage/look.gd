extends RefCounted
## Materials and the hour. Every material is registered here, so day, dusk, night and the pour reach all of them at once
## without project-wide shader globals. The colours of the three hours stand in one place: HOURS. Light values are linear.

const HOME: String = "res://scenes/biome_02_valgant_hd2d_claude/"

## hour 0 = 鉛色の昼, 0.5 = 煤煙の赤い夕, 1 = 眠らぬ炉の夜
const HOURS: Array[Dictionary] = [
	{
		"sun": Vector3(1.0, 0.90, 0.76), "sun_energy": 2.35, "sun_dir": Vector3(0.74, -0.60, -0.33), "sky_light": Vector3(1.22, 1.36, 1.60), "bounce_k": 2.2, "fire": Vector3(1.0, 0.40, 0.115), "fire_k": 0.9,
		"haze_color": Vector3(0.36, 0.41, 0.47), "haze_glow": Vector3(0.12, 0.08, 0.04), "haze_amount": 0.95, "mist_color": Vector3(0.30, 0.36, 0.42), "water_deep": Vector3(0.018, 0.034, 0.036), "water_sky": Vector3(0.42, 0.50, 0.60),
		"smoke": Vector3(0.115, 0.115, 0.125), "smoke_lit": Vector3(0.40, 0.39, 0.39), "sky_top": Vector3(0.24, 0.29, 0.36), "sky_edge": Vector3(0.44, 0.47, 0.50), "shade_floor": Vector3(0.010, 0.012, 0.017),
		"exposure": 1.0, "saturation": 1.12, "contrast": 0.12, "shadow_tint": Color(0.94, 0.98, 1.08), "light_tint": Color(1.03, 1.0, 0.95), "vignette": 0.20, "bloom": 0.45,
	},
	{
		"sun": Vector3(1.0, 0.50, 0.23), "sun_energy": 3.3, "sun_dir": Vector3(0.80, -0.45, -0.40), "sky_light": Vector3(0.98, 0.86, 1.26), "bounce_k": 2.2, "fire": Vector3(1.0, 0.385, 0.10), "fire_k": 1.5,
		"haze_color": Vector3(0.46, 0.20, 0.125), "haze_glow": Vector3(0.30, 0.10, 0.03), "haze_amount": 1.0, "mist_color": Vector3(0.30, 0.17, 0.155), "water_deep": Vector3(0.018, 0.018, 0.026), "water_sky": Vector3(0.56, 0.27, 0.20),
		"smoke": Vector3(0.090, 0.055, 0.060), "smoke_lit": Vector3(0.50, 0.24, 0.15), "sky_top": Vector3(0.22, 0.12, 0.17), "sky_edge": Vector3(0.62, 0.26, 0.13), "shade_floor": Vector3(0.014, 0.008, 0.013),
		"exposure": 1.0, "saturation": 1.08, "contrast": 0.08, "shadow_tint": Color(0.98, 0.94, 1.10), "light_tint": Color(1.03, 0.99, 0.94), "vignette": 0.24, "bloom": 0.60,
	},
	{
		"sun": Vector3(0.50, 0.66, 1.0), "sun_energy": 0.62, "sun_dir": Vector3(0.62, -0.66, -0.42), "sky_light": Vector3(0.30, 0.40, 0.66), "bounce_k": 2.2, "fire": Vector3(1.0, 0.36, 0.085), "fire_k": 3.0,
		"haze_color": Vector3(0.040, 0.050, 0.088), "haze_glow": Vector3(0.200, 0.066, 0.020), "haze_amount": 1.0, "mist_color": Vector3(0.028, 0.040, 0.072), "water_deep": Vector3(0.004, 0.007, 0.012), "water_sky": Vector3(0.050, 0.070, 0.125),
		"smoke": Vector3(0.020, 0.020, 0.030), "smoke_lit": Vector3(0.085, 0.058, 0.060), "sky_top": Vector3(0.020, 0.027, 0.052), "sky_edge": Vector3(0.075, 0.050, 0.060), "shade_floor": Vector3(0.003, 0.004, 0.008),
		"exposure": 1.15, "saturation": 1.08, "contrast": 0.05, "shadow_tint": Color(0.92, 0.96, 1.14), "light_tint": Color(1.04, 0.99, 0.92), "vignette": 0.28, "bloom": 0.85,
	},
]
const SPREAD: Array[String] = ["sky_light", "haze_color", "haze_glow", "haze_amount", "mist_color", "water_deep", "water_sky", "smoke", "smoke_lit", "sky_top", "sky_edge", "shade_floor", "sun_dir"]

static var stage: Dictionary = {}
static var map: Dictionary = {}
static var now: Dictionary = {}
static var _mats: Array[ShaderMaterial] = []
static var _shared: Dictionary = {}


static func open() -> void:
	_mats.clear()
	_shared.clear()
	var meta: Resource = load(HOME + "res/stage.res")
	stage = meta.get_meta("stage")
	map = meta.get_meta("map")
	var skins: Resource = load(HOME + "res/skins.res")
	var r: Array = stage["rect"]
	_shared = {
		"skin_a": _stack(skins.get_meta("a")), "skin_b": _stack(skins.get_meta("b")), "prop_tex": _stack(skins.get_meta("prop")), "soft_tex": _cloud(),
		"floor_rect": Vector4(r[0], r[1], r[2], r[3]), "light_scale": Vector4(stage["scale"][0], stage["scale"][1], stage["scale"][2], stage["scale"][3]),
		"probe_all": load(HOME + "res/probe_all.res"), "probe_side": load(HOME + "res/probe_side.res"),
	}


static func close() -> void:
	_mats.clear()
	_shared.clear()


## The materials travel as WebP bytes and are opened here, several at a time.
static func _stack(files: Array) -> Texture2DArray:
	var images: Array[Image] = []
	images.resize(files.size())
	var job: Callable = func(i: int) -> void:
		var img: Image = Image.new()
		img.load_webp_from_buffer(files[i])
		img.generate_mipmaps()
		images[i] = img
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(job, files.size()))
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


static func make(file: String, params: Dictionary = {}) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(HOME + "shaders/" + file + ".gdshader")
	for key: String in _shared:
		m.set_shader_parameter(key, _shared[key])
	for key: String in params:
		m.set_shader_parameter(key, params[key])
	_mats.append(m)
	return m


static func set_all(key: String, value: Variant) -> void:
	_shared[key] = value
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter(key, value)


## Blends the three hours; h runs from 0 to 1.
static func at(h: float) -> Dictionary:
	var i: int = 0 if h < 0.5 else 1
	var t: float = clampf(h * 2.0 - float(i), 0.0, 1.0)
	var out: Dictionary = {}
	for key: String in HOURS[0]:
		out[key] = lerp(HOURS[i][key], HOURS[i + 1][key], t)
	return out


static func set_hour(h: float) -> void:
	now = at(h)
	now["sun_dir"] = (now["sun_dir"] as Vector3).normalized()
	for key: String in SPREAD:
		set_all(key, now[key])
	var s: Vector3 = (now["sun"] as Vector3) * float(now["sun_energy"])
	set_all("sun_color", s)
	set_all("bounce_light", s * float(now["bounce_k"]))
	set_all("hour", h)
