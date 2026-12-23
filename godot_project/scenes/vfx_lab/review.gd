extends Node

var _args: PackedStringArray = OS.get_cmdline_user_args()
var _folder: String = ProjectSettings.globalize_path("res://").path_join("../docs/screenshots/vfx_lab").simplify_path()
var _report: FileAccess
var _all: PackedFloat64Array
var _impact: PackedFloat64Array


func requested() -> bool:
	return "--capture" in _args or "--bench" in _args or "--verify" in _args or "--batch" in _args


func run(lab: Node) -> void:
	if "--verify" in _args:
		var checks: Node = preload("res://scenes/vfx_lab/lab_checks.gd").new()
		add_child(checks)
		await checks.run(lab)
	elif "--bench" in _args:
		await benchmark(lab)
	elif "--capture" in _args or "--batch" in _args:
		var capture: Node
		if "--batch" in _args:
			capture = preload("res://scenes/vfx_lab/batch_capture.gd").new()
		else:
			capture = preload("res://scenes/vfx_lab/capture.gd").new()
		add_child(capture)
		await capture.run(lab, _folder, "--motion" in _args)


func benchmark(lab: Node) -> void:
	var grid: SubViewport = lab.get_node("PixelGrid")
	print("BENCH  ", RenderingServer.get_video_adapter_name(), "  ", RenderingServer.get_current_rendering_method(),
		"  output=", get_window().size, "  grid=", grid.size, "  vsync=", DisplayServer.window_get_vsync_mode())
	if get_window().size != Vector2i(1920, 1080) or grid.size != Vector2i(480, 270):
		push_error("Benchmark requires 1920x1080 and a 480x270 world")
		get_tree().quit(1)
		return
	if "--batch" in _args or "--break-check" in _args:
		if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED or Engine.max_fps != 0:
			push_error("Use --disable-vsync --max-fps 0 for the batch benchmark")
			get_tree().quit(1)
			return
		if "--break-check" in _args:
			await _break_check(lab)
			return
		_report = FileAccess.open(_folder.path_join("batch1_benchmark.csv"), FileAccess.WRITE)
		if _report == null:
			push_error("Could not write benchmark CSV")
			get_tree().quit(1)
			return
		_report.store_line("effect,mount,quality,tiles,frames,wall_us,fps,mean_ms,p50_ms,p95_ms,p99_ms,max_ms,impact_p95_ms,over_60hz,warm_first_ms,warm_max_ms")
	for i: int in 30:
		await RenderingServer.frame_post_draw
	for low: bool in [false, true]:
		if lab.player.low_spec != low:
			lab._activate(2)
		if _report == null:
			for id: StringName in lab.SLOTS:
				await _measure(lab, id, low)
			continue
		_all.clear()
		_impact.clear()
		for id: StringName in lab.BATCH:
			for mount: StringName in lab.Mount.TYPES:
				if id == &"weapon_break" and mount != &"infantry":
					continue
				var distance: int = 3 if id == &"bow_shot" else (1 if id == &"brawl_combo" else 2)
				lab.configure(mount, distance, 0.0)
				await _measure(lab, id, low)
		_write_result(&"ALL", &"all", low, 0, _all, _impact)
	if _report != null:
		_report.flush()
		if _report.get_error() != OK:
			get_tree().quit(1)
			return
		_report.close()
	get_tree().quit()


## Replay the transition into Low-Spec BREAK. Two distinct throws evict the previous
## shield from the two-entry pool. Keep every interval, including the first frame.
func _break_check(lab: Node) -> void:
	if not lab.player.low_spec:
		lab._activate(2)
	for i: int in 30:
		await RenderingServer.frame_post_draw
	var rows: PackedStringArray = ["run,frame,contact_offset_us,elapsed_us"]
	for run_index: int in 12:
		lab.configure(&"wyvern", 2, 0.0)
		for id: StringName in [&"lance_throw", &"axe_throw"]:
			lab.fire(id)
			while lab.player.sequence != null:
				await RenderingServer.frame_post_draw
		lab.configure(&"infantry", 2, 0.0)
		var offsets: PackedInt32Array = []
		var intervals: PackedInt32Array = []
		var prev: int = Time.get_ticks_usec()
		lab.fire(&"weapon_break")
		while lab.player.sequence != null:
			offsets.append(roundi((lab.player.local_time - lab.player.contact) * 1000000.0))
			await RenderingServer.frame_post_draw
			var now: int = Time.get_ticks_usec()
			intervals.append(now - prev)
			prev = now
		for i: int in intervals.size():
			rows.append("%d,%d,%d,%d" % [run_index + 1, i, offsets[i], intervals[i]])
		print("BREAK LOW ", run_index + 1, " frames=", intervals.size(), " peak_us=", Array(intervals).max())
	var file: FileAccess = FileAccess.open(_folder.path_join("batch1_break_check.csv"), FileAccess.WRITE)
	if file == null:
		push_error("Could not write break check CSV")
		get_tree().quit(1)
		return
	file.store_string("\n".join(rows) + "\n")
	file.flush()
	get_tree().quit(0 if file.get_error() == OK else 1)


func _measure(lab: Node, id: StringName, low: bool) -> void:
	# No screenshot readbacks or clock overrides. Warm one full playback then sample three
	# back-to-back casts, including activation and cleanup, between *rendered* frames.
	var frame_ms: PackedFloat64Array = []
	var starts: PackedFloat64Array = []
	var usec: int = 0
	var wall: int = 0
	var hit_ms: PackedFloat64Array = []
	var warm_first: int = 0
	var warm_max: int = 0
	for run_index: int in 4:
		var first: bool = true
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
			print("WARM ", id, " ", lab.mount, " setup_ms=", setup * 0.001, " first_ms=", warm_first * 0.001,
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
	if _report != null:
		_all.append_array(frame_ms)
		_impact.append_array(hit_ms)
		_write_result(id, &"system" if id == &"weapon_break" else lab.mount, low, lab.distance,
			frame_ms, hit_ms, warm_first, warm_max)


func _write_result(id: StringName, mount: StringName, low: bool, distance: int, frames: PackedFloat64Array,
		hits: PackedFloat64Array, first: int = 0, peak: int = 0) -> void:
	frames.sort()
	hits.sort()
	var n: int = frames.size()
	var wall: int = 0
	var missed: int = 0
	for ms: float in frames:
		wall += roundi(ms * 1000.0)
		if ms > 1000.0 / 60.0:
			missed += 1
	var line: String = "%s,%s,%s,%d,%d,%d,%.2f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%d," % [
		id, mount, "low" if low else "normal", distance, n, wall, n * 1000000.0 / wall, wall / (1000.0 * n),
		frames[ceili(n * 0.50) - 1], frames[ceili(n * 0.95) - 1], frames[ceili(n * 0.99) - 1],
		frames[-1], hits[ceili(hits.size() * 0.95) - 1], missed]
	_report.store_line(line + ("%.3f,%.3f" % [first * 0.001, peak * 0.001] if first > 0 else ","))
	_report.flush()
