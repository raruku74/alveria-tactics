extends Node
## Camera crew, stopwatch and test player. Created only by command-line options (after "--"):
##   --shots=<dir> [--only=a,b]      stills of every screen and state
##   --bench                       frame times of every screen and of staged blows (run with --disable-vsync)
##   --run [--album=<dir>]         the whole chapter with real mouse and touch events (run with --fixed-fps 12)
##   with any of them: --size=1872x864  --mobile-test  --low  --lines=900
## They never read or write the player's settings and suspended battle.

const Studio := preload("res://scenes/ch01_playable_hd2d/field/dev/studio.gd")
const Actor := preload("res://scenes/ch01_playable_hd2d/field/play/actor.gd")
const INSPECTOR: String = "res://scenes/ch01_playable_hd2d/dev/inspector.gd"
const MODES: Array = ["shots", "bench", "run"]

var app: Node
var args: Dictionary = {}
var out: String = ""
var studio: Studio


static func wanted() -> Dictionary:
	var found: Dictionary = Studio.wanted()
	for m: String in MODES:
		if found.has(m):
			return found
	return {}


func _ready() -> void:
	args = wanted()
	Studio.frameless(args)
	if args.has("run"):
		var i: Node = (load(INSPECTOR) as GDScript).new()
		i.app = app
		add_child(i)
	elif args.has("shots"):
		out = args["shots"]
		_shots.call_deferred()
	else:
		_bench.call_deferred()


func sit(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func ready_now() -> void:
	while not app.loaded or app._fade_k > 0.0 or app._next != "" or not app.Cast.ready():
		await get_tree().process_frame


func goto(where: String) -> void:
	app.show_screen(where)
	await ready_now()


func snap(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name_])


func want(name_: String) -> bool:
	return not args.has("only") or name_ in str(args["only"]).split(",")


func shot(name_: String, seconds: float) -> void:
	if want(name_):
		await sit(seconds)
		await snap(name_)


func _any(names: Array) -> bool:
	return names.any(func(n: String) -> bool: return want(n))


func _shots() -> void:
	await ready_now()
	studio = Studio.new()
	studio.scene = app.battle.scene
	studio.args = {}
	if _any(["chart_title", "chart_march", "chart_end"]):
		app.chart.start()
		await shot("chart_title", 3.6)
		if _any(["chart_march"]):
			await sit(5.0)
			await snap("chart_march")
		app.chart.finish()
		await shot("chart_end", 2.4)
	if _any(["talk", "talk_log", "talk_over"]):
		await goto("talk")
		await shot("talk", 4.0)
		for i: int in range(5):
			app.talk.shown = 999.0
			app.talk.advance()
		app.talk.show_log(true)
		await shot("talk_log", 0.5)
		app.talk.show_log(false)
		app.talk.skip()
		await shot("talk_over", 0.8)
	if _any(["base", "base_gear", "base_skill", "settings"]):
		await goto("base")
		await shot("base", 1.2)
		app.settings.open()
		await shot("settings", 0.5)
		app.settings.close()
		app.base.choose("celia")
		app.base.press("gear")
		await shot("base_gear", 1.0)
		app.base.choose("alma")
		app.base.press("skill")
		await shot("base_skill", 1.0)
	if _any(["base_rates", "shop", "shop_full", "shop_ring", "shop_convoy", "shop_sell", "shop_mend", "convoy", "class"]):
		await goto("base")
		var d: Control = app.base.depot
		var s: Control = app.base.shop
		app.base.choose("elias")
		app.base.press("roster")
		app.base.show_rates(true)
		await shot("base_rates", 0.5)
		app.base.show_rates(false)
		app.base.press("shop")
		s.choose(s.seek("steel_sword"))
		await shot("shop", 0.8)
		app.base.choose("bern")
		var bern: RefCounted = app.link.person("bern")
		var had: int = bern.bag.size()
		while bern.bag.size() < 5:
			bern.bag.append({"id": "iron_axe", "uses": 30})
		s.sort_by("axe")
		await shot("shop_full", 0.5)
		bern.bag.resize(had)
		app.base.choose("celia")
		s.sort_by("other")
		s.choose(s.seek("speed_ring"))
		await shot("shop_ring", 0.5)
		s.aim("convoy")
		s.sort_by("all")
		s.choose(s.seek("steel_lance"))
		s.do_it()
		await shot("shop_convoy", 0.5)
		app.base.choose("celia")
		s.turn_to("sell")
		await shot("shop_sell", 0.5)
		app.link.camp.inventory.convoy.append({"id": "regalia", "uses": 0})
		s.aim("convoy")
		s.turn_to("mend")
		await shot("shop_mend", 0.5)
		app.link.camp.inventory.convoy.pop_back()
		app.base.press("convoy")
		d.tap(1)
		await shot("convoy", 0.5)
		app.base.press("class")
		d.tap(0)
		await shot("class", 0.5)
		app.base.press("roster")
	await _battle_shots()
	studio.free()
	print("[SHOTS] done")
	get_tree().quit()


