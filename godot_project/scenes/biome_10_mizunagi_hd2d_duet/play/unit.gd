extends Node3D
## One figure: the production sprite as an upright card, lit by the bay (baked light at chest height, left and right), with its sun
## shadow, a contact shade, a coloured silhouette where something hides it, and a copy that the sea and the wet sand can mirror.

const Look := preload("res://scenes/biome_10_mizunagi_hd2d_duet/stage/look.gd")
const ROOT: String = "res://assets/sprites/"
const ALLY: Color = Color(0.36, 0.74, 1.0, 0.92)
const FOE: Color = Color(1.0, 0.38, 0.26, 0.92)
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
var twin: MeshInstance3D              ## the copy in the mirror world
var adrift: bool = false              ## carried by the water: the stage sets the height


func setup(sprite: String, left: bool) -> void:
	who = sprite
	foe = who != "elias"
	name = who.to_pascal_case()
	var dir: String = ROOT + ("enemies/" if foe else "") + who + "/"
	var sheets: Dictionary = _json(dir + who + "_sprite_meta.json").get("sheets", {})
	for want: Array in [["idle", ["idle_14f", "idle_8f", "idle_4f"]], ["walk", ["walk_14f", "walk_8f", "walk_4f"]]]:
		for key: String in want[1]:
			if sheets.has(key) and not _clips.has(want[0]):
				var s: Dictionary = sheets[key]
				var tex: Texture2D = _texture(dir + str(s["file"]))
				if tex != null:
					_clips[want[0]] = {"tex": tex, "cells": int(s["hframes"]), "fps": float(s["fps"]), "w": tex.get_width() / int(s["hframes"])}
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
	var sun: Vector3 = Look.vec(Look.stage["sun_dir"])
	_caster.pixel_size = TEXEL
	_caster.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_caster.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_caster.rotation.y = atan2(sun.x, sun.z)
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


func _process(delta: float) -> void:
	_time += delta
	twin.position = position
	_shade.visible = not adrift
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


## Swept off by the tide: rises with the water, turns with it and drifts to the shore. sea() tells the height of the water.
func drift(to: Vector3, seconds: float, sea: Callable) -> void:
	busy = true
	adrift = true
	var from: Vector3 = position
	face((to.x - from.x) * 0.866 + (to.z - from.z) * 0.5 < 0.0)
	var tw: Tween = create_tween()
	tw.tween_method(func(t: float) -> void:
		var k: float = smoothstep(0.12, 0.90, t)
		var p: Vector3 = from.lerp(to, k)
		var afloat: float = float(sea.call()) - 0.62 + 0.05 * sin(t * 22.0)
		var ground: float = lerpf(from.y, to.y, smoothstep(0.80, 1.0, t))
		p.y = maxf(ground if t < 0.12 or t > 0.80 else minf(from.y, to.y), afloat) if t < 0.96 else to.y
		position = p, 0.0, 1.0, seconds)
	await tw.finished
	position = to
	adrift = false
	busy = false


func flash(color: Color) -> void:
	var tw: Tween = create_tween()
	tw.tween_method(func(k: float) -> void: _mat.set_shader_parameter("flash", Color(color, k)), 0.9, 0.0, 0.45)


func _both(key: String, value: Variant) -> void:
	(twin.material_override as ShaderMaterial).set_shader_parameter(key, value)
	_mat.set_shader_parameter(key, value)
	_veil.set_shader_parameter(key, value)


static func _json(path: String) -> Dictionary:
	# as a resource first: that also works in an exported game, where loose text files are not packed
	if ResourceLoader.exists(path):
		var j: JSON = load(path) as JSON
		if j != null and j.data is Dictionary:
			return j.data
	if FileAccess.file_exists(path):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if v is Dictionary:
			return v
	return {}


static func _texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	if FileAccess.file_exists(path):                        # delivered but not imported yet
		var img: Image = Image.new()
		if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
			return ImageTexture.create_from_image(img)
	push_error("sprite sheet missing: " + path)
	return null
