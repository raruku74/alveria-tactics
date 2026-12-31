extends RefCounted
## Materials and the hour. Every material is registered here, so morning, noon and night reach all of them at once without project-wide
## shader globals. The colours of the three hours stand in one place: HOURS.

const HOME: String = "res://scenes/biome_06_sylvarain_hd2d_duet/"

## hour 0 = 朝霧の木漏れ日, 0.5 = 澄んだ昼の森, 1 = 月光と結晶灯の夜. Light values are linear; the finishing pass turns them into screen colours. After a change of the
## colours of light run tools/glass.py: the picture that the water throws back is mixed from them.
const HOURS: Array[Dictionary] = [
	{
		"sun_light": Vector3(3.00, 2.36, 1.36), "sky_light": Vector3(0.440, 0.570, 0.510), "bounce_light": Vector3(1.10, 1.02, 0.66), "dusk_light": Vector3(0, 0, 0), "shade_floor": Vector3(0.030, 0.044, 0.042),
		"lamp": Vector3(0.62, 0.86, 1.0), "lamp_power": 0.42, "lamp_k": 1.1, "settle": 0.0,
		"haze_color": Vector3(0.74, 0.86, 0.74), "haze_sun": Vector3(0.36, 0.30, 0.12), "haze_len": 52.0, "sky_low": Vector3(0.80, 0.88, 0.74), "sky_high": Vector3(0.26, 0.42, 0.36), "sky_mid": Vector3(0.60, 0.76, 0.72), "sky_top": Vector3(0.250, 0.430, 0.500), "cloud": Vector3(1.10, 1.02, 0.84), "cloud_k": 0.40,
		"disc": Vector3(12.0, 10.0, 6.5), "disc_size": 0.022, "mist_color": Vector3(0.80, 0.90, 0.80), "mist_k": 0.24,
		"water_body": Vector3(0.055, 0.170, 0.125), "mirror_k": 0.48, "glint": 0.5, "calm": 0.80, "foam_light": Vector3(0.80, 0.86, 0.80), "night": 0.1, "flame_k": 2.4, "smoke_k": 0.55,
		"mote": Vector3(1.5, 1.4, 0.9), "mote_amount": 0.50, "beam_k": 0.20, "beam_light": Vector3(1.0, 0.88, 0.52), "fly_k": 0.0,
		"exposure": 0.86, "saturation": 1.00, "contrast": 1.02, "shadow_tint": Vector3(0.96, 1.02, 1.02), "light_tint": Vector3(1.02, 1.0, 0.95), "vignette": 0.15, "bloom": 0.55, "lift": Vector3(0.004, 0.006, 0.006),
	},
	{
		"sun_light": Vector3(3.60, 3.42, 2.62), "sky_light": Vector3(0.330, 0.480, 0.500), "bounce_light": Vector3(1.90, 2.05, 1.40), "dusk_light": Vector3(0, 0, 0), "shade_floor": Vector3(0.024, 0.036, 0.040),
		"lamp": Vector3(0.62, 0.86, 1.0), "lamp_power": 0.12, "lamp_k": 0.55, "settle": 0.0,
		"haze_color": Vector3(0.66, 1.00, 0.74), "haze_sun": Vector3(0.18, 0.18, 0.08), "haze_len": 95.0, "sky_low": Vector3(0.62, 0.88, 0.86), "sky_high": Vector3(0.10, 0.32, 0.36), "sky_mid": Vector3(0.34, 0.68, 0.88), "sky_top": Vector3(0.070, 0.280, 0.560), "cloud": Vector3(2.00, 2.08, 2.04), "cloud_k": 0.75,
		"disc": Vector3(16.0, 15.0, 13.0), "disc_size": 0.018, "mist_color": Vector3(0.80, 0.90, 0.84), "mist_k": 0.0,
		"water_body": Vector3(0.028, 0.150, 0.128), "mirror_k": 0.24, "glint": 0.9, "calm": 0.78, "foam_light": Vector3(1.05, 1.12, 1.08), "night": 0.0, "flame_k": 2.2, "smoke_k": 0.50,
		"mote": Vector3(1.6, 1.6, 1.1), "mote_amount": 0.24, "beam_k": 0.075, "beam_light": Vector3(1.0, 1.0, 0.78), "fly_k": 0.0,
		"exposure": 0.88, "saturation": 1.02, "contrast": 1.04, "shadow_tint": Vector3(0.95, 1.01, 1.04), "light_tint": Vector3(1.01, 1.0, 0.97), "vignette": 0.12, "bloom": 0.36, "lift": Vector3(0.002, 0.004, 0.004),
	},
	{
		"sun_light": Vector3(0.46, 0.74, 1.02), "sky_light": Vector3(0.155, 0.285, 0.360), "bounce_light": Vector3(0, 0, 0), "dusk_light": Vector3(0.30, 0.46, 0.60), "shade_floor": Vector3(0.018, 0.034, 0.048),
		"lamp": Vector3(0.58, 0.88, 1.0), "lamp_power": 0.80, "lamp_k": 2.10, "settle": 0.0,
		"haze_color": Vector3(0.060, 0.165, 0.205), "haze_sun": Vector3(0.040, 0.075, 0.095), "haze_len": 70.0, "sky_low": Vector3(0.060, 0.150, 0.200), "sky_high": Vector3(0.020, 0.055, 0.110), "sky_mid": Vector3(0.036, 0.095, 0.165), "sky_top": Vector3(0.012, 0.034, 0.090), "cloud": Vector3(0.13, 0.20, 0.26), "cloud_k": 0.60,
		"disc": Vector3(6.0, 6.8, 7.2), "disc_size": 0.030, "mist_color": Vector3(0.10, 0.20, 0.25), "mist_k": 0.22,
		"water_body": Vector3(0.020, 0.090, 0.110), "mirror_k": 0.56, "glint": 0.8, "calm": 0.95, "foam_light": Vector3(0.30, 0.44, 0.52), "night": 0.85, "flame_k": 2.3, "smoke_k": 0.50,
		"mote": Vector3(0.40, 0.62, 0.72), "mote_amount": 0.20, "beam_k": 0.0, "beam_light": Vector3(0.45, 0.72, 1.0), "fly_k": 1.0,
		"exposure": 1.30, "saturation": 1.02, "contrast": 1.02, "shadow_tint": Vector3(0.92, 1.0, 1.10), "light_tint": Vector3(1.0, 1.0, 1.0), "vignette": 0.20, "bloom": 0.62, "lift": Vector3(0.002, 0.005, 0.009),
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
	map = JSON.parse_string(FileAccess.get_file_as_string(HOME + "data/map_sylvarain_moonstone_forest.json")) if FileAccess.file_exists(HOME + "data/map_sylvarain_moonstone_forest.json") else meta.get_meta("map")
	var r: Array = stage["rect"]
	var p: Array = stage["river_rect"]
	var q: Array = stage["glass_rect"]
	_shared = {
		"floor_rect": Vector4(r[0], r[1], r[2], r[3]), "sea_rect": Vector4(p[0], p[1], p[2], p[3]), "glass_rect": Vector4(q[0], q[1], q[2], q[3]), "level": float(stage["level"]),
		"light_scale": Vector4(stage["scale"][0], stage["scale"][1], stage["scale"][2], stage["scale"][3]),
		"sun_folded": 1.0 if SUN_FOLDED else 0.0,
		"noise_tex": texture("noise"), "turf_tex": texture("turf"), "sky_tex": texture("flow"), "glass_tex": texture("glass"), "paint_tex": texture("floor"), "ground_tex": texture("floor_relief"), "leaf_tex": texture("leaf"),
		"skin_tex": texture("skin"), "relief_tex": texture("relief"),
		"floorlight_tex": texture("floorlight"), "probe_all": texture("probe_all"), "probe_side": texture("probe_side"), "sea_tex": texture("river"),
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
	out["glass_hour"] = Vector2(float(i), t) if t < 1.0 else Vector2(float(i + 1), 0.0)
	var suns: Array[Vector3] = [vec(stage["suns"]["morning"]), vec(stage["suns"]["noon"]), vec(stage["suns"]["evening"])]
	out["sun_dir"] = suns[i].slerp(suns[i + 1], t)
	return out


static func set_hour(h: float) -> void:
	now = at(h)
	for key: String in now:
		if (key not in GRADE or key == "exposure") and key not in ["lamp", "lamp_power", "mote_amount"]:
			set_all(key, now[key])
