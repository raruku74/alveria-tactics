class_name BattleCutin
extends Control

## Critical cut-ins. Runs one of three stagings on its own clock (hit stop and slow motion of the world do not
## bend it) and tells the director how long it still takes until the blow has to land.

const NAMES: Dictionary = {"A": "一閃", "B": "黄昏の一幕", "C": "斬鉄"}

var pattern: String = "C"
var pace: float = 1.0              ## fast-forward, or slow playback in the preview
var low_spec: bool = false
var track: Callable                ## -> [attacker, target] on the canvas, asked every frame
var _shows: Dictionary[String, CutinPattern] = {}
var _show: CutinPattern
var _t: float = -1.0
var _age: float = -1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_shows = {"A": CutinSlit.new(), "B": CutinDusk.new(), "C": CutinSeverance.new()}
	for key: String in _shows:
		_shows[key].visible = false
		add_child(_shows[key])


func start(hero: BattleHero, tracker: Callable) -> void:
	stop()
	track = tracker
	_show = _shows[pattern]
	_show.low_spec = low_spec
	_aim()
	_show.open(hero)
	_show.pose(0.0)
	_show.visible = true
	_t = 0.0


func stop() -> void:
	if _show != null:
		_show.visible = false
	_show = null
	_t = -1.0
	_age = -1.0


func active() -> bool:
	return _show != null


## Seconds of cut-in left before the blow (0 when nothing plays).
func time_left() -> float:
	return 0.0 if _show == null or _age >= 0.0 else maxf(0.0, _show.contact() - _t)


## The blow has landed: swap the picture for its echo over the board.
func strike() -> void:
	if _show != null and _age < 0.0:
		_aim()
		_age = 0.0
		_show.strike(0.0)


## 0..1: how far panel, cards and markers have stepped back.
func veil() -> float:
	return 0.0 if _show == null else _show.veil(_t if _age < 0.0 else _show.contact() + _age)


func board_x() -> float:
	return -1.0 if _show == null or _age >= 0.0 else _show.board_x(_t)


func world_speed() -> float:
	return 1.0 if _show == null or _age >= 0.0 else _show.world_speed(_t)


func _aim() -> void:
	var at: Array = track.call()
	_show.actor = at[0]
	_show.mark = at[1]


func _process(delta: float) -> void:
	if _show == null:
		return
	var real: float = minf(delta / maxf(Engine.time_scale, 0.001), 0.05) * pace
	if _age >= 0.0:
		_age += real
		if _age >= _show.tail():
			stop()
		else:
			_show.strike(_age)
		return
	_t += real
	_aim()
	_show.pose(minf(_t, _show.contact()))
	if _t > _show.contact() + 0.6:  # nobody struck (cancelled by hand): never leave the screen covered
		stop()


## Shader compilation, textures and glyphs on the loading frames instead of the first critical.
func warm_up(heroes: Array[BattleHero]) -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(480, 270)
	vp.size_2d_override = Vector2i(1920, 1080)
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	track = func() -> Array: return [Vector2(800, 600), Vector2(900, 600)]
	for hero: BattleHero in heroes:
		for script: GDScript in [CutinSlit, CutinDusk, CutinSeverance]:
			var p: CutinPattern = script.new()
			vp.add_child(p)
			p.actor = Vector2(800, 600)
			p.mark = Vector2(900, 600)
			p.open(hero)
			p.pose(0.60 if script == CutinDusk else 0.43)
		await RenderingServer.frame_post_draw
		for c: Node in vp.get_children():
			c.queue_free()
	vp.queue_free()
