extends Node
const Strike := preload("mount_strike.gd")
const Lab := preload("mount_lab.gd")
const FLIGHT := "flight_nb3_4f"
var lab: Lab
var demo: Strike
var flight_atlas: Texture2D
var outlines: Array[PackedVector3Array] = []
var clearance: float
var checks := 0
var errors := 0
var frames := 0
var report := PackedStringArray()
var preset: String
var output := ProjectSettings.globalize_path("res://").path_join("../docs/screenshots/mount_lab_codex/").simplify_path() + "/"


func run(host: Lab, args: PackedStringArray) -> void:
	lab = host
	demo = host.demo
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	preset = "mobile" if lab.mobile else "pc"
	var settings := "GPU %s / Godot %s / %s / view %s / 3D %s / MSAA %s" % [RenderingServer.get_video_adapter_name(),
		Engine.get_version_info().string, preset, lab.size, lab.world.size, lab.world.msaa_3d]
	log_line(settings)
	var required := Vector2i(1872,864) if lab.mobile else Vector2i(1920,1080)
	check(lab.world.size == required and Vector2i(lab.size) == required, "resolution")
	if "--verify" in args:
		await verify()
		log_line("Checks %d, errors %d, rendered steps %d" % [checks, errors, frames])
		save_report("verify")
	if "--bench" in args:
		if report.is_empty():
			log_line(settings)
		await bench()
		save_report("bench")
	if "--capture" in args:
		var capture := preload("capture.gd").new()
		errors += await capture.render(lab,output)
	get_tree().quit(0 if errors == 0 else 1)


func log_line(s: String) -> void:
	report.append(s)
	print(s)


func save_report(kind: String) -> void:
	var file := FileAccess.open(output + kind + "_" + preset + ".txt", FileAccess.WRITE)
	file.store_string("\n".join(report) + "\n")
	report.clear()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors <= 12:
			log_line("FAIL %s id=%d level=%d left=%s elapsed=%.4f hit=%.4f" % [message, demo.unit.index + 1,
				demo.elevation, demo.left, demo.elapsed, demo.hit])


func press(key: Key, kind: int = 0) -> void:
	for down: bool in [true, false]:
		var event: InputEvent
		if kind == 2:
			var touch := InputEventScreenTouch.new()
			touch.position = lab.hud.rects[key].get_center()
			touch.pressed = down
			event = touch
		elif kind == 1:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.position = lab.hud.rects[key].get_center()
			mouse.pressed = down
			event = mouse
		else:
			var keyboard := InputEventKey.new()
			keyboard.keycode = key
			keyboard.pressed = down
			event = keyboard
		get_viewport().push_input(event, true)


func draw_step(dt: float) -> void:
	demo.advance(dt)
	lab.hud.refresh()
	await RenderingServer.frame_post_draw
	frames += 1


func visible_pixels(image: Image) -> PackedByteArray:
	# Godot can bleed RGB into transparent pixels during lossless import.
	image.convert(Image.FORMAT_RGBA8)
	image.premultiply_alpha()
	return image.get_data()


func read_outlines(png: Image) -> void:
	# Lowest visible edge per column, relative to the unmirrored quad centre.
	# Include the moving wing tips, not just the feet or the shadow pivot.
	outlines.clear()
	clearance = INF
	for frame: int in 4:
		var edge := PackedVector3Array()
		for x: int in 144:
			for y: int in range(111,-1,-1):
				if png.get_pixel(frame*144+x,y).a >= 0.5:
					edge.append(Vector3(x-71.5,55-y,0) * demo.unit.pixel_size)
					break
		check(not edge.is_empty(), "visible pose")
		outlines.append(edge)