func _battle_shots() -> void:
	var b: Control = app.battle
	var f: Node3D = b.scene
	app._next = "march"
	await ready_now()
	await shot("opening", 2.2)
	f._end_opening()
	await shot("phase_player", 0.65)
	while b.busy():
		await get_tree().process_frame
	f.play_opening = false
	await shot("battle", 3.0)
	if want("select"):
		b.pick(Vector2i(7, 12))
		await shot("select", 0.9)
		b.order("back")
	for c: Array in [["unit_ally", "protag_sword", false], ["unit_rates", "protag_sword", true], ["unit_mage", "ally_mage", false], ["unit_cleric", "ally_cleric", false], ["unit_foe", "", false], ["unit_boss", f.game.state.boss_id, false]]:
		if want(c[0]):
			b.dialog = "unit"
			b.dossier.show_unit(f.game.state.units[c[1]] if c[1] != "" else f.game.state.living("enemy")[0])
			b.dossier.turn_to(c[2])
			await shot(c[0], 0.5)
			b._close_dialog()
	if want("danger"):
		b.order("danger")
		await shot("danger", 0.7)
		b.order("danger")
	if want("settings_battle"):
		app.settings.open()
		await shot("settings_battle", 0.5)
		app.settings.close()
	for c: Array in [["forecast", 0], ["forecast_boss", 2], ["forecast_heal", 4]]:
		if want(c[0]):
			b.show_case(c[1])
			await shot(c[0], 1.5)
	if want("tools"):
		b._restart()
		f.game.state.units["protag_sword"].hp = 11
		f.game.state.units["protag_sword"].inventory.append({"id": "vulnerary", "uses": 3})
		f.game.state.units["protag_sword"].inventory.append({"id": "pure_water", "uses": 3})
		b.pick(f.game.state.units["protag_sword"].pos)
		await sit(0.3)
		b.order("item")
		await shot("tools", 0.5)
		b._close_dialog()
	if want("end"):
		b._restart()
		b.order("finish")
		await shot("end", 0.5)
		b._close_dialog()
	if _any(["trade", "supply"]):
		b._restart()
		f.game.state.convoy = [{"id": "iron_sword", "uses": 30}, {"id": "steel_lance", "uses": 30}, {"id": "speed_ring", "accessory": true}]
		b.pick(f.game.state.units["protag_sword"].pos)
		await sit(0.3)
		b.order("trade")
		b.exchange.tap("own", 0)
		await shot("trade", 0.5)
		b._close_dialog()
		b.order("supply")
		b.exchange.tap("other", 0)
		await shot("supply", 0.5)
		b._close_dialog()
	if want("rewind"):
		b._restart()
		for i: int in range(2):
			for id: String in b.PARTY:
				if f.game.state.units[id].alive():
					f.game.act(id, f.game.state.units[id].pos)
			f.game.end_turn()
			while f.game.state.phase == "enemy" and f.game.enemy_step():
				pass
		while f.director.busy():
			await get_tree().process_frame
		b.order("rewind")
		b.order("row/%d" % (f.game.history.size() - 4))
		await shot("rewind", 0.5)
		b._close_dialog()
	if _any(["level", "exp"]):
		b._restart()
		await sit(0.6)
		var p: RefCounted = app.link.war.units["elias"]
		b.growth.push([{"person": "elias", "unit": "protag_sword", "amount": 42, "exp": 12, "exp_after": 54, "level": 1, "ups": []}])
		await shot("exp", 0.9)
		b.growth.push([{"person": "elias", "unit": "protag_sword", "amount": 42, "exp": 70, "exp_after": 12, "level": 1, "ups": [{"level": 2, "gains": {"hp": 1, "str": 1, "skl": 1, "spd": 1, "def": 1}, "stats": p.stats()}]}])
		await shot("level", 3.2)
		b.growth.clear()
	for take: Array in [["alma_cast", "fire", [0.95, 1.30, 1.62, 1.95]], ["alma_thunder", "thunder", [1.62, 1.95]], ["storm_sword", "storm", [0.5, 0.9, 1.2, 1.5, 1.8]], ["therese_heal", "heal", [0.9, 1.5, 1.9]], ["cutin", "critsword", [0.30, 0.52, 0.80]], ["break", "slash", [0.95, 1.10]], ["art", "art", [0.9, 1.25]], ["telegraph", "telegraph", [1.5]], ["ultimate", "ultimate", [1.0, 1.75]]]:
		if not want(take[0]):
			continue
		b._restart()
		await sit(0.6)
		var events: Array = []
		if take[1] == "storm":                   # a sword of magic, from two tiles away
			studio._place("protag_sword", Vector2i(8, 9))
			events = [studio._blow("protag_sword", "e_a1_axe", "storm_sword", {"amount": 9})]
		else:
			events = studio._take(take[1])
		f.director.push(f.game.state.snapshot(), events)
		var at: float = 0.0
		for i: int in range((take[2] as Array).size()):
			while at < take[2][i]:
				await get_tree().process_frame
				at += get_process_delta_time() / maxf(Engine.time_scale, 0.03)
			await snap("%s_%d" % [take[0], i])
		while f.director.busy():
			await get_tree().process_frame
	if want("phase_enemy"):
		b._restart()
		f.game.end_turn()
		await shot("phase_enemy", 0.65)
		await sit(2.0)
	for v: String in ["victory", "defeat"]:
		if want(v):
			b._restart()
			await sit(0.4)
			f.game.state.result = v
			if v == "victory":
				f.stage.eye.frame(f.director.ALTAR, true)
				for a: Actor in f.actors.values():
					if a.team == "enemy":
						a.visible = false
						a.alive = false
				studio._place("protag_sword", Vector2i(8, 2))
				studio._place("ally_lance", Vector2i(6, 3))
				studio._place("ally_cleric", Vector2i(10, 2))
			await shot(v, 2.4)


