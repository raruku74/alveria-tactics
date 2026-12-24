extends Node3D
## Chapter 1 of the Claude contest entry.

const Stage := preload("res://scenes/ch01_contest_claude/world/stage.gd")

var stage: Stage
var viewport: SubViewport
var post: HD2DPostProcessor


func _ready() -> void:
	post = $Post
	viewport = SubViewport.new()
	viewport.name = "World"
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.positional_shadow_atlas_size = 1024
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	post.backdrop_enabled = false
	post.bind_source_viewport(viewport)
	_look()
	stage = Stage.new()
	stage.name = "Stage"
	var root: Node3D = Node3D.new()
	viewport.add_child(root)
	root.add_child(stage)
	stage.build(viewport, post)
	_shots()


## Clear evening air: open shadows with a violet-blue cast, creamy lights, tilt-shift only at the rims.
func _look() -> void:
	post.color_levels = 44.0
	post.contrast = 1.04
	post.saturation = 1.08
	post.exposure = 1.04
	post.shadow_tint = Color(0.95, 0.98, 1.08)
	post.highlight_tint = Color(1.03, 1.0, 0.95)
	post.vignette_strength = 0.34
	post.vignette_color = Color(0.03, 0.05, 0.09)
	post.bloom_strength = 0.55
	post.bloom_threshold = 0.78
	post.bloom_warm_bias = 0.25
	post.dof_top_end = 0.16
	post.dof_top_radius = 5.0
	post.dof_bottom_start = 0.88
	post.dof_bottom_radius = 7.0


func _shots() -> void:
	var out: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out = a.trim_prefix("--shots=")
	if out == "":
		return
	var views: Dictionary = {
		"over": {"at": Vector3(8.5, 0.8, 6.4), "ppm": 20.0, "yaw": -30.0, "pitch": 36.0},
		"play": {"at": Vector3(8.2, 0.8, 9.0), "ppm": 38.0, "yaw": -30.0, "pitch": 36.0},
		"altar": {"at": Vector3(8.5, 2.0, 2.8), "ppm": 38.0, "yaw": -30.0, "pitch": 36.0},
		"west": {"at": Vector3(4.0, 0.2, 10.0), "ppm": 44.0, "yaw": -30.0, "pitch": 36.0},
		"east": {"at": Vector3(12.0, 0.2, 8.6), "ppm": 44.0, "yaw": -30.0, "pitch": 36.0},
		"statue": {"at": Vector3(8.6, 5.2, 0.5), "ppm": 24.0, "yaw": -14.0, "pitch": 6.0},
	}
	for v: String in views:
		stage.eye.frame(views[v], true)
		await get_tree().create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, v])
	print("[SHOTS] fps %d, draws %d, tris %d" % [Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	get_tree().quit()
