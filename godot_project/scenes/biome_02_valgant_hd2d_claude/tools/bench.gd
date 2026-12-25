extends SceneTree
## Frame times on this machine: normal view, wide view, night pour, each in the full and in the light mode.
## godot --path godot_project --script res://scenes/biome_02_valgant_hd2d_claude/tools/bench.gd [-- seconds]

const CASES: Array = [["標準・昼", "day", "normal", false], ["全景・昼", "day", "wide", false], ["標準・夜の鋳込み", "night", "normal", true], ["全景・夜の鋳込み", "night", "wide", true], ["見上げ・夕", "dusk", "up", false]]
var s: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var seconds: float = float(args[0]) if args.size() > 0 else 4.0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.borderless = true                    # else the task bar takes lines away from a 1080-line desktop
	root.position = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	s = load("res://scenes/biome_02_valgant_hd2d_claude/biome_02_valgant_hd2d_claude.tscn").instantiate()
	root.add_child(s)
	await create_timer(3.0).timeout
	print("[bench] ", RenderingServer.get_video_adapter_name(), "  ", RenderingServer.get_video_adapter_api_version(), "  ", s.picture.world.size, "  vsync off")
	for light: bool in [false, true]:
		if s.low != light:
			s.command("light")
		for c: Array in CASES:
			s.set_hour(c[1], 0.0)
			s.view(c[2], true)
			if c[3]:
				s.pour_phase = "flow"
				s._timer = 60.0
				s._front = s.stage.flow_length + 1.0
				s._tail = 0.0
			await create_timer(1.0).timeout
			var times: PackedFloat32Array = PackedFloat32Array()
			var last: int = Time.get_ticks_usec()
			var until: int = last + int(seconds * 1e6)
			while last < until:
				await process_frame
				var now: int = Time.get_ticks_usec()
				times.append(float(now - last) / 1000.0)
				last = now
			var sum: float = 0.0
			for t: float in times:
				sum += t
			times.sort()
			var n: int = times.size()
			var slow: float = 0.0
			var k: int = maxi(1, n / 100)
			for i: int in range(n - k, n):
				slow += times[i]
			print("[bench] %s | %s | 平均 %.1f fps (%.2f ms) | 下位1%% %.1f fps | 最長 %.1f ms | 描画 %d 件 %d 千三角形" % ["軽量" if light else "通常", c[0], 1000.0 * n / sum, sum / n, 1000.0 * k / slow, times[n - 1], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
			if c[3]:
				s.pour_phase = "off"
				s._front = 0.0
	print("[bench] VRAM %d MB" % (RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576))
	quit()
