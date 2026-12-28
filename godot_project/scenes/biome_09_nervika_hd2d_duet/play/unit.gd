extends Node3D
## One figure: a pixel sprite as an upright card, lit by the place where it stands (baked light at chest height, left and right), with its
## sun shadow, a contact shade, a coloured silhouette where something hides it, and a copy that the ice can mirror.
## The sheets lie in res/units.res: Elias and three foes from the project, and lapis-coloured stand-ins for allies (tools/pack.gd).

const Look := preload("res://scenes/biome_09_nervika_hd2d_duet/stage/look.gd")
const ALLY: Color = Color(0.42, 0.82, 1.0, 0.95)
const FOE: Color = Color(1.0, 0.36, 0.24, 0.95)
## One sprite pixel is 1/54 m, in every view: the figures are 53 to 55 pixels high, so they stand 0.98 to 1.02 m tall.
const TEXEL: float = 1.0 / 54.0

var who: String
var tile: Vector2i
var home: Vector2i
var foe: bool = true
var walk_points: int = 3
var reach_tiles: int = 1
var busy: bool = false
var _clips: Dictionary = {}
var _clip: String = ""
var _time: float = 0.0
var _frame: int = -1
var _body: MeshInstance3D = MeshInstance3D.new()
var _mat: ShaderMaterial
var _veil: ShaderMaterial
var _caster: Sprite3D = Sprite3D.new()
var _shade: MeshInstance3D = MeshInstance3D.new()
var _left: bool = false
var _much: bool = false
var twin: MeshInstance3D              ## the copy in the mirror world


func setup(sprite: String, is_foe: bool, left: bool) -> void:
	who = sprite
	foe = is_foe
	name = who.to_pascal_case()
	_clips = ((load(Look.HOME + "res/units.res") as Resource).get_meta("sheets") as Dictionary)[who]
	_mat = Look.make("unit")
	_veil = Look.make("unit_hidden", {"tone": FOE if foe else ALLY})
	_veil.render_priority = 6
	_mat.next_pass = _veil
	var quad: QuadMesh = QuadMesh.new()
	_body.mesh = quad
	_body.material_override = _mat
	_body.layers = 4
	_body.extra_cull_margin = 3.0
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_body)
	twin = MeshInstance3D.new()
	twin.mesh = quad
	twin.material_override = Look.make("unit_below")
	twin.extra_cull_margin = 3.0
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_caster.pixel_size = TEXEL
	_caster.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_caster.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_caster.position.y = 28.0 * _caster.pixel_size
	add_child(_caster)
	var ground: PlaneMesh = PlaneMesh.new()
	ground.size = Vector2(0.84, 0.76) if who != "enemy_boss" else Vector2(1.04, 0.92)
	_shade.mesh = ground
	var m: ShaderMaterial = Look.make("contact")
	m.render_priority = -5
	_shade.material_override = m
	_shade.layers = 2
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shade.position.y = 0.02
	add_child(_shade)
	face(left)
	play("idle", float(hash(get_instance_id()) % 100) * 0.03)


func face(left: bool) -> void:
	_left = left
	_both("flip", left)
	_caster.flip_h = left


func play(clip: String, offset: float = 0.0) -> void:
	if not _clips.has(clip) or clip == _clip:
		return
	_clip = clip
	_time = offset
	_frame = -1
	var c: Dictionary = _clips[clip]
	_both("sheet", c["tex"])
	_both("cells", float(c["cells"]))
	_both("cell_px", Vector2(float(c["w"]), 64.0))
	_caster.texture = c["tex"]
	_caster.frame = 0
	_caster.hframes = int(c["cells"])


## The board that throws the shadow always turns its broad side to the sun or the moon.
func face_sun(d: Vector3) -> void:
	_caster.rotation.y = atan2(d.x, d.z)


func _process(delta: float) -> void:
	_time += delta
	twin.position = position
	if not _clips.has(_clip):
		return
	var c: Dictionary = _clips[_clip]
	var f: int = int(_time * float(c["fps"])) % int(c["cells"])
	if f != _frame:
		_frame = f
		_both("frame", float(f))
		_caster.frame = f


## Walks or jumps to a place; the figure turns towards it.
func go(to: Vector3, seconds: float, hop: float = 0.0) -> void:
	busy = true
	var from: Vector3 = position
	var across: float = (to.x - from.x) * 0.866 + (to.z - from.z) * 0.5
	if absf(across) > 0.05:
		face(across < 0.0)
	play("walk")
	var tw: Tween = create_tween()
	tw.tween_method(func(t: float) -> void:
		position = from.lerp(to, t) + Vector3(0.0, sin(PI * t) * hop, 0.0)
		_shade.position.y = 0.02 - sin(PI * t) * hop, 0.0, 1.0, seconds)
	await tw.finished
	play("idle")
	busy = false


## Down the 雪滑り坂: over all places of the list without a step, faster and faster, snow flying.
func glide(way: PackedVector3Array, seconds: float) -> void:
	busy = true
	var from: Vector3 = position
	var tw: Tween = create_tween()
	tw.tween_method(func(t: float) -> void:
		var f: float = pow(t, 1.35) * float(way.size())
		var i: int = mini(int(f), way.size() - 1)
		position = (from if i == 0 else way[i - 1]).lerp(way[i], clampf(f - float(i), 0.0, 1.0)), 0.0, 1.0, seconds)
	await tw.finished
	busy = false


func flash(color: Color) -> void:
	var tw: Tween = create_tween()
	tw.tween_method(func(k: float) -> void: _mat.set_shader_parameter("flash", Color(color, k)), 0.9, 0.0, 0.45)


## True behind a building or a crown: the silhouette fills up. Behind a post a thin outline is enough.
func hidden_by(much: bool) -> void:
	if much != _much:
		_much = much
		_veil.set_shader_parameter("loud", 1.0 if much else 0.0)


func _both(key: String, value: Variant) -> void:
	(twin.material_override as ShaderMaterial).set_shader_parameter(key, value)
	_mat.set_shader_parameter(key, value)
	_veil.set_shader_parameter(key, value)
