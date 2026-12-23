extends Node3D

## A watch terrace sharing the battle's texel scale, material library, actors and compositor.
const COBBLE: Texture2D = preload("res://assets/terrain/terrain_cobble_64ppm.png")
const ASHLAR: Texture2D = preload("res://assets/terrain/terrain_ashlar_64ppm.png")
const CASTER: Vector3 = Vector3(-1.09, 0, -0.06)
const TARGET: Vector3 = Vector3(0.97, 0, 0.09)
const LAMP: Color = Color(1.0, 0.68, 0.36)

@onready var camera: Camera3D = $Camera
var props: DioramaPropPlacer = DioramaPropPlacer.new()
var environment: Environment = Environment.new()
var moon: DirectionalLight3D = DirectionalLight3D.new()
var hero: DioramaUnitSprite = DioramaUnitSprite.new()
var dummy: DioramaUnitSprite = DioramaUnitSprite.new()
var _ink: MeshInstance3D = MeshInstance3D.new()
var _clock: float = 0.0
var caster: Vector3 = CASTER
var target: Vector3 = TARGET
var _plinth: MeshInstance3D
var _cap: MeshInstance3D
var _clips: Dictionary[StringName, Dictionary] = {}
var _actor: StringName = &"elias"
var _shadow_y: float


func build(post: HD2DPostProcessor) -> void:
	props.world = self
	props.post = post
	camera.position = Vector3(0, 3.60, 8.10)
	camera.look_at(Vector3(0, 0.62, 0))
	_light()
	_stone()
	_dress()
	_actors()
	post.quality_changed.connect(_quality)
	_quality()


func _quality() -> void:
	var low: bool = props.post.low_spec_mode
	moon.shadow_enabled = not low
	_ink.visible = not low
	for lamp: OmniLight3D in props.lamp_lights:
		lamp.shadow_enabled = not low


func _light() -> void:
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.26, 0.38, 0.76)
	environment.ambient_light_energy = 0.35
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white = 2.6
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.22, 0.20, 0.42)
	environment.fog_density = 0.012
	environment.fog_sky_affect = 0.0
	var sky: WorldEnvironment = WorldEnvironment.new()
	sky.environment = environment
	add_child(sky)
	moon.light_color = Color(0.52, 0.67, 1.0)
	moon.light_energy = 0.32
	moon.shadow_bias = 0.025
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.directional_shadow_max_distance = 15.0
	moon.rotation_degrees = Vector3(-48, -38, 0)
	add_child(moon)
	var rim: DirectionalLight3D = DirectionalLight3D.new()
	rim.light_color = Color(1.0, 0.54, 0.40)
	rim.light_energy = 0.085
	rim.rotation_degrees = Vector3(-24, 152, 0)
	add_child(rim)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://shaders/hd2d_ink_edge.gdshader")
	mat.render_priority = -10
	_ink.material_override = mat
	_ink.mesh = QuadMesh.new()
	_ink.extra_cull_margin = 16384.0
	_ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ink)