func verify_strips(raw: Dictionary) -> int:
	var actor := demo.unit
	var cell := Vector2(144,112 if actor.flies else 96)
	var count := 4 if actor.flies else 14
	var foot := 111 if actor.flies else 91
	var quad := actor.body.mesh as QuadMesh
	var mat := actor.body.material_override as ShaderMaterial
	check(actor.cell == cell and actor.count == count and actor.foot == foot, "cell and baseline")
	var scale_px := 0.0148 if actor.index in [2,5] else 0.0135
	check(quad.size.is_equal_approx(cell * scale_px) and
		is_equal_approx(actor.body.position.y,(foot+1-cell.y*0.5)*scale_px), "body scale and foot height")
	var poses := 0
	for key: String in ["idle", "move", "attack"]:
		var strip := FLIGHT if actor.flies else key
		var motion: Dictionary = raw[strip]
		var fps := float(motion.fps)
		var expected_file := "%s/%s" % [Strike.Actor.IDS[actor.index],
			"flight_se_4f.png" if actor.flies else key + "_se_14f.png"]
		check(motion.file == expected_file and motion.saddle_offsets.size() == count, "strip metadata")
		for left: bool in [false,true]:
			for frame: int in count:
				var seconds := frame / fps
				actor.pose(Strike.VIEW,key,0.0 if actor.flies else seconds,0.3,left,0.0,-0.41,seconds)
				check(actor.motion == strip and actor.frame == frame, "strip fps")
				check(mat.get_shader_parameter("strip") == Vector2(frame,count) and
					mat.get_shader_parameter("mirrored") == left, "rendered cell and facing")
				var tex: Texture2D = mat.get_shader_parameter("atlas")
				check(tex.get_size() == Vector2(cell.x * count, cell.y), "single-row atlas size")
				if frame == 0 and not left and (not actor.flies or key == "idle"):
					var png := Image.new()
					var bytes := FileAccess.get_file_as_bytes(Strike.Actor.MOUNTS + expected_file)
					check(png.load_png_from_buffer(bytes) == OK and
						visible_pixels(png) == visible_pixels(tex.get_image()), "atlas pixels " + expected_file)
					if actor.flies:
						flight_atlas = tex
						read_outlines(png)
				if actor.flies:
					check(tex == flight_atlas, "same NB3 atlas")
				# Convert the actual saddle and rider waist back into source-cell pixels.
				var waist: float = actor.rider.material_override.get_shader_parameter("waist")
				var seat := Vector3((waist-31.5)*(-1 if left else 1), -5.5, 0)*Strike.Actor.HUMAN
				var x := int(motion.saddle_anchor[0]) + int(motion.saddle_offsets[frame][0])
				var y := int(motion.saddle_anchor[1]) + int(motion.saddle_offsets[frame][1])
				if actor.index == 5:
					check(y == [72,66,32,62][frame], "06 original strap and rim marks")
					y = [63,58,32,55][frame]
				var expect := Vector2(143-x if left else x,y)
				for point: Vector3 in [actor.saddle.global_position,actor.rider.to_global(seat)]:
					var p := actor.body.to_local(point)
					var real := Vector2(p.x,-p.y)/actor.pixel_size + (cell-Vector2.ONE)*0.5
					check(real.distance_to(expect) < 0.01, "%s saddle px F%d" % [key,frame])
				poses += 1
		actor.pose(Strike.VIEW,key,count/fps,0.3,false,0.0,0.0,count/fps)
		check(actor.frame == (0 if motion.loop else count-1), "loop or clamp")
	if actor.flies:
		var fps := float(raw[FLIGHT].fps)
		for f: int in count:
			actor.pose(Strike.VIEW,"idle",0,0,false,1,0,(f+0.5)/fps)
			check(actor.pivot.position.is_equal_approx(Vector3.UP), "authored lift at cell centre")
			actor.pose(Strike.VIEW,"idle",0,0,false,1,0,(f+0.9999)/fps)
			var before := actor.saddle.global_position
			actor.pose(Strike.VIEW,"idle",0,0,false,1,0,(f+1.0001)/fps)
			check(absf(Strike.VIEW.y.dot(actor.saddle.global_position-before)) < 0.001, "smooth saddle lift")
	return poses


