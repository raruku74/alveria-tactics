extends RefCounted
## Materials and the hour. Every material is registered here, so day, dusk, night and the pour reach all of them at once
## without project-wide shader globals. The colours of the three hours stand in one place: HOURS.

const HOME: String = "res://scenes/biome_02_valgant_duet/"

## hour 0 = 鉛色の昼, 0.5 = 煤煙の赤い夕, 1 = 眠らぬ炉の夜. Light values are linear.
const HOURS: Array[Dictionary] = [
	{
		"sun": Color("#efe3cf"), "sun_energy": 2.7, "sky_light": Vector3(1.55, 1.66, 1.86), "bounce_light": Vector3(4.6, 4.0, 3.2), "fire": Vector3(1.0, 0.43, 0.13), "fire_k": 1.0,
		"shade_floor": Vector3(0.74, 0.78, 0.88), "haze_color": Vector3(0.30, 0.315, 0.335), "haze_amount": 0.95, "smoke_shade": 0.52, "water_deep": Vector3(0.030, 0.062, 0.070), "water_sky": Vector3(0.34, 0.40, 0.47),
		"smoke": Vector3(0.34, 0.335, 0.34), "exposure": 1.02, "saturation": 1.24, "contrast": 1.05, "shadow_tint": Color(0.93, 0.97, 1.08), "light_tint": Color(1.03, 1.0, 0.95), "vignette": 0.22, "bloom": 0.50, "lift": Vector3(0.092, 0.098, 0.120),
	},
	{
		"sun": Color("#ff8a4e"), "sun_energy": 4.2, "sky_light": Vector3(1.40, 0.92, 1.38), "bounce_light": Vector3(6.0, 2.4, 1.2), "fire": Vector3(1.0, 0.40, 0.11), "fire_k": 1.55,
		"shade_floor": Vector3(0.66, 0.42, 0.66), "haze_color": Vector3(0.330, 0.115, 0.070), "haze_amount": 1.0, "smoke_shade": 0.46, "water_deep": Vector3(0.030, 0.034, 0.048), "water_sky": Vector3(0.60, 0.235, 0.150),
		"smoke": Vector3(0.36, 0.170, 0.130), "exposure": 1.02, "saturation": 1.08, "contrast": 1.06, "shadow_tint": Color(1.02, 0.94, 1.08), "light_tint": Color(1.04, 0.99, 0.93), "vignette": 0.26, "bloom": 0.60, "lift": Vector3(0.098, 0.074, 0.106),
	},
	{
		"sun": Color("#8fa4dc"), "sun_energy": 1.9, "sky_light": Vector3(0.560, 0.700, 1.200), "bounce_light": Vector3(1.0, 1.3, 2.2), "fire": Vector3(1.0, 0.375, 0.095), "fire_k": 2.7,
		"shade_floor": Vector3(0.340, 0.390, 0.660), "haze_color": Vector3(0.040, 0.036, 0.074), "haze_amount": 1.05, "smoke_shade": 0.40, "water_deep": Vector3(0.010, 0.018, 0.034), "water_sky": Vector3(0.070, 0.090, 0.165),
		"smoke": Vector3(0.085, 0.066, 0.092), "exposure": 1.06, "saturation": 1.10, "contrast": 1.04, "shadow_tint": Color(0.92, 0.95, 1.14), "light_tint": Color(1.05, 0.99, 0.91), "vignette": 0.30, "bloom": 0.80, "lift": Vector3(0.066, 0.074, 0.136),
	},
]

static var stage: Dictionary = {}
static var map: Dictionary = {}
static var now: Dictionary = {}
static var _mats: Array[ShaderMaterial] = []
static var _shared: Dictionary = {}
static var _grain: Texture2DArray


static func open() -> void:
	_mats.clear()
	_shared.clear()
	var meta: Resource = load(HOME + "res/stage.res")
	stage = meta.get_meta("stage")
	map = meta.get_meta("map")
	var layers: Array[Image] = []
	for img: Image in (load(HOME + "res/grain.res") as Resource).get_meta("layers"):
		layers.append(img)
	_grain = Texture2DArray.new()
	_grain.create_from_images(layers)
	var r: Array = stage["rect"]
	_shared = {
		"grain_tex": _grain, "soft_tex": _grain, "sun_dir": vec(stage["sun_dir"]), "floor_rect": Vector4(r[0], r[1], r[2], r[3]),
		"light_scale": Vector4(stage["scale"][0], stage["scale"][1], stage["scale"][2], stage["scale"][3]),
		"probe_all": load(HOME + "res/probe_all.res"), "probe_side": load(HOME + "res/probe_side.res"),
	}


static func close() -> void:
	_mats.clear()
	_shared.clear()
	_grain = null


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


static func forget(m: ShaderMaterial) -> void:
	_mats.erase(m)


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
	for key: String in ["sky_light", "bounce_light", "shade_floor", "haze_color", "haze_amount", "smoke_shade", "water_deep", "water_sky", "smoke"]:
		set_all(key, now[key])
	set_all("hour", h)
