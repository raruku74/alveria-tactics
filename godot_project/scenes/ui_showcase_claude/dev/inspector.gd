extends Node
## Plays the whole suite with real mouse and touch events and measures the layout of every state.
## Prints one line per failure and a summary; the exit code is 1 when anything failed.

const Ink := preload("res://scenes/ui_showcase_claude/kit/ink.gd")
const Tap := preload("res://scenes/ui_showcase_claude/kit/tap.gd")

var app: Node
var done_: int = 0
var bad: int = 0
var states: int = 0
var sayings: int = 0
var keys: int = 0
var _finger: bool = false
var smallest: Vector2 = Vector2(9999, 9999)
var least: int = 999


func _ready() -> void:
	_run.call_deferred()


func ok(what: String, good: bool, more: String = "") -> void:
	done_ += 1
	if not good:
		bad += 1
		if bad < 60:
			print("[FAIL] %s %s" % [what, more])


func frames(n: int) -> void:
	for i: int in range(n):
		await get_tree().process_frame


func until(test: Callable, seconds: float) -> bool:
	var end: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if test.call():
			return true
		await get_tree().process_frame
	return test.call()


# --- Hands --------------------------------------------------------------------------------------------------

func _window(p: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * p


func _push(p: Vector2, down: bool, finger: bool) -> void:
	if finger:
		var e: InputEventScreenTouch = InputEventScreenTouch.new()
		e.index = 0
		e.position = _window(p)
		e.pressed = down
		Input.parse_input_event(e)
	else:
		var m: InputEventMouseMotion = InputEventMouseMotion.new()
		m.position = _window(p)
		m.global_position = m.position
		m.button_mask = MOUSE_BUTTON_MASK_LEFT if not down else 0
		Input.parse_input_event(m)
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = _window(p)
		e.global_position = e.position
		e.pressed = down
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(e)


func touch(p: Vector2, finger: bool) -> void:
	_push(p, true, finger)
	await frames(2)
	_push(p, false, finger)
	await frames(2)


## Mouse and finger take turns, so every kind of control gets both.
func hit(c: Control) -> void:
	_finger = not _finger
	await touch(c.get_global_rect().get_center(), _finger)


func drag(from: Vector2, to: Vector2, finger: bool) -> void:
	_push(from, true, finger)
	await frames(2)
	for i: int in range(1, 9):
		var p: Vector2 = _window(from.lerp(to, float(i) / 8.0))
		var e: InputEventFromWindow
		if finger:
			var d: InputEventScreenDrag = InputEventScreenDrag.new()
			d.index = 0
			d.position = p
			d.relative = (_window(to) - _window(from)) / 8.0
			e = d
		else:
			var m: InputEventMouseMotion = InputEventMouseMotion.new()
			m.position = p
			m.global_position = p
			m.relative = (_window(to) - _window(from)) / 8.0
			m.button_mask = MOUSE_BUTTON_MASK_LEFT
			e = m
		Input.parse_input_event(e)
		await frames(1)
	_push(to, false, finger)
	await frames(2)


func press(code: Key) -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await frames(1)


func arrive(where: String) -> bool:
	return await until(func() -> bool: return app.current == where and app._fade_k <= 0.0 and app.Cast.ready(), 6.0)


# --- Ruler --------------------------------------------------------------------------------------------------

func _all(n: Node, out: Array) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is CanvasLayer and not (n as CanvasLayer).visible:
		return
	if n is Control:
		out.append(n)
	for c: Node in n.get_children():
		_all(c, out)


## Words and buttons of what is on screen now: nothing cut, nothing tiny, nothing under something else.
func measure(state: String, top: Node = null) -> void:
	states += 1
	var shown: Array = []
	for l: Node in [app.get_node("BattleHud"), app.get_node("Pages"), app.get_node("Showcase")]:
		_all(l, shown)
	Ink.words.clear()
	Ink.auditing = true
	for c: Control in shown:
		c.queue_redraw()
	await frames(2)
	Ink.auditing = false
	var screen: Rect2 = Rect2(Vector2.ZERO, app.base.size)
	var seen: Dictionary = {}
	var texts: Array = []
	for w: Dictionary in Ink.words:
		var k: String = "%s|%s" % [w["text"], w["rect"].position.round()]
		if str(w["text"]).strip_edges() == "" or seen.has(k):
			continue
		seen[k] = true
		sayings += 1
		least = mini(least, w["px"])
		ok("%s: word fits" % state, not w["over"], "%s (%s)" % [w["text"], w["who"]])
		ok("%s: word size" % state, w["px"] >= Ink.FINE, "%s %d" % [w["text"], w["px"]])
		if w["who"] != "Feet":                              # numbers at the feet travel with the board
			ok("%s: word on screen" % state, screen.encloses(w["rect"]), "%s %s" % [w["text"], w["rect"]])
			texts.append(w)
	if top == null:
		for i: int in range(texts.size()):
			for j: int in range(i):
				var a: Rect2 = (texts[i]["rect"] as Rect2).grow(-3.0)
				if a.has_area() and a.intersects((texts[j]["rect"] as Rect2).grow(-3.0)) and texts[i]["text"] != texts[j]["text"]:
					ok("%s: words apart" % state, false, "%s / %s" % [texts[i]["text"], texts[j]["text"]])
		done_ += 1
	var taps: Array = shown.filter(func(c: Control) -> bool: return is_instance_valid(c) and c is Tap and (top == null or top.is_ancestor_of(c) or app._bar.is_ancestor_of(c)))
	for i: int in range(taps.size()):
		var r: Rect2 = taps[i].get_global_rect()
		keys += 1
		smallest = smallest.min(r.size)
		ok("%s: target size" % state, r.size.x >= Ink.TOUCH - 0.5 and r.size.y >= Ink.TOUCH - 0.5, "%s %s" % [taps[i].name, r.size])
		ok("%s: target on screen" % state, screen.encloses(r), "%s %s" % [taps[i].name, r])
		if not app._bar.is_ancestor_of(taps[i]):
			var side: float = 32.0 if screen.size.x > screen.size.y * 1.95 else 0.0        # phones only
			ok("%s: clear of rounded corners" % state, r.position.x >= side and r.end.x <= screen.end.x - side, "%s %s" % [taps[i].name, r])
		for j: int in range(i):
			var both: Rect2 = r.intersection(taps[j].get_global_rect())
			if both.size.x > 1.0 and both.size.y > 1.0:
				ok("%s: targets apart" % state, false, "%s / %s" % [taps[i].name, taps[j].name])


# --- The tour -----------------------------------------------------------------------------------------------

func _run() -> void:
	var began: int = Time.get_ticks_msec()
	await until(func() -> bool: return app.current == "battle" and app._fade_k <= 0.0, 10.0)
	await frames(5)
	print("[CHECK] window %s  canvas %s" % [DisplayServer.window_get_size(), app.base.size])
	var part: String = str(app.get_node("Crew").args["uicheck"])       # three independent parts, or everything
	if part in ["1", "battle"]:
		await _travel()
		await _battle()
	if part in ["1", "base"]:
		await _people()
		await _base()
	if part in ["1", "talk"]:
		await _talk()
		await _chart()
	print("[CHECK] states %d  words %d (smallest %d)  targets %d (smallest %s)" % [states, sayings, least, keys, smallest])
	print("[CHECK] %d checks, %d failures, %.1f s  %s" % [done_, bad, float(Time.get_ticks_msec() - began) / 1000.0, "ALL PASS" if bad == 0 else "FAILED"])
	get_tree().quit(1 if bad > 0 else 0)


func _people() -> void:
	var cast: Variant = app.Cast
	await until(func() -> bool: return cast.ready(), 20.0)
	ok("32 people", cast.ids.size() == 32, str(cast.ids.size()))
	ok("32 thumbnails", cast.thumbs.size() == 32, str(cast.thumbs.size()))
	var n: int = 0
	for id: String in cast.ids:
		for f: String in cast.faces(id):
			n += 1
			await until(func() -> bool: return cast.portrait(id, f) != null, 5.0)
			var t: Texture2D = cast.portrait(id, f)
			ok("portrait %s/%s" % [id, f], t != null and t.get_size() == Vector2(683, 1024))
	ok("50 portraits", n == 50, str(n))


func _travel() -> void:
	for round_: int in range(2):
		for where: String in ["base", "talk", "chart", "battle"]:
			await touch(app.tabs[where].get_global_rect().get_center(), round_ == 1)
			ok("tab to %s (%s)" % [where, "touch" if round_ == 1 else "mouse"], await arrive(where))
			var n: int = 0
			for k: String in app.screens:
				n += 1 if app.screens[k].visible else 0
			ok("only one screen shows", n == 1)
	for i: int in range(4):
		await press([KEY_2, KEY_3, KEY_4, KEY_1][i])
		ok("key to screen", await arrive(["base", "talk", "chart", "battle"][i]))
	await hit(app.fold)
	ok("tabs fold", app.folded and not app.tabs["base"].visible)
	await measure("folded")
	await hit(app.fold)
	ok("tabs unfold", not app.folded)


func _spot(t: Vector2i) -> Vector2:
	var s: Node3D = app.battle.scene
	return s.stage.post.world_viewport_to_screen(s.stage.eye.camera.unproject_position(s.ground.center(t)))


func _calm() -> bool:
	return await until(func() -> bool: return not app.battle.busy(), 40.0)


func _battle() -> void:
	var b: Control = app.battle
	for i: int in range(b.CASES.size()):
		b.show_case((i + b.CASES.size() - 1) % b.CASES.size())
		await frames(3)
		await hit(app.sample)
		await get_tree().create_timer(0.9).timeout
		ok("sample %d opens its forecast" % i, b.case_index == i and b.forecast.visible and not b.scene.selection.pending.is_empty())
		var plan: Dictionary = b.scene.selection.pending
		for t: Vector2i in [plan["to"], plan["target"], b.scene.selection.unit.pos]:
			var foot: Vector2 = _spot(t)
			ok("sample %d: fighters in view" % i, foot.y > 150.0 and foot.y < app.base.size.y * 0.58 and absf(foot.x / app.base.size.x - 0.5) < 0.25, str(foot))
		await measure("battle sample %d" % i)
	for finger: bool in [false, true]:
		_finger = not finger
		b.begin()
		ok("phase ribbon plays", b.band.running())
		await _calm()
		await frames(30)
		var state: RefCounted = b.scene.game.state
		var who: Vector2i = state.units["protag_sword"].pos
		await touch(_spot(who), finger)
		await frames(20)
		ok("board: choose a unit", b.scene.selection.unit != null and b.scene.selection.unit.id == "protag_sword")
		await measure("battle chosen unit")
		await hit(b.cancel)
		ok("board: back", b.scene.selection.unit == null or b.scene.selection.pending.is_empty())
		b.order("back")
		await hit(b.danger)
		ok("danger on", b.scene.selection.show_danger)
		await measure("battle danger")
		await hit(b.danger)
		ok("danger off", not b.scene.selection.show_danger)
		var eye: Vector3 = b.scene.stage.eye.camera.global_position
		await drag(app.base.size * Vector2(0.45, 0.60), app.base.size * Vector2(0.62, 0.50), finger)
		await frames(20)
		ok("board: drag moves the view", eye.distance_to(b.scene.stage.eye.camera.global_position) > 0.1)
		# a blow, then time turned back
		b.show_case(1)
		await frames(40)
		var foe: RefCounted = b.scene.game.state.units[b.CASES[1][3]]
		var full: int = foe.hp
		var arrows: Array = b.forecast.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Tap and n.symbol == "next" and n.is_visible_in_tree() and not n.disabled)
		if not arrows.is_empty():
			var was: String = str([b.scene.selection.slot, b.scene.selection.art])
			await hit(arrows[0])
			ok("forecast: other weapon", str([b.scene.selection.slot, b.scene.selection.art]) != was)
			b.order("weapon_prev")
			await frames(4)
		var go: Array = b.forecast.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Tap and n.look == Tap.Look.GOLD and n.is_visible_in_tree())
		ok("forecast: one gold key", go.size() == 1)
		b.scene.director.pace = 3.0
		await touch(go[0].get_global_rect().get_center(), finger)
		await frames(10)
		ok("forecast: attack starts", b.busy())
		await _calm()
		await frames(5)
		foe = b.scene.game.state.units[b.CASES[1][3]]
		ok("attack lands", foe.hp < full, "%d of %d" % [foe.hp, full])
		var left: int = b.scene.game.rewinds
		ok("three rewinds", left == 3)
		await hit(b.rewind)
		ok("rewind list opens", b.dialog == "rewind")
		await hit(b._shield.get_node("Key_row_%d" % (b.scene.game.history.size() - 1)))
		await frames(3)
		await measure("battle rewind", b._shield)
		await hit(b._shield.get_node("Key_accept"))
		await frames(10)
		ok("time turned back", b.scene.game.rewinds == left - 1 and b.scene.game.state.units[b.CASES[1][3]].hp == full)
		ok("other rewinds shown", b.rewind.pips == left - 1)
	b._restart()
	await frames(5)
	for i: int in range(6):                              # more than one page of history
		var id: String = b.PARTY.keys()[i]
		b.scene.game.act(id, b.scene.game.state.units[id].pos)
	if b.scene.game.history.size() > 4:
		await _calm()
		b.order("rewind")
		await frames(3)
		await measure("battle rewind pages", b._shield)
		await hit(b._shield.get_node("Key_older"))
		await frames(3)
		ok("rewind: older page", b._page == 1)
		b.order("dialog_close")
	b.begin()
	await _calm()
	var turn: int = b.scene.game.state.turn
	await hit(b.finish)
	ok("end of turn asks", b.dialog == "end")
	await frames(2)
	await measure("battle end", b._shield)
	await hit(b._shield.get_node("Key_accept"))
	ok("enemy phase", await until(func() -> bool: return b.scene.game.state.phase != "player" or b.band.running(), 4.0))
	b.scene.director.pace = 3.0
	ok("turn comes back", await until(func() -> bool: return b.scene.game.state.turn > turn and not b.busy(), 60.0))


