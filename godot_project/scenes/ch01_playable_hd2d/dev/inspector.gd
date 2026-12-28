extends "res://scenes/ch01_playable_hd2d/field/dev/inspector.gd"
## The acceptance run of the whole chapter through real mouse and touch events (window events, never direct calls):
##   --run=all       old map -> settings -> talk -> camp -> battle with forecast, danger, rewind -> victory -> camp
##   --run=defeat    the hero falls: defeat screen, back in time, then again and back to the camp
##   --run=renew     a victory fought once more is taken back; the record starts over from the settings
##   --run=tools     bought tools are used in the battle, taken back in time and suspended; the skills of the six at work
##   --run=trade     belongings change hands in the battle, with companions and with the convoy, and what follows
##   --run=leave_locked / --run=return_locked  with the same --slot=<name>: closed between a deal and the attack after it
##   --run=leave / --run=return  with the same --slot=<name>: the battle survives closing the game
## Every screen is also measured: words fit, nothing overlaps, keys are large enough. --album=<dir> keeps pictures.
## Run with --fixed-fps 12: the staging is played in full, only faster than on the clock.

const Ink := preload("res://scenes/ch01_playable_hd2d/kit/ink.gd")
const Tap := preload("res://scenes/ch01_playable_hd2d/kit/tap.gd")
const Sound := preload("res://scenes/ch01_playable_hd2d/kit/sound.gd")
const Options := preload("res://scenes/ch01_playable_hd2d/kit/options.gd")
const Link := preload("res://scenes/ch01_playable_hd2d/kit/link.gd")
const Roll := preload("res://scenes/ch01_playable_hd2d/kit/roll.gd")
const Settings := preload("res://scenes/ch01_playable_hd2d/screens/settings.gd")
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
		"tools": await _with_tools()
		"trade": await _with_trade()
		"leave_locked": await _leave_locked()
		"return_locked": await _return_locked()
		"leave": await _leave()
		"return": await _return()
		"renew": await _renew()
	print("[RULER] %d states, %d words (smallest %d px), smallest key %s" % [states, sayings, least, smallest])
	print("[TUNES] ", " > ".join(tunes))
	if not args["run"] in ["leave", "leave_locked"]:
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
		_ok(not "準備中" in w["text"] and not "この人だけの力" in w["text"], "%s: '%s' is no placeholder" % [state, w["text"]])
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
	_crosses(state, top, seen_ones, taps, texts)


## Every sheet has one cross, in its upper right corner, and nothing else reaches into it.
func _crosses(state: String, top: Node, all: Array, taps: Array, texts: Array) -> void:
	var found: Array = taps.filter(func(t: Tap) -> bool: return t.look == Tap.Look.CLOSE)
	if top != null and (top in [app.settings.sheet, app.talk._log, ui.dossier, ui.exchange] or top == ui._shield and ui.dialog != "result"):
		_ok(found.size() == 1, "%s: one cross (%d)" % [state, found.size()])
		_ok(not texts.any(func(w: Dictionary) -> bool: return "閉じる" in w["text"]), "%s: no second key to close" % state)
	for t: Tap in found:
		var r: Rect2 = t.get_global_rect()
		var box: Rect2 = ui.dialog_box()
		if t == app.settings.close_key:
			box = app.settings.box()
		elif t == app.talk.close_key:
			box = app.talk.log_box()
		elif t == ui.dossier.close_key:
			box = ui.dossier.box()
		elif t == ui.exchange.close_key:
			box = ui.exchange.box()
		_ok(box.encloses(r) and box.end.x - r.end.x < 12.0 and r.position.y - box.position.y < 12.0, "%s: the cross is in the corner %s of %s" % [state, r, box])
		for w: Dictionary in texts:
			_ok(not r.intersects(w["rect"]), "%s: '%s' keeps clear of the cross" % [state, w["text"]])
		for c: Variant in all:
			if is_instance_valid(c) and (c == ui.past or c is Roll or c is Settings.Dial):
				_ok(not r.intersects((c as Control).get_global_rect()), "%s: %s keeps clear of the cross" % [state, c.name])
		if app.settings.gear.is_visible_in_tree():
			_ok(not r.intersects(app.settings.gear.get_global_rect()), "%s: the settings key keeps clear of the cross" % state)


## A dialog of the battle put away by mouse, finger and Escape; a tap beside it leaves it open. Nothing may change.
func _put_away(opener: Control, what: String) -> void:
	var sel: RefCounted = scene.selection
	var was: Array = [scene.game.state.snapshot(), scene.game.history.size(), scene.game.rewinds, sel.unit, sel.destination, sel.pending.duplicate(true)]
	for way: String in ["cross", "cross again", "escape"]:
		await _hit(opener, what)
		_ok(ui.dialog == what, "%s opens" % what)
		await _press(Vector2(ui.dialog_box().position.x * 0.5, ui.size.y * 0.5))
		_ok(ui.dialog == what, "a tap beside %s leaves it open, as before" % what)
		if way == "escape":
			await _key(KEY_ESCAPE)
		else:
			_touch = way == "cross"                  # _hit turns it round: once the mouse, once the finger
			await _dialog("dialog_close")
		_ok(ui.dialog == "" and not ui._shield.visible, "%s is put away by %s" % [what, way])
		_ok(was == [scene.game.state.snapshot(), scene.game.history.size(), scene.game.rewinds, sel.unit, sel.destination, sel.pending], "and nothing has changed")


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
	await _hit(s.gear, "gear")
	await _hit(s.close_key, "close with the other pointer")
	_ok(not s.opened and not get_tree().paused, "with mouse and finger")
	await _key(KEY_O)
	_ok(s.opened, "O opens them")
	await _key(KEY_ESCAPE)
	_ok(not s.opened and not get_tree().paused, "Escape closes them")
	await _key(KEY_O)
	await _key(KEY_O)
	_ok(not s.opened and not get_tree().paused, "O closes them, too")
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
	await _picture("03_talk_log")
	await _hit(t.close_key, "close log")
	_ok(not t.logging, "the log closes")
	await _key(KEY_L)
	await _key(KEY_ESCAPE)
	_ok(not t.logging and not t.over, "Escape closes only the log")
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
	await _hit(app.settings.gear, "gear")
	await _measure_screen("settings, camp", app.settings.sheet)
	await _picture("04_settings_camp")
	await _hit(app.settings.close_key, "close")
	_ok(not app.settings.opened, "the settings close in the camp")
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
	await _powers()
	await _hit(b.rows[2], "free skill")
	_ok(b.says != "", "a free place without a learned skill says why")
	await _measure_screen("camp, free skill")
	await _trade()
	await _hit(b.menu["roster"], "roster")


