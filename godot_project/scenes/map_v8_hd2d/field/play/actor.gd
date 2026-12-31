extends Node3D
## One fighter on the board: pixel card lit by the stage, sun shadow, contact shade, afterimages, and the values its
## markers show. shown_* follows the animation; the rules engine is never written to.

signal hit_frame

const Kit := preload("res://scenes/map_v8_hd2d/field/world/kit.gd")
const Bank := preload("res://scenes/map_v8_hd2d/field/play/bank.gd")
const BODY: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/actor.gdshader")
const HIDDEN: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/actor_hidden.gdshader")
const CONTACT: Shader = preload("res://scenes/map_v8_hd2d/field/shaders/contact.gdshader")
const PX: float = 1.02 / 64.0
const FEET: float = 4.0
const L_ACTOR: int = 4
const FILL: float = 0.74
const SHADE_LIFT: float = 0.55
const L_OVERLAY: int = 2
const ALLY: Color = Color(0.30, 0.76, 1.0)      ## the shapes behind a house
const FOE: Color = Color(1.0, 0.27, 0.10)

var id: String
var who: String                    ## sprite set
var team: String
var title: String
var is_boss: bool = false
var max_hp: int = 1
var max_shields: int = 0
var tile: Vector2i
var family: String = ""

var shown_hp: float = 1.0
var shown_shields: int = 0
var shown_broken: bool = false
var shown_acted: bool = false
var shown_charge: bool = false     ## the ultimate has been announced
var alive: bool = true

var clip: String = ""
var speed: float = 1.0
var sink: float = 0.0:
	set(v):
		sink = v
		_both("sink_px", roundf(v))
		_contact.visible = v < 1.0 and _solid
var facing_left: bool = false:
	set(v):
		facing_left = v
		_both("flip_h", v)
		_caster.flip_h = v
var lift: float = 0.0:             ## metres above the ground while leaping
	set(v):
		lift = v
		_seat()
		_contact.scale = Vector3.ONE * clampf(1.0 - v * 0.35, 0.4, 1.0)
var shift: Vector3 = Vector3.ZERO: ## lunge, recoil or leap away from the tile it stands on
	set(v):
		shift = v
		_seat()

var _clips: Dictionary
var _card: Node3D = Node3D.new()
var _body: MeshInstance3D = MeshInstance3D.new()
var _mat: ShaderMaterial
var _veil: ShaderMaterial = ShaderMaterial.new()
var _caster: Sprite3D = Sprite3D.new()
var _contact: MeshInstance3D = MeshInstance3D.new()
var _time: float = 0.0
var _frame: int = -1
var _solid: bool = true
var _told: bool = false
var masked: float = 0.0            ## 1 = a house stands in front, open or not: ring and life bar are drawn stronger
var loud: float = 0.0              ## 1 = and it is whole: the shape shines through


func setup(unit: RefCounted, sprite: String) -> void:
	id = unit.id
	name = id.to_pascal_case()
	who = sprite
	team = unit.team
	title = str(unit.title).replace("(仮)", "")
	max_hp = int(unit.stats.hp)
	max_shields = unit.max_shields
	is_boss = max_shields > 0
	_clips = Bank.clips(who)
	var pr: Array = Kit.stage["probe"]
	var sun: Vector3 = Kit.vec(Kit.stage["sun_dir"])
	var to_sun: Vector3 = -Vector3(sun.x, 0.0, sun.z).normalized()
	_mat = Kit.make(BODY, {"probe_tex": load("res://scenes/map_v8_hd2d/res/probe.res"), "probe_rect": Vector4(pr[0], pr[1], pr[2], pr[3])})
	_veil.shader = HIDDEN
	_veil.set_shader_parameter("tone", ALLY if team == "player" else FOE)
	_veil.render_priority = 3
	_mat.next_pass = _veil
	_both("to_sun", to_sun)
	_both("metres_per_px", PX)
	_both("feet_px", FEET)
	_body.mesh = QuadMesh.new()
	_body.material_override = _mat
	_body.extra_cull_margin = 2.0
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.layers = L_ACTOR
	add_child(_card)
	_card.add_child(_body)
	_caster.pixel_size = PX
	_caster.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_caster.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_caster.layers = L_OVERLAY
	_caster.rotation.y = atan2(sun.x, sun.z)
	add_child(_caster)
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(0.80, 0.56) if not is_boss else Vector2(1.02, 0.72)
	_contact.mesh = quad
	var shade: ShaderMaterial = ShaderMaterial.new()
	shade.shader = CONTACT
	shade.render_priority = -5
	_contact.material_override = shade
	_contact.layers = L_OVERLAY
	_contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_contact)
	lift = 0.0
	play("idle", float(hash(id) % 100) * 0.02)


func play(name_: String, offset: float = 0.0) -> void:
	clip = name_ if _clips.has(name_) else "attack"
	speed = 1.0
	_time = offset
	_frame = -1
	_told = false
	var c: Dictionary = _clips[clip]
	_both("albedo_tex", c["tex"])
	_both("sheet_cells", Vector2(float(c["cells"]), 1.0))
	_both("cell_px", Vector2(float(c["w"]), 64.0))
	_caster.texture = c["tex"]
	_caster.frame = 0
	_caster.hframes = int(c["cells"])
	_show()


func _process(delta: float) -> void:
	_time += delta * speed
	_show()


func _show() -> void:
	var c: Dictionary = _clips[clip]
	var times: PackedFloat32Array = c["times"]
	var whole: float = length(clip)
	var t: float = fmod(_time, whole) if c["loop"] else _time
	var i: int = 0
	while i < times.size() - 1 and t >= times[i]:
		t -= times[i]
		i += 1
	if i != _frame:
		_frame = i
		_both("frame", i)
		_caster.frame = i
		if not _told and not c["loop"] and i >= int(c["hit"]):
			_told = true
			hit_frame.emit()


