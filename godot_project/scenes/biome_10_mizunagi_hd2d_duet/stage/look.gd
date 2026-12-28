extends RefCounted
## Materials and the hour. Every material is registered here, so morning, noon, evening and the tide reach all of them at once
## without project-wide shader globals. The colours of the three hours stand in one place: HOURS.

const HOME: String = "res://scenes/biome_10_mizunagi_hd2d_duet/"

## hour 0 = 花曇りの朝, 0.5 = 潮の昼, 1 = 提灯の宵. All light values are linear; the finishing pass turns them into screen colours.
const HOURS: Array[Dictionary] = [
	{
		"sun_light": Vector3(2.45, 1.95, 1.58), "sky_light": Vector3(1.02, 1.04, 1.26), "bounce_light": Vector3(5.2, 4.0, 3.3), "lamp": Vector3(1.0, 0.52, 0.20), "lamp_power": 0.75, "lamp_k": 0.9,
		"glimmer": Vector3(0.26, 0.26, 0.30), "shade_floor": Vector3(0.085, 0.085, 0.120), "haze_color": Vector3(0.86, 0.80, 0.90), "haze_len": 40.0, "cloud": 0.42,
		"water_tint": Vector3(0.36, 0.66, 0.68), "water_body": Vector3(0.090, 0.240, 0.270), "sky_low": Vector3(1.05, 0.86, 0.86), "sky_high": Vector3(0.36, 0.46, 0.68), "mirror_k": 0.52, "glint": 0.55, "foam_light": Vector3(1.10, 1.04, 1.04),
		"exposure": 0.72, "saturation": 1.06, "contrast": 1.0, "shadow_tint": Vector3(0.94, 0.96, 1.12), "light_tint": Vector3(1.03, 1.0, 0.97), "vignette": 0.20, "bloom": 0.55, "lift": Vector3(0.004, 0.004, 0.008),
	},
	{
		"sun_light": Vector3(3.60, 3.12, 2.42), "sky_light": Vector3(0.74, 0.94, 1.26), "bounce_light": Vector3(6.8, 5.6, 4.0), "lamp": Vector3(1.0, 0.54, 0.22), "lamp_power": 0.12, "lamp_k": 0.4,
		"glimmer": Vector3(0.34, 0.44, 0.40), "shade_floor": Vector3(0.060, 0.080, 0.115), "haze_color": Vector3(0.66, 0.90, 1.06), "haze_len": 74.0, "cloud": 0.26,
		"water_tint": Vector3(0.24, 0.72, 0.76), "water_body": Vector3(0.022, 0.230, 0.285), "sky_low": Vector3(0.80, 1.00, 1.10), "sky_high": Vector3(0.13, 0.34, 0.66), "mirror_k": 0.46, "glint": 1.0, "foam_light": Vector3(1.75, 1.75, 1.65),
		"exposure": 0.70, "saturation": 1.08, "contrast": 1.02, "shadow_tint": Vector3(0.92, 0.98, 1.10), "light_tint": Vector3(1.03, 1.0, 0.95), "vignette": 0.18, "bloom": 0.45, "lift": Vector3(0.002, 0.004, 0.007),
	},
	{
		"sun_light": Vector3(0.26, 0.28, 0.66), "sky_light": Vector3(0.165, 0.185, 0.430), "bounce_light": Vector3(0.60, 0.55, 1.15), "lamp": Vector3(1.0, 0.50, 0.175), "lamp_power": 2.5, "lamp_k": 2.3,
		"glimmer": Vector3(0.05, 0.04, 0.08), "shade_floor": Vector3(0.018, 0.018, 0.050), "haze_color": Vector3(0.150, 0.090, 0.200), "haze_len": 56.0, "cloud": 0.25,
		"water_tint": Vector3(0.28, 0.46, 0.66), "water_body": Vector3(0.006, 0.020, 0.055), "sky_low": Vector3(0.62, 0.215, 0.240), "sky_high": Vector3(0.020, 0.032, 0.125), "mirror_k": 0.80, "glint": 0.0, "foam_light": Vector3(0.17, 0.17, 0.33),
		"exposure": 1.10, "saturation": 1.08, "contrast": 1.0, "shadow_tint": Vector3(0.92, 0.95, 1.16), "light_tint": Vector3(1.04, 1.0, 0.94), "vignette": 0.30, "bloom": 0.85, "lift": Vector3(0.004, 0.004, 0.012),
	},
]
const GRADE: Array[String] = ["exposure", "saturation", "contrast", "shadow_tint", "light_tint", "vignette", "bloom", "lift"]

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
	var r: Array = stage["rect"]
	_shared = {
		"noise_tex": load(HOME + "res/noise.res"), "sun_dir": vec(stage["sun_dir"]), "floor_rect": Vector4(r[0], r[1], r[2], r[3]),
		"light_scale": Vector4(stage["scale"][0], stage["scale"][1], stage["scale"][2], stage["scale"][3]),
		"probe_all": load(HOME + "res/probe_all.res"), "probe_side": load(HOME + "res/probe_side.res"),
		"skin_tex": _layers("skin"), "relief_tex": _layers("relief"), "leaf_tex": load(HOME + "res/leaf.res"),
	}


static func _layers(id: String) -> Texture2DArray:
	var list: Array[Image] = []
	for img: Image in (load(HOME + "res/" + id + ".res") as Resource).get_meta("layers"):
		list.append(img)
	var t: Texture2DArray = Texture2DArray.new()
	t.create_from_images(list)
	return t


static func close() -> void:
	_mats.clear()
	_shared.clear()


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
	for key: String in now:
		if (key not in GRADE or key == "exposure") and not key.begins_with("lamp"):
			set_all(key, now[key])
	set_all("lamp_k", now["lamp_k"])
	set_all("hour", h)
