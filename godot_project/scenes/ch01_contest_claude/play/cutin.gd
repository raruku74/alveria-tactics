extends Control
## Plan B "a scene at dusk", retimed: the same picture as the approved cut-in, played in 0.70 s instead of 0.95 s,
## so a critical never stops the battle. Runs on real time; hit stop and slow motion do not bend it.

const RATE: float = 0.95 / 0.70

var low_spec: bool = false
var track: Callable                ## -> [attacker, target] in canvas pixels
var _show: CutinDusk
var _t: float = -1.0
var _age: float = -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	_show = CutinDusk.new()
	_show.visible = false
	add_child(_show)


func start(hero: BattleHero, tracker: Callable) -> void:
	stop()
	track = tracker
	_show.low_spec = low_spec
	_aim()
	_show.open(hero)
	_show.pose(0.0)
	_show.visible = true
	_t = 0.0


func stop() -> void:
	_show.visible = false
	_t = -1.0
	_age = -1.0


func active() -> bool:
	return _t >= 0.0


func time_left() -> float:
	return 0.0 if _t < 0.0 or _age >= 0.0 else maxf(0.0, (_show.contact() - _t) / RATE)


func strike() -> void:
	if _t >= 0.0 and _age < 0.0:
		_aim()
		_age = 0.0
		_show.strike(0.0)


func veil() -> float:
	return 0.0 if _t < 0.0 else _show.veil(_t if _age < 0.0 else _show.contact() + _age)


func board_x() -> float:
	return -1.0 if _t < 0.0 or _age >= 0.0 else _show.board_x(_t)


func world_speed() -> float:
	return 1.0 if _t < 0.0 or _age >= 0.0 else _show.world_speed(_t)


func _aim() -> void:
	var at: Array = track.call()
	_show.actor = at[0]
	_show.mark = at[1]


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	var real: float = minf(delta / maxf(Engine.time_scale, 0.001), 0.05) * RATE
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
	if _t > _show.contact() + 1.0:
		stop()


## Draws one hidden frame of the staging while loading, so the first critical does not stall.
func warm_up(hero: BattleHero) -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(480, 270)
	vp.size_2d_override = Vector2i(1920, 1080)
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var p: CutinDusk = CutinDusk.new()
	vp.add_child(p)
	p.actor = Vector2(800, 600)
	p.mark = Vector2(900, 600)
	p.open(hero)
	p.pose(0.60)
	await RenderingServer.frame_post_draw
	vp.queue_free()
