extends Node

const Terrace := preload("res://scenes/vfx_lab/terrace.gd")
const Player := preload("res://scripts/vfx/vfx_player.gd")
const Dock := preload("res://scenes/vfx_lab/controls.gd")
const Review := preload("res://scenes/vfx_lab/review.gd")
const SLOTS: Array[StringName] = [&"thunderstorm", &"crimson_slash"]

@onready var room: Terrace = $PixelGrid/Terrace
@onready var post: HD2DPostProcessor = $HD2DPostProcessor
var player: Player = Player.new()
var dock: Dock = Dock.new()
var attack_frame: int = -1
var _last_pose: int = -1


func _ready() -> void:
	post.bind_source_viewport($PixelGrid)
	room.build(post)
	room.add_child(player)
	player.bind(post, room.environment, room.moon)
	var choices: Dictionary = {}
	for id: StringName in SLOTS:
		choices[id] = Player.CATALOG.effects[id]
		player.prepare(id, Terrace.CASTER, Terrace.TARGET)
	player.sampled.connect(_pose)
	player.reset_pose.connect(_release)
	add_child(dock)
	dock.action.connect(_activate)
	dock.setup(choices)
	var review: Review = Review.new()
	if review.requested():
		add_child(review)
		review.run.call_deferred(self)
	else:
		review.free()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1, KEY_KP_1: _activate(0)
		KEY_2, KEY_KP_2: _activate(1)
		KEY_L: _activate(2)
		KEY_S: _activate(3)
		KEY_H: dock.visible = not dock.visible
		_: return
	get_viewport().set_input_as_handled()


func _activate(index: int) -> void:
	match index:
		0, 1: fire(SLOTS[index])
		2: player.low_spec = not player.low_spec
		3: player.speed = 0.35 if player.speed == 1.0 else 1.0
	dock.toggle(2, player.low_spec)
	dock.toggle(3, player.speed != 1.0)


func fire(id: StringName) -> void:
	player.play(id, Terrace.CASTER, Terrace.TARGET, {"strike_delay": room.hero.hit_time()})


func _pose() -> void:
	var t: float = player.local_time
	var hit: float = t - player.contact
	var clip: Dictionary = room.hero.clips["attack"]
	var fps: float = clip.fps
	# The art advances from frame zero at its native rate. The spell holds the wind-up pose.
	var attack_time: float = t - player.cue.windup if player.cue.sync_attack else maxf(hit, -1.0 / fps) + room.hero.hit_time()
	attack_frame = floori(attack_time * fps + 0.00001)
	if attack_frame < 0 or attack_frame >= int(clip.count):
		attack_frame = -1
	if attack_frame != _last_pose:
		room.hero.play("idle" if attack_frame < 0 else "attack", maxf(0.0, attack_frame / fps))
		_last_pose = attack_frame
	room.hero.speed = 0.0
	room.hero.position = Terrace.CASTER + player.sequence.caster_offset
	room.hero.set_flash(Color(player.cue.accent, player.sequence.caster_flash))
	room.dummy.speed = 0.0
	room.dummy.position = Terrace.TARGET + player.target_offset
	room.dummy.set_flash(Color(1, 1, 1, player.target_flash))


func _release() -> void:
	_last_pose = -1
	attack_frame = -1
	room.hero.position = Terrace.CASTER
	room.dummy.position = Terrace.TARGET
	for actor: DioramaUnitSprite in [room.hero, room.dummy]:
		actor.set_flash(Color(1, 1, 1, 0))
		actor.play("idle")
