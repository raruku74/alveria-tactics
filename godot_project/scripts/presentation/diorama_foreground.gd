class_name DioramaForeground
extends Node

## Independent framing layer (#16 dead branch, #17 ruin corner): its own small 3D world with its own
## rim light, drawn into a transparent SubViewport that HD2DPostProcessor lens-blurs as a whole.
## Pieces live in camera space, so they frame every view; panning shifts them faster than the map (parallax).

const LENS_DISTANCE: float = 3.2
const PARALLAX: float = 0.085
const FOLIAGE_TEX: Texture2D = preload("res://scenes/ch01_diorama/textures/ch01_foliage_atlas.png")

var _viewport: SubViewport = SubViewport.new()
var _camera: Camera3D = Camera3D.new()
var _anchor: Node3D = Node3D.new()
var _rig: DioramaCameraRig
var _post: HD2DPostProcessor
var _target_opacity: float = 1.0

## Share of the screen width covered by a panel on the right; the right-hand frame moves next to it.
var right_inset: float = 0.0:
	set(v):
		right_inset = v
		_follow()


func setup(rig: DioramaCameraRig, post: HD2DPostProcessor, placer: DioramaPropPlacer) -> void:
	_rig = rig
	_post = post
	_viewport.name = "ForegroundViewport"
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_camera.fov = rig.fov_deg
	_camera.near = 0.2
	_viewport.add_child(_camera)
	_camera.current = true
	_anchor.name = "ForegroundFrame"
	_anchor.position = Vector3(0.0, 0.0, -LENS_DISTANCE)
	_viewport.add_child(_anchor)
	_add_light()

	var home: Node3D = placer.world
	placer.world = _anchor
	for p: Dictionary in placer.frame_props:
		# x picks the corner of the screen; scale and yaw come from the JSON.
		var side: float = -1.0 if float(p["x"]) < 7.0 else 1.0
		var s: float = float(p["scale"]) * 0.23
		var holder: Node3D = Node3D.new()
		holder.set_meta("side", side)
		_anchor.add_child(holder)
		placer.world = holder
		placer.spawn(str(p["glb"]).get_basename(), Vector3(-side * 0.30, 0.0, 0.0), Vector3.ONE * s, float(p["rot_y_deg"]) + side * 90.0)
	placer.world = home
	_add_ruin(placer, 1.0)
	_add_leaves(1.0)
	post.bind_foreground_viewport(_viewport)
	rig.view_changed.connect(_follow)
	_follow()


func _add_light() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.30, 0.36, 0.66)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 2.6
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	_viewport.add_child(we)
	var rim: DirectionalLight3D = DirectionalLight3D.new()
	rim.light_color = Color(1.0, 0.60, 0.36)
	rim.light_energy = 1.5
	rim.look_at_from_position(Vector3(-3.0, 3.2, -1.6), Vector3.ZERO, Vector3.UP)
	_viewport.add_child(rim)


## #17 closes the lower corner across from the branch: broken wall, falling towards the stage.
func _add_ruin(placer: DioramaPropPlacer, side: float) -> void:
	var holder: Node3D = Node3D.new()
	holder.set_meta("side", side)
	_anchor.add_child(holder)
	var home: Node3D = placer.world
	placer.world = holder
	placer.spawn("prop_frame_ruin_corner_01", Vector3(-0.02, -0.05, -0.05), Vector3.ONE * 0.36, -62.0)
	placer.world = home


## Dark leaves grow over the ruin and tie it to the ground.
func _add_leaves(side: float) -> void:
	var holder: Node3D = Node3D.new()
	holder.set_meta("side", side)
	_anchor.add_child(holder)
	for l: Array in [[Vector3(-0.22, 0.04, 0.22), 0.24, 0], [Vector3(-0.32, 0.02, 0.16), 0.18, 2]]:
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = FOLIAGE_TEX
		atlas.region = Rect2(64.0 * float(l[2]), 0.0, 64.0, 64.0)
		var spr: Sprite3D = Sprite3D.new()
		spr.texture = atlas
		spr.pixel_size = float(l[1]) / 64.0
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		spr.modulate = Color(0.24, 0.25, 0.36)
		spr.position = l[0]
		holder.add_child(spr)


func _follow() -> void:
	if _rig == null:
		return
	var half_h: float = LENS_DISTANCE * tan(deg_to_rad(_rig.fov_deg) * 0.5)
	var win: Vector2 = Vector2(_viewport.size)
	var half_w: float = half_h * win.x / maxf(win.y, 1.0)
	var off: Vector2 = (_rig.focus - Vector2(7.5, 6.0)) * PARALLAX
	for holder: Node in _anchor.get_children():
		var side: float = float(holder.get_meta("side", 1.0))
		var inset: float = 0.10 if side < 0.0 else 0.06
		(holder as Node3D).position = Vector3(side * (half_w - inset) - (2.0 * half_w * right_inset if side > 0.0 else 0.0) - clampf(off.x, -0.30, 0.30), -half_h - 0.13 + clampf(off.y, -0.10, 0.10), 0.0)


## Fades the frame while the tile the player is working on lies underneath it (canvas UV 0..1).
func keep_clear(uv: Vector2) -> void:
	var under: bool = uv.y > 0.62 and (uv.x < 0.24 or uv.x > 0.86 - right_inset)
	_target_opacity = 0.22 if under else 1.0


func _process(delta: float) -> void:
	if _post != null and absf(_post.foreground_opacity - _target_opacity) > 0.004:
		_post.foreground_opacity = move_toward(_post.foreground_opacity, _target_opacity, delta * 4.0)