func _block(at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var block: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	block.position = at
	block.mesh = box
	block.material_override = material
	add_child(block)
	return block


func _stone() -> void:
	var floor_mat: ShaderMaterial = ShaderMaterial.new()
	floor_mat.shader = preload("res://shaders/hd2d_terrain_pixel.gdshader")
	floor_mat.set_shader_parameter("top_tex", COBBLE)
	floor_mat.set_shader_parameter("side_tex", ASHLAR)
	floor_mat.set_shader_parameter("grid_strength", 0.035)
	floor_mat.set_shader_parameter("top_tint", Color(0.60, 0.68, 0.81))
	floor_mat.set_shader_parameter("edge_fade_x", 2.3)
	_block(Vector3(0, -0.28, 0.4), Vector3(14, 0.56, 6.2), floor_mat)
	_plinth = _block(Vector3.ZERO, Vector3(0.96, 1, 1.10), floor_mat)
	_cap = _block(Vector3.ZERO, Vector3(1.02, 0.075, 1.16), floor_mat)
	_plinth.hide()
	_cap.hide()
	var wall: ShaderMaterial = floor_mat.duplicate() as ShaderMaterial
	wall.set_shader_parameter("top_tex", ASHLAR)
	wall.set_shader_parameter("grid_strength", 0)
	wall.set_shader_parameter("side_tint", Color(0.50, 0.52, 0.64))
	_block(Vector3(0, 0.23, -2.42), Vector3(14, 0.46, 0.38), wall)
	_block(Vector3(0, 0.47, -2.42), Vector3(14, 0.10, 0.45), wall)
	_block(Vector3(0, 0.05, -2.18), Vector3(14, 0.10, 0.21), wall)
	for n: int in range(-6, 7):
		_block(Vector3(1.12 * n, 0.64, -2.42), Vector3(0.52, 0.24, 0.37), wall)
	for side: float in [-1.0, 1.0]:
		_block(Vector3(side * 3.22, 0.32, -0.15), Vector3(0.38, 0.64, 4.4), wall)
		_block(Vector3(side * 3.22, 0.66, -0.15), Vector3(0.46, 0.08, 4.4), wall)
		_block(Vector3(side * 2.48, 0.22, 1.95), Vector3(1.85, 0.44, 0.45), wall)
		_block(Vector3(side * 2.48, 0.46, 1.95), Vector3(1.94, 0.08, 0.52), wall)


func _dress() -> void:
	_skyline()
	_ivy()
	for side: float in [-1.0, 1.0]:
		var base: Vector3 = Vector3(side * 2.77, 0, -0.76)
		var glass: Vector3 = base + Vector3(-0.35 * side, 1.04, 0)
		props.spawn("prop_lantern_post_01", base, Vector3.ONE * 1.80, 180.0 if side > 0 else 0.0, {
			"emit_center": glass, "emit_radius": 0.25, "emit_color": LAMP, "emit_energy": 1.5, "emit_threshold": 0.38,
		})
		props.lamp_lights.append(props.add_omni(glass + Vector3(0, -0.04, 0.18), LAMP, 1.36, 2.95, true))
		props.post.add_glow(glass, 0.30, LAMP, 0.98)
		props.add_contact_shadow(base, Vector2(0.72, 0.54))
		props.spawn("prop_fortress_corner_turret_01", Vector3(side * 4.2, -1.5, -3.52), Vector3(2.50, 3.35, 2.50), side * 38.0)
		props.add_lamp_pillar(Vector3(2.25 * side, 0.51, 1.95), 0.80, 0.0)
		props.soft_lights.back().set_meta("base", 0.70)
		props.soft_lights.back().light_energy = 0.70
		props.soft_lights.back().omni_range = 1.75
	props.spawn("prop_weapon_rack_01", Vector3(-2.15, 0, -1.81), Vector3.ONE * 0.87, 5.0)
	props.spawn("prop_barrel_cluster_01", Vector3(2.41, 0, -1.59), Vector3.ONE * 0.69, 24.0)
	props.spawn("prop_crate_sack_stack_01", Vector3(2.96, 0, -1.28), Vector3.ONE * 0.55, -18.0)
	var mist: MeshInstance3D = MeshInstance3D.new()
	var card: QuadMesh = QuadMesh.new()
	card.size = Vector2(18, 2.9)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = preload("res://shaders/hd2d_valley_mist.gdshader")
	material.set_shader_parameter("noise_tex", preload("res://assets/terrain/noise_fbm_256.png"))
	material.set_shader_parameter("mist_color", Color("afa5db"))
	material.set_shader_parameter("opacity", 0.27)
	mist.mesh = card
	mist.position = Vector3(0, 0.5, -3.15)
	mist.material_override = material
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mist)


func _skyline() -> void:
	# Two staggered ranks of roofs and bell towers beyond the parapet.
	for row: int in 2:
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = preload("res://scenes/vfx_lab/keep.gdshader")
		mat.set_shader_parameter("rank", float(row))
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2(14.3 + 2.0 * row, 2.02)
		var layer: MeshInstance3D = MeshInstance3D.new()
		layer.mesh = quad
		layer.material_override = mat
		layer.position = Vector3(-0.94, 0.41 - 0.49 * row, -5.3 - row * 2.5)
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(layer)


func _ivy() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.center_offset = Vector3(0, 0.5, 0)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://shaders/hd2d_foliage.gdshader")
	mat.set_shader_parameter("atlas", preload("res://scenes/ch01_diorama/textures/ch01_foliage_atlas.png"))
	mat.set_shader_parameter("tint", Color(0.65, 0.80, 1.0))
	var leaves: MultiMesh = MultiMesh.new()
	leaves.transform_format = MultiMesh.TRANSFORM_3D
	leaves.use_custom_data = true
	leaves.mesh = quad
	# x, y, z, width. Hanging ivy on the walls, low shrubs in front of the lens.
	var layout: Array[Vector4] = [
		Vector4(-1.93, 0.02, -2.18, 0.56), Vector4(-1.44, 0.10, -2.18, 0.45),
		Vector4(1.45, 0.10, -2.18, 0.45), Vector4(1.86, -0.06, -2.17, 0.64),
		Vector4(-2.1, -0.29, 2.37, 1.41), Vector4(2.16, -0.28, 2.44, 1.35),
		Vector4(1.80, -0.32, 2.72, 1.01), Vector4(-1.77, -0.33, 2.66, 0.95),
	]
	leaves.instance_count = layout.size()
	for i: int in layout.size():
		var p: Vector4 = layout[i]
		leaves.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * p.w), Vector3(p.x, p.y, p.z)))
		leaves.set_instance_custom_data(i, Color(7.0 if i < 4 else float(i % 3), float(i), 0.014, 0.76))
	var plants: MultiMeshInstance3D = MultiMeshInstance3D.new()
	plants.multimesh = leaves
	plants.material_override = mat
	plants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plants)