func _base() -> void:
	var b: Control = app.base
	await touch(app.tabs["base"].get_global_rect().get_center(), true)
	await arrive("base")
	for id: String in app.Cast.ids:
		await hit(b.cells[id])
		ok("choose %s" % id, b.chosen == id and b.bust.id == id)
		ok("portrait of %s shows" % id, await until(func() -> bool: return b.bust.loaded(), 3.0))
		for m: String in ["roster", "gear", "skill"]:
			b.press(m)
			await measure("base %s %s" % [id, m])
		b.press("roster")
	for m: String in ["gear", "skill", "roster"]:
		await hit(b.menu[m])
		ok("menu %s" % m, b.mode == m)
	for id: String in ["elias", "celia", "bern", "lutz", "alma", "therese"]:
		b.choose(id)
		var found: Dictionary = {}
		for i: int in range(4):
			found[b.bust.face] = true
			await until(func() -> bool: return b.bust.loaded(), 3.0)
			await measure("face %s %s" % [id, b.bust.face])
			await hit(b.face_next)
		ok("four faces of %s" % id, found.size() == 4 and b.bust.face == "default")
	b.choose("elias")
	await hit(b.deploy)
	ok("the protagonist always marches", "elias" in b.deployed)
	for id: String in ["finn", "lieselotte", "milka", "vittorio"]:
		b.choose(id)
		await hit(b.deploy)
		ok("deploy %s" % id, id in b.deployed)
	b.choose("arnaud")
	await hit(b.deploy)
	ok("no more than ten", b.deployed.size() == 10 and not "arnaud" in b.deployed)
	b.choose("finn")
	await hit(b.deploy)
	ok("take back", not "finn" in b.deployed)
	b.choose("celia")
	await hit(b.rows[0])
	ok("shelf opens the list", b.mode == "gear")
	await hit(b.rows[1])
	ok("equip another", b.equipped.get("celia", 0) == 1)
	await press(KEY_RIGHT)
	ok("arrow key", b.chosen == "bern")
	await hit(b.menu["talk"])
	ok("camp to talk", await arrive("talk"))
	await press(KEY_ESCAPE)
	ok("talk to camp", await arrive("base"))
	await hit(b.menu["chart"])
	ok("camp to map", await arrive("chart"))
	await press(KEY_ESCAPE)
	await arrive("base")
	await hit(b.menu["battle"])
	ok("camp to battle", await arrive("battle"))
	ok("chapter starts on turn 1", app.battle.scene.game.state.turn == 1 and app.battle.scene.game.history.is_empty())


