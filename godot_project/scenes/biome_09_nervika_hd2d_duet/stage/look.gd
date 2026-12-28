extends RefCounted
## Materials and the hour. Every material is registered here, so noon, dusk and night reach all of them at once without project-wide
## shader globals. The colours of the three hours stand in one place: HOURS.

const HOME: String = "res://scenes/biome_09_nervika_hd2d_duet/"

## hour 0 = 冬の澄んだ晴天, 0.5 = 蒼氷の夕暮れ, 1 = 星雪の月夜. Light values are linear; the finishing pass turns them into screen colours.
const HOURS: Array[Dictionary] = [
	{
		"sun_light": Vector3(2.62, 2.40, 2.02), "sky_light": Vector3(0.215, 0.430, 0.95), "bounce_light": Vector3(2.7, 2.65, 2.6), "dusk_light": Vector3(0, 0, 0), "shade_floor": Vector3(0.020, 0.032, 0.062),
		"lamp": Vector3(1.0, 0.54, 0.20), "lamp_power": 0.22, "lamp_k": 0.75, "snow_deep": Vector3(0.42, 0.72, 1.12),
		"haze_color": Vector3(0.80, 0.98, 1.22), "haze_sun": Vector3(0.30, 0.24, 0.14), "haze_len": 150.0, "sky_low": Vector3(0.78, 1.00, 1.26), "sky_high": Vector3(0.10, 0.27, 0.62), "sky_mid": Vector3(0.34, 0.66, 1.10), "sky_top": Vector3(0.045, 0.190, 0.60), "cloud": Vector3(0.80, 0.86, 0.94),
		"disc": Vector3(16.0, 15.0, 13.0), "disc_size": 0.018, "star_k": 0.0, "aurora": Vector3(0, 0, 0),
		"ice_shallow": Vector3(0.200, 0.460, 0.520), "ice_deep": Vector3(0.010, 0.075, 0.130), "ice_white": Vector3(0.62, 0.78, 0.86), "mirror_k": 0.30, "dusted": 0.50,
		"sparkle": 0.85, "sparkle_color": Vector3(3.4, 3.4, 3.4), "streamers": 0.45, "settle": 0.25, "night": 0.0, "fresh": 0.0, "flame_k": 2.2, "smoke_k": 0.62,
		"flake": Vector3(1.6, 1.65, 1.75), "flake_amount": 0.10, "glitter": 1.0,
		"exposure": 0.60, "saturation": 1.10, "contrast": 1.10, "shadow_tint": Vector3(0.93, 0.98, 1.12), "light_tint": Vector3(1.02, 1.0, 0.97), "vignette": 0.14, "bloom": 0.34, "lift": Vector3(0.002, 0.003, 0.006),
	},
	{
		"sun_light": Vector3(2.55, 0.86, 0.62), "sky_light": Vector3(0.165, 0.215, 0.62), "bounce_light": Vector3(0, 0, 0), "dusk_light": Vector3(1.9, 0.72, 0.66), "shade_floor": Vector3(0.026, 0.022, 0.066),
		"lamp": Vector3(1.0, 0.395, 0.085), "lamp_power": 1.60, "lamp_k": 2.0, "snow_deep": Vector3(0.46, 0.56, 1.15),
		"haze_color": Vector3(0.92, 0.42, 0.62), "haze_sun": Vector3(1.00, 0.36, 0.20), "haze_len": 118.0, "sky_low": Vector3(0.98, 0.50, 0.66), "sky_high": Vector3(0.16, 0.13, 0.42), "sky_mid": Vector3(0.52, 0.22, 0.52), "sky_top": Vector3(0.075, 0.065, 0.30), "cloud": Vector3(1.10, 0.42, 0.42),
		"disc": Vector3(18.0, 7.0, 3.0), "disc_size": 0.028, "star_k": 0.10, "aurora": Vector3(0, 0, 0),
		"ice_shallow": Vector3(0.170, 0.330, 0.460), "ice_deep": Vector3(0.012, 0.050, 0.120), "ice_white": Vector3(0.58, 0.66, 0.86), "mirror_k": 0.52, "dusted": 0.50,
		"sparkle": 0.40, "sparkle_color": Vector3(3.0, 1.8, 1.7), "streamers": 0.55, "settle": 0.7, "night": 0.25, "fresh": 0.12, "flame_k": 2.3, "smoke_k": 0.55,
		"flake": Vector3(0.95, 0.72, 0.92), "flake_amount": 0.42, "glitter": 0.0,
		"exposure": 0.80, "saturation": 1.10, "contrast": 1.04, "shadow_tint": Vector3(0.90, 0.96, 1.14), "light_tint": Vector3(1.03, 1.0, 0.97), "vignette": 0.22, "bloom": 0.58, "lift": Vector3(0.004, 0.003, 0.010),
	},
	{
		"sun_light": Vector3(0.26, 0.40, 0.92), "sky_light": Vector3(0.056, 0.112, 0.330), "bounce_light": Vector3(0.12, 0.19, 0.42), "dusk_light": Vector3(0, 0, 0), "shade_floor": Vector3(0.010, 0.017, 0.050),
		"lamp": Vector3(1.0, 0.335, 0.045), "lamp_power": 1.70, "lamp_k": 1.9, "snow_deep": Vector3(0.45, 0.72, 1.20),
		"haze_color": Vector3(0.062, 0.110, 0.235), "haze_sun": Vector3(0.05, 0.08, 0.15), "haze_len": 92.0, "sky_low": Vector3(0.095, 0.165, 0.330), "sky_high": Vector3(0.016, 0.036, 0.120), "sky_mid": Vector3(0.026, 0.060, 0.170), "sky_top": Vector3(0.008, 0.018, 0.070), "cloud": Vector3(0.020, 0.034, 0.072),
		"disc": Vector3(2.4, 2.8, 3.6), "disc_size": 0.026, "star_k": 1.0, "aurora": Vector3(0.12, 0.30, 0.40),
		"ice_shallow": Vector3(0.110, 0.300, 0.420), "ice_deep": Vector3(0.008, 0.050, 0.105), "ice_white": Vector3(0.52, 0.68, 0.84), "mirror_k": 0.72, "dusted": 0.55,
		"sparkle": 0.55, "sparkle_color": Vector3(0.75, 1.0, 1.7), "streamers": 0.35, "settle": 1.0, "night": 1.0, "fresh": 1.0, "flame_k": 2.3, "smoke_k": 0.50,
		"flake": Vector3(0.40, 0.46, 0.62), "flake_amount": 1.0, "glitter": 0.0,
		"exposure": 1.15, "saturation": 1.08, "contrast": 1.0, "shadow_tint": Vector3(0.92, 0.97, 1.16), "light_tint": Vector3(1.04, 1.0, 0.94), "vignette": 0.26, "bloom": 0.85, "lift": Vector3(0.004, 0.005, 0.014),
	},
]
## Godot 4.8 sends sunlight through linear_to_srgb() once too often (see sunlit() in shaders/air.gdshaderinc). true = make up for it.
const SUN_FOLDED: bool = true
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
	map = JSON.parse_string(FileAccess.get_file_as_string(HOME + "data/map_nervika_winter_store.json")) if FileAccess.file_exists(HOME + "data/map_nervika_winter_store.json") else meta.get_meta("map")
	var r: Array = stage["rect"]
	var p: Array = stage["lake_rect"]
	_shared = {
		"floor_rect": Vector4(r[0], r[1], r[2], r[3]), "lake_rect": Vector4(p[0], p[1], p[2], p[3]), "level": float(stage["level"]),
		"light_scale": Vector4(stage["scale"][0], stage["scale"][1], stage["scale"][2], stage["scale"][3]),
		"sun_folded": 1.0 if SUN_FOLDED else 0.0,
		"noise_tex": texture("noise"), "snow_tex": texture("snow"), "ice_tex": texture("ice"), "paint_tex": texture("floor"), "ground_tex": texture("floor_relief"), "leaf_tex": texture("leaf"),
		"skin_tex": texture("skin"), "relief_tex": texture("relief"),
		"floorlight_tex": texture("floorlight"), "probe_all": texture("probe_all"), "probe_side": texture("probe_side"), "lake_tex": texture("lake"),
	}


