extends "res://scenes/ch01_playable_hd2d/field/dev/inspector.gd"
## The acceptance run of the whole chapter through real mouse and touch events (window events, never direct calls):
##   --run=all       old map -> settings -> talk -> camp -> battle with forecast, danger, rewind -> victory -> camp
##   --run=defeat    the hero falls: defeat screen, back in time, then again and back to the camp
##   --run=renew     a victory fought once more is taken back; the record starts over from the settings
##   --run=leave / --run=return  with the same --slot=<name>: the battle survives closing the game
## Every screen is also measured: words fit, nothing overlaps, keys are large enough. --album=<dir> keeps pictures.
## Run with --fixed-fps 12: the staging is played in full, only faster than on the clock.

const Ink := preload("res://scenes/ch01_playable_hd2d/kit/ink.gd")
const Tap := preload("res://scenes/ch01_playable_hd2d/kit/tap.gd")
const Sound := preload("res://scenes/ch01_playable_hd2d/kit/sound.gd")
const Options := preload("res://scenes/ch01_playable_hd2d/kit/options.gd")
const Link := preload("res://scenes/ch01_playable_hd2d/kit/link.gd")
const Unit := preload("res://scripts/core/battle_unit.gd")
const Dossier := preload("res://scenes/ch01_playable_hd2d/screens/unit_sheet.gd")
const Rules := preload("res://scripts/core/combat_math.gd")

var app: Node
var ui: Control                       ## the battle screen
var states: int = 0
var sayings: int = 0
var least: int = 999
var _gold: int = 0
var smallest: Vector2 = Vector2(9999, 9999)
var tiles_asked: int = 0
var tiles_wrong: int = 0
var tunes: Array[String] = []
var levels: int = 0                   ## new levels the rules have given
var sheets: int = 0                   ## sheets measured
var moments: Dictionary = {}          ## entries of the history -> [battle, campaign] as they stood before it
var _promise: Dictionary = {}         ## what the shop said Elias would become with the killing edge
var stage_marks: Dictionary = {}      ## which kinds of staging the run has really played


func _ready() -> void:
	args = Studio.wanted()
	OS.add_logger(log_errors)
	_go.call_deferred()


func _process(delta: float) -> void:
	super(delta)
	var now: String = Sound.tune()
	if now != "" and (tunes.is_empty() or tunes[-1] != now):
		tunes.append(now)


func _go() -> void:
	while not app.loaded:
		await get_tree().process_frame
	ui = app.battle
	scene = ui.scene
	Sound.listening = true
	app.link.grew.connect(func(gains: Array) -> void:
		for g: Dictionary in gains:
			levels += (g["ups"] as Array).size())
	await _arrive("chart")
	match args["run"]:
		"all", "1": await _all_of_it()
		"defeat": await _defeat()
		"leave": await _leave()
		"return": await _return()
		"renew": await _renew()
	print("[RULER] %d states, %d words (smallest %d px), smallest key %s" % [states, sayings, least, smallest])
	print("[TUNES] ", " > ".join(tunes))
	if args["run"] != "leave":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.suspend_path))
	_done("run=" + str(args["run"]))


# --- Hands --------------------------------------------------------------------------------------------------

func _until(test: Callable, seconds: float) -> bool:
	var t: float = 0.0
	while not test.call() and t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()
	return test.call()


func _arrive(where: String) -> bool:
	return _ok(await _until(func() -> bool: return app.current == where and app._fade_k <= 0.0 and app._next == "" and app.Cast.ready(), 12.0), "the %s opens" % where)


func _shown(c: Control) -> bool:
	return is_instance_valid(c) and c.is_visible_in_tree()


## Presses a key on the screen, mouse and finger in turns.
func _hit(c: Control, what: String) -> bool:
	await _until(func() -> bool: return _shown(c) and not (c is Tap and c.disabled), 4.0)
	if not _ok(_shown(c), "key %s is offered" % what):
		return false
	_touch = not _touch
	await _press(c.get_global_rect().get_center())
	return true


func _dialog(key: String) -> bool:
	var b: Control = ui._shield.get_node_or_null("Key_" + key)
	if not _ok(b != null, "dialog key %s" % key):
		return false
	return await _hit(b, key)


func _picture(name_: String) -> void:
	if args.has("album"):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args["album"], name_])


# --- Ruler --------------------------------------------------------------------------------------------------

func _gather(n: Node, out: Array) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible or n is CanvasLayer and not (n as CanvasLayer).visible:
		return
	if n is Control:
		out.append(n)
	for c: Node in n.get_children():
		_gather(c, out)


## `top`: a sheet lies over the rest; only it is measured.
func _measure_screen(state: String, top: Node = null) -> void:
	states += 1
	var seen_ones: Array = []
	for l: String in ["BattleHud", "Pages", "System"]:
		_gather(top if top != null else app.get_node(l), seen_ones)
		if top != null:
			break
	Ink.words.clear()
	Ink.auditing = true
	for c: Control in seen_ones:
		c.queue_redraw()
	await _frames(2)
	Ink.auditing = false
	var screen: Rect2 = Rect2(Vector2.ZERO, app.base.size)
	var known: Dictionary = {}
	var texts: Array = []
	var names: Array = seen_ones.filter(func(c: Variant) -> bool: return is_instance_valid(c)).map(func(c: Control) -> String: return str(c.name))
	for w: Dictionary in Ink.words.duplicate():
		if not names.has(w["who"]):
			continue
		var k: String = "%s|%s" % [w["text"], w["rect"].position.round()]
		if str(w["text"]).strip_edges() == "" or known.has(k):
			continue
		known[k] = true
		sayings += 1
		least = mini(least, w["px"])
		_ok(not w["over"], "%s: '%s' fits (%s)" % [state, w["text"], w["who"]])
		_ok(w["px"] >= Ink.FINE, "%s: '%s' is large enough (%d)" % [state, w["text"], w["px"]])
		if w["who"] != "Feet":
			_ok(screen.encloses(w["rect"]), "%s: '%s' is on the screen %s" % [state, w["text"], w["rect"]])
			texts.append(w)
	for i: int in range(texts.size()):
		for j: int in range(i):
			var a: Rect2 = (texts[i]["rect"] as Rect2).grow(-3.0)
			if a.has_area() and a.intersects((texts[j]["rect"] as Rect2).grow(-3.0)) and texts[i]["text"] != texts[j]["text"]:
				_ok(false, "%s: '%s' and '%s' overlap" % [state, texts[i]["text"], texts[j]["text"]])
	var taps: Array = seen_ones.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c is Tap)
	for i: int in range(taps.size()):
		var r: Rect2 = taps[i].get_global_rect()
		smallest = smallest.min(r.size)
		_ok(r.size.x >= Ink.TOUCH - 0.5 and r.size.y >= Ink.TOUCH - 0.5, "%s: key %s is large enough %s" % [state, taps[i].name, r.size])
		_ok(screen.encloses(r), "%s: key %s is on the screen" % [state, taps[i].name])
		for j: int in range(i):
			var both: Rect2 = r.intersection(taps[j].get_global_rect())
			if both.size.x > 1.0 and both.size.y > 1.0:
				_ok(false, "%s: keys %s and %s overlap" % [state, taps[i].name, taps[j].name])


# --- The board under the new screen --------------------------------------------------------------------------

func _free_spot(canvas: Vector2) -> bool:
	if not Rect2(Vector2(4, 4), ui.size - Vector2(8, 8)).has_point(canvas) or ui.covered(canvas):
		return false
	var all: Array = []
	_gather(ui, all)
	_gather(app.get_node("System"), all)
	return not all.any(func(c: Control) -> bool: return c is Tap and c.get_global_rect().has_point(canvas))