func check_flight(previous: int) -> void:
	var actor := demo.unit
	var mat := actor.body.material_override as ShaderMaterial
	check(actor.motion == FLIGHT and mat.get_shader_parameter("atlas") == flight_atlas and
		mat.get_shader_parameter("strip") == Vector2(actor.frame,4), "NB3 in action")
	check(actor.frame == previous or actor.frame == (previous+1)%4, "continuous wing cycle")
	var world := actor.body.global_transform
	if actor.flip_h:
		world.basis.x = -world.basis.x
	var gap := INF
	for point: Vector3 in outlines[actor.frame]:
		var p := world * point
		gap = minf(gap, p.y - demo.stage.floor_at(p.x,p.z))
	clearance = minf(clearance, gap)
	check(gap > 0.0, "visible flight pixels clear of deck")


func verify() -> void:
	var hud := lab.hud
	var min_dp := INF
	for key: int in hud.rects:
		var rect := hud.rects[key]
		min_dp = minf(min_dp, minf(rect.size.x,rect.size.y) / hud.dp)
		check(Rect2(Vector2.ZERO,lab.size).encloses(rect), "hit area inside viewport")
		for other: int in hud.rects:
			if other != key:
				check(not rect.intersects(hud.rects[other]), "button overlap")
	check(min_dp >= 48, "48dp minimum")
	log_line("Minimum target %.2f dp at %.2f px/dp / keyboard, mouse, touch via viewport" % [min_dp,hud.dp])
	check(demo.stage.environment.background_mode == Environment.BG_SKY, "sky")
	for low: bool in [true, false]:
		press(KEY_L, 2 if low else 1)
		check(demo.low == low and lab.world.positional_shadow_atlas_size == (1024 if low else 2048), "low")
		check(lab.world.msaa_3d == (Viewport.MSAA_DISABLED if low or lab.mobile else Viewport.MSAA_2X), "MSAA")
	press(KEY_D, 1)
	check(not demo.stage.dusk, "day")
	press(KEY_D, 2)
	check(demo.stage.dusk, "dusk")
	var meta := Strike.Actor.read_meta()
	for i: int in 6:
		press(KEY_1+i, i%3)
		var actor := demo.unit
		check(actor.index == i and actor.hero == Strike.Actor.RIDERS[i], "selection")
		check(actor.flies == (i in [1,2,4,5]), "flight selection")
		var raw: Dictionary = meta.mounts[Strike.Actor.IDS[i]].motions
		var poses := verify_strips(raw)
		demo.begin(Strike.Mode.IDLE)
		if actor.flies:
			var fps := float(raw[FLIGHT].fps)
			check(raw[FLIGHT].loop and actor.frame == 0, "hover start")
			for f: int in 4:
				await draw_step(1.0 / fps)
				check_flight(f)
				check(actor.frame == (f+1)%4, "hover cadence")
		for layout: int in 3:
			if layout == 1:
				press(KEY_R,2)
				press(KEY_W,2)
				press(KEY_S,1)
				press(KEY_L)
			if layout == 2:
				press(KEY_S,2)
				press(KEY_L,1)
				press(KEY_D)
			if layout > 0:
				press(KEY_H,layout)
			check(demo.elevation == [0,1,-1][layout] and demo.left == (layout != 0), "layout")
			check(demo.slow == (layout == 1), "slow")
			check(demo.steep == (actor.flies and layout != 0), "dive angle")
			await exercise(layout)
		press(KEY_H)
		press(KEY_R)
		press(KEY_W)
		press(KEY_D)
		var detail := "NB3 hover, F1 glide+hit, fast exit" if actor.flies else "14f gallop, F7 hit"
		if actor.flies:
			detail += ", min outline clearance %.3f m" % clearance
		log_line("%02d %s %d saddle poses / %s / attack+move flat, uphill slow mirrored low, downhill mirrored day / cumulative failures %d" % [i+1, Strike.Actor.IDS[i],poses,detail,errors])
	press(KEY_1,2)
	press(KEY_C,2)
	check(demo.unit.hero == "elias" and demo.cue.motif == &"sword", "Elias")
	await exercise(0)
	press(KEY_SPACE)
	demo.advance(demo.contact-0.03)
	press(KEY_5)
	check(demo.weapon == null and demo.mode == Strike.Mode.IDLE and not demo.lamp.visible, "interrupt")
	log_line("Elias sword + switch during attack / cumulative failures %d" % errors)


