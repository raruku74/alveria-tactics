extends Node
## Camera crew and inspector, created only by command-line options (after "--"):
## (names start with "ui": the docked battlefield has its own crew that answers to --film, --bench and --check)
##   --uishots=<dir> [--size=1872x864]     stills of every screen and state
##   --uifilm=<dir> --uitakes=a,b            frame sequences (run with --fixed-fps 30)
##   --uibench                             frame times of every screen (run with --disable-vsync)
##   --uicheck                           real mouse and touch events through every screen; exit code 1 on failure

const Inspector: String = "res://scenes/ui_showcase_claude/dev/inspector.gd"

var app: Node
var args: Dictionary = {}
var out: String = ""
var _roll: String = ""
var _n: int = 0


static func wanted() -> Dictionary:
	var found: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			found[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
	return found


func _ready() -> void:
	args = wanted()
	if args.has("size"):
		var s: PackedStringArray = str(args["size"]).split("x")
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_size(Vector2i(int(s[0]), int(s[1])))
		DisplayServer.window_set_position(Vector2i.ZERO)
	if args.has("folded"):
		app.set_folded.call_deferred(true)
	if args.has("uishots"):
		out = args["uishots"]
		_shots.call_deferred()
	elif args.has("uifilm"):
		out = args["uifilm"]
		_film.call_deferred()
	elif args.has("uibench"):
		_bench.call_deferred()
	elif args.has("uicheck"):
		var i: Node = (load(Inspector) as GDScript).new()
		i.app = app
		add_child(i)


func sit(seconds: float) -> void:
	await get_tree().process_frame
	while not app.Cast.ready():
		await get_tree().process_frame
	await get_tree().create_timer(seconds).timeout


func goto(where: String) -> void:
	app.show_screen(where)
	while app.current != where or app._fade_k > 0.0 or not app.Cast.ready():
		await get_tree().process_frame


func snap(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name_])


func _want(name_: String) -> bool:
	return not args.has("only") or name_ in str(args["only"]).split(",")


func _shots() -> void:
	await sit(1.0)
	var b: Control = app.battle
	for i: int in range(b.CASES.size()):
		if _want("battle_case%d" % i):
			b.show_case(i)
			await sit(1.6)
			await snap("battle_case%d" % i)
	if _want("battle_select"):
		b.show_case(0)
		b.order("back")
		b.order("back")
		b.order("back")
		b.scene.stage.eye.look(b.scene.HOME, 40.0, true)
		b.pick(Vector2i(8, 9))
		b.pick(Vector2i(9, 9))
		await sit(1.0)
		await snap("battle_select")
	if _want("battle_danger"):
		b._restart()
		b.order("danger")
		await sit(1.0)
		await snap("battle_danger")
		b.order("danger")
	for p: bool in [true, false]:
		var n: String = "battle_phase_" + ("player" if p else "enemy")
		if _want(n):
			b._restart()
			b.band.play(p, 2)
			await sit(0.62)
			await snap(n)
			await sit(1.2)
	if _want("battle_rewind"):
		b._restart()
		var g: RefCounted = b.scene.game
		g.act("protag_sword", Vector2i(8, 11))
		g.act("ally_lance", Vector2i(7, 11))
		await sit(3.0)
		b.order("rewind")
		b.order("row/0")
		await sit(0.6)
		await snap("battle_rewind")
		b.order("dialog_close")
	if _want("battle_duel"):
		b.show_case(0)
		await sit(0.4)
		b.order("confirm")
		await sit(1.1)
		await snap("battle_duel")
		await sit(3.0)
	await goto("base")
	for who: Array in [["elias", "roster", "base_elias"], ["celia", "gear", "base_gear"], ["alma", "skill", "base_skill"], ["leonhard", "roster", "base_leonhard"], ["saran", "gear", "base_saran"]]:
		if _want(who[2]):
			app.base.press(who[1])
			app.base.choose(who[0])
			await sit(0.9)
			await snap(who[2])
	await goto("talk")
	if _want("talk_left"):
		app.talk.start(0)
		await sit(4.0)
		await snap("talk_left")
	if _want("talk_right"):
		app.talk.start(0)
		for i: int in range(5):
			app.talk.shown = 999.0
			app.talk.advance()
		await sit(3.0)
		await snap("talk_right")
	if _want("talk_log"):
		app.talk.show_log(true)
		await sit(0.4)
		await snap("talk_log")
		app.talk.show_log(false)
	if _want("talk_pair"):
		app.talk.start(1)
		await sit(4.0)
		await snap("talk_pair")
	if _want("talk_over"):
		app.talk.skip()
		await sit(0.8)
		await snap("talk_over")
	await goto("chart")
	app.chart.start()
	await sit(3.6)
	if _want("chart_title"):
		await snap("chart_title")
	await sit(5.2)
	if _want("chart_march"):
		await snap("chart_march")
	app.chart.finish()
	await sit(2.4)
	if _want("chart_goal"):
		await snap("chart_goal")
	get_tree().quit()


