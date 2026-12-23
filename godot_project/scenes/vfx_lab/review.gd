extends Node

var _args: PackedStringArray = OS.get_cmdline_user_args()


func requested() -> bool:
	return "--capture" in _args or "--bench" in _args or "--verify" in _args


func run(lab: Node) -> void:
	if "--verify" in _args:
		var checks: Node = preload("res://scenes/vfx_lab/lab_checks.gd").new()
		add_child(checks)
		await checks.run(lab)
	elif "--bench" in _args:
		await benchmark(lab)
	elif "--capture" in _args:
		var capture: Node = preload("res://scenes/vfx_lab/capture.gd").new()
		add_child(capture)
		var folder: String = ProjectSettings.globalize_path("res://").path_join("../docs/screenshots/vfx_lab").simplify_path()
		await capture.run(lab, folder, "--motion" in _args)


func benchmark(lab: Node) -> void:
	var grid: SubViewport = lab.get_node("PixelGrid")
	print("BENCH  ", RenderingServer.get_video_adapter_name(), "  ", RenderingServer.get_current_rendering_method(),
		"  output=", get_window().size, "  grid=", grid.size, "  vsync=", DisplayServer.window_get_vsync_mode())
	if get_window().size != Vector2i(1920, 1080) or grid.size != Vector2i(480, 270):
		push_error("Benchmark requires 1920x1080 and a 480x270 world")
		get_tree().quit(1)
		return
	for i: int in 30:
		await RenderingServer.frame_post_draw
	for low: bool in [false, true]:
		if lab.player.low_spec != low:
			lab._activate(2)
		for id: StringName in [&"thunderstorm", &"crimson_slash"]:
			await _measure(lab, id, low)
	get_tree().quit()


func _measure(lab: Node, id: StringName, low: bool) -> void:
	# No screenshot readbacks or clock overrides. Warm one full playback then sample three
	# back-to-back casts, including activation and cleanup, between *rendered* frames.
	var frame_ms: PackedFloat64Array = []
	var starts: PackedFloat64Array = []
	var usec: int = 0
	var wall: int = 0
	var hit_ms: PackedFloat64Array = []
	for run_index: int in 4:
		var first: bool = true
		var warm_first: int = 0
		var warm_max: int = 0
		var warm_peak: float = 0.0
		var prev: int = Time.get_ticks_usec()
		lab.fire(id)
		var setup: int = Time.get_ticks_usec() - prev
		while lab.player.sequence != null:
			var rel: float = lab.player.local_time - lab.player.contact
			await RenderingServer.frame_post_draw
			var now: int = Time.get_ticks_usec()
			usec = now - prev
			prev = now
			if run_index > 0:
				wall += usec
				var ms: float = usec * 0.001
				frame_ms.append(ms)
				if rel >= -0.08 and rel < 0.24:
					hit_ms.append(ms)
				if first:
					starts.append(ms)
			else:
				if first:
					warm_first = usec
				if usec > warm_max:
					warm_max = usec
					warm_peak = rel
			first = false
		if run_index == 0:
			print("WARM ", id, " setup_ms=", setup * 0.001, " first_ms=", warm_first * 0.001,
				" max_ms=", warm_max * 0.001, " at_contact_offset_s=", warm_peak)
	frame_ms.sort()
	hit_ms.sort()
	var n: int = frame_ms.size()
	var missed: int = 0
	for f: float in frame_ms:
		if f > 1000.0 / 60.0:
			missed += 1
	print("RESULT %s %s  n=%d wall=%.3fs  %.1f fps  mean=%.3f ms  p50=%.3f  p95=%.3f  p99=%.3f  max=%.3f  impact_p95=%.3f over16=%d  starts_ms=%s" % [
		id, "low" if low else "normal", n, wall * 0.000001, n * 1000000.0 / wall, float(wall) / (n * 1000.0),
		frame_ms[ceili(n * 0.50) - 1], frame_ms[ceili(n * 0.95) - 1], frame_ms[ceili(n * 0.99) - 1],
		frame_ms[-1], hit_ms[ceili(hit_ms.size() * 0.95) - 1], missed, starts])