func _bring(p: Vector3) -> void:
	for i: int in range(8):
		var c: Vector2 = scene.marks.spot(p)
		var room: Rect2 = Rect2(ui.size * Vector2(0.16, 0.22), ui.size * Vector2(0.56, 0.36))
		if room.has_point(c) and _free_spot(c):
			return
		var by: Vector2 = (room.get_center() - c).limit_length(420.0)
		await _drag(ui.size * Vector2(0.47, 0.42) - by * 0.5, by)
		await _frames(6)


## Asks for a tile by hand and looks which one the game understood.
func _tap_tile(t: Vector2i) -> bool:
	_touch = not _touch
	await _bring(scene.ground.stand(t))
	await _frames(3)
	var c: Vector2 = _spot_on(t)
	if c.x < 0.0:
		var who: RefCounted = scene.game.state.unit_at(t)
		if who != null:
			c = scene.marks.spot((scene.actors[who.id] as Actor).chest())
	if not _ok(c.x >= 0.0 and _free_spot(c) and scene.resolve(c) == t, "tile %s can be tapped" % t):
		return false
	tiles_asked += 1
	await _press(c)
	return true


func _still(limit: float = 90.0) -> void:
	var t: float = 0.0
	while t < limit and (ui.growth.blocking() or ui.growth.waiting() or ui.busy() and scene.game.state.result == ""):
		if ui.growth.complete():                 # a new level is read and tapped away
			if sheets < 2:
				await _measure_screen("level up", ui.growth)
				await _picture("09_level_up_%d" % sheets)
			sheets += 1
			var n: int = ui.growth.shown
			_touch = not _touch
			await _press(ui.size * Vector2(0.5, 0.6))
			_ok(not ui.growth.open_sheet() or ui.growth.shown > n, "a tap closes the new level")
		await get_tree().process_frame
		t += get_process_delta_time()
	_ok(t < limit, "the staging comes to an end")
	await _frames(3)


# --- The chapter --------------------------------------------------------------------------------------------

func _all_of_it() -> void:
	var began: int = Time.get_ticks_msec()
	await _sit(3.0)
	await _picture("01_chart")
	await _measure_screen("old map, title")
	await _settings()
	await _hit(app.chart.skip_key, "skip")
	await _sit(2.0)
	await _measure_screen("old map, end")
	await _growing()
	_ok(Sound.tune() == "bgm_oldmap_narration", "the old map has its tune")
	await _hit(app.chart.march, "onward")
	if not await _arrive("talk"):
		return
	await _talk()
	if not await _arrive("base"):
		return
	await _camp()
	await _hit(app.base.menu["battle"], "march")
	if not await _arrive("battle"):
		return
	_ok(scene.opening, "the flight down the nave plays")
	await _sit(2.0)
	await _press(ui.size * 0.5)
	await _still()
	_ok(Sound.tune() == "bgm_ch01_dusk_battle", "the battle has its tune")
	scene.game.changed.connect(func(events: Array) -> void: _events.append_array(events.duplicate(true)))
	await _measure_screen("battle")
	await _camera()
	await _board_keys()
	await _fight()
	if scene.game.state.result != "victory":
		return
	await _until(func() -> bool: return ui.dialog == "result" and ui._result_t > 2.0, 12.0)
	await _picture("20_victory")
	await _measure_screen("victory")
	_ok(tunes.has("bgm_boss"), "the commander had his tune")
	_ok(tunes[-1] == "bgm_victory", "the victory has its tune")
	_home_again()
	await _dialog("camp")
	if await _arrive("base"):
		await _hit(app.base.cells["elias"], "elias")
		await _measure_screen("camp after the victory")
		await _picture("22_camp_after")
		_ok(Sound.tune() == "bgm_camp", "the camp after the victory has its tune")
		await _hit(app.base.menu["chart"], "chart")
		if await _arrive("chart"):
			await _hit(app.chart.skip_key, "skip")
			await _sit(1.0)
			_ok(not app.chart.modes["fixed"].visible and not app.link.untouched(), "after a victory the way of growing is settled")
			app.link.set_mode("fixed")
			_ok(app.link.camp.growth.mode == "random", "and cannot be changed any more")
			await _hit(app.chart.march, "back to the camp")
			await _arrive("base")
	print("[RUN] %.0f s, mouse %d, touch %d, keys %d, tiles asked %d, misunderstood %d" % [float(Time.get_ticks_msec() - began) / 1000.0, by_mouse, by_touch, by_key, tiles_asked, tiles_wrong])
	_ok(tiles_wrong == 0, "no tile is misunderstood")
	_ok(levels > 0 and ui.growth.shown == levels, "every new level was shown (%d of %d)" % [ui.growth.shown, levels])
	for id: String in ["ui_confirm", "ui_cancel", "ui_time_rewind", "se_level_up", "se_stat_up", "ui_item_get", "map_foot_stone", "se_sword_slash"]:
		_ok(Sound.heard.has(id), "sound %s was heard" % id)
	var counted: Dictionary = {}
	for id: String in Sound.heard:
		counted[id] = int(counted.get(id, 0)) + 1
	print("[SOUND] ", counted)


func _settings() -> void:
	var s: Control = app.settings
	var had: Array = [app.Options.lines, app.Options.fps, app.Options.low]
	await _hit(s.gear, "gear")
	await _sit(0.3)
	_ok(s.opened and get_tree().paused, "the settings open and the game waits")
	await _measure_screen("settings", s.sheet)
	await _picture("02_settings")
	for l: int in [720, 900, 1080]:
		await _hit(s.keys["lines/%d" % l], "%d lines" % l)
		var high: int = scene.viewport.size.y
		_ok(app.Options.lines == l and high == mini(l, get_window().size.y), "the world is drawn with %d lines (%d)" % [l, high])
	await _hit(s.keys["low/true"], "light mode")
	_ok(app.Options.low, "light mode is on")
	await _hit(s.keys["low/%s" % str(had[2]).to_lower()], "light mode back")
	await _auto_end(false, true)
	await _auto_end(true, true)
	await _hit(s.keys["fps/120"], "120 frames")
	_ok(Engine.max_fps == 120, "120 frames are allowed")
	await _hit(s.keys["fps/60"], "60 frames")
	_ok(Engine.max_fps == 60, "60 frames are the limit")
	var d: Control = s.dials["bgm"]
	var r: Rect2 = d.get_global_rect()
	_touch = true
	await _drag(Vector2(r.position.x + r.size.x * 0.7, r.get_center().y), Vector2(-r.size.x * 0.4, 0.0))
	_ok(app.Options.bgm < 0.6 and absf(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("BGM")) - app.Options.bgm) < 0.35, "the dial turns the music down (%.2f)" % app.Options.bgm)
	_touch = false
	await _drag(Vector2(r.position.x + r.size.x * 0.4, r.get_center().y), Vector2(r.size.x * 0.4, 0.0))
	await _hit(s.keys["lines/%d" % had[0]], "lines back")
	await _hit(s.close_key, "close")
	_ok(not s.opened and not get_tree().paused, "the settings close and the game goes on")
	Engine.max_fps = 0
	app.uncapped = true