func _process(_delta: float) -> void:
	if _roll == "":
		return
	_n += 1
	if _n % 2 == 0:
		var img: Image = get_viewport().get_texture().get_image()
		img.resize(960, roundi(960.0 * float(img.get_height()) / float(img.get_width())), Image.INTERPOLATE_BILINEAR)
		img.save_jpg("%s/%s_%04d.jpg" % [out, _roll, _n / 2], 0.92)


func _film() -> void:
	await sit(1.0)
	for take: String in str(args.get("uitakes", "battle,base,talk,chart")).split(","):
		match take:
			"battle":
				app.battle._restart()
				app.battle.show_case(0)
				app.battle.order("back")
				app.battle.order("back")
				app.battle.order("back")
				await sit(0.5)
				_roll = take
				app.battle.band.play(true, 1)
				await sit(1.7)
				app.battle.pick(Vector2i(8, 9))
				await sit(0.9)
				app.battle.pick(Vector2i(7, 8))
				await sit(2.4)
				app.battle.order("weapon_next")
				await sit(1.1)
				app.battle.order("weapon_prev")
				await sit(0.8)
				app.battle.order("confirm")
				await sit(3.6)
				app.battle.band.play(false, 1)
				await sit(1.6)
			"base":
				await goto("base")
				_roll = take
				for id: String in ["elias", "lieselotte", "irena", "saran", "celia"]:
					app.base.choose(id)
					await sit(0.95)
				app.base.turn_face(1)
				await sit(0.6)
				app.base.turn_face(1)
				await sit(0.6)
				app.base.press("gear")
				await sit(0.9)
				app.base.press("skill")
				await sit(0.9)
			"talk":
				await goto("talk")
				app.talk.start(0)
				app.talk.set_auto(true)
				_roll = take
				await sit(13.0)
				app.talk.set_auto(false)
			"chart":
				await goto("chart")
				app.chart.start()
				_roll = take
				await sit(17.5)
		_roll = ""
		print("[UIFILM] %s %d" % [take, _n / 2])
		_n = 0
	get_tree().quit()


func _bench() -> void:
	await sit(1.5)
	var b: Control = app.battle
	await _time("battle: forecast")
	b.order("back")
	b.order("back")
	b.order("back")
	b.order("danger")
	await _time("battle: field + danger")
	b.order("danger")
	b.show_case(0)
	b.order("confirm")
	await _time("battle: blows", 3.0)
	b.band.play(false, 1)
	await _time("battle: phase ribbon", 1.3)
	await goto("base")
	await _time("base")
	await goto("talk")
	app.talk.set_auto(true)
	await _time("talk")
	await goto("chart")
	await _time("chart", 8.0)
	get_tree().quit()


func _time(what: String, seconds: float = 4.0) -> void:
	var ms: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(20):
		await get_tree().process_frame
	var last: int = Time.get_ticks_usec()
	var end: int = last + int(seconds * 1e6)
	while last < end:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		ms.append(float(now - last) / 1000.0)
		last = now
	ms.sort()
	var sum: float = 0.0
	for v: float in ms:
		sum += v
	print("[UIBENCH] %-26s %6.1f fps  p95 %5.2f  p99 %5.2f  max %5.2f ms  over16.7 %d / %d" % [what, 1000.0 * float(ms.size()) / sum, ms[int(ms.size() * 0.95)], ms[int(ms.size() * 0.99)], ms[-1], Array(ms).filter(func(v: float) -> bool: return v > 16.7).size(), ms.size()])