## Did the screen that was measured last say this?
func _said(text: String) -> bool:
	return Ink.words.any(func(w: Dictionary) -> bool: return w["text"] == text)


const POWERS: Dictionary = {          ## what data/skills.json gives the first six, in words
	"elias": ["自分から攻撃時 威力+2", "味方隣接時 命中+5・回避+5"], "celia": ["槍を装備時 技+2", "攻撃された時 命中+10"],
	"bern": ["被弾時 ダメージ-2", "常に 守備+1・ブレイク無効"], "lutz": ["HP満タン時 命中+10・必殺+5", "移動していない時 命中+15"],
	"alma": ["自軍の番 魔力+2", "自分から攻撃時 命中+5"], "therese": ["HP半分未満の時 戦闘後HP+3", "杖を装備時 魔力+3"]}


func _powers() -> void:
	var b: Control = app.base
	for id: String in POWERS:
		await _hit(b.cells[id], id)
		await _measure_screen("camp, skills of " + id)
		_ok(_said(POWERS[id][0]) and _said(POWERS[id][1]), "%s's own and class skill are explained" % id)
		if id == "elias":
			await _picture("04_skill")


## Tools for the battle: bought into the bag, to the convoy and back. A bag that is full is part of _special().
func _tools() -> void:
	var b: Control = app.base
	var h: Control = b.shop
	var link: RefCounted = app.link
	await _hit(b.menu["shop"], "shop")
	await _hit(h.kinds["other"], "others")
	for o: Array in [["elias", "vulnerary", 300], ["elias", "pure_water", 900], ["celia", "vulnerary", 300], ["celia", "antitoxin", 450]]:
		await _hit(h.faces[o[0]], o[0])
		await _ware(o[1])
		_ok(h.warning() == "", "%s goes to %s directly" % [o[1], o[0]])
		await _measure_screen("shop, " + o[1])
		if o[1] == "vulnerary" and o[0] == "elias":
			await _picture("04_shop_tool")
		var gold: int = link.camp.shop.gold
		var n: int = link.person(o[0]).bag.size()
		await _order("buy")
		var last: Dictionary = link.person(o[0]).bag[-1]
		_ok(link.person(o[0]).bag.size() == n + 1 and last["id"] == o[1] and int(last["uses"]) == 3 and link.camp.shop.gold == gold - int(o[2]), "%s lies in the bag of %s: %s" % [o[1], o[0], h.word])
	await _hit(b.menu["convoy"], "convoy")
	await _line("bag", "antitoxin")
	await _measure_screen("convoy, a tool")
	await _do("give")
	_ok(link.camp.inventory.convoy[-1]["id"] == "antitoxin", "a tool goes to the convoy")
	await _line("convoy", "antitoxin")
	await _do("take")
	_ok(link.person("celia").bag[-1]["id"] == "antitoxin", "and comes back")
	await _hit(b.menu["gear"], "gear")
	await _measure_screen("camp, gear with tools")
	await _hit(b.menu["roster"], "roster")
	await _measure_screen("camp, roster with tools")


## All nine boosters, laid into the convoy for the test only. Afterwards the camp is what it was.
func _boosters() -> void:
	var b: Control = app.base
	var d: Control = b.depot
	var link: RefCounted = app.link
	var had: String = link.camp.serialize()
	var all: Dictionary = link.catalog.rules["boosters"]
	_ok(all.size() == 9, "nine boosters are known")
	for id: String in all:
		link.camp.inventory.convoy.append({"id": id, "uses": 1})
	link.camp.inventory.convoy.append({"id": "advanced_seal", "uses": 1})
	b.refresh()
	await _hit(b.cells["elias"], "elias")
	await _hit(b.menu["convoy"], "convoy")
	var p: RefCounted = link.person("elias")
	for id: String in all:
		var stat: String = all[id]["stat"]
		var was: int = p.value(stat)
		var room: int = p.cap(stat) - was
		var goal: int = was + mini(room, int(all[id]["amount"]))
		await _line("convoy", id)
		_ok(d.act.label == "使う" and p.value(stat) == was, "%s can be used, nothing has happened yet" % id)
		await _measure_screen("booster " + id)
		_ok(_said("%s %d → %d" % [link.STAT_WORDS[stat], was, goal]) and _said("上限まであと %d" % room), "%s: %d → %d is shown before" % [id, was, goal])
		if id == "seraph_robe":
			await _picture("04_booster")
		var heard: int = Sound.heard.count("se_stat_up")
		await _do("use")
		_ok(p.value(stat) == goal and goal > was and d.seek("convoy", id) < 0, "%s: %s is %d now" % [id, stat, p.value(stat)])
		_ok(Sound.heard.count("se_stat_up") == heard + 1 and _reads(link), "it is heard and written down at once")
	link.camp.inventory.convoy.append_array([{"id": "seraph_robe", "uses": 1}, {"id": "seraph_robe", "uses": 1}])
	p.gains["hp"] = p.cap("hp") - p.base("hp") - 3
	b.refresh()
	await _line("convoy", "seraph_robe")
	await _measure_screen("booster, nearly at the limit")
	_ok(_said("HP %d → %d" % [p.cap("hp") - 3, p.cap("hp")]), "only what is left to the limit is promised")
	await _do("use")
	_ok(p.value("hp") == p.cap("hp"), "and given")
	await _line("convoy", "seraph_robe")
	_ok(d.act.disabled and _reads(link), "at the limit it cannot be used")
	await _measure_screen("booster, at the limit")
	_ok(_said("HP %d　HPはもう上限です" % p.cap("hp")), "and says why")
	await _picture("04_booster_limit")
	await _line("convoy", "advanced_seal")
	_ok(d.act.disabled, "a seal stays in the convoy")
	await _measure_screen("convoy, a seal")
	link.camp.restore(had)
	link.save()
	b.refresh()
	_ok(link.camp.serialize() == had and _reads(link), "the boosters of the test are gone again")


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
	await _tools()
	await _boosters()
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
	await _ware("vulnerary")
	_ok(h.warning() == "ベルンの所持品がいっぱいのため輸送隊へ送ります", "so it is for a tool: " + h.warning())
	await _measure_screen("shop, tool and a full bag")
	await _order("buy")
	_ok(bern.bag.size() == 5 and link.camp.inventory.convoy.pop_back()["id"] == "vulnerary", "which goes to the convoy")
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
	_ok(h.warning() == "戦闘で使わない品のため輸送隊へ送ります", "a tool is told before: " + h.warning())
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
	await _picture("05_end")
	await _dialog("stay")
	_ok(ui.dialog == "" and scene.game.state.phase == "player", "and can be refused")
	await _put_away(ui.finish, "end")
	await _hit(app.settings.gear, "gear")
	await _measure_screen("settings, battle", app.settings.sheet)
	await _picture("05_settings_battle")
	await _hit(app.settings.close_key, "close")
	_ok(not app.settings.opened and scene.game.state.phase == "player", "the settings leave the battle alone")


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
			var beside: int = u.stat("hit", u.weapon(), f["near"]) - u.stat("hit", u.weapon(), false)      # the shop knows of no neighbours
			_ok(f["attack"] == _promise["attack"] and f["hit"] - beside == _promise["hit"] and f["crit"] == _promise["crit"] and f["speed"] == _promise["speed"], "the battle keeps what the shop promised %s %s" % [f, _promise])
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
		# what only counts in this phase, for the one who begins or the one who is struck, is not on the sheet
		var more: Dictionary = _besides(u, item, f["near"], state.phase, "initiate")
		var less: Dictionary = _besides(v, v.weapon(), g["near"], state.phase, "defend")
		var skl: int = int(more.get("skl", 0))
		var hit: int = f["hit"] + skl * 2 + int(more.get("hit", 0)) + edge * int(state.data.rules.triangle_hit) + int(p["height_hit"]) - g["avoid"] - int(less.get("avoid", 0))
		var good: bool = f["speed"] == p["speed"] and g["avoid"] + int(less.get("avoid", 0)) == p["avoid"] and clampi(hit, 0, 100) == p["hit"] and maxi(0, f["crit"] + int(more.get("crit", 0)) - v.stat("lck", v.weapon(), g["near"])) == p["crit"]
		if not p["effective"]:
			good = good and f["attack"] + int(more.get("might", 0)) + int(more.get("mag" if item["kind"] == "magic" else "str", 0)) + edge * int(state.data.rules.triangle_might) == p["attack"]
		_ok(good, "the numbers of %s against %s are those of the rules" % [u.id, v.id])


