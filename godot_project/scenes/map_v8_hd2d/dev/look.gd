extends SceneTree
## Pictures of the empty harbour, without a battle: for judging the stage alone.
## godot --path godot_project --script res://scenes/map_v8_hd2d/dev/look.gd -- --to=<dir> [--size=1920x1080] [--only=name,name]

const Stage := preload("res://scenes/map_v8_hd2d/field/world/stage.gd")
const Picture := preload("res://scenes/map_v8_hd2d/field/world/picture.gd")
const SHOTS: Dictionary = {
	"whole": [Vector3(12.0, 0.4, 7.4), 19.0, -30.0, 44.0, false], "home": [Vector3(6.4, 0.4, 7.8), 34.0, -30.0, 36.0, false], "bridge": [Vector3(11.0, 0.2, 8.0), 52.0, -30.0, 36.0, true],
	"pier": [Vector3(20.6, 0.4, 7.4), 34.0, -30.0, 36.0, false], "low": [Vector3(12.0, 0.4, 7.4), 24.0, -30.0, 21.0, false], "top": [Vector3(12.0, 0.4, 7.4), 24.0, -30.0, 60.0, false], "south": [Vector3(8.0, 0.4, 12.6), 40.0, -30.0, 36.0, false],
}


func _initialize() -> void:
	var to: String = "user://"
	var only: PackedStringArray = []
	var size: Vector2i = Vector2i(1920, 1080)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--to="):
			to = a.trim_prefix("--to=")
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",")
		elif a.begins_with("--size="):
			size = Vector2i(int(a.trim_prefix("--size=").get_slice("x", 0)), int(a.get_slice("x", 1)))
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	root.set_flag(Window.FLAG_BORDERLESS, true)
	root.set_flag(Window.FLAG_MOUSE_PASSTHROUGH, true)
	root.size = size
	root.position = Vector2i(DisplayServer.screen_get_size().x - 8, 0)
	await process_frame
	var post: Picture = Picture.new()
	root.add_child(post)
	var vp: SubViewport = SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	post.backdrop_enabled = false
	post.bind_source_viewport(vp)
	var stage: Stage = Stage.new()
	vp.add_child(stage)
	stage.build(vp, post)
	post.contrast = 0.92
	post.saturation = 0.94
	post.bloom_strength = 0.30
	post.bloom_threshold = 0.86
	post.dof_top_end = 0.16
	post.dof_top_radius = 5.0
	post.dof_bottom_start = 0.88
	post.dof_bottom_radius = 7.0
	for id: String in SHOTS:
		if not only.is_empty() and not id in only:
			continue
		var s: Array = SHOTS[id]
		stage.bridge(s[4])
		stage.eye.frame({"at": s[0], "ppm": s[1], "yaw": s[2], "pitch": s[3]}, true)
		for i: int in range(12):
			await process_frame
		root.get_texture().get_image().save_jpg(to.path_join(id + ".jpg"), 0.9)
	print("[look] done")
	quit()