func _talk() -> void:
	var t: Control = app.talk
	_ok(Sound.tune() == "bgm_talk_somber", "the talk has its tune")
	await _sit(2.5)
	await _measure_screen("talk")
	await _picture("03_talk")
	var at: int = t.at
	await _press(ui.size * Vector2(0.5, 0.45))
	await _press(ui.size * Vector2(0.5, 0.45))
	_ok(t.at > at or t.shown >= float(t.total()), "a tap goes on")
	await _hit(t.log_key, "log")
	_ok(t.logging, "the log opens")
	await _measure_screen("talk log", t._log)
	await _hit(t.close_key, "close log")
	await _hit(t.auto_key, "auto")
	at = t.at
	_ok(await _until(func() -> bool: return t.at > at, 12.0), "auto turns the page")
	await _hit(t.auto_key, "auto off")
	await _hit(t.skip_key, "skip")
	_ok(t.over, "skip ends the talk")
	await _sit(0.6)
	await _measure_screen("talk over")
	await _hit(t.leave, "to the camp")


func _camp() -> void:
	var b: Control = app.base
	_ok(Sound.tune() in ["bgm_sortie_prep", "bgm_camp"], "the camp has its tune")
	await _sit(0.8)
	await _measure_screen("camp")
	await _picture("04_camp")
	for id: String in ["celia", "bern", "alma", "therese", "lutz", "elias"]:
		await _hit(b.cells[id], id)
		_ok(b.chosen == id, "%s is shown" % id)
	await _hit(b.menu["gear"], "gear")
	await _sit(0.4)
	await _measure_screen("camp, gear")
	await _hit(b.cells["celia"], "celia")
	await _hit(b.rows[1], "second weapon")
	await _hit(b.wield, "wield")
	_ok(app.link.person("celia").bag[app.link.in_hand("celia")]["id"] == "javelin", "the javelin is in hand")
	await _hit(b.menu["skill"], "skill")
	await _sit(0.4)
	await _measure_screen("camp, skill")
	await _hit(b.rows[2], "free skill")
	_ok(b.says != "", "a free place without a learned skill says why")
	await _measure_screen("camp, free skill")
	await _trade()
	await _hit(b.menu["roster"], "roster")


## Taps a line of the depot, leafing with the arrows.
func _line(where: String, id: String) -> bool:
	var d: Control = app.base.depot
	var n: int = d.seek(where, id)
	if not _ok(n >= 0, "%s lies on the table (%s)" % [id, where]):
		return false
	for p: int in range(d.pages()):
		for i: int in range(d.cells.size()):
			if d.line_of(i) == n:
				await _hit(d.cells[i], id)
				return _ok(d.pick == n, "%s is chosen" % id)
		await _hit(d.next, "next page")
	return _ok(false, "%s is found by leafing" % id)


func _do(what: String) -> void:
	_ok(not app.base.depot.act.disabled, what + " is offered")
	await _hit(app.base.depot.act, what)


## The way of growing: only on the old map of a new record.
func _growing() -> void:
	var c: Control = app.chart
	var link: RefCounted = app.link
	_ok(link.camp.growth.mode == "random" and c.modes["random"].lit, "a new record grows at random")
	await _hit(c.modes["fixed"], "fixed growth")
	_ok(link.camp.growth.mode == "fixed" and _reads(link), "fixed growth is chosen and kept")
	await _measure_screen("old map, fixed growth")
	await _picture("01_growth_fixed")
	await _hit(c.modes["random"], "random growth")
	_ok(link.camp.growth.mode == "random" and _reads(link), "and random growth again")


## Finds a line of the shop with finger and mouse: drags the list until it can be seen, then taps it.
func _ware(id: String) -> bool:
	var h: Control = app.base.shop
	var n: int = h.seek(id)
	if not _ok(n >= 0, "%s is in the list" % id):
		return false
	var roll: Control = h.roll
	for i: int in range(20):
		await _until(roll.settled, 3.0)
		var y: float = h.ROW * (float(n) + 0.5) - roll.at
		if y > 10.0 and y < roll.size.y - 10.0:
			_touch = not _touch
			await _press(roll.global_position + Vector2(roll.room() * 0.4, y))
			return _ok(h.pick == n, "%s is chosen (%d, not %d)" % [id, n, h.pick])
		_touch = not _touch
		var by: float = clampf(roll.size.y * 0.5 - y, -440.0, 440.0)
		await _drag(roll.global_position + Vector2(roll.room() * 0.4, roll.size.y * 0.5 - by * 0.5), Vector2(0.0, by))
	return _ok(false, "%s is found by rolling" % id)


func _order(what: String) -> void:
	_ok(not app.base.shop.act.disabled, what + " is offered")
	await _hit(app.base.shop.act, what)


## The list under finger, mouse, wheel, bar and keys.
func _rolling() -> void:
	var h: Control = app.base.shop
	var roll: Control = h.roll
	var mid: Vector2 = roll.global_position + Vector2(roll.room() * 0.4, roll.size.y * 0.75)
	for finger: bool in [true, false]:
		_touch = finger
		var was: int = h.pick
		await _drag(mid, Vector2(0.0, -300.0))
		_ok(roll.at > 200.0 and h.pick == was, "a %s drag rolls the list and chooses nothing" % ("touch" if finger else "mouse"))
		await _until(roll.settled, 3.0)
		_ok(roll.settled() and is_zero_approx(fmod(roll.at, h.ROW)) or is_equal_approx(roll.at, roll.limit()), "it comes to rest on whole rows")
		await _drag(mid - Vector2(0.0, 320.0), Vector2(0.0, 600.0))
		await _until(func() -> bool: return roll.settled() and roll.at == 0.0, 3.0)
		_ok(roll.at == 0.0, "and back to the top")
	_motion(mid, Vector2.ZERO, false)
	_mouse(mid, true, MOUSE_BUTTON_WHEEL_DOWN)
	_mouse(mid, false, MOUSE_BUTTON_WHEEL_DOWN)
	await _until(roll.settled, 3.0)
	_ok(is_equal_approx(roll.at, h.ROW), "the wheel rolls one row (%.0f)" % roll.at)
	for finger: bool in [true, false]:
		_touch = finger
		var x: float = roll.global_position.x + roll.size.x - 20.0
		await _drag(Vector2(x, roll.global_position.y + 40.0), Vector2(0.0, roll.size.y - 50.0))
		await _until(roll.settled, 3.0)
		_ok(is_equal_approx(roll.at, roll.limit()), "the bar goes to the end (%.0f of %.0f)" % [roll.at, roll.limit()])
		await _press(Vector2(x, roll.global_position.y + 6.0))
		await _until(roll.settled, 3.0)
		_ok(roll.at == 0.0, "a tap on the bar goes to the beginning")
	var at: int = h.pick
	await _key(KEY_DOWN)
	_ok(h.pick == at + 1, "the arrow keys choose")
	await _key(KEY_UP)
	await _key(KEY_X)
	_ok(h.kind == "sword", "X turns to the next kind")
	await _key(KEY_Z)
	await _key(KEY_RIGHT)
	_ok(h.to == "celia" and app.base.chosen == "celia", "the arrows turn to the next person")
	await _key(KEY_LEFT)