static func _besides(u: Unit, item: Dictionary, near: bool, phase: String, role: String) -> Dictionary:
	var out: Dictionary = u.effects(item, near, phase, role, true)
	var plain: Dictionary = u.effects(item, near, "")
	for k: String in out.keys():
		out[k] = int(out[k]) - int(plain.get(k, 0))
	return out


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
	await _put_away(ui.rewind, "rewind")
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
		await _hit(app.base.shop.kinds["other"], "others")
		await _ware("vulnerary")
		await _order("buy")
		await _hit(app.base.shop.faces["celia"], "celia")
		await _ware("pure_water")
		await _order("buy")
	if args["run"] == "tools":
		await _hit(app.base.menu["shop"], "shop")
		await _hit(app.base.shop.kinds["other"], "others")
		for id: String in ["vulnerary", "concoction", "antitoxin", "pure_water"]:
			await _ware(id)
			await _order("buy")
	if args["run"] in ["trade", "leave_locked"]:
		await _hit(app.base.menu["shop"], "shop")
		await _hit(app.base.shop.kinds["other"], "others")
		await _ware("vulnerary")
		await _order("buy")
		for id: String in ["steel_lance", "speed_ring", "vulnerary", "iron_sword", "fire_tome", "iron_axe", "iron_bow", "heal_staff", "concoction", "steel_sword"]:      # laid there for the test
			app.link.camp.inventory.convoy.append({"id": id, "uses": int(app.link.definition(id).get("uses", 0))})
	await _hit(app.base.menu["battle"], "march")
	await _arrive("battle")
	await _press(ui.size * 0.5)
	await _still()


## Chooses somebody, a tile to go to, the key "道具", a tool, and uses it: all by hand.
func _use_tool(id: String, to: Vector2i, item: String, picture: String = "") -> void:
	var u: Unit = scene.game.state.units[id]
	await _tap_tile(u.pos)
	if to != u.pos:
		await _tap_tile(to)
		_ok(scene.selection.destination == to, "%s is the place to go" % to)
	await _hit(ui.tools, "tools")
	_ok(ui.dialog == "item", "the bag opens")
	var n: int = range(u.inventory.size()).filter(func(i: int) -> bool: return u.inventory[i].id == item)[0]
	await _dialog("row_%d" % n)
	await _measure_screen("battle, tools", ui._shield)
	if picture != "":
		await _picture(picture)
	await _dialog("accept")
	if picture != "":
		await _sit(1.8 if item == "vulnerary" else 1.0)      # the test walks before this one
		await _picture(picture + "_used")
	await _still()
	_ok(u.acted and u.pos == to, "%s has used %s" % [id, item])


## A record of the first version, with its own list of gear, goes on under the official one.
func _old_record() -> void:
	var file: String = app.link.path + ".old_test"
	var was: Link = Link.new()
	was.open(app.base.sheet, file)
	var list: RefCounted = was.catalog.get_script().new()
	_ok(list.load_files(was.plan["classes"], Link.OLD_GEAR) and list.signature != was.catalog.signature, "the first version had another list")
	was.catalog = list
	was.renew(4711)
	for id: String in ["iron_axe", "iron_sword", "vulnerary"]:
		was.camp.inventory.convoy.append({"id": id, "uses": int(list.gear[id]["uses"])})
	was.camp.shop.gold = 1234
	_ok(was.save(), "an old record is written")
	var old: String = FileAccess.get_file_as_string(file)
	var now: Link = Link.new()
	now.open(app.base.sheet, file)
	_ok(now.camp.shop.gold == 1234 and now.camp.inventory.convoy.size() == 3 and now.camp.units.size() == was.camp.units.size() and now.camp.units.has_all(was.camp.units.keys()), "money, convoy and people have come over")
	_ok(now.camp.inventory.convoy.all(func(i: Dictionary) -> bool: return int(i["uses"]) > 0 and int(i["uses"]) <= int(now.catalog.gear[i["id"]]["uses"])), "nothing lasts longer than the official list allows")
	_ok(FileAccess.get_file_as_string(file + ".before_official") == old, "the original is kept")
	var again: Link = Link.new()
	again.open(app.base.sheet, file)
	_ok(again.camp.serialize() == now.camp.serialize(), "and it is read directly from now on")
	for f: String in DirAccess.get_files_at("user://"):
		if f.begins_with(file.get_file()):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))


