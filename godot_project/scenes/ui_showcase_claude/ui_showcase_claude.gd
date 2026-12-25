extends Node
## The four screens of the UI and staging suite in one place. Tabs or the keys 1-4 switch, H folds the tabs away.
## Launch options are in dev/crew.gd.

const Ink := preload("res://scenes/ui_showcase_claude/kit/ink.gd")
const Tap := preload("res://scenes/ui_showcase_claude/kit/tap.gd")
const Safe := preload("res://scenes/ui_showcase_claude/kit/safe.gd")
const Cast := preload("res://scenes/ui_showcase_claude/kit/cast.gd")
const BattleScreen := preload("res://scenes/ui_showcase_claude/screens/battle.gd")
const BaseScreen := preload("res://scenes/ui_showcase_claude/screens/base.gd")
const TalkScreen := preload("res://scenes/ui_showcase_claude/screens/talk.gd")
const ChartScreen := preload("res://scenes/ui_showcase_claude/screens/chart.gd")
const Crew := preload("res://scenes/ui_showcase_claude/dev/crew.gd")
const SHEET: String = "res://scenes/ui_showcase_claude/data/showcase.json"
const TABS: Array = [["battle", "バトル"], ["base", "拠点"], ["talk", "会話"], ["chart", "古地図"]]

var battle: BattleScreen
var base: BaseScreen
var talk: TalkScreen
var chart: ChartScreen
var screens: Dictionary = {}
var current: String = ""
var tabs: Dictionary = {}
var fold: Tap
var sample: Tap
var folded: bool = false
var _bar: Control = Control.new()
var _fade: ColorRect = ColorRect.new()
var _fade_k: float = 1.0
var _next: String = ""
var _begin: bool = false


func _ready() -> void:
	Ink.open()
	Cast.open()
	var sheet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SHEET))
	battle = BattleScreen.new()
	base = BaseScreen.new()
	base.sheet = sheet
	talk = TalkScreen.new()
	talk.talks = sheet["talks"]
	chart = ChartScreen.new()
	chart.plan = sheet["chart"]
	screens = {"battle": battle, "base": base, "talk": talk, "chart": chart}
	battle.dock(self)
	_layer("BattleHud", 15).add_child(battle)        # above the field and its numbers, below its cut-ins
	var pages: CanvasLayer = _layer("Pages", 20)
	for c: Control in [base, talk, chart]:
		pages.add_child(c)
		c.go.connect(show_screen)
	for k: String in screens:
		(screens[k] as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		screens[k].close()
	_build_tabs()
	_fade.color = Ink.NIGHT
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer("Fade", 40).add_child(_fade)
	if not Crew.wanted().is_empty():
		var crew: Node = Crew.new()
		crew.app = self
		crew.name = "Crew"
		add_child(crew)
	_switch("battle")


func _exit_tree() -> void:
	Cast.close()


func _layer(name_: String, index: int) -> CanvasLayer:
	var l: CanvasLayer = CanvasLayer.new()
	l.name = name_
	l.layer = index
	add_child(l)
	return l


func _build_tabs() -> void:
	_bar.name = "Tabs"
	_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_layer("Showcase", 30).add_child(_bar)
	for d: Array in TABS:
		var b: Tap = Tap.make(Tap.Look.TAB, d[1], "", 32)
		b.inset = Vector4(0, 0, 0, 48)
		b.pressed.connect(show_screen.bind(d[0]))
		_bar.add_child(b)
		tabs[d[0]] = b
	fold = Tap.make(Tap.Look.TAB, "", "up", 28)
	fold.inset = Vector4(8, 0, 8, 48)
	fold.pressed.connect(func() -> void: set_folded(not folded))
	_bar.add_child(fold)
	sample = Tap.make(Tap.Look.TAB, "局面", "next", 28)
	sample.inset = Vector4(0, 0, 0, 48)
	sample.pressed.connect(func() -> void: battle.show_case(battle.case_index + 1))
	_bar.add_child(sample)
	_bar.resized.connect(_seat)
	_seat()


## Showcase furniture only: a real chapter would not carry these tabs.
func _seat() -> void:
	var w: float = 148.0
	var whole: float = w * 4.0 + 112.0 + (148.0 if current == "battle" else 0.0)
	var x: float = (_bar.size.x - whole) * 0.5
	if folded:
		fold.place(Rect2((_bar.size.x - 112.0) * 0.5, 0.0, 112.0, 112.0))
	else:
		for d: Array in TABS:
			tabs[d[0]].place(Rect2(x, 0.0, w, 112.0))
			x += w
		sample.place(Rect2(x, 0.0, 148.0, 112.0))
		if current == "battle":
			x += 148.0
		fold.place(Rect2(x, 0.0, 112.0, 112.0))
	for b: Tap in tabs.values():
		b.visible = not folded
	sample.visible = not folded and current == "battle"
	fold.symbol = "down" if folded else "up"
	fold.queue_redraw()


func set_folded(on: bool) -> void:
	folded = on
	_seat()


func show_screen(where: String) -> void:
	if where == current or _next != "":
		return
	_begin = where == "march"                    # sent out from the camp or the map: the chapter from its first turn
	_next = "battle" if _begin else where


func _switch(where: String) -> void:
	if current != "":
		screens[current].close()
	current = where
	screens[where].open()
	if _begin:
		_begin = false
		battle.begin()
	for k: String in tabs:
		tabs[k].set_lit(k == where)
	_seat()


func _process(delta: float) -> void:
	if Cast.pump():
		base.pictures_arrived()
	if _next != "":
		_fade_k = minf(1.0, _fade_k + delta * 7.0)
		if _fade_k >= 1.0:
			_switch(_next)
			_next = ""
	elif _fade_k > 0.0:
		_fade_k = maxf(0.0, _fade_k - minf(delta, 0.05) * 4.0)
	_fade.visible = _fade_k > 0.0
	_fade.color.a = _fade_k


func _input(event: InputEvent) -> void:
	var e: InputEventKey = event as InputEventKey
	if e == null or not e.pressed or e.echo or current == "":
		return
	var used: bool = true
	match e.keycode:
		KEY_1, KEY_F1: show_screen("battle")
		KEY_2, KEY_F2: show_screen("base")
		KEY_3, KEY_F3: show_screen("talk")
		KEY_4, KEY_F4: show_screen("chart")
		KEY_H: set_folded(not folded)
		KEY_N:
			if current == "battle":
				battle.show_case(battle.case_index + 1)
		_:
			used = screens[current].key(e)
	if used:
		get_viewport().set_input_as_handled()
