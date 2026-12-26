extends RefCounted
## Materials of the cathedral. Every one is registered here, so staging (dusk, spell light, see-through circles)
## can reach the whole set at once without project-wide shader globals.

const HOME: String = "res://scenes/ch01_playable_hd2d/field/"
const NOISE: Texture2D = preload("res://assets/terrain/noise_fbm_256.png")

static var stage: Dictionary = {}
static var mats: Array[ShaderMaterial] = []
static var _shared: Dictionary = {}


static func open() -> void:
	mats.clear()
	stage = JSON.parse_string(FileAccess.get_file_as_string(HOME + "data/stage.json"))
	var g: Array = stage["gobo"]
	var sun: Vector3 = vec(stage["sun_dir"])
	_shared = {
		"gobo_tex": load(HOME + "tex/gobo.res"), "noise_tex": NOISE, "sun_dir": sun,
		"gobo_rect": Vector4(g[0], g[1], g[2], stage["facade_z"]), "dusk": Vector3.ONE, "pool": Vector4.ZERO, "pool_size": Vector2(0.0, 2.4),
		"cast_light": Vector4.ZERO, "cast_color": Vector3.ZERO,
	}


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