func _actors() -> void:
	add_child(hero)
	hero.position = CASTER
	hero.setup(DioramaUnitSprite.elias_clips(), DioramaUnitSprite.elias_feet_px(), Color.SKY_BLUE, props, 0.31)
	_shadow_y = hero._shadow.position.y
	_clips[&"elias"] = hero.clips
	for id: StringName in [&"celia", &"bern", &"lutz"]:
		_load_actor(id)
	add_child(dummy)
	dummy.position = TARGET
	var idle: Dictionary = {
		"tex": preload("res://scenes/ch01_battle/sprites/enemy_armor.png"),
		"normal": preload("res://scenes/ch01_battle/sprites/enemy_armor_n.png"),
		"cells": 12, "first": 0, "count": 4, "fps": 3.4, "loop": true,
	}
	dummy.setup({"idle": idle}, 4.0, Color.TOMATO, props, 0.20, 0.78)
	dummy.facing_left = true


## Optional lab-only guest sheets. Use the official attack timing and a neutral normal
## rather than borrowing Elias's lighting detail for another character.
func _load_actor(id: StringName) -> void:
	var folder: String = "res://assets/sprites/%s/" % id
	var meta_path: String = folder + id + "_sprite_meta.json"
	if not FileAccess.file_exists(meta_path):
		return
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	var clips: Dictionary = {}
	var neutral: Image = Image.create_empty(1, 1, false, Image.FORMAT_RGB8)
	neutral.fill(Color(0.5, 0.5, 1.0))
	var normal: Texture2D = ImageTexture.create_from_image(neutral)
	for clip: String in ["idle", "attack"]:
		var info: Dictionary = meta.sheets[clip + "_4f"]
		var path: String = folder + str(info.file)
		if not ResourceLoader.exists(path):
			return
		clips[clip] = {
			"tex": load(path), "normal": normal, "cells": int(info.hframes), "first": 0,
			"count": int(info.hframes), "fps": float(info.fps), "loop": bool(info.loop),
			"hit": int(info.get("hit_frame", 0)),
		}
	_clips[id] = clips


func arrange(id: StringName, distance: int, rise: float, original: bool, air: bool) -> void:
	var actor: StringName = id if _clips.has(id) else &"elias"
	if actor != _actor:
		_actor = actor
		hero.clips = _clips[actor]
		hero.play("idle")
	caster = CASTER if original else Vector3(-0.5 * distance, maxf(0.0, -rise), 0.0)
	target = TARGET if original else Vector3(0.5 * distance, maxf(0.0, rise), 0.0)
	hero.position = caster
	dummy.position = target
	var high: Vector3 = caster if caster.y > target.y else target
	_plinth.visible = high.y > 0.0
	_cap.visible = _plinth.visible
	if _plinth.visible:
		_plinth.position = high - Vector3.UP * (high.y * 0.5 + 0.04)
		_plinth.scale.y = high.y - 0.075
		_cap.position = high - Vector3.UP * 0.0375
	# Leave headroom for a raised axe while the lower unit's feet remain above the HUD.
	var back: float = high.y * 0.78 + (0.42 if air else 0.0)
	camera.position.z = 8.10 + back
	camera.position.y = 3.60 + back * 0.368 + high.y * 0.42 + (0.22 if air else 0.0)


func ground_shadow(lift: float) -> void:
	hero._shadow.position.y = _shadow_y - lift
	hero._shadow.scale = Vector3.ONE * (1.0 - minf(0.47, lift * 0.31))


func _process(delta: float) -> void:
	_clock += delta
	for i: int in props.lamp_lights.size():
		var t: float = _clock + i * 1.7
		props.lamp_lights[i].light_energy = 1.36 + 0.065 * sin(t * 6.2) + 0.033 * sin(t * 13.1)
