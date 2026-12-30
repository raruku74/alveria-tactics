extends RefCounted
## Materials and the hour. Every material is registered here, so morning, noon and evening reach all of them at once without project-wide
## shader globals. The colours of the three hours stand in one place: HOURS.

const HOME: String = "res://scenes/biome_01_leordia_hd2d_duet/"

## hour 0 = 朝霧の街道, 0.5 = 澄んだ昼, 1 = 蜜色の夕. Light values are linear; the finishing pass turns them into screen colours.
const HOURS: Array[Dictionary] = [
	{
		"sun_light": Vector3(2.05, 1.46, 0.90), "sky_light": Vector3(0.36, 0.45, 0.60), "bounce_light": Vector3(1.5, 1.15, 0.80), "dusk_light": Vector3(0, 0, 0), "shade_floor": Vector3(0.030, 0.036, 0.050),
		"lamp": Vector3(1.0, 0.56, 0.20), "lamp_power": 0.42, "lamp_k": 0.95, "settle": 0.4,
		"haze_color": Vector3(0.80, 0.78, 0.74), "haze_sun": Vector3(0.16, 0.12, 0.06), "haze_len": 78.0, "sky_low": Vector3(0.92, 0.86, 0.76), "sky_high": Vector3(0.28, 0.44, 0.62), "sky_mid": Vector3(0.46, 0.60, 0.74), "sky_top": Vector3(0.160, 0.330, 0.560), "cloud": Vector3(1.05, 0.92, 0.78), "cloud_k": 0.55,
		"disc": Vector3(12.0, 9.0, 6.0), "disc_size": 0.022, "mist_color": Vector3(0.92, 0.82, 0.68), "mist_k": 0.48,
		"water_body": Vector3(0.095, 0.235, 0.235), "mirror_k": 0.38, "glint": 0.8, "foam_light": Vector3(0.86, 0.84, 0.80), "night": 0.1, "flame_k": 2.4, "smoke_k": 0.55,
		"mote": Vector3(1.3, 1.1, 0.8), "mote_amount": 0.45,
		"exposure": 0.86, "saturation": 0.98, "contrast": 1.00, "shadow_tint": Vector3(0.96, 0.99, 1.06), "light_tint": Vector3(1.03, 1.0, 0.95), "vignette": 0.16, "bloom": 0.52, "lift": Vector3(0.004, 0.004, 0.005),
	},
	{
		"sun_light": Vector3(2.80, 2.46, 1.92), "sky_light": Vector3(0.265, 0.385, 0.640), "bounce_light": Vector3(2.6, 2.25, 1.65), "dusk_light": Vector3(0, 0, 0), "shade_floor": Vector3(0.024, 0.030, 0.044),
		"lamp": Vector3(1.0, 0.56, 0.20), "lamp_power": 0.12, "lamp_k": 0.42, "settle": 0.2,
		"haze_color": Vector3(0.72, 0.90, 1.08), "haze_sun": Vector3(0.22, 0.18, 0.10), "haze_len": 150.0, "sky_low": Vector3(0.80, 0.98, 1.18), "sky_high": Vector3(0.12, 0.30, 0.62), "sky_mid": Vector3(0.34, 0.62, 1.00), "sky_top": Vector3(0.060, 0.210, 0.590), "cloud": Vector3(1.35, 1.36, 1.38), "cloud_k": 0.90,
		"disc": Vector3(16.0, 15.0, 13.0), "disc_size": 0.018, "mist_color": Vector3(0.86, 0.86, 0.82), "mist_k": 0.0,
		"water_body": Vector3(0.052, 0.250, 0.235), "mirror_k": 0.33, "glint": 1.0, "foam_light": Vector3(1.10, 1.12, 1.12), "night": 0.0, "flame_k": 2.2, "smoke_k": 0.50,
		"mote": Vector3(1.6, 1.5, 1.2), "mote_amount": 0.30,
		"exposure": 0.82, "saturation": 0.98, "contrast": 1.03, "shadow_tint": Vector3(0.95, 0.99, 1.08), "light_tint": Vector3(1.02, 1.0, 0.97), "vignette": 0.13, "bloom": 0.36, "lift": Vector3(0.002, 0.003, 0.004),
	},
	{
		"sun_light": Vector3(2.95, 1.62, 0.66), "sky_light": Vector3(0.225, 0.265, 0.430), "bounce_light": Vector3(0, 0, 0), "dusk_light": Vector3(2.35, 1.25, 0.56), "shade_floor": Vector3(0.022, 0.023, 0.040),
		"lamp": Vector3(1.0, 0.47, 0.125), "lamp_power": 1.18, "lamp_k": 1.75, "settle": 0.75,
		"haze_color": Vector3(0.98, 0.64, 0.38), "haze_sun": Vector3(0.95, 0.48, 0.16), "haze_len": 112.0, "sky_low": Vector3(1.08, 0.72, 0.42), "sky_high": Vector3(0.22, 0.24, 0.40), "sky_mid": Vector3(0.70, 0.48, 0.42), "sky_top": Vector3(0.155, 0.190, 0.370), "cloud": Vector3(1.55, 0.78, 0.40), "cloud_k": 0.80,
		"disc": Vector3(18.0, 9.0, 3.5), "disc_size": 0.028, "mist_color": Vector3(0.95, 0.66, 0.40), "mist_k": 0.0,
		"water_body": Vector3(0.080, 0.170, 0.180), "mirror_k": 0.52, "glint": 1.3, "foam_light": Vector3(1.02, 0.82, 0.62), "night": 0.35, "flame_k": 2.3, "smoke_k": 0.50,
		"mote": Vector3(2.0, 1.25, 0.55), "mote_amount": 0.85,
		"exposure": 0.92, "saturation": 0.98, "contrast": 1.02, "shadow_tint": Vector3(0.94, 0.98, 1.10), "light_tint": Vector3(1.03, 1.0, 0.96), "vignette": 0.20, "bloom": 0.56, "lift": Vector3(0.004, 0.003, 0.007),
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
	map = JSON.parse_string(FileAccess.get_file_as_string(HOME + "data/map_leordia_bell_bridge.json")) if FileAccess.file_exists(HOME + "data/map_leordia_bell_bridge.json") else meta.get_meta("map")
	var r: Array = stage["rect"]
	var p: Array = stage["river_rect"]
	_shared = {
		"floor_rect": Vector4(r[0], r[1], r[2], r[3]), "river_rect": Vector4(p[0], p[1], p[2], p[3]), "level": float(stage["level"]),
		"light_scale": Vector4(stage["scale"][0], stage["scale"][1], stage["scale"][2], stage["scale"][3]),
		"sun_folded": 1.0 if SUN_FOLDED else 0.0,
		"noise_tex": texture("noise"), "turf_tex": texture("turf"), "flow_tex": texture("flow"), "paint_tex": texture("floor"), "ground_tex": texture("floor_relief"), "leaf_tex": texture("leaf"),
		"skin_tex": texture("skin"), "relief_tex": texture("relief"),
		"floorlight_tex": texture("floorlight"), "probe_all": texture("probe_all"), "probe_side": texture("probe_side"), "river_tex": texture("river"),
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


## Blends the three hours; h runs from 0 to 1. The sun wanders on without a jump.
static func at(h: float) -> Dictionary:
	var i: int = 0 if h < 0.5 else 1
	var t: float = clampf(h * 2.0 - float(i), 0.0, 1.0)
	var out: Dictionary = {}
	for key: String in HOURS[0]:
		out[key] = lerp(HOURS[i][key], HOURS[i + 1][key], t)
	var suns: Array[Vector3] = [vec(stage["suns"]["morning"]), vec(stage["suns"]["noon"]), vec(stage["suns"]["evening"])]
	out["sun_dir"] = suns[i].slerp(suns[i + 1], t)
	return out


static func set_hour(h: float) -> void:
	now = at(h)
	for key: String in now:
		if (key not in GRADE or key == "exposure") and key not in ["lamp", "lamp_power", "mote_amount"]:
			set_all(key, now[key])
