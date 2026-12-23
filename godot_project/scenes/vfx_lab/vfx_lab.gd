extends Node

const Terrace := preload("res://scenes/vfx_lab/terrace.gd")
const Player := preload("res://scripts/vfx/vfx_player.gd")
const Dock := preload("res://scenes/vfx_lab/controls.gd")
const Review := preload("res://scenes/vfx_lab/review.gd")
const SLOTS: Array[StringName] = [&"thunderstorm", &"crimson_slash"]
const BATCH: Array[StringName] = [
	&"sword_slash", &"lance_thrust", &"axe_cleave", &"bow_shot", &"shuriken_throw",
	&"brawl_combo", &"lance_throw", &"axe_throw", &"weapon_break",
]
const Mount := preload("res://scripts/vfx/mount_profile.gd")
const HEIGHTS: Array[float] = [0.0, 0.5, 1.0, -1.0, -0.5]
const ACTORS: Dictionary[StringName, StringName] = {
	&"lance_thrust": &"celia", &"lance_throw": &"celia",
	&"axe_cleave": &"bern", &"axe_throw": &"bern", &"bow_shot": &"lutz",
}

@onready var room: Terrace = $PixelGrid/Terrace
@onready var post: HD2DPostProcessor = $HD2DPostProcessor
var player: Player = Player.new()
var dock: Dock = Dock.new()
var attack_frame: int = -1
var _last_pose: int = -1
var mount: StringName = &"infantry"
var distance: int = 2
var rise: float = 0.0
var selected: StringName = &""
var _shield: bool


func _ready() -> void:
	post.bind_source_viewport($PixelGrid)
	room.build(post)
	room.add_child(player)
	player.bind(post, room.environment, room.moon)
	var choices: Dictionary = {}
	for id: StringName in SLOTS:
		choices[id] = Player.CATALOG.effects[id]
	for id: StringName in BATCH:
		choices[id] = Player.CATALOG.effects[id]
	# Keep the original two warm casts resident. Geometry for basic attacks is cheap.
	player.prepare(&"weapon_break", Terrace.CASTER, Terrace.TARGET)
	for id: StringName in SLOTS:
		player.prepare(id, Terrace.CASTER, Terrace.TARGET)
	player.sampled.connect(_pose)
	player.reset_pose.connect(_release)
	add_child(dock)
	dock.action.connect(_activate)
	dock.setup(choices)
	_status()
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
		KEY_3, KEY_KP_3: _activate(4)
		KEY_4, KEY_KP_4: _activate(5)
		KEY_5, KEY_KP_5: _activate(6)
		KEY_6, KEY_KP_6: _activate(7)
		KEY_7, KEY_KP_7: _activate(8)
		KEY_8, KEY_KP_8: _activate(9)
		KEY_9, KEY_KP_9: _activate(10)
		KEY_0, KEY_KP_0: _activate(11)
		KEY_B: fire(&"weapon_break", key.shift_pressed)
		KEY_M: _activate(13)
		KEY_D: _activate(14)
		KEY_Y: _activate(15)
		KEY_Q: configure(&"infantry", distance, rise)
		KEY_W: configure(&"cavalry", distance, rise)
		KEY_E: configure(&"pegasus", distance, rise)
		KEY_R: configure(&"wyvern", distance, rise)
		KEY_SPACE: fire(&"sword_slash" if selected == &"" else selected, _shield)
		KEY_ESCAPE: player.cancel()
		KEY_H: dock.visible = not dock.visible
		_: return
	get_viewport().set_input_as_handled()


func _activate(index: int) -> void:
	match index:
		0, 1: fire(SLOTS[index])
		2: player.low_spec = not player.low_spec
		3: player.speed = 0.35 if player.speed == 1.0 else 1.0
		13: configure(Mount.TYPES[(Mount.TYPES.find(mount) + 1) % Mount.TYPES.size()], distance, rise)
		14: configure(mount, distance % 4 + 1, rise)
		15: configure(mount, distance, HEIGHTS[(HEIGHTS.find(rise) + 1) % HEIGHTS.size()])
		_: fire(BATCH[index - 4])
	_status()


func _status() -> void:
	dock.toggle(2, player.low_spec)
	dock.toggle(3, player.speed != 1.0)
	dock.settings(Mount.TYPES.find(mount), distance, rise, selected)


func configure(profile: StringName, tiles: int, elevation: float) -> void:
	player.cancel()
	mount = profile
	distance = tiles
	rise = elevation
	_arrange()
	_status()


func _arrange() -> void:
	var original: bool = (selected in SLOTS or selected == &"") and distance == 2 and rise == 0.0
	var air: bool = mount in [&"pegasus", &"wyvern"] and selected in BATCH and selected != &"weapon_break"
	room.arrange(ACTORS.get(selected, &"elias"), distance, rise, original, air)


func fire(id: StringName, shield: bool = false) -> void:
	player.cancel()
	selected = id
	_shield = shield
	_arrange()
	player.play(id, room.caster, room.target, {
		"strike_delay": room.hero.hit_time(), "mount_type": mount, "shield_break": shield,
	})
	_status()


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
	room.hero.position = room.caster + player.sequence.caster_offset
	room.ground_shadow(player.sequence.caster_offset.y)
	room.hero.set_flash(Color(player.cue.accent, player.sequence.caster_flash))
	room.dummy.speed = 0.0
	room.dummy.position = room.target + player.target_offset
	room.dummy.set_flash(Color(1, 1, 1, player.target_flash))


func _release() -> void:
	_last_pose = -1
	attack_frame = -1
	room.hero.position = room.caster
	room.dummy.position = room.target
	room.ground_shadow(0.0)
	for actor: DioramaUnitSprite in [room.hero, room.dummy]:
		actor.set_flash(Color(1, 1, 1, 0))
		actor.play("idle")