func _trade() -> void:
	var b: Control = app.base
	var d: Control = b.depot
	var h: Control = b.shop
	var link: RefCounted = app.link
	var gold: int = link.camp.shop.gold
	_ok(not b.menu.has("growth") and b.menu["chart"].size == b.menu["roster"].size, "the menu is without growth, the map is as wide as the roster")
	await _hit(b.menu["roster"], "roster")
	for id: String in ["alma", "elias"]:
		await _hit(b.cells[id], id)
		await _hit(b.grow, "growth rates")
		_ok(b.rates, "%s's growth rates are shown" % id)
		await _measure_screen("camp, growth rates of " + id)
		await _picture("04_rates_" + id)
		await _hit(b.grow, "back to the strengths")
	await _hit(b.cells["bern"], "bern")
	await _hit(b.menu["shop"], "shop")
	_ok(h.to == "bern", "whoever was chosen in the camp is served")
	_ok(b.cells.values().all(func(c: Control) -> bool: return not c.visible), "the wall of faces has stepped aside")
	await _hit(h.faces["elias"], "elias")
	_ok(h.to == "elias" and b.chosen == "elias", "a face changes the person")
	await _measure_screen("shop, buying")
	await _rolling()
	var seen: Dictionary = {}
	for k: Array in h.KINDS:
		await _hit(h.kinds[k[0]], k[1])
		var right: bool = not h.lines.is_empty()
		for l: Dictionary in h.lines:
			var family: String = link.definition(l["id"]).get("family", "")
			right = right and (k[0] == "all" or family in k[2] or k[0] == "other" and family == "")
			if k[0] != "all":
				seen[l["id"]] = true
		_ok(right, "%s: only what belongs there (%d)" % [k[1], h.lines.size()])
		await _measure_screen("shop, kind " + k[1])
	_ok(seen.size() == (link.plan["wares"] as Array).size(), "every ware has its kind (%d)" % seen.size())
	await _hit(h.kinds["all"], "all")
	await _ware("iron_lance")
	_ok(not h._suits("iron_lance"), "a lance is marked as not for Elias")
	await _measure_screen("shop, not for him")
	await _ware("killer_sword")
	var two: Array = h.compare("killer_sword")
	_promise = two[1]
	_ok(two[1]["attack"] > two[0]["attack"] and two[1]["crit"] > two[0]["crit"], "the killing edge is compared: %s" % [two])
	_ok(h.warning() == "", "and goes to Elias directly")
	await _measure_screen("shop, compared")
	await _picture("04_shop")
	await _order("buy")
	var elias: RefCounted = link.person("elias")
	_ok(link.camp.shop.gold == gold - 1300 and elias.bag.size() == 2 and elias.bag[1]["id"] == "killer_sword" and link.camp.inventory.convoy.is_empty() and int(link.camp.shop.stock["killer_sword"]) == 0, "it is bought, lies in his bag and was the last")
	_ok(h.good and h.word == "必殺の剣を購入し、エリアスに渡しました", "said so: " + h.word)
	await _measure_screen("shop, bought")
	_ok(h.act.disabled and h.hindrance().begins_with("売り切れです"), "sold out: %s" % h.hindrance())
	await _special()
	h = b.shop
	await _ware("iron_sword")
	await _hit(h.faces["convoy"], "convoy")
	_ok(h.to == "convoy" and h.warning() == "", "the convoy is chosen")
	await _measure_screen("shop, for the convoy")
	await _picture("04_shop_convoy")
	gold = link.camp.shop.gold
	await _order("buy")
	_ok(link.camp.inventory.convoy.size() == 1 and link.camp.shop.gold == gold - 480 and h.word == "鉄の剣を購入し、輸送隊へ送りました", "bought straight into the convoy: " + h.word)
	gold = link.camp.shop.gold
	await _hit(h.tabs["sell"], "sell")
	await _measure_screen("shop, selling from the convoy")
	await _ware("iron_sword")
	await _order("sell")
	_ok(link.camp.shop.gold == gold + 240 and link.camp.inventory.convoy.is_empty(), "an unused sword brings half its price")
	_ok(h.pick == -1 and h.act.disabled, "a second press sells nothing")
	await _hit(h.faces["celia"], "celia")
	await _measure_screen("shop, selling from a bag")
	await _picture("04_shop_sell")
	await _hit(b.menu["convoy"], "convoy")
	await _hit(b.cells["elias"], "elias")
	await _line("bag", "killer_sword")
	await _do("give")
	gold = link.camp.shop.gold
	await _hit(b.menu["convoy"], "convoy")
	await _line("convoy", "killer_sword")
	await _measure_screen("convoy")
	await _picture("04_convoy")
	await _do("take")
	_ok(link.person("elias").bag.size() == 2 and d.seek("convoy", "killer_sword") < 0, "Elias takes it")
	await _line("bag", "killer_sword")
	await _do("give")
	_ok(link.person("elias").bag.size() == 1 and d.seek("convoy", "killer_sword") >= 0, "and gives it back")
	await _line("convoy", "killer_sword")
	await _do("take")
	await _hit(b.menu["gear"], "gear")
	await _hit(b.rows[1], "killing edge")
	await _hit(b.wield, "wield")
	_ok(link.person("elias").bag[0]["id"] == "killer_sword", "and holds it")
	await _hit(b.cells["celia"], "celia")
	await _hit(b.rows[1], "iron lance")
	await _hit(b.store, "put away")
	_ok(link.person("celia").bag.size() == 1, "a lance goes to the convoy from the gear page")
	await _hit(b.rows[3], "empty place")
	_ok(b.mode == "convoy", "an empty place leads to the convoy")
	await _line("convoy", "iron_lance")
	await _do("take")
	await _hit(b.cells["elias"], "elias")
	await _hit(b.menu["class"], "class")
	await _line("class", "master_lord")
	await _measure_screen("change of class")
	await _picture("04_class")
	_ok(d.act.disabled and link.demands("elias", "master_lord").any(func(x: Dictionary) -> bool: return not x["good"]), "a change of class shows what is missing")
	for id: String in ["celia", "bern", "lutz", "alma", "therese"]:
		await _hit(b.cells[id], id)
		await _hit(d.cells[0], id + "'s way")
		await _measure_screen("change of class, " + id)
	await _hit(b.menu["roster"], "roster")
	await _hit(b.cells[app.Cast.ids[10]], "somebody who has not joined")
	for m: String in ["class", "convoy", "shop", "gear"]:
		await _hit(b.menu[m], m)
		await _measure_screen("a stranger, " + m)
		if m == "shop":
			_ok(b.shop.to == "convoy", "for a stranger the shop delivers to the convoy")
	_ok(_reads(link), "the camp's file reads back exactly")


