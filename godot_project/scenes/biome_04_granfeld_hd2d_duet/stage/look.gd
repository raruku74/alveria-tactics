extends RefCounted
## Materials and the hour. Every material is registered here, so morning, noon and dusk reach all of them at once without project-wide
## shader globals. The colours of the three hours stand in one place: HOURS.

const HOME: String = "res://scenes/biome_04_granfeld_hd2d_duet/"

## hour 0 = 澄んだ朝の雲海, 0.5 = 晴天の山の昼, 1 = 赤く染まる山岳の夕暮れ. Light values are linear; the finishing pass turns them into screen colours. After a change of the
## colours of light run tools/glass.py: the picture that the water throws back is mixed from them.
const HOURS: Array[Dictionary] = [
	{
		"sun_light": Vector3(3.55, 2.84, 1.92), "sky_light": Vector3(0.400, 0.540, 0.740), "bounce_light": Vector3(0.90, 0.86, 0.72), "dusk_light": Vector3(0, 0, 0), "shade_floor": Vector3(0.026, 0.036, 0.050),
		"lamp": Vector3(1.0, 0.60, 0.26), "lamp_power": 0.34, "lamp_k": 1.4, "settle": 0.0,
		"haze_color": Vector3(0.66, 0.79, 0.93), "haze_sun": Vector3(0.38, 0.26, 0.10), "haze_len": 420.0, "sky_low": Vector3(0.78, 0.86, 0.94), "sky_high": Vector3(0.24, 0.42, 0.68), "sky_mid": Vector3(0.46, 0.66, 0.90), "sky_top": Vector3(0.100, 0.280, 0.620), "cloud": Vector3(1.30, 1.16, 1.00), "cloud_k": 0.35,
		"disc": Vector3(14.0, 12.0, 8.0), "disc_size": 0.020, "cloud_lit": Vector3(1.62, 1.36, 1.06), "cloud_dim": Vector3(0.52, 0.66, 0.92), "cloud_cover": 1.0,
		"water_body": Vector3(0.080, 0.300, 0.330), "mirror_k": 0.34, "glint": 0.7, "calm": 0.0, "foam_light": Vector3(0.92, 0.98, 1.06), "night": 0.0, "smoke_k": 0.50,
		"mote": Vector3(1.5, 1.4, 1.2), "mote_amount": 0.22,
		"exposure": 0.98, "saturation": 1.02, "contrast": 1.05, "shadow_tint": Vector3(0.95, 1.0, 1.06), "light_tint": Vector3(1.02, 1.0, 0.95), "vignette": 0.13, "bloom": 0.46, "lift": Vector3(0.003, 0.005, 0.008),
	},
	{
		"sun_light": Vector3(3.95, 3.72, 3.20), "sky_light": Vector3(0.345, 0.475, 0.670), "bounce_light": Vector3(2.00, 1.95, 1.80), "dusk_light": Vector3(0, 0, 0), "shade_floor": Vector3(0.022, 0.032, 0.046),
		"lamp": Vector3(1.0, 0.60, 0.26), "lamp_power": 0.10, "lamp_k": 0.60, "settle": 0.0,
		"haze_color": Vector3(0.50, 0.72, 1.00), "haze_sun": Vector3(0.16, 0.14, 0.10), "haze_len": 640.0, "sky_low": Vector3(0.62, 0.82, 1.02), "sky_high": Vector3(0.12, 0.34, 0.74), "sky_mid": Vector3(0.24, 0.52, 0.98), "sky_top": Vector3(0.040, 0.180, 0.580), "cloud": Vector3(2.05, 2.10, 2.16), "cloud_k": 0.70,
		"disc": Vector3(16.0, 15.0, 13.0), "disc_size": 0.018, "cloud_lit": Vector3(1.90, 1.92, 1.92), "cloud_dim": Vector3(0.56, 0.74, 1.04), "cloud_cover": 0.52,
		"water_body": Vector3(0.050, 0.280, 0.330), "mirror_k": 0.22, "glint": 1.0, "calm": 0.0, "foam_light": Vector3(1.15, 1.20, 1.24), "night": 0.0, "smoke_k": 0.42,
		"mote": Vector3(1.6, 1.6, 1.4), "mote_amount": 0.12,
		"exposure": 0.95, "saturation": 1.04, "contrast": 1.06, "shadow_tint": Vector3(0.95, 1.0, 1.05), "light_tint": Vector3(1.0, 1.0, 0.98), "vignette": 0.11, "bloom": 0.34, "lift": Vector3(0.002, 0.004, 0.006),
	},
	{
		"sun_light": Vector3(5.60, 1.72, 0.46), "sky_light": Vector3(0.285, 0.280, 0.370), "bounce_light": Vector3(0, 0, 0), "dusk_light": Vector3(2.30, 0.74, 0.28), "shade_floor": Vector3(0.028, 0.026, 0.044),
		"lamp": Vector3(1.0, 0.56, 0.20), "lamp_power": 0.95, "lamp_k": 3.0, "settle": 0.45,
		"haze_color": Vector3(0.80, 0.38, 0.36), "haze_sun": Vector3(0.70, 0.22, 0.04), "haze_len": 520.0, "sky_low": Vector3(0.96, 0.52, 0.36), "sky_high": Vector3(0.24, 0.18, 0.36), "sky_mid": Vector3(0.72, 0.36, 0.40), "sky_top": Vector3(0.130, 0.110, 0.300), "cloud": Vector3(1.50, 0.56, 0.32), "cloud_k": 0.80,
		"disc": Vector3(16.0, 7.0, 2.4), "disc_size": 0.028, "cloud_lit": Vector3(2.30, 0.80, 0.32), "cloud_dim": Vector3(0.36, 0.22, 0.40), "cloud_cover": 0.88,
		"water_body": Vector3(0.080, 0.150, 0.190), "mirror_k": 0.42, "glint": 0.8, "calm": 0.0, "foam_light": Vector3(1.02, 0.66, 0.58), "night": 0.35, "smoke_k": 0.50,
		"mote": Vector3(1.7, 0.9, 0.4), "mote_amount": 0.24,
		"exposure": 0.98, "saturation": 1.06, "contrast": 1.05, "shadow_tint": Vector3(0.94, 0.98, 1.06), "light_tint": Vector3(1.03, 0.99, 0.93), "vignette": 0.18, "bloom": 0.60, "lift": Vector3(0.005, 0.004, 0.009),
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
	map = JSON.parse_string(FileAccess.get_file_as_string(HOME + "data/map_granfeld_gorge_fort.json")) if FileAccess.file_exists(HOME + "data/map_granfeld_gorge_fort.json") else meta.get_meta("map")
	var r: Array = stage["rect"]
	var p: Array = stage["river_rect"]
	var q: Array = stage["glass_rect"]
	_shared = {
		"floor_rect": Vector4(r[0], r[1], r[2], r[3]), "sea_rect": Vector4(p[0], p[1], p[2], p[3]), "glass_rect": Vector4(q[0], q[1], q[2], q[3]), "level": float(stage["level"]),
		"light_scale": Vector4(stage["scale"][0], stage["scale"][1], stage["scale"][2], stage["scale"][3]),
		"sun_folded": 1.0 if SUN_FOLDED else 0.0,
		"noise_tex": texture("noise"), "cloud_tex": texture("clouds"), "cloud_top": float(stage["cloud_top"]), "turf_tex": texture("turf"), "sky_tex": texture("flow"), "glass_tex": texture("glass"), "paint_tex": texture("floor"), "ground_tex": texture("floor_relief"), "leaf_tex": texture("leaf"),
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