func _with_tools() -> void:
	_old_record()
	await _to_battle()
	var game: Battle = scene.game
	var hero: Unit = game.state.units["protag_sword"]
	_ok(hero.inventory.map(func(i: Dictionary) -> String: return i.id) == ["iron_sword", "vulnerary", "concoction", "antitoxin", "pure_water"], "the bought tools are in the bag")
	await _skills_at_work()
	await _tap_tile(game.state.units["ally_lance"].pos)
	_ok(not ui.tools.visible, "without a tool there is no key")
	await _key(KEY_ESCAPE)
	hero.hp = 11                                 # a wound and poison for the test; everything after it is played
	hero.statuses = {"poison": 3, "silence": 1}
	scene.actors["protag_sword"].sync(hero.snapshot(), scene.ground, "sword")
	var state: Dictionary = game.state.snapshot()
	var war: String = app.link.war.serialize()
	var step: Vector2i = hero.pos
	for t: Vector2i in game.state.destinations(hero):
		if t != hero.pos and Battle.Grid.distance(t, hero.pos) == 2:
			step = t
	# a potion after a walk, with the sheet looked at before
	await _tap_tile(hero.pos)
	_ok(ui.tools.visible, "a wound offers the key")
	await _measure_screen("battle, tools offered")
	await _picture("11_tools_key")
	await _put_away(ui.tools, "item")
	await _key(KEY_I)
	await _measure_screen("sheet with tools and poison", ui.dossier)
	_ok(_said("毒 残3・沈黙 残1") and _said("HPを10回復") and _said("残り 3/3") and _said("自分から攻撃時 威力+2"), "the sheet tells of tools, poison and skills")
	await _picture("11_sheet_tools")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	var places: Array = [step, hero.pos, hero.pos]
	var items: Array = ["vulnerary", "antitoxin", "pure_water"]
	for i: int in range(3):
		var at: int = game.history.size()
		await _use_tool("protag_sword", places[i], items[i], "11_" + items[i])
		var left: Array = hero.inventory.filter(func(x: Dictionary) -> bool: return x.id == items[i])
		_ok(int(left[0].uses) == 2, "%s has two uses left" % items[i])
		match items[i]:
			"vulnerary": _ok(hero.hp == 21 and roundi(scene.actors["protag_sword"].shown_hp) == 21 and Sound.heard.has("se_staff_heal"), "ten points come back, bar and sound too (%d)" % hero.hp)
			"antitoxin": _ok(not hero.statuses.has("poison") and hero.statuses.has("silence") and Sound.heard.has("se_staff_cure"), "the poison is gone")
			"pure_water": _ok(int(hero.buffs["res"]) == 7 and Sound.heard.has("se_staff_shield"), "seven points of resistance")
		_ok(ui.told(game.history[at]) == "エリアス：%sを使用" % game.data.items[items[i]].name, "the scroll says: " + ui.told(game.history[at]))
		var copy: Battle = Battle.new(scene.CHAPTER)
		var other: Link = Link.new()
		other.open(app.base.sheet, app.link.path)
		other.teach(copy)
		_ok(Suspend.resume(copy, scene.suspend_path) and other.resume(copy, scene.suspend_path) and copy.state.snapshot() == game.state.snapshot() and ui.told(copy.history[at]) == ui.told(game.history[at]), "a suspended battle keeps uses, life, blessing and the words")
		if items[i] == "pure_water":
			await _tap_tile(hero.pos)
			await _key(KEY_I)
			await _measure_screen("sheet with holy water", ui.dossier)
			_ok((_said("毒 残3・沈黙 残1・魔防+7") or _said("毒 残3・沈黙 残1・")), "the sheet tells of the blessing")
			await _picture("11_sheet_blessed")
			await _key(KEY_ESCAPE)
			await _key(KEY_ESCAPE)
		await _hit(ui.rewind, "rewind")
		await _sit(0.3)
		await _moment(at)
		await _measure_screen("rewind of a tool", ui._shield)
		await _picture("11_rewind_" + items[i])
		await _dialog("accept")
		await _still()
		_ok(game.state.snapshot() == state and app.link.war.serialize() == war and game.history.size() == at, "back in time: uses, life, poison and blessing as before")
	_ok(not Sound.heard.has("se_weapon_broken"), "no weapon has broken")
	# the last sip empties the bottle
	hero.inventory[1].uses = 1
	await _use_tool("protag_sword", hero.pos, "vulnerary")
	_ok(hero.inventory.size() == 4 and hero.weapon().id == "iron_sword" and not Sound.heard.has("se_weapon_broken"), "an empty bottle leaves the bag, the sword stays in hand")