## Everything that needs more money, full bags or losses: played on the real screen, then the camp is put back.
func _special() -> void:
	var b: Control = app.base
	var h: Control = b.shop
	var link: RefCounted = app.link
	var had: String = link.camp.serialize()
	link.camp.shop.credit(20000)
	var bern: RefCounted = link.person("bern")
	while bern.bag.size() < 5:
		bern.bag.append({"id": "iron_axe", "uses": 30})
	await _hit(h.faces["bern"], "bern")
	await _hit(h.kinds["axe"], "axes")
	await _ware("steel_axe")
	_ok(h.warning() == "ベルンの所持品がいっぱいのため輸送隊へ送ります", "a full bag is told before: " + h.warning())
	await _measure_screen("shop, bag full")
	await _picture("04_shop_full")
	await _order("buy")
	_ok(bern.bag.size() == 5 and link.camp.inventory.convoy.size() == 1 and h.word == "鋼の斧を購入し、輸送隊へ送りました", "and after: " + h.word)
	await _hit(h.kinds["other"], "others")
	await _ware("speed_ring")
	_ok(h.warning() == "" and h.compare("speed_ring")[1]["speed"] > h.compare("speed_ring")[0]["speed"], "a full bag has still a place for a ring")
	await _order("buy")
	_ok(bern.accessory.get("id", "") == "speed_ring" and h.word == "速さの指輪を購入し、ベルンに渡しました", "the ring is worn at once: " + h.word)
	var next: String = ""
	var tool: String = ""
	for l: Dictionary in h.lines:
		if link.catalog.accessories.has(l["id"]) and l["id"] != "speed_ring":
			next = l["id"]
		elif link.catalog.items.has(l["id"]):
			tool = l["id"]
	await _ware(next)
	_ok(h.warning() == "ベルンの装身具枠がいっぱいのため輸送隊へ送ります", "a second one is told before: " + h.warning())
	await _measure_screen("shop, ring place full")
	await _order("buy")
	_ok(bern.accessory["id"] == "speed_ring" and link.camp.inventory.convoy.size() == 2 and h.word.ends_with("輸送隊へ送りました"), "and goes to the convoy")
	await _ware(tool)
	_ok(h.warning() == "道具のため輸送隊へ送ります", "a tool is told before: " + h.warning())
	await _measure_screen("shop, tool")
	await _order("buy")
	_ok(link.camp.inventory.convoy[-1]["id"] == tool and h.word.ends_with("輸送隊へ送りました"), "and goes to the convoy")
	link.camp.inventory.fall(link.person("lutz"))
	await _hit(h.faces["lutz"], "lutz")
	await _hit(h.kinds["sword"], "swords")
	await _ware("iron_sword")
	_ok(h.warning() == "ルッツは戦線を離れているため輸送隊へ送ります", "an absent one is told before: " + h.warning())
	await _measure_screen("shop, absent")
	var bag: int = link.person("lutz").bag.size()
	await _order("buy")
	_ok(link.person("lutz").bag.size() == bag and link.camp.inventory.convoy[-1]["id"] == "iron_sword", "and gets nothing")
	# selling and mending out of a bag
	await _hit(h.tabs["sell"], "sell")
	await _hit(h.faces["bern"], "bern")
	var gold: int = link.camp.shop.gold
	await _ware("speed_ring")
	await _order("sell")
	_ok(bern.accessory.is_empty() and link.camp.shop.gold == gold + 1500, "the ring is sold off the finger")
	bern.bag.resize(1)
	bern.bag.append({"id": "regalia", "uses": 0})
	link.camp.inventory.convoy.append({"id": "regalia", "uses": 0})
	link.camp.shop.gold = 5000
	for who: String in ["bern", "convoy"]:
		await _hit(h.tabs["mend"], "mend")
		await _hit(h.faces[who], who)
		await _ware("regalia")
		await _measure_screen("shop, mending for " + who)
		if who == "bern":
			await _picture("04_shop_mend")
			await _order("mend")
			_ok(int(bern.bag[1]["uses"]) == int(link.definition("regalia")["uses"]) and link.camp.shop.gold == 0, "a broken regalia is mended in the bag")
			_ok(h.act.disabled and h.hindrance() == "壊れていません", "what is whole is not mended again")
		else:
			_ok(h.act.disabled and h.hindrance() == "軍資金が足りません", "without money nothing is mended")
	await _hit(h.tabs["buy"], "buy")
	await _ware("iron_sword")
	_ok(h.act.disabled and h.hindrance() == "軍資金が足りません", "without money nothing is sold")
	await _measure_screen("shop, no money")
	link.camp.restore(had)
	link.save()
	b.refresh()
	await _hit(h.faces["elias"], "elias")


## Another link, fed from the file alone, holds the very same camp.
func _reads(link: RefCounted) -> bool:
	var other: Link = Link.new()
	other.open(app.base.sheet, link.path)
	return other.camp.serialize() == link.camp.serialize() and other.camp.serialize() != ""


func _home_again() -> void:
	var link: RefCounted = app.link
	_ok(link.spoils == int(link.plan["reward"]) and link.camp.cleared.has("ch01"), "the reward is paid once")
	_ok(link.camp.shop.gold == _gold + link.spoils, "gold %d + %d = %d" % [_gold, link.spoils, link.camp.shop.gold])
	var worn: int = 0
	var up: int = 0
	for id: String in Link.PARTY:
		var f: Unit = scene.game.state.units[id]
		var p: RefCounted = link.person(Link.PARTY[id])
		up += p.level - 1
		if not f.alive():
			_ok(not p.available() and p.bag.is_empty(), "%s has fallen" % id)
			continue
		var same: bool = true
		for k: String in link.catalog.stats:
			same = same and int(f.stats[k]) == int(p.stats()[k])
		_ok(same, "%s comes home with the numbers of the battle" % id)
		var left: Array = f.inventory.filter(func(i: Dictionary) -> bool: return int(i["uses"]) > 0).map(func(i: Dictionary) -> String: return "%s %d" % [i["id"], i["uses"]])
		var home: Array = p.bag.map(func(i: Dictionary) -> String: return "%s %d" % [i["id"], i["uses"]])
		left.sort()
		home.sort()
		_ok(left == home, "%s: weapons come home as worn as they are %s" % [id, home])
		for i: Dictionary in p.bag:
			worn += int(link.definition(i["id"])["uses"]) - int(i["uses"])
	_ok(worn > 0 and up > 0, "the battle has worn %d uses and given %d levels" % [worn, up])
	_ok(_reads(link), "the camp after the victory reads back exactly")


func _auto_end(on: bool, open: bool = false) -> void:
	if not open:
		await _hit(app.settings.gear, "gear")
		await _sit(0.3)
	await _hit(app.settings.keys["auto_end/%s" % str(on).to_lower()], "auto end")
	_ok(Options.auto_end == on, "the turn ends by itself: %s" % on)
	if not open:
		await _hit(app.settings.close_key, "close")
		await _sit(0.2)


func _board_keys() -> void:
	_gold = app.link.camp.shop.gold
	var lance: Unit = scene.game.state.units["ally_lance"]
	_ok(lance.inventory[lance.equipped]["id"] == "javelin" and scene.game.state.units["protag_sword"].inventory[0]["id"] == "killer_sword", "the camp's choice of weapon goes to the battle")
	await _hit(ui.danger, "danger")
	_ok(not scene.selection.danger.is_empty(), "the enemies' reach is shown")
	await _sit(0.6)
	await _picture("05_danger")
	await _hit(ui.danger, "danger")
	_ok(scene.selection.danger.is_empty(), "and hidden again")
	await _hit(ui.order_key, "timeline")
	_ok(scene.selection.unit != null, "the timeline goes to the next one")
	await _sit(0.6)
	await _measure_screen("battle, chosen")
	await _sheets()
	await _hit(ui.cancel, "back")
	_ok(scene.selection.unit == null, "back takes it back")
	await _foe_sheet()
	await _key(KEY_TAB)
	_ok(scene.selection.unit != null, "Tab selects")
	await _key(KEY_ESCAPE)
	_ok(scene.selection.unit == null, "Escape takes it back")
	await _hit(ui.finish, "finish")
	_ok(ui.dialog == "end", "ending the turn is asked for")
	await _measure_screen("battle, end", ui._shield)
	await _dialog("dialog_close")
	_ok(ui.dialog == "" and scene.game.state.phase == "player", "and can be refused")