func exercise(kind: int) -> void:
	var actor := demo.unit
	var dt := 1.0 / 30.0
	var rate := 0.35 if demo.slow else 1.0
	var dir := demo.stage.sign_x
	var home := Vector3(Strike.Bridge.HOME * dir,0,0)
	var previous := actor.frame
	var exit_steps := 0
	press(KEY_SPACE,kind)
	check(demo.mode == Strike.Mode.STRIKE and is_equal_approx(demo.cue.stop,0.05), "start, stop duration")
	check(demo.weapon.mount_type == ([&"cavalry",&"pegasus",&"wyvern"][actor.index % 3]), "mount profile")
	if actor.flies:
		check(actor.frame == previous, "hover to climb")
		check(is_equal_approx(demo.contact,0.93 if actor.heavy else 0.76), "flight contact")
	await draw_step(dt)
	check(is_equal_approx(demo.elapsed,dt*rate), "clock")
	var counter := 0
	var peak := 0.0
	var saw_impact := false
	var saw_recoil := false
	var holds := 0
	var contact_height := 0.0
	var contact_clock := 0.0
	var lowest := INF
	var visible_heads := true
	var visible_feet := true
	var visible_shadows := true
	var margin := lab.hud.rects[KEY_1].end.y / lab.size.y
	while demo.mode == Strike.Mode.STRIKE and counter < 240:
		var h := actor.altitude
		peak = maxf(h, peak)
		lowest = minf(h,lowest)
		check(demo.hits <= 1 and actor.position.y == 0.0, "single hit, shadow on deck")
		var head := actor.rider.to_global(Vector3.UP*26.0*Strike.Actor.HUMAN)
		var head_uv := demo.camera.unproject_position(head)/Vector2(lab.world.size)
		var feet_uv := demo.camera.unproject_position(demo.enemy.position)/Vector2(lab.world.size)
		visible_heads = visible_heads and head_uv.y > margin and head_uv.x > 0.04 and head_uv.x < 0.96
		visible_feet = visible_feet and feet_uv.y < 1.0-margin
		visible_shadows = visible_shadows and actor.shadow.is_visible_in_tree() and absf(actor.shadow.global_position.y - 0.012)<0.001
		check(actor.flip_h == (demo.left != (demo.hit > 0.33 and demo.hit < Strike.RETURN_TIME - 0.07)), "turn")
		if actor.flies:
			check_flight(previous)
			if demo.elapsed >= demo.lead and demo.hit <= 0.0:
				check(actor.frame == 1, "F1 glide")
			if demo.hit > 0.0 and demo.hit <= 0.50 and actor.frame != previous:
				exit_steps += 1
			previous = actor.frame
		if demo.hit == 0.0:
			if not saw_impact:
				contact_clock = demo.clock
			check(is_equal_approx(demo.clock,contact_clock), "stop clock")
			saw_impact = true
			holds += 1
			contact_height = h
			check(actor.motion == (FLIGHT if actor.flies else "attack") and
				actor.frame == (1 if actor.flies else 7) and actor.hero_frame == 2, "rider hit sync")
			check(demo.weapon.path.tip.distance_to(Strike.Physical.CHEST)<0.0001, "chest")
			check((demo.weapon.path.hand+demo.goal).distance_to(actor.grip())<0.0001, "grip")
			check(demo.enemy.body.material_override.get_shader_parameter("flash")==1.0, "white")
			check(demo.elapsed <= demo.contact+0.05001 and demo.hits == 1, "hold length")
		if demo.hit > 0 and (demo.enemy.position.x-demo.goal.x)*dir > 0.10:
			saw_recoil = true
		await draw_step(dt)
		counter += 1
	check(saw_impact and saw_recoil and holds >= 1, "contact and knockback")
	check(visible_heads and visible_feet and visible_shadows, "HUD clearance or floor shadow")
	check(is_equal_approx(lowest,contact_height), "lowest at impact")
	if actor.flies:
		check(absf(peak-(2.30 if actor.heavy else 2.10)) < 0.05, "peak")
		# Normal hover can advance at most four cells in half a second.
		check(exit_steps >= 5, "faster pull-up")
		check_flight(previous)
		previous = actor.frame
	check(demo.mode == Strike.Mode.IDLE and actor.position.is_equal_approx(home) and demo.enemy.position == demo.goal, "return")
	var move_origin := demo.flight_seconds
	press(KEY_M,kind)
	var crossed := false
	var distance := 0.0
	var seen := 0
	counter = 0
	while demo.mode == Strike.Mode.MOVE and counter < 240:
		distance = maxf(distance,absf(actor.position.x-home.x))
		if actor.flies:
			check_flight(previous)
			check(is_equal_approx(demo.flight_seconds,move_origin+demo.elapsed), "move cadence")
			seen |= 1 << actor.frame
			previous = actor.frame
		if absf(actor.position.x*dir-Strike.Bridge.BLOCK) < 0.50:
			crossed = true
			if actor.flies:
				check(actor.position.y == 1.0 and actor.altitude > 0.35 and actor.position.z == 0.0,"fly over")
			else:
				check(actor.position.y == 0.0 and actor.position.z > 1.0 and actor.altitude == 0.0,"ride around")
		await draw_step(dt)
		counter += 1
	check(crossed and is_equal_approx(distance,3.0), "movement 3m")
	if actor.flies:
		check(seen == 0b1111, "all four cells in flight")
		check_flight(previous)
	check(demo.mode == Strike.Mode.IDLE and actor.position.is_equal_approx(home) and not demo.stage.step.visible,"move return")


