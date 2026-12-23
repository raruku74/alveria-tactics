extends Node
## Test range for the two Claude effects. 1 / 2 cast, L Low-Spec, S slow motion, H hide the panel.
const Stage := preload("res://scenes/vfx_lab_claude/canal_stage.gd")
const Director := preload("res://scripts/vfx_claude/cast_director.gd")
const Dock := preload("res://scenes/vfx_lab_claude/lab_dock.gd")
const SLOTS: Array[StringName] = [&"blizzard", &"silver_pierce"]
const SLOW: float = 0.35

@onready var stage: Stage = $PixelGrid/Canal
@onready var post: HD2DPostProcessor = $HD2DPostProcessor
var fx: Director = Director.new()
var dock: Dock = Dock.new()
var _posed: String


func _ready() -> void:
	post.bind_source_viewport($PixelGrid)
	stage.build(post)
	stage.add_child(fx)
	fx.bind(post, {"environment": stage.environment, "key": stage.moon, "frost": [stage.water, stage.rime]})
	fx.sampled.connect(_pose)
	fx.reset_pose.connect(_release)
	for id: StringName in [SLOTS[1], SLOTS[0]]:
		stage.show_set(id)
		fx.prepare(id, stage.caster, stage.target, options(id))
	add_child(dock)
	dock.action.connect(activate)
	if not OS.get_cmdline_user_args().is_empty():
		var review: Node = preload("res://scenes/vfx_lab_claude/lab_review.gd").new()
		add_child(review)
		review.run.call_deferred(self)


func options(id: StringName) -> Dictionary:
	var out: Dictionary = {"height_at": stage.height_at, "px": 1.0 / float(Stage.SETS[id].ppm)}
	if id == &"silver_pierce":
		out.strike_delay = stage.celia.hit_time()
		out.sheet = stage.celia.clips.attack
	else:
		out.lanterns = [Vector4(1.83, 1.03, -1.55, 1.7), Vector4(-1.83, 1.03, -1.55, 1.7)]
	return out


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1, KEY_KP_1: activate(0)
		KEY_2, KEY_KP_2: activate(1)
		KEY_L: activate(2)
		KEY_S: activate(3)
		KEY_H: dock.visible = not dock.visible
		_: return
	get_viewport().set_input_as_handled()


func activate(index: int) -> void:
	match index:
		0, 1: fire(SLOTS[index])
		2: fx.low_spec = not fx.low_spec
		3: fx.speed = SLOW if fx.speed == 1.0 else 1.0
	dock.light(2, fx.low_spec)
	dock.light(3, fx.speed != 1.0)


func fire(id: StringName) -> bool:
	fx.cancel()
	stage.show_set(id)
	stage.set_rime(id == &"blizzard")
	return fx.play(id, stage.caster, stage.target, options(id))


func _pose() -> void:
	var cast: Director.Cast = fx.cast
	var clip: Dictionary = stage.hero.clips[cast.caster_clip]
	var frame: int = int(cast.get_meta("frame")) if cast.caster_clip == &"attack" else int(fx.local_time * float(clip.fps)) % int(clip.count)
	var pose: String = "%s%d" % [cast.caster_clip, frame]
	if pose != _posed:
		_posed = pose
		stage.hero.play(cast.caster_clip, (frame + 0.01) / float(clip.fps))
	stage.hero.speed = 0.0
	stage.hero.position = stage.caster + cast.caster_offset
	stage.hero.set_nudge(cast.caster_nudge)
	stage.hero.set_flash(cast.caster_flash)
	stage.foe.position = stage.target + cast.target_offset
	stage.foe.set_flash(cast.target_flash)
	# During a hold only the enemy trembles, one pixel either way.
	var sway: float = 0.0
	if fx.holding >= 0.0:
		sway = 1.0 if int(fx.holding * 60.0 / 2.0) % 2 == 0 else -1.0
	stage.foe.set_nudge(Vector2(sway * cast.target_sway, 0))
	stage.foe.speed = 0.0 if fx.holding >= 0.0 or fx.local_time > cast.contact - 0.3 and fx.local_time < cast.contact + 0.9 else 1.0
	stage.set_lamps(cast.lamps)
	post.scroll_px = stage.frame(cast.framing)


func _release() -> void:
	_posed = ""
	stage.set_lamps(1.0)
	stage.set_rime(false)
	stage.hero.position = stage.caster
	stage.foe.position = stage.target
	for actor: DioramaUnitSprite in [stage.hero, stage.foe]:
		actor.set_nudge(Vector2.ZERO)
		actor.set_flash(Color(1, 1, 1, 0))
		actor.play("idle")
	post.scroll_px = stage.frame(Vector2.ZERO)