## The sheet of a fighter: opened and closed in every way, leafed through the whole field, checked against the rules.
func _sheets() -> void:
	var s: Control = ui.dossier
	var who: Unit = scene.selection.unit
	var before: Array = [scene.game.state.snapshot(), scene.game.history.size()]
	await _hit(ui.detail, "status strip")
	_ok(s.visible and s.unit == who and ui.dialog == "unit", "a tap on the strip opens the sheet of %s" % who.id)
	await _press(s.close_key.get_global_rect().get_center())
	_ok(not s.visible and scene.selection.unit == who, "the key closes it and the choice stays")
	await _key(KEY_I)
	_ok(s.visible, "I opens it")
	await _key(KEY_I)
	_ok(not s.visible, "I closes it")
	await _key(KEY_X)
	_ok(s.visible, "X opens it")
	await _key(KEY_X)
	_ok(not s.visible, "X closes it")
	for finger: bool in [true, false]:
		await _key(KEY_I)
		_touch = finger
		await _press(Vector2(s.box().end.x + 40.0, s.box().end.y - 300.0))
		_ok(not s.visible and scene.selection.unit == who, "a %s beside the sheet closes it" % ("tap" if finger else "click"))
	await _hit(ui.detail, "status strip")
	await _press(s.box().get_center())
	_ok(s.visible, "a tap inside leaves it open")
	var all: Array = scene.game.state.living("player") + scene.game.state.living("enemy")
	var met: Dictionary = {}
	for i: int in range(all.size()):
		var u: Unit = s.unit
		met[u.id] = true
		await _measure_screen("sheet of " + u.id, s)
		_check_numbers(u)
		if u.team == "player":
			await _hit(s.tabs["rates"], "growth rates")
			_ok(s.rates and not s.roll.visible, "%s's growth rates are shown" % u.id)
			await _measure_screen("growth rates of " + u.id, s)
			if u.id == "protag_sword":
				await _picture("05_sheet_rates")
			await _hit(s.tabs["now"], "strengths")
		else:
			_ok(not s.tabs["rates"].visible, "a foe has no page of growth")
		if u.id in ["protag_sword", "ally_mage", scene.game.state.boss_id]:
			await _picture("05_sheet_" + u.id)
		if s.roll.limit() > 1.0:
			_touch = true
			await _drag(s.roll.get_global_rect().get_center(), Vector2(0.0, -200.0))
			_ok(s.roll.at > 50.0, "a long list rolls")
			await _measure_screen("sheet of %s, rolled" % u.id, s)
		if u.id == "protag_sword":
			var f: Dictionary = Dossier.figures(scene.game.state, u)
			_ok(f["attack"] == _promise["attack"] and f["hit"] == _promise["hit"] and f["crit"] == _promise["crit"] and f["speed"] == _promise["speed"], "the battle keeps what the shop promised %s %s" % [f, _promise])
		if i % 3 == 2:
			await _key(KEY_RIGHT)
		else:
			await _hit(s.next, "next")
	_ok(met.size() == all.size() and s.unit == who, "leafing meets all %d and comes round" % met.size())
	await _hit(s.prev, "previous")
	_ok(s.unit == all[posmod(all.find(who) - 1, all.size())], "and goes back")
	await _key(KEY_ESCAPE)
	_ok(not s.visible and ui.dialog == "" and scene.selection.unit == who, "Escape closes only the sheet")
	_ok(scene.game.state.snapshot() == before[0] and scene.game.history.size() == before[1], "reading has changed nothing")


## Against scripts/core/combat_math.gd, which knows nothing of the sheet.
func _check_numbers(u: Unit) -> void:
	var state: RefCounted = scene.game.state
	var f: Dictionary = Dossier.figures(state, u)
	var item: Dictionary = u.weapon()
	for v: Unit in state.living("enemy" if u.team == "player" else "player"):
		var g: Dictionary = Dossier.figures(state, v)
		if not Rules.offensive(item):
			break
		var p: Dictionary = Rules.profile(state, u, v, u.pos, v.pos, item, v.weapon())
		var edge: int = int(p["advantage"])
		var hit: int = f["hit"] + edge * int(state.data.rules.triangle_hit) + int(p["height_hit"]) - g["avoid"]
		var good: bool = f["speed"] == p["speed"] and g["avoid"] == p["avoid"] and clampi(hit, 0, 100) == p["hit"] and maxi(0, f["crit"] - v.stat("lck", v.weapon(), g["near"])) == p["crit"]
		if not p["effective"]:
			good = good and f["attack"] + edge * int(state.data.rules.triangle_might) == p["attack"]
		_ok(good, "the numbers of %s against %s are those of the rules" % [u.id, v.id])


## A foe is tapped on the board, the strip speaks of them, the sheet opens.
func _foe_sheet() -> void:
	var foes: Array = scene.game.state.living("enemy")
	foes.sort_custom(func(a: Unit, b: Unit) -> bool: return a.pos.y > b.pos.y)
	for finger: bool in [false, true]:
		var foe: Unit = foes[int(finger)]
		_touch = finger
		await _tap_tile(foe.pos)
		_ok(ui._strip_unit == foe, "the strip speaks of %s" % foe.id)
		_touch = not finger                      # _hit turns it back: the pointer that chose the foe goes on
		await _hit(ui.detail, "status strip")
		_ok(ui.dossier.visible and ui.dossier.unit == foe, "the sheet of %s opens" % foe.id)
		await _picture("05_sheet_foe_%d" % int(finger))
		await _hit(ui.dossier.close_key, "close")
		_ok(ui.dialog == "" and not ui.dossier.visible, "and closes")
		if scene.selection.unit != null:
			await _key(KEY_ESCAPE)
	scene.stage.eye.look(scene.HOME, scene.HOME_PPM, true)
	await _frames(3)


func _fight() -> void:
	var pilot: Pilot = Pilot.new()
	pilot.care = float(args.get("care", "1.3"))
	pilot.bold = float(args.get("bold", "1.0"))
	var orders: int = 0
	var rewound: bool = false
	var ended: Array[int] = []
	var kinds: Dictionary = {}
	var measured: Dictionary = {}
	while scene.game.state.result == "" and scene.game.state.turn < 24 and failed < 10:
		if scene.game.state.phase != "player":
			await _still(240.0)
			for id: String in scene.actors:
				var a: Actor = scene.actors[id]
				if a.alive and a.tile != scene.game.state.units[id].pos:
					_ok(false, "%s stands where the rules say" % id)
			continue
		var o: Dictionary = pilot.order(scene.game)
		if o.is_empty():
			var turn: int = scene.game.state.turn
			if turn == 2 and not ended.has(2):        # by hand once
				ended.append(2)
				await _auto_end(false)
				await _sit(3.0)
				_ok(scene.game.state.phase == "player" and ui.all_done(), "switched off, the turn waits")
				await _pass_turn()
				await _auto_end(true)
			elif turn == 1 and not ended.has(1):
				ended.append(1)
				await _pass_turn()
				await _no_misfire()
			else:
				await _pass_turn()
			continue
		orders += 1
		moments[scene.game.history.size()] = [scene.game.state.snapshot(), app.link.war.serialize()]
		var seen: int = _events.size()
		if not await _obey(o, orders, measured):
			await _picture("99_trouble")
			break
		await _watch(orders)
		await _still()
		for e: Dictionary in _events.slice(seen):
			var k: String = e["kind"]
			if k == "strike" and str(e["unit"]) == "ally_mage":
				stage_marks["Alma casts"] = int(stage_marks.get("Alma casts", 0)) + 1
			if k == "heal" and str(e["unit"]) == "ally_cleric":
				stage_marks["Therese heals"] = int(stage_marks.get("Therese heals", 0)) + 1
		if orders == 10 and not rewound:
			rewound = true
			await _wind_back()
		if orders == 14:
			var copy: Battle = Battle.new(scene.CHAPTER)
			var other: Link = Link.new()
			other.open(app.base.sheet, app.link.path)
			other.teach(copy)
			_ok(Suspend.resume(copy, scene.suspend_path) and other.resume(copy, scene.suspend_path) and other.war.serialize() == app.link.war.serialize() and copy.state.snapshot() == scene.game.state.snapshot(), "a suspended battle resumes exactly")
	for e: Dictionary in _events:
		kinds[e["kind"]] = int(kinds.get(e["kind"], 0)) + 1
		if e["kind"] == "strike":
			if e["critical"]:
				stage_marks["critical"] = int(stage_marks.get("critical", 0)) + 1
			if e.get("break", "") != "":
				stage_marks[e["break"]] = int(stage_marks.get(e["break"], 0)) + 1
	_ok(scene.game.state.result == "victory", "the commander falls (%s, turn %d)" % [scene.game.state.result, scene.game.state.turn])
	for m: String in ["Alma casts", "Therese heals", "critical", "break", "shield_break"]:
		_ok(stage_marks.has(m), "the run has shown: " + m)
	print("[FIGHT] %s in turn %d, %d orders, rewinds left %d, events %s, shown %s" % [scene.game.state.result, scene.game.state.turn, orders, scene.game.rewinds, kinds, stage_marks])