## The numbers of the rules with and without the skills that kit/link.gd has handed over.
func _skills_at_work() -> void:
	var s: RefCounted = scene.game.state
	for id: String in Link.PARTY:
		var p: RefCounted = app.link.war.units[Link.PARTY[id]]
		_ok(s.units[id].skills == [p.personal_skill, p.job()["class_skill"]], "%s fights with %s" % [id, s.units[id].skills])
	var foe: Unit = s.units["e_a1_axe"]
	var way: Callable = func(a: Unit, b: Unit) -> Array:
		var who: Unit = a if a.team == "player" else b
		var had: Array = who.skills
		var out: Array = [Rules.profile(s, a, b, a.pos, b.pos, a.weapon(), b.weapon())]
		who.skills = []
		out.append(Rules.profile(s, a, b, a.pos, b.pos, a.weapon(), b.weapon()))
		who.skills = had
		return out
	var by: Callable = func(two: Array, k: String) -> int: return int(two[0][k]) - int(two[1][k])
	var elias: Array = way.call(s.units["protag_sword"], foe)
	_ok(by.call(elias, "attack") == 2, "Elias begins: attack +2")
	var bern: Array = way.call(foe, s.units["ally_armor_axe"])
	_ok(by.call(bern, "base_damage") == -3, "Bern is struck: 2 less and one point of defence")
	var alma: Array = way.call(s.units["ally_mage"], foe)
	_ok(by.call(alma, "attack") == 2, "Alma in our phase: magic +2")
	var lutz: Array = way.call(s.units["ally_archer"], foe)
	_ok(by.call(lutz, "crit") == 5, "Lutz unhurt: critical +5")
	var celia: Unit = s.units["ally_lance"]
	_ok(celia.stat("skl", celia.weapon()) == int(celia.stats.skl) + 2, "Celia with a lance: skill +2")
	var therese: Unit = s.units["ally_cleric"]
	_ok(Rules.healing(therese, foe, therese.weapon()) >= 0 and therese.stat("mag", therese.weapon()) == int(therese.stats.mag) + 3, "Therese with a staff: magic +3")
	var hp: int = therese.hp
	therese.hp = 1
	_ok(int(therese.effects(therese.weapon(), false, "player").get("post_combat_heal", 0)) == 3, "Therese badly hurt: three points after a fight")
	therese.hp = hp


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
	var hero: Unit = scene.game.state.units["protag_sword"]
	hero.hp = 11                                 # a wound for the test
	await _use_tool("protag_sword", hero.pos, "vulnerary")
	await _use_tool("ally_lance", scene.game.state.units["ally_lance"].pos, "pure_water")
	await _obey(pilot.order(scene.game), 1, {"attack": true, "heal": true})
	await _still()
	print("[LEAVE] state %d  war %d  camp %d" % [hash(var_to_str(scene.game.state.snapshot())), hash(app.link.war.serialize()), hash(app.link.camp.serialize())])


func _return() -> void:
	print("[RETURN] state %d  war %d  camp %d" % [hash(var_to_str(scene.game.state.snapshot())), hash(app.link.war.serialize()), hash(app.link.camp.serialize())])
	_ok(app.link.camp.shop.gold == 5000 - 480 - 300 - 900 and app.link.person("elias").bag.size() == 3, "the camp's purchase has survived closing the game")
	_ok(app.chart.can_resume, "the battle that was left is offered")
	await _hit(app.chart.skip_key, "skip")
	await _sit(1.5)
	await _measure_screen("old map, battle waiting")
	await _picture("08_resume")
	await _hit(app.chart.resume_key, "resume")
	await _arrive("battle")
	await _still()
	_ok(scene.game.history.size() == 3 and scene.game.state.turn == 1, "the battle goes on where it was left")
	var hero: Unit = scene.game.state.units["protag_sword"]
	var mended: bool = ui.told(scene.game.history[2]).begins_with("テレーゼ：エリアスを回復")      # the third order may be hers
	_ok(hero.hp == (30 if mended else 21) and int(hero.inventory[-1].uses) == 2 and int(scene.game.state.units["ally_lance"].buffs["res"]) == 7, "life, uses and blessing have survived closing the game (%d, %s, %s; %s)" % [hero.hp, hero.inventory, scene.game.state.units["ally_lance"].buffs, ui.told(scene.game.history[2])])
	_ok(ui.told(scene.game.history[0]) == "エリアス：傷薬を使用" and ui.told(scene.game.history[1]) == "セリア：聖水を使用", "and so has the scroll")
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


# --- Belongings change hands -----------------------------------------------------------------------------------

func _bag(u: Unit) -> Array:
	return u.inventory.map(func(i: Dictionary) -> String: return i.id)


## Puts somebody somewhere for the test only.
func _stage(id: String, at: Vector2i) -> void:
	var u: Unit = scene.game.state.units[id]
	u.pos = at
	scene.actors[id].sync(u.snapshot(), scene.ground, str(u.weapon().get("family", "")))


## Everything the player sees agrees with the rules: figures, weapons in hand, the only square left to go to.
func _settled(u: Unit, at: Vector2i, what: String) -> void:
	var a: Actor = scene.actors[u.id]
	_ok(u.pos == at and u.move_locked and not u.acted and scene.game.state.ready(u), what + ": the walk is settled, the order is still open")
	_ok(a.tile == at and a.position.is_equal_approx(scene.ground.stand(at)) and a.family == str(u.weapon().get("family", "")), what + ": the figure stands there with the right weapon")
	_ok(scene.selection.unit == u and scene.selection.moves == {at: 0} and scene.selection.slot == u.equipped and scene.selection.pending.get("kind", "") == "wait", what + ": every older plan is void")


## A row of the convoy, rolled into sight by hand.
func _load(id: String) -> void:
	var x: Control = ui.exchange
	var row: int = -1
	for i: int in range(x.lines.size()):
		if scene.game.state.convoy[x.lines[i]]["id"] == id:
			row = i
	if not _ok(row >= 0, "%s lies in the convoy" % id):
		return
	for i: int in range(12):
		await _until(x.roll.settled, 3.0)
		var y: float = x.ROW * (float(row) + 0.5) - x.roll.at
		_touch = not _touch
		if y > 10.0 and y < x.roll.size.y - 10.0:
			await _press(x.roll.global_position + Vector2(x.roll.room() * 0.4, y))
			return
		var by: float = clampf(x.roll.size.y * 0.5 - y, -440.0, 440.0)
		await _drag(x.roll.global_position + Vector2(x.roll.room() * 0.4, x.roll.size.y * 0.5 - by * 0.5), Vector2(0.0, by))
	_ok(false, "%s is found by rolling" % id)


func _walk_to(u: Unit, to: Vector2i) -> void:
	await _tap_tile(u.pos)
	_ok(scene.selection.unit == u, "%s is chosen" % u.id)
	if to != u.pos:
		await _tap_tile(to)
	_ok(ui.place() == to, "%s is the place to go" % to)


## A square to walk to with an enemy put beside it: {to, foe}. The hero and one more stand next to it.
func _meeting(u: Unit) -> Dictionary:
	var g: Battle = scene.game
	for t: Vector2i in g.state.destinations(u):
		if t == u.pos or g.trade_partners(u.id, t).size() < 2 or not g.state.hero_id in g.trade_partners(u.id, t):
			continue
		for d: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			if g.state.grid.cells.has(t + d) and g.state.unit_at(t + d) == null and not scene.ground.symbol(t + d) in "W#c~" and absf(g.state.grid.elevation(t + d) - g.state.grid.elevation(t)) < 0.6:
				return {"to": t, "foe": t + d}
	return {}