func _talk() -> void:
	var t: Control = app.talk
	app.show_screen("talk")
	await arrive("talk")
	for i: int in range(t.talks.size()):
		t.start(i)
		await frames(30)
		for n: int in range(t.talks[i]["lines"].size()):
			ok("line %d/%d" % [i, n], t.at == n and not t.over)
			ok("both stand there", await until(func() -> bool: return t.left.loaded() and t.right.loaded(), 3.0))
			ok("line fits the box", t._lines.size() <= 3)
			_finger = not _finger
			await touch(app.base.size * Vector2(0.5, 0.45), _finger)
			ok("first tap completes", t.shown >= float(t.total()) and t.at == n)
			await until(func() -> bool: return absf(t._focus) > 0.97, 1.5)
			var left_speaks: bool = t.line()[0] == t.talks[i]["left"]
			ok("the speaker is lit", (t._focus < 0.0) == left_speaks)
			await measure("talk %d/%d" % [i, n])
			await touch(app.base.size * Vector2(0.5, 0.45), _finger)
		ok("talk ends", t.over)
		await frames(15)
		await measure("talk over", t)
	await hit(t.again)
	ok("again", not t.over and t.at == 0)
	await frames(20)
	await hit(t.auto_key)
	ok("auto on", t.auto)
	ok("auto turns the page", await until(func() -> bool: return t.at == 1, 9.0))
	await hit(t.auto_key)
	ok("auto off", not t.auto)
	await hit(t.log_key)
	ok("log opens", t.logging)
	await measure("talk log", t._log)
	await hit(t.close_key)
	ok("log closes", not t.logging)
	await hit(t.skip_key)
	ok("skip", t.over)
	await frames(20)
	var was: int = t.index
	await hit(t.other)
	ok("next talk", t.index == (was + 1) % t.talks.size() and not t.over)
	t.skip()
	await frames(20)
	await hit(t.leave)
	ok("back to camp", await arrive("base"))


func _chart() -> void:
	var c: Control = app.chart
	app.show_screen("chart")
	await arrive("chart")
	ok("title first", c.step == -1)
	await until(func() -> bool: return c.t > 3.2, 5.0)
	await measure("map title")
	await touch(app.base.size * Vector2(0.5, 0.5), true)
	ok("tap leaves the title", await until(func() -> bool: return c.step == 0, 2.0))
	for i: int in range(3):
		ok("passage %d" % i, c.step == i)
		await touch(app.base.size * Vector2(0.5, 0.5), i % 2 == 0)
		await until(func() -> bool: return absf(c._zoom - c._near()) < 0.02, 5.0)
		await measure("map passage %d" % i)
		await touch(app.base.size * Vector2(0.5, 0.5), i % 2 == 0)
	ok("finished", c.done())
	await frames(4)
	await measure("map finished")
	await hit(c.again)
	ok("again", c.step == -1)
	await frames(4)
	await hit(c.skip_key)
	ok("skip", c.done())
	await frames(4)
	await hit(c.march)
	ok("map to battle", await arrive("battle"))
	ok("chapter starts on turn 1", app.battle.scene.game.state.turn == 1)