## Pictures of the first few blows for the album.
func _watch(n: int) -> void:
	if args.has("album") and n in [2, 4, 6, 9, 12, 15, 18] and scene.director.busy():
		await _sit(1.2)
		await _picture("10_order_%02d" % n)


func _obey(o: Dictionary, n: int, measured: Dictionary) -> bool:
	var sel: RefCounted = scene.selection
	var game: Battle = scene.game
	var unit: Unit = game.state.units[o["unit"]]
	if not await _tap_tile(unit.pos):
		return false
	if sel.unit != unit:
		tiles_wrong += 1
		return _ok(false, "%s is chosen" % o["unit"])
	if o["target"] == NONE or o["to"] != unit.pos or n % 2 == 0 or int(o["slot"]) != sel.slot or str(o["art"]) != sel.art:
		if not await _tap_tile(o["to"]):
			return false
		if sel.pending.get("to", NONE) != o["to"]:
			tiles_wrong += 1
			return _ok(false, "order %d: %s is proposed, not %s" % [n, o["to"], sel.pending.get("to", NONE)])
	if o["target"] == NONE:
		if n % 3 == 0:
			await _tap_tile(o["to"])
		else:
			await _hit(ui.finish, "wait")
	else:
		if not await _tap_tile(o["target"]):
			return false
		if sel.pending.get("target", NONE) != o["target"]:
			tiles_wrong += 1
			return _ok(false, "order %d: a forecast for %s" % [n, o["target"]])
		_ok(ui.forecast.visible and not ui.forecast.model.is_empty(), "the forecast is shown")
		for i: int in range(8):                   # the arrows leaf through weapons and arts
			if sel.slot == int(o["slot"]) and sel.art == str(o["art"]):
				break
			await _hit([ui.forecast.newer, ui.forecast.older][n % 2], "next weapon")
		var plan: Dictionary = sel.pending.duplicate(true)
		if not _ok(plan["slot"] == o["slot"] and plan["art"] == o["art"] and plan["target"] == o["target"] and plan["to"] == o["to"], "order %d: the forecast is for %s, not %s" % [n, o, plan]):
			return false
		if not measured.has(plan["kind"]):
			measured[plan["kind"]] = true
			await _sit(0.6)
			await _measure_screen("forecast, " + str(plan["kind"]))
			await _picture("06_forecast_" + str(plan["kind"]))
			await _key(KEY_I)
			_ok(ui.dossier.visible and ui.dossier.unit.id == str(plan["other"]), "with a forecast open, I shows the other one")
			await _key(KEY_ESCAPE)
			_ok(not ui.dossier.visible and sel.pending.get("target", NONE) == o["target"], "and the forecast is still there")
		var seen: int = _events.size()
		await _hit(ui.forecast.go, "attack")
		if plan["kind"] == "attack":
			for e: Dictionary in _events.slice(seen):
				if e["kind"] == "strike" and e["unit"] == o["unit"]:
					if e["hit"] and not e["critical"]:
						_ok(int(e["amount"]) == int(plan["attack"]["strikes"][0]), "order %d: forecast %d, dealt %d" % [n, plan["attack"]["strikes"][0], e["amount"]])
					break
	return _ok(unit.acted and (unit.pos == o["to"] or not unit.alive()) or game.state.result != "" or game.state.phase == "enemy", "order %d is carried out" % n)


## Rolls the scroll with a finger until the entry can be tapped, and taps it.
func _moment(n: int) -> bool:
	var past: Control = ui.past
	for i: int in range(30):
		var r: Rect2 = past.box(n)
		if past.settled() and r.position.y > -1.0 and r.end.y < past.size.y + 1.0:
			_touch = not _touch
			await _press(past.global_position + r.get_center())
			break
		if past.settled():
			var by: float = clampf(past.size.y * 0.5 - r.get_center().y, -400.0, 400.0)
			if absf(by) < 60.0:
				by = 60.0 * signf(by)
			await _drag(past.global_position + Vector2(past.size.x * 0.5, past.size.y * 0.5 - by * 0.5), Vector2(0.0, by))
		await _frames(2)
	return _ok(past.pick == n and ui.choice == n, "entry %d of the scroll is chosen (%d)" % [n, past.pick])


## Back to the moment in which everybody had acted: the turn must not run off again.
func _no_misfire() -> void:
	if scene.game.state.result != "":
		return
	var left: int = scene.game.rewinds
	await _hit(ui.rewind, "rewind")
	await _sit(0.3)
	var n: int = scene.game.history.size() - 1
	while n > 0 and not (scene.game.history[n]["unit"] == "" and scene.game.history[n]["phase"] == "player"):
		n -= 1
	await _moment(n)
	_ok(ui.told(scene.game.history[n]) == "敵軍ターン開始前", "the end of the turn is in the scroll")
	await _dialog("accept")
	await _sit(4.0)
	_ok(scene.game.rewinds == left - 1 and scene.game.state.phase == "player" and ui.all_done(), "after a turn back nothing ends by itself")
	await _hit(ui.finish, "finish")
	await _dialog("accept")
	await _still(240.0)


func _wind_back() -> void:
	var left: int = scene.game.rewinds
	await _hit(ui.rewind, "rewind")
	await _sit(0.3)
	await _measure_screen("battle, rewind", ui._shield)
	var to: int = scene.game.history.size() - 1
	for back: int in range(3):                    # three orders of ours back, not just the last
		to -= 1
		while to > 0 and not moments.has(to):
			to -= 1
	await _moment(to)
	await _measure_screen("battle, rewind chosen", ui._shield)
	await _picture("07_rewind")
	_ok(scene.game.rewinds == left, "choosing a moment changes nothing yet")
	await _dialog("accept")
	await _still()
	_ok(scene.game.rewinds == left - 1 and scene.game.history.size() == to, "a rewind is spent and leads to entry %d" % to)
	_ok(scene.game.state.snapshot() == moments[to][0], "the battle stands exactly as before the order")
	_ok(app.link.war.serialize() == moments[to][1], "so do experience, levels and the dice of growth")
	for id: String in Link.PARTY:
		_ok(int(scene.game.state.units[id].stats.hp) == int(app.link.war.units[Link.PARTY[id]].stats()["hp"]), "%s has the numbers of that moment" % id)
	for id: String in scene.actors:
		var a: Actor = scene.actors[id]
		_ok(a.tile == scene.game.state.units[id].pos and a.alive == scene.game.state.units[id].alive(), "%s stands where the rules say" % id)


