extends Node
## Command line work (after `--`), 1920x1080:
##   --verify                        behaviour checks through the real keys, buttons and frames
##   --bench                         frame times, normal and Low-Spec (use --disable-vsync --max-fps 0)
##   --shots=<dir> --id=<skill>      still frames: --at=12,40,...   every frame at 960x540: --all   Low-Spec: --low
const SLOTS: Array[StringName] = [&"blizzard", &"silver_pierce"]
const STEP: float = 1.0 / 60.0
var lab: Node
var _args: PackedStringArray = OS.get_cmdline_user_args()


func _arg(key: String, fallback: String = "") -> String:
	for a: String in _args:
		if a.begins_with("--%s=" % key):
			return a.get_slice("=", 1)
	return fallback


func run(scene: Node) -> void:
	lab = scene
	# Windows may shrink a borderless window to the desktop's work area: ask again once it exists.
	var window: Window = get_window()
	window.borderless = true
	for i: int in 30:
		if window.size == Vector2i(1920, 1080):
			break
		window.size = Vector2i(1920, 1080)
		await get_tree().process_frame
	if get_viewport().get_visible_rect().size != Vector2(1920, 1080):
		push_error("Review needs a 1920x1080 picture")
	if "--verify" in _args:
		var checks: Node = preload("res://scenes/vfx_lab_claude/lab_checks.gd").new()
		add_child(checks)
		await checks.run(lab)
		return
	if "--bench" in _args:
		await _bench()
	elif _arg("shots") != "":
		await _shots()
	get_tree().quit()


func _shots() -> void:
	var dir: String = _arg("shots")
	var id: StringName = _arg("id", "blizzard")
	var every: bool = "--all" in _args
	lab.dock.hide()
	lab.fx.set_process(false)
	lab.fx.low_spec = "--low" in _args
	for i: int in 8:
		await RenderingServer.frame_post_draw
	if "--idle" in _args:
		lab.dock.show()
		lab.stage.show_set(id)
		for i: int in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_idle.png" % [dir, id])
		return
	lab.fire(id)
	print("DURATION ", lab.fx.duration(), " contact ", lab.fx.cast.contact, " f", ceili(lab.fx.cast.contact * 60.0))
	var wanted: PackedInt32Array = []
	for part: String in _arg("at", "0").split(","):
		wanted.append(int(part))
	var count: int = ceili((lab.fx.duration() + 0.35) * 60.0) if every else wanted[-1] + 1
	for f: int in count:
		await RenderingServer.frame_post_draw
		if every or f in wanted:
			var image: Image = get_viewport().get_texture().get_image()
			if f in wanted:
				image.save_png("%s/%s_%03d.png" % [dir, id, f])
			if every:
				image.resize(960, 540, Image.INTERPOLATE_BILINEAR)
				image.save_png("%s/reel_%s_%03d.png" % [dir, id, f])
		lab.fx.advance(STEP)


func _bench() -> void:
	var grid: SubViewport = lab.get_node("PixelGrid")
	print("BENCH  ", RenderingServer.get_video_adapter_name(), "  ", RenderingServer.get_current_rendering_method(),
		"  output=", get_window().size, "  grid=", grid.size, "  vsync=", DisplayServer.window_get_vsync_mode())
	for i: int in 30:
		await RenderingServer.frame_post_draw
	for low: bool in [false, true]:
		if lab.fx.low_spec != low:
			lab.activate(2)
		for id: StringName in SLOTS:
			await _measure(id, low)


## One warm-up cast, then three casts back to back, start and clean-up included. No readback, no fixed clock.
func _measure(id: StringName, low: bool) -> void:
	var all: PackedFloat64Array = []
	var near: PackedFloat64Array = []
	var warm: float = 0.0
	var warm_at: float = 0.0
	for take: int in 4:
		var last: int = Time.get_ticks_usec()
		lab.fire(id)
		while lab.fx.cast != null:
			var h: float = lab.fx.local_time - lab.fx.cast.contact
			await RenderingServer.frame_post_draw
			var now: int = Time.get_ticks_usec()
			var ms: float = (now - last) * 0.001
			last = now
			if take == 0:
				if ms > warm:
					warm = ms
					warm_at = h
				continue
			all.append(ms)
			if h >= -0.08 and h < 0.24:
				near.append(ms)
	var sum: float = 0.0
	var over: int = 0
	for ms: float in all:
		sum += ms
		over += int(ms > 1000.0 / 60.0)
	all.sort()
	near.sort()
	var n: int = all.size()
	print("RESULT %-14s %-8s n=%d  %.1f fps  mean=%.2f  p50=%.2f  p95=%.2f  p99=%.2f  max=%.2f  contact_p95=%.2f ms  over16.7=%d   first cast: max %.1f ms at %.2f s" % [
		id, "low" if low else "normal", n, n * 1000.0 / sum, sum / n, all[ceili(n * 0.50) - 1], all[ceili(n * 0.95) - 1],
		all[ceili(n * 0.99) - 1], all[-1], near[ceili(near.size() * 0.95) - 1], over, warm, warm_at])