func length(name_: String) -> float:
	var n: float = 0.0
	for t: float in (_clips[name_]["times"] as PackedFloat32Array):
		n += t
	return n


## Seconds from the start of a clip to one of its marks ("hit" or "release").
func mark(mark_name: String, name_: String = "attack") -> float:
	var c: Dictionary = _clips[name_]
	var n: float = 0.0
	for i: int in range(int(c[mark_name])):
		n += (c["times"] as PackedFloat32Array)[i]
	return n


func _seat() -> void:
	var o: Vector3 = shift + Vector3(0.0, lift, 0.0)
	_card.position = o
	_caster.position = o + Vector3(0.0, (32.0 - FEET) * PX, 0.0)
	_contact.position = Vector3(shift.x, 0.022, shift.z)


func has_clip(name_: String) -> bool:
	return _clips.has(name_)


func chest() -> Vector3:
	return position + shift + Vector3(0.0, 0.46 + lift - sink * PX, 0.0)


## Pixels of the world picture that one texel of this figure covers.
func texel_on(camera: Camera3D) -> float:
	var deep: float = (_card.global_position - camera.global_position).dot(-camera.global_basis.z)
	return float(camera.get_viewport().size.y) * 0.5 / (tan(deg_to_rad(camera.fov) * 0.5) * maxf(deep, 0.1)) * PX


## Is this world-viewport pixel on an opaque texel of the figure? Mirrors the vertex shader exactly.
func covers(px: Vector2, camera: Camera3D) -> bool:
	var c: Dictionary = _clips[clip]
	var d: Vector2 = (px - camera.unproject_position(_card.global_position)) / texel_on(camera)
	var w: float = float(c["w"])
	var cell: Vector2 = Vector2(d.x + w * 0.5, 64.0 + d.y - FEET - roundf(sink))
	if cell.x < 0.0 or cell.x >= w or cell.y < 0.0 or cell.y >= 64.0 - FEET - roundf(sink):
		return false
	if facing_left:
		cell.x = w - 1.0 - floorf(cell.x)
	if not c.has("img"):
		var img: Image = (c["tex"] as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		c["img"] = img
	return (c["img"] as Image).get_pixel(int(cell.x) + maxi(_frame, 0) * int(w), int(cell.y)).a > 0.5


func set_spent(on: bool) -> void:
	_mat.set_shader_parameter("spent", 1.0 if on else 0.0)


func set_masked(on: bool, shut: float) -> void:
	var to: float = 1.0 if on else 0.0
	if masked != to:
		masked = move_toward(masked, to, get_process_delta_time() / 0.25)
		_mat.set_shader_parameter("self_fill", FILL + SHADE_LIFT * masked)     # houses throw shadows on whoever stands behind them
	if not is_equal_approx(shut, loud):
		loud = shut
		_veil.set_shader_parameter("loud", loud)


func set_share(k: float) -> void:
	_mat.set_shader_parameter("dusk_share", k)


func set_thin(k: float) -> void:
	_mat.set_shader_parameter("thin", k)


func set_flash(color: Color) -> void:
	_mat.set_shader_parameter("flash", color)


func set_edge(color: Color) -> void:
	_mat.set_shader_parameter("edge", color)


func set_nudge(px: Vector2) -> void:
	_both("nudge_px", px)


## Texels the head moves to the right of the screen.
func set_lean(texels: float) -> void:
	_both("lean", texels)


func set_dissolve(k: float) -> void:
	_mat.set_shader_parameter("dissolve", k)
	_solid = k < 0.35
	_veil.set_shader_parameter("tone", Color(ALLY if team == "player" else FOE, 1.0 if k <= 0.0 else 0.0))
	_contact.visible = _solid and sink < 1.0
	_caster.visible = _solid


## Leaves a fading copy of the present frame behind.
func afterimage(color: Color, seconds: float) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _body.mesh
	mi.layers = L_OVERLAY
	mi.extra_cull_margin = 2.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m: ShaderMaterial = _mat.duplicate() as ShaderMaterial
	m.next_pass = null
	m.set_shader_parameter("ghost_color", color)
	m.set_shader_parameter("ghost", 0.35)
	mi.material_override = m
	get_parent().add_child(mi)
	mi.global_position = _card.global_position - get_viewport().get_camera_3d().global_basis.z * 0.12   # behind the body
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("ghost", k), 0.35, 1.0, seconds)
	tw.tween_callback(mi.queue_free)


## Jumps to a snapshot without animation.
func sync(state: Dictionary, ground: RefCounted, weapon_family: String) -> void:
	tile = state["pos"]
	alive = str(state["lost"]) == "" and int(state["hp"]) > 0
	visible = alive
	position = ground.stand(tile)
	lift = 0.0
	shift = Vector3.ZERO
	sink = ground.sink(tile)
	shown_hp = float(state["hp"])
	shown_shields = int(state["shields"])
	shown_broken = int(state["broken"]) > 0
	shown_acted = bool(state["acted"]) and team == "player"
	shown_charge = not (state["stance"] as Dictionary).is_empty()
	family = weapon_family
	set_spent(shown_acted)
	set_flash(Color(1, 1, 1, 0))
	set_nudge(Vector2.ZERO)
	set_lean(0.0)
	set_thin(0.0)
	set_dissolve(0.0)
	if clip != "idle":
		play("idle", _time)
	speed = 1.0


func _both(param: StringName, value: Variant) -> void:
	_mat.set_shader_parameter(param, value)
	_veil.set_shader_parameter(param, value)


func _exit_tree() -> void:
	if _mat != null:
		Kit.forget(_mat)