## Pictures travel as small files inside res/*.res (see tools/pack.gd) and are unpacked here once, smaller copies included.
static func texture(id: String) -> Texture:
	var box: Resource = load(HOME + "res/" + id + ".res")
	var list: Array[Image] = []
	for raw: PackedByteArray in box.get_meta("webp", []):
		var img: Image = Image.new()
		img.load_webp_from_buffer(raw)
		img.convert(Image.FORMAT_RGBA8)
		if box.get_meta("mips", false):
			img.generate_mipmaps()
		list.append(img)
	if box.has_meta("image"):
		list.append(box.get_meta("image"))
	if not box.get_meta("array", false):
		return ImageTexture.create_from_image(list[0])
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


## Blends the three hours; h runs from 0 to 1. The sun sinks from noon to dusk; then it goes out before the moon comes up.
static func at(h: float) -> Dictionary:
	var i: int = 0 if h < 0.5 else 1
	var t: float = clampf(h * 2.0 - float(i), 0.0, 1.0)
	var out: Dictionary = {}
	for key: String in HOURS[0]:
		out[key] = lerp(HOURS[i][key], HOURS[i + 1][key], t)
	var noon: Vector3 = vec(stage["suns"]["noon"])
	var dusk: Vector3 = vec(stage["suns"]["dusk"])
	var moon: Vector3 = vec(stage["suns"]["moon"])
	if i == 0:
		out["sun_dir"] = noon.slerp(dusk, t)
	else:
		out["sun_dir"] = dusk if t < 0.5 else moon
		out["sun_light"] = (HOURS[1]["sun_light"] as Vector3) * maxf(0.0, 1.0 - t * 2.0) if t < 0.5 else (HOURS[2]["sun_light"] as Vector3) * (t * 2.0 - 1.0)
		for key: String in ["disc", "haze_sun"]:
			out[key] = (HOURS[1][key] as Vector3) * maxf(0.0, 1.0 - t * 2.0) if t < 0.5 else (HOURS[2][key] as Vector3) * (t * 2.0 - 1.0)
	return out


static func set_hour(h: float) -> void:
	now = at(h)
	for key: String in now:
		if (key not in GRADE or key == "exposure") and key not in ["lamp", "lamp_power", "flake_amount"]:
			set_all(key, now[key])