func _bench() -> void:
	await ready_now()
	studio = Studio.new()
	studio.scene = app.battle.scene
	studio.args = {}
	var f: Node3D = app.battle.scene
	f.play_opening = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	app.chart.start()
	await _time("old map", 6.0)
	await goto("talk")
	app.talk.set_auto(true)
	await _time("talk", 4.0)
	await goto("base")
	await _time("camp", 4.0)
	app.base.press("shop")
	await _time("camp: shop", 3.0)
	app.base.press("roster")
	await goto("march")
	while app.battle.busy():
		await get_tree().process_frame
	var all: PackedFloat32Array = await _time("battle: resting", 5.0)
	app.battle.pick(Vector2i(7, 12))
	app.battle.order("danger")
	all.append_array(await _time("battle: chosen + danger", 3.0))
	app.battle.order("danger")
	app.battle.order("inspect")
	all.append_array(await _time("battle: unit sheet", 3.0))
	app.battle._close_dialog()
	f.game.state.units["protag_sword"].inventory.append({"id": "vulnerary", "uses": 3})
	for i: int in range(16):
		f.game.state.convoy.append({"id": ["iron_sword", "steel_lance", "vulnerary", "fire_tome"][i % 4], "uses": 3})
	for what: String in ["trade", "supply"]:
		app.battle.order(what)
		app.battle.exchange.tap("own", 0)
		all.append_array(await _time("battle: %s sheet" % what, 3.0))
		app.battle._close_dialog()
	app.battle.order("back")
	f.stage.eye.smoothing = 1.6
	for i: int in range(3):
		f.stage.eye.look([Vector3(8.5, 1.7, 2.8), Vector3(13.0, 0.8, 7.0), f.HOME][i], [34.0, 48.0, 40.0][i])
		all.append_array(await _time("battle: camera %d" % i, 2.0))
	app.battle.show_case(0)
	all.append_array(await _time("battle: forecast", 3.0))
	for take: String in ["slash", "critsword", "fire", "thunder", "heal", "ultimate", "finale"]:
		app.battle._restart()
		await sit(0.2)
		var events: Array = studio._take(take)
		f.director.push(f.game.state.snapshot(), events)
		all.append_array(await _time("blow: " + take, 30.0, true))
	_tell("BATTLE ALL", all)
	print("[BENCH] %s  window %s  world %s  low %s  phone path %s  draws %d  tris %d  video %.0f MB" % [RenderingServer.get_video_adapter_name(), DisplayServer.window_get_size(), f.viewport.size, app.Options.low, app.Options.mobile,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / 1048576.0])
	studio.free()
	get_tree().quit()


func _time(what: String, seconds: float, till_idle: bool = false) -> PackedFloat32Array:
	var ms: PackedFloat32Array = PackedFloat32Array()
	await get_tree().process_frame
	var last: int = Time.get_ticks_usec()
	var end: int = last + int(seconds * 1e6)
	while last < end and not (till_idle and not app.battle.scene.director.busy()):
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		ms.append(float(now - last) / 1000.0)
		last = now
	_tell(what, ms)
	return ms


func _tell(what: String, ms: PackedFloat32Array) -> void:
	var s: PackedFloat32Array = ms.duplicate()
	s.sort()
	var sum: float = 0.0
	var late: int = 0
	for v: float in s:
		sum += v
		late += int(v > 16.7)
	print("[BENCH] %-24s %6.1f fps  p50 %5.2f  p95 %5.2f  p99 %5.2f  max %6.2f ms  over 16.7: %d / %d" % [what, 1000.0 * float(s.size()) / sum, s[s.size() / 2], s[int(s.size() * 0.95)], s[int(s.size() * 0.99)], s[-1], late, s.size()])


## The trial battle's slot goes with the trial.
func _exit_tree() -> void:
	if app.battle != null and app.battle.slot != "" and not args.get("run", "") in ["leave", "leave_locked"]:
		for file: String in [app.battle.slot, app.battle.slot + ".campaign", app.link.path]:
			if FileAccess.file_exists(file):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
