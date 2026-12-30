extends SubViewport
## What the river mirrors. A second, small world holds the things near the water; a camera below the surface looks up at them exactly as
## the battle camera looks down. A third of the picture's size, no sun shadow, no depth texture: cheap and safe on phones.

const Look := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/look.gd")
const SHARE: int = 3

var camera: Camera3D = Camera3D.new()
var _env: Environment = Environment.new()


func setup() -> void:
	name = "Mirror"
	own_world_3d = true
	transparent_bg = true
	use_hdr_2d = true
	msaa_3d = Viewport.MSAA_DISABLED
	positional_shadow_atlas_size = 0
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0, 0, 0, 0)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	camera.environment = _env
	camera.far = 90.0
	add_child(camera)
	camera.current = true


func copy(mesh: Mesh, mat: Material, at: Transform3D) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = at
	add_child(mi)
	return mi


## Puts the camera as deep below the water as the battle camera stands above it.
func follow(eye: Camera3D, level: float) -> void:
	camera.fov = eye.fov
	camera.near = eye.near
	camera.position = Vector3(eye.position.x, 2.0 * level - eye.position.y, eye.position.z)
	camera.rotation = Vector3(-eye.rotation.x, eye.rotation.y, 0.0)


func set_on(on: bool) -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	Look.set_all("mirror_on", 1.0 if on else 0.0)
