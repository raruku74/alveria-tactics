extends Node
## MAP_V8, a harbour town early in the morning after rain: one battle in native HD-2D, two wagons to bring to the pier in time, a drawbridge
## that opens the short way for everybody. The rules are scripts/core/battle.gd with data/units_map_v8_conquest.json (the hard battle, ten
## turns) or data/units_map_v8.json (the usual one, twelve): --conquest, --normal, or the settings. Checks and captures: dev/crew.gd.

const Ink := preload("res://scenes/map_v8_hd2d/kit/ink.gd")
const Cast := preload("res://scenes/map_v8_hd2d/kit/cast.gd")
const Options := preload("res://scenes/map_v8_hd2d/kit/options.gd")
const Sound := preload("res://scenes/map_v8_hd2d/kit/sound.gd")
const BattleScreen := preload("res://scenes/map_v8_hd2d/screens/battle.gd")
const Settings := preload("res://scenes/map_v8_hd2d/screens/settings.gd")
const Bank := preload("res://scenes/map_v8_hd2d/field/play/bank.gd")
const Kit := preload("res://scenes/map_v8_hd2d/field/world/kit.gd")
const Crew := preload("res://scenes/map_v8_hd2d/dev/crew.gd")

var battle: BattleScreen
var settings: Settings
var loaded: bool = false
var uncapped: bool = false                   ## measurements run free
var _fade: ColorRect = ColorRect.new()
var _wait: Label = Label.new()
var _fade_k: float = 1.0


func _ready() -> void:
	var asked: Dictionary = Crew.wanted()
	Options.keep = asked.is_empty()
	Options.open()
	uncapped = not asked.is_empty()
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
	battle = BattleScreen.new()
	if not asked.is_empty():                     # checks never touch the player's own battle
		battle.slot = "user://map_v8_hd2d_check_%s.bin" % str(asked.get("slot", OS.get_process_id()))
	battle.conquest = Options.conquest
	battle.dock(self)
	battle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer("BattleHud", 15).add_child(battle)        # above the field and its numbers, below its cut-ins
	settings = Settings.new()
	settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings.in_battle = true
	_layer("System", 30).add_child(settings)
	settings.changed.connect(apply_options)
	settings.restart.connect(battle.begin)
	settings.war.connect(battle.change_war)
	apply_options()
	battle._wake(true)
	await battle.scene.rehearse()
	battle.open()
	if battle.resumable():
		battle.carry_on()
	else:
		battle.begin()
	loaded = true
	_wait.visible = false


func apply_options() -> void:
	Engine.max_fps = 0 if uncapped else Options.fps
	Sound.volume("BGM", Options.bgm)
	Sound.volume("SE", Options.se)
	Sound.volume("UI", Options.se)
	battle.scene.apply_options()


func _exit_tree() -> void:
	Cast.close()
	Bank._cache.clear()
	Kit.close()


func _layer(name_: String, index: int) -> CanvasLayer:
	var l: CanvasLayer = CanvasLayer.new()
	l.name = name_
	l.layer = index
	add_child(l)
	return l


func _process(delta: float) -> void:
	Cast.pump()
	if loaded and _fade_k > 0.0:
		_fade_k = maxf(0.0, _fade_k - minf(delta, 0.05) * 3.0)
		_fade.visible = _fade_k > 0.0
		_fade.color.a = _fade_k


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and loaded:       # the back gesture of a phone
		var e: InputEventKey = InputEventKey.new()
		e.keycode = KEY_ESCAPE
		if not settings.key(e):
			battle.key(e)


func _input(event: InputEvent) -> void:
	var e: InputEventKey = event as InputEventKey
	if e == null or not e.pressed or e.echo or not loaded:
		return
	if settings.key(e) or battle.key(e):
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_O:
		settings.open()
		get_viewport().set_input_as_handled()