func _with_trade() -> void:
	await _to_battle()
	var g: Battle = scene.game
	var x: Control = ui.exchange
	var hero: Unit = g.state.units["protag_sword"]
	var celia: Unit = g.state.units["ally_lance"]
	_ok(_bag(hero) == ["iron_sword", "vulnerary"] and _bag(celia) == ["iron_lance", "javelin"] and g.state.convoy.size() == 10, "everybody has what the camp gave %s %s" % [_bag(hero), _bag(celia)])
	_stage("ally_armor_axe", Vector2i(8, 10))
	var plan: Dictionary = _meeting(celia)
	if not _ok(not plan.is_empty(), "there is a square between two companions"):
		return
	var to: Vector2i = plan["to"]
	var home: Vector2i = celia.pos
	_stage("e_a1_axe", plan["foe"])
	var foe: Unit = g.state.units["e_a1_axe"]
	g.changed.connect(func(events: Array) -> void: _events.append_array(events.duplicate(true)))
	var state: Dictionary = g.state.snapshot()
	var war: String = app.link.war.serialize()
	# opened and closed without a deed
	await _walk_to(celia, to)
	_ok(ui.trade.visible and ui.supply.visible, "both keys are offered beside the hero")
	await _measure_screen("battle, trade offered")
	await _picture("60_trade_key")
	var pending: Dictionary = scene.selection.pending.duplicate(true)
	for way: String in ["key", "beside", "escape"]:
		await _hit(ui.trade, "trade")
		_ok(ui.dialog == "trade" and x.visible, "the sheet opens")
		if way == "key":
			await _hit(x.other[0], "a look at a thing")
			await _hit(x.close_key, "close")
		elif way == "beside":
			await _press(Vector2(x.box().position.x * 0.5, ui.size.y * 0.5))
		else:
			await _key(KEY_ESCAPE)
		_ok(ui.dialog == "" and not x.visible and g.state.snapshot() == state and g.history.is_empty() and scene.selection.pending == pending and scene.selection.destination == to, "closed by %s without a deed, the proposal is as before" % way)
	await _hit(ui.supply, "supply")
	await _hit(x.close_key, "close")
	_ok(g.state.snapshot() == state and scene.selection.pending == pending, "so it is with the convoy")
	await _hit(ui.cancel, "back")
	_ok(scene.selection.destination == NONE and scene.selection.moves.size() > 1 and celia.pos == home, "and the walk can still be taken back")
	await _tap_tile(to)
	# companions
	await _hit(ui.trade, "trade")
	await _measure_screen("trade, two companions", x)
	_ok(x.partners.size() >= 2 and x.tabs[1].visible, "two companions have their tabs")
	while x.ally != hero:
		await _hit(x.tabs[posmod(x.partners.find(x.ally.id) + 1, x.partners.size())], "the other companion")
	await _hit(x.own[3], "an empty place")
	await _hit(x.other[3], "another empty place")
	_ok(not x.good and g.history.is_empty() and Sound.heard[-1] == "ui_error", "nothing for nothing: " + x.word)
	await _hit(x.other[1], "the potion")
	await _measure_screen("trade, a thing is chosen", x)
	_ok(_said("ここへ受け取る"), "the empty place invites")
	await _picture("61_trade_pick")
	await _hit(x.own[2], "the empty place")
	_ok(_bag(celia) == ["iron_lance", "javelin", "vulnerary"] and _bag(hero) == ["iron_sword"] and x.word == "傷薬をエリアスから受け取りました", "taken: " + x.word)
	_ok(Sound.heard[-1] == "ui_item_get", "and heard")
	_settled(celia, to, "taken")
	await _measure_screen("trade, taken", x)
	await _picture("62_trade_done")
	_ok(ui.told(g.history[0]) == "セリア：エリアスと交換" and g.history[0]["turn"] == 1, "the scroll says: " + ui.told(g.history[0]))
	await _hit(x.own[4], "an empty place first")
	await _hit(x.other[0], "then the sword")
	_ok(_bag(celia)[-1] == "iron_sword" and hero.inventory.is_empty() and scene.actors["protag_sword"].family == "", "an empty place may be chosen first; the hero's hands are empty")
	await _hit(x.own[3], "the sword")
	await _measure_screen("trade, not for her", x)
	_ok(_said("鉄の剣　エリアスは装備できます") and x.wield.disabled, "who can hold it is said, she cannot")
	await _hit(x.other[0], "back to the hero")
	_ok(hero.weapon().get("id", "") == "iron_sword" and scene.actors["protag_sword"].family == "sword", "the hero holds it again")
	await _hit(x.own[0], "the lance")
	await _hit(x.other[0], "for the sword")
	_ok(_bag(celia)[0] == "iron_sword" and _bag(hero) == ["iron_lance"] and x.word == "鉄の槍と鉄の剣を交換しました", "swapped: " + x.word)
	await _hit(x.other[0], "the lance")
	await _hit(x.own[0], "for the sword again")
	_ok(_bag(celia) == ["iron_lance", "javelin", "vulnerary"], "and swapped back")
	var first: Unit = x.ally
	await _hit(x.tabs[posmod(x.partners.find(first.id) + 1, x.partners.size())], "the other companion")
	_ok(x.ally != first and x.pick.is_empty(), "turned to " + x.ally.title)
	var had: int = x.ally.inventory.size()
	await _hit(x.own[2], "the potion")
	await _hit(x.other[had], "to the second companion")
	_ok(_bag(x.ally)[-1] == "vulnerary" and _bag(celia).size() == 2, "one session serves two companions")
	await _hit(x.other[had], "the potion")
	await _hit(x.own[2], "back")
	await _hit(x.own[0], "the lance in hand")
	_ok(x.wield.disabled == (celia.equipped == 0), "what is in hand and first is not taken up again")
	await _hit(x.own[1], "the javelin")
	await _measure_screen("trade, to take up", x)
	await _hit(x.wield, "take up")
	_ok(_bag(celia)[0] == "javelin" and celia.equipped == 0 and x.word == "手槍を装備しました", "taken up: " + x.word)
	_ok(ui.told(g.history[-1]) == "セリア：装備を持ち替え", "the scroll says: " + ui.told(g.history[-1]))
	await _measure_screen("trade, taken up", x)
	await _picture("63_trade_wield")
	await _hit(x.close_key, "close")
	_settled(celia, to, "closed")
	await _measure_screen("battle, walk settled")
	_ok(_said("移動は確定済み　この場から行動できます"), "it is said that the walk is settled")
	await _picture("64_locked")
	# no way back
	await _tap_tile(home)
	_ok(celia.pos == to and scene.selection.destination != home, "the old square cannot be chosen any more")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	_ok(celia.pos == to and celia.move_locked, "back does not lead back either")
	_ok(not ui.all_done() and g.state.ready(celia), "she still counts as somebody who can act")
	_same_on_disk("a settled walk")
	if scene.selection.unit != celia:
		await _tap_tile(to)
	# again, then the blow from where she stands
	var deeds: int = g.history.size()
	await _hit(ui.trade, "trade again")
	await _hit(x.close_key, "close")
	_ok(g.history.size() == deeds, "looking again costs nothing")
	await _tap_tile(foe.pos)
	_ok(scene.selection.pending.get("other", "") == foe.id and scene.selection.pending["to"] == to, "the forecast is for the blow from here")
	await _sit(0.5)
	await _picture("65_locked_forecast")
	await _hit(ui.forecast.go, "attack")
	await _still()
	_ok(celia.acted and celia.pos == to and _events.any(func(e: Dictionary) -> bool: return e["kind"] == "strike" and e["unit"] == celia.id), "she strikes and her order is over")
	_ok(not Sound.heard.has("se_weapon_broken"), "nothing that was given away counts as broken")
	# back to the moment before the deal
	await _back_to(0, state, war, "66_trade_rewind", "before the deal")
	_ok(scene.actors["ally_lance"].tile == home, "the figure is at home again")
	# deal and wait
	await _walk_to(celia, to)
	await _hit(ui.trade, "trade")
	while x.ally != hero:
		await _hit(x.tabs[posmod(x.partners.find(x.ally.id) + 1, x.partners.size())], "the other companion")
	await _hit(x.own[1], "the javelin")
	await _hit(x.other[2], "to the hero")
	_ok(x.word == "手槍をエリアスに渡しました" and Sound.heard[-1] == "ui_confirm", "given: " + x.word)
	await _hit(x.close_key, "close")
	await _hit(ui.finish, "wait")
	await _still()
	_ok(celia.acted and celia.pos == to and g.history.size() == 2, "a deal and waiting")
	await _convoy_run(hero)
	await _chest_run()


