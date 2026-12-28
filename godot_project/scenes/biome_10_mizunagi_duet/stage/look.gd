extends RefCounted
## Materials and the hour. Every material is registered here, so morning, noon, evening and the tide reach all of them at once
## without project-wide shader globals. The colours of the three hours stand in one place: HOURS.

const HOME: String = "res://scenes/biome_10_mizunagi_duet/"

## hour 0 = 花曇りの朝, 0.5 = 潮の昼, 1 = 提灯の宵. Light values are linear.
const HOURS: Array[Dictionary] = [
	{
		"sun": Color("#ffe2cf"), "sun_energy": 1.25, "sky_light": Vector3(1.62, 1.60, 1.86), "bounce_light": Vector3(3.2, 2.7, 2.6), "lamp": Vector3(1.0, 0.56, 0.24), "lamp_power": 0.55, "lamp_k": 0.62,
		"glimmer": Vector3(0.62, 0.60, 0.66), "shade_floor": Vector3(0.80, 0.79, 0.96), "haze_color": Vector3(0.66, 0.55, 0.57), "haze_amount": 1.0, "cloud": 0.34,
		"water_tint": Vector3(0.40, 0.66, 0.68), "water_body": Vector3(0.070, 0.190, 0.225), "sky_low": Vector3(0.86, 0.66, 0.66), "sky_high": Vector3(0.34, 0.45, 0.62), "mirror_k": 0.46, "glint": 0.75, "foam_light": Vector3(0.88, 0.84, 0.84),
		"exposure": 1.02, "saturation": 1.16, "contrast": 1.03, "shadow_tint": Color(0.97, 0.97, 1.07), "light_tint": Color(1.03, 0.99, 0.97), "vignette": 0.16, "bloom": 0.55, "lift": Vector3(0.090, 0.090, 0.125), "knee": 0.76,
	},
	{
		"sun": Color("#fff0cf"), "sun_energy": 1.95, "sky_light": Vector3(1.12, 1.30, 1.66), "bounce_light": Vector3(4.2, 3.7, 2.9), "lamp": Vector3(1.0, 0.58, 0.26), "lamp_power": 0.12, "lamp_k": 0.10,
		"glimmer": Vector3(0.62, 0.86, 0.80), "shade_floor": Vector3(0.56, 0.72, 0.86), "haze_color": Vector3(0.42, 0.62, 0.68), "haze_amount": 0.9, "cloud": 0.22,
		"water_tint": Vector3(0.24, 0.70, 0.74), "water_body": Vector3(0.020, 0.205, 0.255), "sky_low": Vector3(0.52, 0.72, 0.76), "sky_high": Vector3(0.10, 0.34, 0.58), "mirror_k": 0.36, "glint": 1.0, "foam_light": Vector3(0.93, 0.95, 0.92),
		"exposure": 1.02, "saturation": 1.16, "contrast": 1.05, "shadow_tint": Color(0.94, 1.0, 1.06), "light_tint": Color(1.03, 1.0, 0.95), "vignette": 0.16, "bloom": 0.50, "lift": Vector3(0.066, 0.098, 0.122), "knee": 0.76,
	},
	{
		"sun": Color("#b79be0"), "sun_energy": 1.35, "sky_light": Vector3(0.52, 0.52, 1.02), "bounce_light": Vector3(1.7, 1.3, 2.0), "lamp": Vector3(1.0, 0.47, 0.145), "lamp_power": 2.6, "lamp_k": 1.70,
		"glimmer": Vector3(0.34, 0.22, 0.40), "shade_floor": Vector3(0.33, 0.30, 0.62), "haze_color": Vector3(0.155, 0.085, 0.190), "haze_amount": 1.0, "cloud": 0.25,
		"water_tint": Vector3(0.30, 0.46, 0.66), "water_body": Vector3(0.010, 0.038, 0.105), "sky_low": Vector3(0.62, 0.235, 0.270), "sky_high": Vector3(0.030, 0.050, 0.200), "mirror_k": 0.62, "glint": 0.42, "foam_light": Vector3(0.36, 0.33, 0.54),
		"exposure": 1.05, "saturation": 1.14, "contrast": 1.04, "shadow_tint": Color(0.95, 0.95, 1.12), "light_tint": Color(1.05, 0.99, 0.92), "vignette": 0.24, "bloom": 0.80, "lift": Vector3(0.070, 0.066, 0.140), "knee": 0.76,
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
	for key: String in ["sky_light", "bounce_light", "glimmer", "shade_floor", "haze_color", "haze_amount", "cloud", "water_tint", "water_body", "sky_low", "sky_high", "mirror_k", "glint", "foam_light", "lamp_k"]:
		set_all(key, now[key])
	var c: Color = (now["sun"] as Color).srgb_to_linear()
	set_all("sun_light", Vector3(c.r, c.g, c.b) * float(now["sun_energy"]))
	set_all("hour", h)