func _pass_turn() -> void:
	if Options.auto_end and ui.all_done():
		var turn: int = scene.game.state.turn
		_ok(await _until(func() -> bool: return scene.game.state.phase == "enemy" or scene.game.state.turn > turn, 5.0), "turn %d ends by itself" % turn)
		await _still(240.0)
		return
	if scene.selection.unit != null:
		await _hit(ui.cancel, "back")
	await _hit(ui.finish, "finish")
	await _dialog("accept")
	await _still(240.0)


# --- The other ways a battle can go --------------------------------------------------------------------------

func _to_battle() -> void:
	await _hit(app.chart.skip_key, "skip")
	await _hit(app.chart.march, "onward")
	await _arrive("talk")
	await _hit(app.talk.skip_key, "skip")
	await _hit(app.talk.leave, "to the camp")
	await _arrive("base")
	if args["run"] == "leave":
		await _hit(app.base.menu["shop"], "shop")
		await _ware("iron_sword")
		await _order("buy")
	await _hit(app.base.menu["battle"], "march")
	await _arrive("battle")
	await _press(ui.size * 0.5)
	await _still()


func _defeat() -> void:
	await _to_battle()
	var camp: String = app.link.camp.serialize()
	var hero: Unit = scene.game.state.units["protag_sword"]
	hero.hp = 1                                  # a wound for the test; everything after it is played
	hero.pos = Vector2i(8, 9)
	for i: int in range(6):
		if scene.game.state.result != "":
			break
		await _pass_turn()
	_ok(scene.game.state.result == "defeat", "without the hero the battle is lost (%s)" % scene.game.state.result)
	await _until(func() -> bool: return ui.dialog == "result" and ui._result_t > 2.0, 12.0)
	_ok(Sound.tune() == "bgm_gameover", "the defeat has its tune")
	await _measure_screen("defeat", ui._shield)
	await _picture("21_defeat")
	await _dialog("undo")
	await _sit(0.3)
	await _measure_screen("defeat, rewind", ui._shield)
	_ok(app.link.camp.serialize() == camp, "a defeat leaves the camp as it was")
	var to: int = scene.game.history.size() - 1
	while to > 0 and scene.game.history[to]["phase"] != "player":
		to -= 1
	await _moment(to)
	await _picture("21_defeat_rewind")
	await _dialog("accept")
	await _sit(0.5)
	_ok(scene.game.history.size() == to, "back to the chosen moment, not only to the last one")
	_ok(scene.game.state.result == "" and hero_lives(), "turning back undoes the defeat")
	_ok(scene.game.rewinds == 2, "it costs one of three")
	if scene.hud.paused:
		await _measure_screen("battle, paused")
		await _hit(ui.resume_key, "resume")
	await _until(func() -> bool: return ui.dialog == "result" and ui._result_t > 1.5 or scene.game.state.phase == "player" and not ui.busy(), 200.0)
	if ui.dialog == "result":
		await _dialog("retry")
		await _sit(0.5)
		_ok(scene.game.state.result == "" and scene.game.state.turn == 1 and scene.game.rewinds == 3, "again from the first turn")


func hero_lives() -> bool:
	return scene.game.state.units["protag_sword"].alive()


func _leave() -> void:
	await _to_battle()
	var pilot: Pilot = Pilot.new()
	for i: int in range(3):
		await _obey(pilot.order(scene.game), i + 1, {"attack": true, "heal": true})
		await _still()
	print("[LEAVE] state %d  war %d  camp %d" % [hash(var_to_str(scene.game.state.snapshot())), hash(app.link.war.serialize()), hash(app.link.camp.serialize())])


func _return() -> void:
	print("[RETURN] state %d  war %d  camp %d" % [hash(var_to_str(scene.game.state.snapshot())), hash(app.link.war.serialize()), hash(app.link.camp.serialize())])
	_ok(app.link.camp.shop.gold == 5000 - 480 and app.link.person("elias").bag.size() == 2, "the camp's purchase has survived closing the game")
	_ok(app.chart.can_resume, "the battle that was left is offered")
	await _hit(app.chart.skip_key, "skip")
	await _sit(1.5)
	await _measure_screen("old map, battle waiting")
	await _picture("08_resume")
	await _hit(app.chart.resume_key, "resume")
	await _arrive("battle")
	await _still()
	_ok(scene.game.history.size() == 3 and scene.game.state.turn == 1, "the battle goes on where it was left")
	await _pass_turn()
	_ok(scene.game.state.turn == 2, "and can be played")


func _renew() -> void:
	await _to_battle()
	var link: RefCounted = app.link
	var before: String = link.camp.serialize()
	var game: Battle = scene.game
	var hero: Unit = game.state.units["protag_sword"]
	var boss: Unit = game.state.units[game.state.boss_id]
	boss.hp = 1                                  # staged for the test: the last blow at once
	boss.shields = 0
	for step: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		if game.state.unit_at(boss.pos + step) == null:
			hero.pos = boss.pos + step
			break
	_ok(game.act("protag_sword", hero.pos, boss.pos), "the last blow is struck")
	await _still()
	if not _ok(game.state.result == "victory", "the commander falls (%s)" % game.state.result):
		return
	_ok(link.camp.shop.gold == 8000 and link.camp.cleared.has("ch01"), "the victory is in the camp")
	await _until(func() -> bool: return ui.dialog == "result" and ui._result_t > 2.0, 12.0)
	await _dialog("retry")
	await _sit(1.0)
	_ok(link.camp.serialize() == before and _reads(link), "fought once more, the victory has not happened")
	app.show_screen("base")
	await _arrive("base")
	await _hit(app.base.menu["shop"], "shop")
	await _ware("iron_sword")
	await _hit(app.base.shop.faces["convoy"], "convoy")
	await _order("buy")
	_ok(link.camp.shop.gold == 4520 and link.camp.inventory.convoy.size() == 1, "a purchase")
	await _hit(app.settings.gear, "gear")
	await _sit(0.3)
	await _measure_screen("settings in the camp", app.settings.sheet)
	await _hit(app.settings.again_key, "clear the record")
	_ok(link.camp.shop.gold == 4520, "it is asked for first")
	await _measure_screen("settings, asked", app.settings.sheet)
	await _hit(app.settings.again_key, "clear it")
	await _sit(0.5)
	_ok(link.camp.shop.gold == 5000 and link.camp.inventory.convoy.is_empty() and link.camp.cleared.is_empty() and _reads(link), "the record starts over")
	_ok(not ui.resumable(), "no battle waits any more")
	if not await _arrive("chart"):
		return
	_ok(not app.chart.from_camp, "a new record begins with the old map")
	await _hit(app.chart.skip_key, "skip")
	await _sit(1.0)
	await _measure_screen("old map, new record")
	await _hit(app.chart.modes["fixed"], "fixed growth")
	await _hit(app.chart.march, "onward")
	await _arrive("talk")
	await _hit(app.talk.skip_key, "skip")
	await _hit(app.talk.leave, "to the camp")
	await _arrive("base")
	await _hit(app.base.grow, "growth rates")
	await _measure_screen("camp, fixed growth")
	await _hit(app.base.menu["battle"], "march")
	await _arrive("battle")
	_ok(link.war.growth.mode == "fixed" and link.camp.growth.mode == "fixed", "the battle grows as it was chosen")