func bench() -> void:
	log_line("VSync off, unlimited, normal quality, NB3 + steep dive for fliers, real time. One attack + one move per unit, no readback.")
	log_line("id frames elapsed_s fps p95_ms max_ms above16.67ms")
	var samples: Array[float] = []
	for i: int in 6:
		demo.select(i)
		demo.steep = demo.unit.flies
		demo.begin(Strike.Mode.STRIKE)
		for j: int in 24:
			await draw_step(0.054)
	for i: int in 6:
		demo.select(i)
		demo.steep = demo.unit.flies
		await draw_step(0.016)
		var group: Array[float] = []
		for mode: Strike.Mode in [Strike.Mode.STRIKE, Strike.Mode.MOVE]:
			var before := Time.get_ticks_usec()
			demo.begin(mode)
			while demo.mode != Strike.Mode.IDLE:
				lab.hud.refresh()
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				var ms := float(now-before)/1000.0
				before = now
				group.append(ms)
				demo.advance(ms/1000.0)
		samples.append_array(group)
		summary("%02d"%(i+1),group)
	summary("ALL",samples)


func summary(label: String, sample: Array[float]) -> void:
	sample.sort()
	var total := 0.0
	var late := 0
	for ms: float in sample:
		total += ms
		if ms > 1000.0/60.0:
			late += 1
	log_line("%s %d %.4f %.2f %.3f %.3f %d" % [label,sample.size(),total*0.001,
		sample.size()*1000.0/total,sample[ceili(0.95*sample.size())-1],sample[-1],late])
