class_name DioramaUnitSprite
extends Node3D

## One pixel-art character standing in the diorama: lit billboard, sun shadow, contact shadow and a
## faction silhouette where scenery hides it. The node's origin is the point between the feet.

const BODY_SHADER: Shader = preload("res://shaders/hd2d_sprite_pixel.gdshader")
const HIDDEN_SHADER: Shader = preload("res://shaders/hd2d_sprite_hidden.gdshader")
const CELL: int = 64
const METRES_PER_PX: float = 1.02 / 64.0

## name -> {tex, normal, cells, first, count, fps, loop, hit}
var clips: Dictionary = {}
var clip: String = ""
var speed: float = 1.0
var facing_left: bool = false:
	set(v):
		facing_left = v
		_set_both("flip_h", v)

var _body: MeshInstance3D = MeshInstance3D.new()
var _mat: ShaderMaterial = ShaderMaterial.new()
var _hidden: ShaderMaterial = ShaderMaterial.new()
var _caster: Sprite3D = Sprite3D.new()
var _shadow: MeshInstance3D
var _time: float = 0.0
var _frame: int = -1


func setup(sheets: Dictionary, feet_px: float, tone: Color, placer: DioramaPropPlacer, fill: float = 0.24, wide: float = 0.62) -> void:
	clips = sheets
	_mat.shader = BODY_SHADER
	_mat.set_shader_parameter("self_fill", fill)
	_hidden.shader = HIDDEN_SHADER
	_hidden.set_shader_parameter("tone", tone)
	_hidden.render_priority = 3
	_mat.next_pass = _hidden
	_set_both("metres_per_px", METRES_PER_PX)
	_set_both("feet_px", feet_px)
	_body.mesh = QuadMesh.new()
	_body.material_override = _mat
	_body.extra_cull_margin = 1.0
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.layers = 2
	add_child(_body)
	_caster.pixel_size = METRES_PER_PX
	_caster.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_caster.position.y = (float(CELL) * 0.5 - feet_px) * METRES_PER_PX
	_caster.rotation_degrees.y = -60.0
	add_child(_caster)
	_shadow = placer.add_contact_shadow(Vector3.ZERO, Vector2(wide, wide * 0.7))
	_shadow.get_parent().remove_child(_shadow)
	add_child(_shadow)
	play("idle")


func play(clip_name: String, offset: float = 0.0) -> void:
	clip = clip_name
	speed = 1.0
	_time = offset
	_frame = -1
	var c: Dictionary = clips[clip]
	_set_both("albedo_tex", c["tex"])
	_mat.set_shader_parameter("normal_tex", c["normal"])
	_set_both("sheet_cells", Vector2(float(c["cells"]), 1.0))
	_caster.texture = c["tex"]
	_caster.frame = 0
	_caster.hframes = int(c["cells"])
	_show_frame()


func _process(delta: float) -> void:
	_time += delta * speed
	_show_frame()


func _show_frame() -> void:
	var c: Dictionary = clips[clip]
	var i: int = floori(_time * float(c["fps"]))
	i = posmod(i, int(c["count"])) if c["loop"] else mini(i, int(c["count"]) - 1)
	if i != _frame:
		_frame = i
		_set_both("frame", int(c["first"]) + i)
		_caster.frame = int(c["first"]) + i


func clip_length() -> float:
	return float(clips[clip]["count"]) / float(clips[clip]["fps"])


func hit_time() -> float:
	return float(clips["attack"]["hit"]) / float(clips["attack"]["fps"])


func set_spent(on: bool) -> void:
	_mat.set_shader_parameter("spent", 1.0 if on else 0.0)


func set_flash(color: Color) -> void:
	_mat.set_shader_parameter("flash", color)


func set_nudge(px: Vector2) -> void:
	_set_both("nudge_px", px.round())


func set_dissolve(amount: float) -> void:
	_mat.set_shader_parameter("dissolve", amount)
	_hidden.set_shader_parameter("tone", Color(_hidden.get_shader_parameter("tone") as Color, 0.6 if amount <= 0.0 else 0.0))
	_shadow.visible = amount < 0.4
	_caster.visible = amount < 0.4


func set_half_res_below(ratio: float) -> void:
	_set_both("half_res_below", ratio)


func _set_both(param: StringName, value: Variant) -> void:
	_mat.set_shader_parameter(param, value)
	_hidden.set_shader_parameter(param, value)


## Clips of the official Elias sheets, timed by their own metadata file.
static func elias_clips() -> Dictionary:
	const DIR: String = "res://assets/sprites/elias/"
	const NORMALS: String = "res://scenes/ch01_battle/sprites/"
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "elias_sprite_meta.json"))
	var out: Dictionary = {}
	for pair: Array in [["idle", "idle_4f"], ["walk", "walk_8f"], ["attack", "attack_4f"]]:
		var s: Dictionary = meta["sheets"][pair[1]]
		var file: String = str(s["file"])
		out[pair[0]] = {
			"tex": load(DIR + file), "normal": load(NORMALS + file.get_basename() + "_n.png"), "cells": int(s["hframes"]),
			"first": 0, "count": int(s["hframes"]), "fps": float(s["fps"]), "loop": bool(s["loop"]), "hit": int(s.get("hit_frame", 0)),
		}
	return out


static func elias_feet_px() -> float:
	return 4.0  # 64 px cell, foot_y = 60
