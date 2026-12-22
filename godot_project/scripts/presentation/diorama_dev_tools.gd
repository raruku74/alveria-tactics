class_name DioramaDevTools
extends Node

## Command-line checks for the diorama (after "--"):
##   --capture=<dir> [--shots=a,b]   PNG per view, then quit
##   --bench                         uncapped frame time per view and quality, then quit
##   --shimmer=<dir>                 slow-pan frame sequences with and without the pixel-snapped camera
##   --picktest                      clicks and taps every tile through the real input path

var scene: Ch01Diorama


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_capture.call_deferred(arg.trim_prefix("--capture="))
		elif arg == "--bench":
			_bench.call_deferred()
		elif arg.begins_with("--shimmer="):
			_shimmer.call_deferred(arg.trim_prefix("--shimmer="))
		elif arg == "--picktest":
			_picktest.call_deferred()


func _settle(frames: int) -> void:
	for _i: int in range(frames):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _save(path: String) -> void:
	var err: Error = get_viewport().get_texture().get_image().save_png(path)
	print("[CAPTURE] %s %s" % [path, error_string(err)])


func _capture(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var wanted: PackedStringArray = PackedStringArray()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			wanted = arg.trim_prefix("--shots=").split(",")
	await _settle(30)
	for shot: String in ["overview", "battle", "bridge", "fortress", "pick", "pick_gate", "lowspec"]:
		if not wanted.is_empty() and not wanted.has(shot):
			continue
		scene.post.low_spec_mode = shot == "lowspec"
		scene.hud.set_clean(not shot.begins_with("pick"))
		match shot:
			"pick":
				scene.rig.go_to("battle", true)
				scene.select_tile(Vector2i(7, 10))
				scene.select_tile(Vector2i(10, 5))
			"pick_gate":
				scene.rig.go_to("fortress", true)
				scene.select_tile(Vector2i(7, 5))
				scene.select_tile(Vector2i(8, 2))
			"lowspec":
				scene.rig.go_to("battle", true)
			_:
				scene.rig.go_to(shot, true)
		scene.hover_tile(DioramaMapData.NO_TILE)
		await _settle(40)
		_save(dir.path_join(shot + ".png"))
	get_tree().quit()


func _bench() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	print("[BENCH] window %s, world %s, %s" % [get_window().size, scene.world_viewport.size, RenderingServer.get_video_adapter_name()])
	for low: bool in [false, true]:
		scene.post.low_spec_mode = low
		for view: String in DioramaCameraRig.VIEWS:
			scene.rig.go_to(view, true)
			await _settle(40)
			var times: PackedFloat32Array = PackedFloat32Array()
			var t0: int = Time.get_ticks_usec()
			var last: int = t0
			while Time.get_ticks_usec() - t0 < 4_000_000:
				await get_tree().process_frame
				var now: int = Time.get_ticks_usec()
				times.append(float(now - last) / 1000.0)
				last = now
			var ms: float = float(last - t0) / 1000.0 / float(times.size())
			times.sort()
			print("[BENCH] %-9s low=%-5s avg %.2f ms (%.0f fps)  p99 %.2f ms  draws %d" % [view, low, ms, 1000.0 / ms, times[int(float(times.size()) * 0.99)], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()


## 24 frames of a slow pan (0.3 world pixels per frame) with animation time frozen for a fair diff.
func _shimmer(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	scene.hud.set_clean(true)
	scene.post.foreground_opacity = 0.0
	scene.rig.go_to("battle", true)
	await _settle(30)
	Engine.time_scale = 0.0
	for mode: String in ["raw", "snap"]:
		scene.rig.pixel_snap = mode == "snap"
		for axis: String in ["x", "y"]:
			for i: int in range(24):
				var px: float = 1.0 / 44.0 * 0.3 * float(i)
				var a: float = deg_to_rad(scene.rig.yaw_deg)
				var start: Vector2 = Vector2(7.4, 7.2)
				var dir2: Vector2 = Vector2(cos(a), -sin(a)) if axis == "x" else Vector2(sin(a), cos(a)) / sin(deg_to_rad(scene.rig.pitch_deg))
				scene.rig.set_target(start + dir2 * px, 44.0, true)
				await _settle(2)
				get_viewport().get_texture().get_image().save_png(dir.path_join("%s_%s_%02d.png" % [mode, axis, i]))
	print("[SHIMMER] done")
	get_tree().quit()


func _picktest() -> void:
	await _settle(10)
	var total: int = 0
	var exact: int = 0
	var hidden: int = 0
	var bad: PackedStringArray = PackedStringArray()
	var to_window: Transform2D = get_window().get_final_transform()
	var frame: Rect2 = get_viewport().get_visible_rect().grow(-4.0)
	for view: String in DioramaCameraRig.VIEWS:
		scene.rig.go_to(view, true)
		# An odd offset leaves a sub-pixel scroll remainder, which the picking has to undo as well.
		scene.rig.set_target(scene.rig.focus + Vector2(0.0137, 0.0071), scene.rig.ppm, true)
		await _settle(4)
		for y: int in range(scene.map.height):
			for x: int in range(scene.map.width):
				for o: Vector2 in [Vector2(0.5, 0.5), Vector2(0.12, 0.12), Vector2(0.88, 0.88), Vector2(0.12, 0.88), Vector2(0.88, 0.12)]:
					var t: Vector2i = Vector2i(x, y)
					var wx: float = float(x) + o.x
					var wz: float = float(y) + o.y
					var p: Vector2 = scene.canvas_position_of(Vector3(wx, scene.map.surface_height(wx, wz), wz))
					if not frame.has_point(p) or _over_ui(p):
						continue
					total += 1
					scene.selected = DioramaMapData.NO_TILE
					_tap(to_window * p, (x + y) % 2 == 0)
					if scene.selected == t:
						exact += 1
					elif scene.map.in_bounds(scene.selected) and scene.map.elevation(scene.selected) > scene.map.elevation(t) and scene.selected.y >= t.y:
						hidden += 1  # a higher tile really stands in front of that point
					else:
						bad.append("%s %s -> %s" % [view, t, scene.selected])
	print("[PICK] window %s: %d points, %d exact, %d behind higher ground, %d wrong" % [get_window().size, total, exact, hidden, bad.size()])
	for b: String in bad.slice(0, 20):
		print("[PICK]   ", b)
	get_tree().quit()


func _over_ui(p: Vector2) -> bool:
	for c: Node in scene.hud.find_children("*", "Button", true, false):
		if (c as Button).get_global_rect().grow(2.0).has_point(p):
			return true
	return false


## Sends a real event: finger taps on even tiles, mouse clicks on odd ones.
func _tap(window_pos: Vector2, touch: bool) -> void:
	for pressed: bool in [true, false]:
		if touch:
			var e: InputEventScreenTouch = InputEventScreenTouch.new()
			e.position = window_pos
			e.pressed = pressed
			Input.parse_input_event(e)
		else:
			var m: InputEventMouseButton = InputEventMouseButton.new()
			m.button_index = MOUSE_BUTTON_LEFT
			m.position = window_pos
			m.global_position = window_pos
			m.pressed = pressed
			Input.parse_input_event(m)
		Input.flush_buffered_events()
