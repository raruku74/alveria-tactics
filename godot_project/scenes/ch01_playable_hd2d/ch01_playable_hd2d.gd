extends Node
## Chapter 1 from beginning to end: the old map tells where we are, two of the six talk, the camp prepares, the battle of
## the Drowned Cathedral is fought in native HD-2D, victory leads back to the camp. Launch options are in dev/crew.gd.

const Ink := preload("res://scenes/ch01_playable_hd2d/kit/ink.gd")
const Cast := preload("res://scenes/ch01_playable_hd2d/kit/cast.gd")
const Options := preload("res://scenes/ch01_playable_hd2d/kit/options.gd")
const Sound := preload("res://scenes/ch01_playable_hd2d/kit/sound.gd")
const BattleScreen := preload("res://scenes/ch01_playable_hd2d/screens/battle.gd")
const BaseScreen := preload("res://scenes/ch01_playable_hd2d/screens/base.gd")
const TalkScreen := preload("res://scenes/ch01_playable_hd2d/screens/talk.gd")
const ChartScreen := preload("res://scenes/ch01_playable_hd2d/screens/chart.gd")
const Link := preload("res://scenes/ch01_playable_hd2d/kit/link.gd")
const Settings := preload("res://scenes/ch01_playable_hd2d/screens/settings.gd")
const Crew := preload("res://scenes/ch01_playable_hd2d/dev/crew.gd")
const Battle := preload("res://scripts/core/battle.gd")
const SHEET: String = "res://scenes/ch01_playable_hd2d/data/chapter_screens.json"
const CHAPTER: String = "res://scenes/ch01_playable_hd2d/field/data/chapter.json"

var link: Link = Link.new()              ## the campaign: people, money, belongings
var battle: BattleScreen
var base: BaseScreen
var talk: TalkScreen
var chart: ChartScreen
var settings: Settings
var screens: Dictionary = {}
var current: String = ""
var loaded: bool = false
var uncapped: bool = false                   ## measurements run free
var _fade: ColorRect = ColorRect.new()
var _wait: Label = Label.new()
var _fade_k: float = 1.0
var _next: String = ""
var _anew: bool = false                      ## the record has just been cleared: the old map opens as at the first start
var _won: bool = false                       ## the chapter has been finished in this sitting


func _ready() -> void:
	var asked: Dictionary = Crew.wanted()
	Options.keep = asked.is_empty()
	Options.open()
	uncapped = asked.has("bench") or asked.has("shots")
	Ink.open()
	Cast.open()
	get_tree().quit_on_go_back = false
	add_child(Sound.new())
	_fade.color = Ink.NIGHT
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer("Fade", 40).add_child(_fade)
	_wait.text = "読み込み中"
	_wait.add_theme_font_override("font", Ink.serif)
	_wait.add_theme_font_size_override("font_size", 40)
	_wait.add_theme_color_override("font_color", Ink.GOLD)
	_wait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wait.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fade.add_child(_wait)
	if not asked.is_empty():
		var crew: Node = Crew.new()
		crew.app = self
		crew.name = "Crew"
		add_child(crew)
	for i: int in range(3):                      # the first picture appears before the long work begins
		await get_tree().process_frame
	await _build(asked)