## Turns back by hand and compares with what was noted.
func _back_to(n: int, state: Dictionary, war: String, picture: String, what: String) -> void:
	await _hit(ui.rewind, "rewind")
	await _sit(0.3)
	await _moment(n)
	await _measure_screen("rewind, " + what, ui._shield)
	await _picture(picture)
	await _dialog("accept")
	await _still()
	_ok(scene.game.state.snapshot() == state and app.link.war.serialize() == war and scene.game.history.size() == n, "back %s: places, belongings, convoy and growth" % what)


func _same_on_disk(what: String) -> void:
	var copy: Battle = Battle.new(scene.CHAPTER)
	var twin: Link = Link.new()
	twin.open(app.base.sheet, app.link.path)
	twin.teach(copy)
	_ok(Suspend.resume(copy, scene.suspend_path) and twin.resume(copy, scene.suspend_path) and copy.state.snapshot() == scene.game.state.snapshot() and copy.history.size() == scene.game.history.size(), what + " is written down exactly")


func _convoy_run(hero: Unit) -> void:
	var g: Battle = scene.game
	var x: Control = ui.exchange
	var state: Dictionary = g.state.snapshot()
	var war: String = app.link.war.serialize()
	var at: int = g.history.size()
	await _tap_tile(hero.pos)
	await _hit(ui.supply, "supply")
	_ok(ui.dialog == "supply" and x.lines.size() == 10, "the convoy opens")
	await _measure_screen("convoy", x)
	var seen: int = 0
	for k: String in x.kinds:
		await _hit(x.kinds[k], k)
		await _measure_screen("convoy, kind " + k, x)
		seen += x.lines.size() if k != "all" else 0
	_ok(seen == 10, "every thing has its kind (%d)" % seen)
	await _hit(x.kinds["all"], "all")
	var mid: Vector2 = x.roll.global_position + Vector2(x.roll.room() * 0.4, x.roll.size.y * 0.8)
	for finger: bool in [true, false]:
		_touch = finger
		await _drag(mid, Vector2(0.0, -300.0))
		_ok(x.roll.at > 100.0 and x.pick.is_empty(), "a drag rolls and chooses nothing")
		await _drag(mid - Vector2(0.0, 320.0), Vector2(0.0, 600.0))
		await _until(func() -> bool: return x.roll.settled() and x.roll.at == 0.0, 3.0)
	await _load("steel_sword")
	await _measure_screen("convoy, a sword is chosen", x)
	await _picture("67_convoy_pick")
	await _hit(x.act, "take")
	_ok(_bag(hero) == ["iron_sword", "vulnerary", "javelin", "steel_sword"] and g.state.convoy.size() == 9 and x.word == "鋼の剣を受け取りました", "taken: " + x.word)
	_settled(hero, hero.pos, "convoy")
	_ok(ui.told(g.history[at]) == "エリアス：輸送隊を使用", "the scroll says: " + ui.told(g.history[at]))
	await _hit(x.own[3], "the steel sword")
	await _hit(x.wield, "take up")
	_ok(hero.weapon().id == "steel_sword" and hero.equipped == 0, "it can be taken up at once")
	await _hit(x.own[3], "the javelin")
	await _hit(x.act, "put away")
	_ok(g.state.convoy.size() == 10 and g.state.convoy[-1]["id"] == "javelin" and hero.inventory.size() == 3, "put away: " + x.word)
	await _load("concoction")
	await _hit(x.own[2], "for the potion")
	_ok(_bag(hero)[2] == "concoction" and x.word == "傷薬を預け、調合薬を受け取りました", "swapped: " + x.word)
	# the ring
	await _hit(x.own[5], "the place of the ring")
	await _load("speed_ring")
	_ok(hero.accessory_id == "speed_ring" and x.word == "速さの指輪を受け取りました", "worn by two taps: " + x.word)
	await _measure_screen("convoy, ring worn", x)
	await _picture("68_convoy_ring")
	await _hit(x.own[5], "the ring")
	await _hit(x.act, "take off")
	_ok(hero.accessory_id == "" and g.state.convoy[-1].get("accessory", false), "taken off: " + x.word)
	await _load("speed_ring")
	_ok(x.act.label == "着ける", "the key says so")
	await _hit(x.act, "wear")
	_ok(hero.accessory_id == "speed_ring", "worn by the key")
	# a full bag
	for id: String in ["iron_axe", "iron_bow"]:
		await _load(id)
		await _hit(x.act, "take")
	_ok(hero.inventory.size() == 5, "five things")
	await _load("fire_tome")
	_ok(x.act.disabled, "a sixth cannot be taken")
	await _measure_screen("convoy, bag full", x)
	_ok(_said("所持品がいっぱいです。左の品を選ぶと入れ替えます"), "and it is said what to do")
	await _picture("69_convoy_full")
	await _hit(x.own[3], "for the axe")
	_ok(_bag(hero)[3] == "fire_tome" and hero.inventory.size() == 5, "but it can be swapped: " + x.word)
	await _hit(x.close_key, "close")
	_settled(hero, hero.pos, "convoy closed")
	hero.hp = 11                                 # a wound for the test
	scene.actors["protag_sword"].sync(hero.snapshot(), scene.ground, "sword")
	ui._sig = ""
	await _frames(3)
	await _use_open_tool(hero, "concoction")
	await _back_to(at, state, war, "70_convoy_rewind", "before the convoy")
	# a companion walks to the hero and uses the convoy
	var bern: Unit = g.state.units["ally_armor_axe"]
	var to: Vector2i = NONE
	for t: Vector2i in g.state.destinations(bern):
		if t != bern.pos and g.can_supply(bern.id, t):
			to = t
	if not _ok(to != NONE, "Bern can walk to the hero"):
		return
	await _walk_to(bern, to)
	await _hit(ui.supply, "supply")
	await _load("iron_axe")
	await _hit(x.act, "take")
	_settled(bern, to, "Bern at the convoy")
	await _hit(x.close_key, "close")
	await _hit(ui.finish, "wait")
	await _still()
	_ok(bern.acted and bern.pos == to and ui.told(g.history[-2]) == "ベルン：輸送隊を使用", "and waits")
	_same_on_disk("the convoy")


