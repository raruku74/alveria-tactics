extends RefCounted
## Materials and the hour. Every material is registered here, so noon, dusk and night reach all of them at once without project-wide
## shader globals. The colours of the three hours stand in one place: HOURS.

const HOME: String = "res://scenes/biome_05_zaharia_hd2d_duet/"

## hour 0 = 灼熱の真昼, 0.5 = 紅の砂漠夕暮れ, 1 = 星砂の月夜. Light values are linear; the finishing pass turns them into screen colours.
const HOURS: Array[Dictionary] = [
	{
		"sun_light": Vector3(4.10, 3.35, 2.25), "sky_light": Vector3(0.24, 0.60, 1.85), "bounce_light": Vector3(6.6, 4.4, 2.3), "dusk_light": Vector3(0, 0, 0), "shade_floor": Vector3(0.018, 0.036, 0.095),
		"lamp": Vector3(1.0, 0.54, 0.20), "lamp_power": 0.10, "lamp_k": 0.35,
		"haze_color": Vector3(1.80, 1.46, 1.02), "haze_sun": Vector3(0.20, 0.15, 0.08), "haze_len": 118.0, "sky_low": Vector3(1.00, 1.02, 0.98), "sky_high": Vector3(0.10, 0.34, 0.78), "sky_mid": Vector3(0.30, 0.68, 1.12), "sky_top": Vector3(0.030, 0.185, 0.66),
		"disc": Vector3(16.0, 14.0, 10.0), "disc_size": 0.020, "star_k": 0.0,
		"water_tint": Vector3(0.150, 0.800, 0.780), "water_body": Vector3(0.005, 0.345, 0.360), "mirror_k": 0.40, "glint": 1.0, "seam_light": Vector3(1.9, 1.85, 1.65),
		"gold_glow": 0.0, "sparkle": 0.30, "sparkle_color": Vector3(2.4, 2.1, 1.5), "mirage": 0.90, "streamers": 0.60, "night": 0.0,
		"mote": Vector3(1.55, 1.18, 0.66), "mote_amount": 0.75, "mote_glow": 0.0,
		"exposure": 0.62, "saturation": 1.10, "contrast": 1.05, "shadow_tint": Vector3(0.84, 0.95, 1.28), "light_tint": Vector3(1.03, 1.0, 0.94), "vignette": 0.16, "bloom": 0.40, "lift": Vector3(0.002, 0.003, 0.006), "heat": 1.0,
	},
	{
		"sun_light": Vector3(6.20, 2.10, 0.62), "sky_light": Vector3(0.30, 0.27, 0.72), "bounce_light": Vector3(0, 0, 0), "dusk_light": Vector3(6.0, 2.0, 0.95), "shade_floor": Vector3(0.036, 0.022, 0.075),
		"lamp": Vector3(1.0, 0.50, 0.17), "lamp_power": 0.95, "lamp_k": 1.7,
		"haze_color": Vector3(1.42, 0.52, 0.29), "haze_sun": Vector3(1.10, 0.42, 0.10), "haze_len": 92.0, "sky_low": Vector3(1.25, 0.56, 0.36), "sky_high": Vector3(0.22, 0.17, 0.42), "sky_mid": Vector3(0.72, 0.24, 0.32), "sky_top": Vector3(0.095, 0.075, 0.28),
		"disc": Vector3(18.0, 7.0, 2.0), "disc_size": 0.030, "star_k": 0.12,
		"water_tint": Vector3(0.24, 0.62, 0.66), "water_body": Vector3(0.012, 0.105, 0.150), "mirror_k": 0.58, "glint": 1.2, "seam_light": Vector3(1.7, 0.90, 0.60),
		"gold_glow": 0.10, "sparkle": 0.25, "sparkle_color": Vector3(3.0, 1.5, 0.7), "mirage": 0.35, "streamers": 0.75, "night": 0.12,
		"mote": Vector3(2.1, 0.92, 0.36), "mote_amount": 0.95, "mote_glow": 0.0,
		"exposure": 0.62, "saturation": 1.12, "contrast": 1.04, "shadow_tint": Vector3(0.96, 0.92, 1.16), "light_tint": Vector3(1.04, 1.0, 0.93), "vignette": 0.24, "bloom": 0.60, "lift": Vector3(0.005, 0.003, 0.010), "heat": 0.35,
	},
	{
		"sun_light": Vector3(0.25, 0.43, 1.30), "sky_light": Vector3(0.070, 0.128, 0.400), "bounce_light": Vector3(0.20, 0.35, 0.85), "dusk_light": Vector3(0, 0, 0), "shade_floor": Vector3(0.012, 0.020, 0.060),
		"lamp": Vector3(1.0, 0.50, 0.165), "lamp_power": 2.6, "lamp_k": 2.6,
		"haze_color": Vector3(0.080, 0.115, 0.260), "haze_sun": Vector3(0.05, 0.08, 0.16), "haze_len": 80.0, "sky_low": Vector3(0.115, 0.165, 0.360), "sky_high": Vector3(0.018, 0.032, 0.120), "sky_mid": Vector3(0.045, 0.072, 0.200), "sky_top": Vector3(0.008, 0.016, 0.066),
		"disc": Vector3(2.4, 2.8, 3.6), "disc_size": 0.026, "star_k": 1.0,
		"water_tint": Vector3(0.20, 0.52, 0.66), "water_body": Vector3(0.003, 0.028, 0.060), "mirror_k": 0.80, "glint": 0.8, "seam_light": Vector3(0.36, 0.50, 0.80),
		"gold_glow": 0.55, "sparkle": 0.70, "sparkle_color": Vector3(0.65, 0.95, 1.7), "mirage": 0.0, "streamers": 0.35, "night": 1.0,
		"mote": Vector3(0.55, 0.62, 0.80), "mote_amount": 0.30, "mote_glow": 1.0,
		"exposure": 1.15, "saturation": 1.08, "contrast": 1.0, "shadow_tint": Vector3(0.92, 0.96, 1.16), "light_tint": Vector3(1.04, 1.0, 0.94), "vignette": 0.28, "bloom": 0.85, "lift": Vector3(0.004, 0.005, 0.014), "heat": 0.0,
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
	map = JSON.parse_string(FileAccess.get_file_as_string(HOME + "data/map_zaharia_oasis.json")) if FileAccess.file_exists(HOME + "data/map_zaharia_oasis.json") else meta.get_meta("map")
	var r: Array = stage["rect"]
	var p: Array = stage["pool_rect"]
	_shared = {
		"floor_rect": Vector4(r[0], r[1], r[2], r[3]), "pool_rect": Vector4(p[0], p[1], p[2], p[3]), "level": float(stage["level"]),
		"light_scale": Vector4(stage["scale"][0], stage["scale"][1], stage["scale"][2], stage["scale"][3]),
		"sun_folded": 1.0 if SUN_FOLDED else 0.0,
		"noise_tex": texture("noise"), "sand_tex": texture("sand"), "paint_tex": texture("floor"), "ground_tex": texture("floor_relief"), "leaf_tex": texture("leaf"),
		"skin_tex": texture("skin"), "relief_tex": texture("relief"), "tile_tex": texture("tile"), "tile_relief": texture("tile_relief"),
		"floorlight_tex": texture("floorlight"), "probe_all": texture("probe_all"), "probe_side": texture("probe_side"), "pool_tex": texture("pool"),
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
		if (key not in GRADE or key == "exposure") and key not in ["lamp", "lamp_power", "mote_amount", "mote_glow"]:
			set_all(key, now[key])