func _build(asked: Dictionary) -> void:
	var sheet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SHEET))
	battle = BattleScreen.new()
	var mark: String = str(asked.get("slot", OS.get_process_id()))
	if asked.is_empty():
		link.open(sheet)
	else:
		link.open(sheet, "user://ch01_playable_hd2d_check_%s_campaign.json" % mark, int(asked.get("dice", "0")) if int(asked.get("dice", "0")) != 0 else 90127)
	battle.link = link
	base = BaseScreen.new()
	base.link = link
	base.sheet = sheet
	var fresh: Battle = Battle.new(CHAPTER)        # the camp shows the very people the battle will field
	for id: String in BattleScreen.PARTY:
		base.party[BattleScreen.PARTY[id]] = fresh.state.units[id]
	talk = TalkScreen.new()
	talk.talks = sheet["talks"]
	chart = ChartScreen.new()
	chart.plan = sheet["chart"]
	chart.link = link
	screens = {"battle": battle, "base": base, "talk": talk, "chart": chart}
	if not asked.is_empty():
		battle.slot = "user://ch01_playable_hd2d_check_%s.bin" % mark
	battle.dock(self)
	_layer("BattleHud", 15).add_child(battle)        # above the field and its numbers, below its cut-ins
	var pages: CanvasLayer = _layer("Pages", 20)
	for c: Control in [base, talk, chart]:
		pages.add_child(c)
	for k: String in screens:
		(screens[k] as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		screens[k].go.connect(show_screen)
		screens[k].close()
	settings = Settings.new()
	settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer("System", 30).add_child(settings)
	settings.changed.connect(apply_options)
	settings.restart.connect(func() -> void: battle.begin(true))
	settings.renew.connect(_renew)
	apply_options()
	battle._wake(true)
	await battle.scene.rehearse()
	battle._wake(false)
	chart.can_resume = battle.resumable()
	loaded = true
	_won = not link.camp.cleared.is_empty()
	_wait.visible = false
	_switch("chart")


func apply_options() -> void:
	Engine.max_fps = 0 if uncapped else Options.fps
	Sound.volume("BGM", Options.bgm)
	Sound.volume("SE", Options.se)
	Sound.volume("UI", Options.se)
	battle.scene.apply_options()


## The record starts over; a battle that waited belonged to the old one.
func _renew() -> void:
	link.renew()
	_won = false
	battle.forget()
	chart.can_resume = false
	base.press("roster")
	base.refresh()
	_anew = true
	show_screen("chart")


func _exit_tree() -> void:
	Cast.close()


func _layer(name_: String, index: int) -> CanvasLayer:
	var l: CanvasLayer = CanvasLayer.new()
	l.name = name_
	l.layer = index
	add_child(l)
	return l


## chart, talk, base; march = a new battle, resume = the one that was left.
func show_screen(where: String) -> void:
	if _next == "" and loaded:
		_next = where


func _switch(where: String) -> void:
	var from: String = current
	if current != "":
		screens[current].close()
	if from == "battle" and battle.scene.game.state.result == "victory":
		_won = true
	current = "battle" if where in ["march", "resume"] else where
	match where:
		"chart":
			chart.from_camp = from == "base" and not _anew
			_anew = false
			Sound.bgm("bgm_oldmap_narration")
		"talk":
			talk.story = from == "chart"
			if talk.story:
				talk.index = 0
			Sound.bgm("bgm_talk_somber" if talk.story or talk.index == 0 else "bgm_talk_daily")
		"base":
			Sound.bgm("bgm_camp" if _won else "bgm_sortie_prep")
	chart.can_resume = battle.resumable()
	screens[current].open()
	settings.in_battle = current == "battle"
	settings.in_camp = current == "base"
	match where:
		"march":
			battle.begin()
		"resume":
			battle.carry_on()


func _process(delta: float) -> void:
	if Cast.pump() and base != null:
		base.pictures_arrived()
	if not loaded:
		return
	if _next != "":
		_fade_k = minf(1.0, _fade_k + delta * 5.0)
		if _fade_k >= 1.0:
			_switch(_next)
			_next = ""
	elif _fade_k > 0.0:
		_fade_k = maxf(0.0, _fade_k - minf(delta, 0.05) * 3.0)
	_fade.visible = _fade_k > 0.0
	_fade.color.a = _fade_k


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and loaded:       # the back gesture of a phone
		var e: InputEventKey = InputEventKey.new()
		e.keycode = KEY_ESCAPE
		if not settings.key(e):
			screens[current].key(e)


func _input(event: InputEvent) -> void:
	var e: InputEventKey = event as InputEventKey
	if e == null or not e.pressed or e.echo or not loaded or current == "" or _next != "":
		return
	if settings.key(e) or (screens[current] as Control).call("key", e):
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_O:
		settings.open()
		get_viewport().set_input_as_handled()