func _use_open_tool(u: Unit, item: String) -> void:
	await _hit(ui.tools, "tools")
	await _dialog("row_%d" % _bag(u).find(item))
	await _dialog("accept")
	await _still()
	_ok(u.acted and u.hp > 11, "a tool is used after the deal (%d)" % u.hp)


## A deal on the square of the chest opens it as well: two people are put there for the test.
func _chest_run() -> void:
	var g: Battle = scene.game
	var x: Control = ui.exchange
	var spot: Vector2i = g.state.grid.chests.keys()[0]
	var lutz: Unit = g.state.units["ally_archer"]
	var free: Array = [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP].map(func(d: Vector2i) -> Vector2i: return spot + d).filter(func(t: Vector2i) -> bool: return g.state.grid.cells.has(t) and g.state.unit_at(t) == null and not scene.ground.symbol(t) in "W#c~")
	if not _ok(free.size() >= 2, "there is room beside the chest"):
		return
	_stage("ally_archer", free[0])
	_stage("ally_mage", free[1])
	await _walk_to(lutz, spot)
	await _hit(ui.trade, "trade")
	await _hit(x.other[0], "a book")
	await _hit(x.own[lutz.inventory.size()], "for Lutz")
	_ok(g.state.grid.chests.is_empty() and x.more.begins_with("宝箱から") and Sound.heard.has("map_chest_open"), "the chest is opened with it: " + x.more)
	await _measure_screen("trade on a chest", x)
	_settled(lutz, spot, "on the chest")
	await _hit(x.close_key, "close")


func _leave_locked() -> void:
	await _to_battle()
	var g: Battle = scene.game
	var x: Control = ui.exchange
	var celia: Unit = g.state.units["ally_lance"]
	_stage("ally_armor_axe", Vector2i(8, 10))
	var plan: Dictionary = _meeting(celia)
	_stage("e_a1_axe", plan["foe"])
	await _walk_to(celia, plan["to"])
	await _hit(ui.trade, "trade")
	while x.ally.id != "protag_sword":
		await _hit(x.tabs[posmod(x.partners.find(x.ally.id) + 1, x.partners.size())], "the other companion")
	await _hit(x.other[1], "the potion")
	await _hit(x.own[2], "for Celia")
	_settled(celia, plan["to"], "left behind")
	print("[LEAVE] state %d  war %d  camp %d" % [hash(var_to_str(g.state.snapshot())), hash(app.link.war.serialize()), hash(app.link.camp.serialize())])


func _return_locked() -> void:
	var g: Battle = scene.game
	var celia: Unit = g.state.units["ally_lance"]
	print("[RETURN] state %d  war %d  camp %d" % [hash(var_to_str(g.state.snapshot())), hash(app.link.war.serialize()), hash(app.link.camp.serialize())])
	var to: Vector2i = celia.pos
	_ok(celia.move_locked and to != celia.home, "the settled walk has survived closing the game")
	await _hit(app.chart.skip_key, "skip")
	await _hit(app.chart.resume_key, "resume")
	await _arrive("battle")
	await _still()
	_settled(celia, to, "after the return")
	_ok(_bag(celia) == ["iron_lance", "javelin", "vulnerary"] and ui.told(g.history[0]) == "セリア：エリアスと交換", "with the belongings and the scroll")
	await _measure_screen("battle, resumed with a settled walk")
	await _picture("71_resumed_locked")
	var foe: Unit = g.state.units["e_a1_axe"]
	await _tap_tile(foe.pos)
	_ok(scene.selection.pending.get("other", "") == foe.id and scene.selection.pending["to"] == to, "the blow from there is offered")
	await _hit(ui.forecast.go, "attack")
	await _still()
	_ok(celia.acted and celia.pos == to, "and struck")
	await _hit(ui.rewind, "rewind")
	await _sit(0.3)
	await _moment(0)
	await _dialog("accept")
	await _still()
	_ok(celia.pos == celia.home and not celia.move_locked and _bag(g.state.units["protag_sword"]) == ["iron_sword", "vulnerary"], "even then time leads back before the deal")
