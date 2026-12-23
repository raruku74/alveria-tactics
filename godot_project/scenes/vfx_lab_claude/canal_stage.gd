extends Node3D
## Moonlit canal of the test range. Two quays, 3.4 m of water between them and six tiles from caster to target.
## Terrain, sprites, props and compositor are the battle's own; only the water, the painted city and Alma's
## derived sheets are new. The spell never touches this file: it writes the shared frost field, nothing else.
const COBBLE: Texture2D = preload("res://assets/terrain/terrain_cobble_64ppm.png")
const ASHLAR: Texture2D = preload("res://assets/terrain/terrain_ashlar_64ppm.png")
const NOISE: Texture2D = preload("res://assets/terrain/noise_fbm_256.png")
const TERRAIN: Shader = preload("res://shaders/hd2d_terrain_pixel.gdshader")
const ART: String = "res://scenes/vfx_lab_claude/art/"
const LAMP: Color = Color(1.0, 0.70, 0.38)
const WATER_Y: float = -0.55
const BANK: float = 1.70
const FOV: float = 24.2
const PITCH: float = 20.0
## id -> caster tile, target tile, camera centre x, pixels per metre at 270 lines
const SETS: Dictionary = {
	&"blizzard": {"caster": Vector3(-3.0, 0, 0), "target": Vector3(3.0, 0, 0), "x": 0.0, "ppm": 55.0},
	&"silver_pierce": {"caster": Vector3(4.7, 0, 0), "target": Vector3(5.7, 0, 0), "x": 5.45, "ppm": 63.0},
}

var camera: Camera3D = Camera3D.new()
var props: DioramaPropPlacer = DioramaPropPlacer.new()
var environment: Environment = Environment.new()
var moon: DirectionalLight3D = DirectionalLight3D.new()
var alma: DioramaUnitSprite = DioramaUnitSprite.new()
var celia: DioramaUnitSprite = DioramaUnitSprite.new()
var foe: DioramaUnitSprite = DioramaUnitSprite.new()
var hero: DioramaUnitSprite
var caster: Vector3
var target: Vector3
var water: ShaderMaterial = ShaderMaterial.new()
var rime: ShaderMaterial = ShaderMaterial.new()
var stones: Array[GeometryInstance3D] = []
var lamps: Array[OmniLight3D] = []
var lamp_level: float = 1.0
var _post: HD2DPostProcessor
var _ink: MeshInstance3D = MeshInstance3D.new()
var _centre: float
var _ppm: float = 55.0
var _glass: Array[Vector3] = []
var _base: PackedFloat32Array = []
var _clock: float


func build(post: HD2DPostProcessor) -> void:
	_post = post
	props.world = self
	props.post = post
	camera.fov = FOV
	camera.near = 1.0
	camera.far = 60.0
	add_child(camera)
	camera.current = true
	_light()
	_stone()
	_harbour()
	_dress()
	_plants()
	_actors()
	for lamp: OmniLight3D in props.lamp_lights + props.soft_lights:
		lamps.append(lamp)
		_base.append(lamp.light_energy)
	rime.shader = preload("res://scripts/vfx_claude/frost_overlay.gdshader")
	rime.set_shader_parameter("frost_noise", NOISE)
	post.quality_changed.connect(_quality)
	_quality()
	show_set(&"blizzard")


func show_set(id: StringName) -> void:
	var set_up: Dictionary = SETS[id]
	caster = set_up.caster
	target = set_up.target
	hero = celia if id == &"silver_pierce" else alma
	alma.visible = hero == alma
	celia.visible = hero == celia
	hero.position = caster
	foe.position = target
	_centre = set_up.x
	_ppm = set_up.ppm
	frame(Vector2.ZERO)


## Presentation camera move in metres (right, up). The camera steps in whole world pixels at the focus plane;
## the remainder is returned for the compositor's full-resolution scroll, so slow drifts never shimmer.
func frame(offset: Vector2) -> Vector2:
	var pitch: float = deg_to_rad(PITCH)
	var px: float = 270.0 / (_ppm * float((get_viewport() as SubViewport).size.y))
	var wish: Vector2 = Vector2(_centre + offset.x, offset.y) / px
	var step: Vector2 = wish.round()
	var distance: float = 270.0 / (2.0 * tan(deg_to_rad(FOV) * 0.5) * _ppm)
	var up: Vector3 = Vector3(0, cos(pitch), -sin(pitch))
	camera.position = Vector3(step.x * px, 0.92, 0) + up * step.y * px + Vector3(0, sin(pitch), cos(pitch)) * distance
	camera.rotation = Vector3(-pitch, 0, 0)
	_post.backdrop_pan = Vector2(4.9 + (_centre + offset.x) * 0.02, 0)
	water.set_shader_parameter("moon_x", 0.245 + _post.backdrop_pan.x * 0.05)
	return Vector2(wish.x - step.x, step.y - wish.y)


## Floor height under a world position: lets a spell run down onto the water and up the other bank.
func height_at(p: Vector3) -> float:
	return WATER_Y if absf(p.x) < BANK - 0.02 else 0.0


## Lamps answer to the cold: 1 = normal, 0 = almost out.
func set_lamps(level: float) -> void:
	lamp_level = level
	_post.lamp_glow_strength = level


func set_rime(on: bool) -> void:
	for stone: GeometryInstance3D in stones:
		stone.material_overlay = rime if on else null


func _quality() -> void:
	var low: bool = _post.low_spec_mode
	moon.shadow_enabled = not low
	_ink.visible = not low
	for lamp: OmniLight3D in props.lamp_lights:
		lamp.shadow_enabled = not low


func _light() -> void:
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.25, 0.36, 0.74)
	environment.ambient_light_energy = 0.40
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white = 2.6
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.20, 0.19, 0.40)
	environment.fog_density = 0.010
	environment.fog_sky_affect = 0.0
	var sky: WorldEnvironment = WorldEnvironment.new()
	sky.environment = environment
	add_child(sky)
	# The moon hangs over the canal, so it lights edges from behind.
	moon.light_color = Color(0.58, 0.72, 1.0)
	moon.light_energy = 0.42
	moon.shadow_bias = 0.025
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.directional_shadow_max_distance = 18.0
	moon.rotation_degrees = Vector3(-52, 202, 0)
	add_child(moon)
	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.light_color = Color(0.62, 0.56, 1.0)
	fill.light_energy = 0.16
	fill.rotation_degrees = Vector3(-35, -28, 0)
	add_child(fill)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://shaders/hd2d_ink_edge.gdshader")
	mat.render_priority = -10
	_ink.material_override = mat
	_ink.mesh = QuadMesh.new()
	_ink.extra_cull_margin = 16384.0
	_ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ink)


func _terrain(top: Texture2D, tint: Color, side: Color) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = TERRAIN
	mat.set_shader_parameter("top_tex", top)
	mat.set_shader_parameter("side_tex", ASHLAR)
	mat.set_shader_parameter("top_tint", tint)
	mat.set_shader_parameter("side_tint", side)
	mat.set_shader_parameter("grid_strength", 0.03 if top == COBBLE else 0.0)
	return mat


func _block(from: Vector3, to: Vector3, material: Material) -> void:
	var block: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = to - from
	block.position = (from + to) * 0.5
	block.mesh = box
	block.material_override = material
	add_child(block)
	stones.append(block)


func _stone() -> void:
	var paving: ShaderMaterial = _terrain(COBBLE, Color(0.62, 0.67, 0.80), Color(0.52, 0.54, 0.66))
	var trim: ShaderMaterial = _terrain(ASHLAR, Color(0.78, 0.80, 0.92), Color(0.62, 0.62, 0.74))
	var wall: ShaderMaterial = _terrain(ASHLAR, Color(0.66, 0.68, 0.82), Color(0.46, 0.46, 0.60))
	for side: float in [-1.0, 1.0]:
		var far: float = 14.0
		var span: Callable = func(a: float, b: float, y0: float, y1: float, z0: float, z1: float, mat: Material) -> void:
			_block(Vector3(minf(a, b) if side > 0 else -maxf(a, b), y0, z0), Vector3(maxf(a, b) if side > 0 else -minf(a, b), y1, z1), mat)
		span.call(BANK + 0.24, far, -1.2, 0.0, -2.55, 7.0, paving)
		span.call(BANK, BANK + 0.24, -1.2, 0.055, -2.55, 7.0, trim)
		# balustrade over the harbour
		span.call(BANK, far, 0.0, 0.12, -2.55, -2.20, trim)
		span.call(BANK + 0.18, far, 0.12, 0.40, -2.46, -2.29, wall)
		span.call(BANK, far, 0.40, 0.49, -2.52, -2.23, trim)
		var x: float = BANK + 0.16
		while x < far - 0.4:
			span.call(x - 0.16, x + 0.16, 0.0, 0.62, -2.56, -2.19, wall)
			span.call(x - 0.20, x + 0.20, 0.62, 0.69, -2.60, -2.15, trim)
			x += 1.55
		# mooring posts and steps down to the water
		for z: float in [-1.75, 1.15]:
			span.call(BANK - 0.17, BANK - 0.03, -1.0, 0.24, z, z + 0.14, wall)
			span.call(BANK - 0.19, BANK - 0.01, 0.24, 0.29, z - 0.02, z + 0.16, trim)


func _card(art: String, rect: Vector4, z: float) -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(rect.z, rect.w)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://scenes/vfx_lab_claude/skyline.gdshader")
	mat.set_shader_parameter("art", load(ART + art))
	var card: MeshInstance3D = MeshInstance3D.new()
	card.mesh = quad
	card.material_override = mat
	card.position = Vector3(rect.x, rect.y + rect.w * 0.5, z)
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(card)


func _harbour() -> void:
	var far_rect: Vector4 = Vector4(1.0, WATER_Y - 0.05, 960.0 / 31.0, 104.0 / 31.0)
	var near_rect: Vector4 = Vector4(0.9, WATER_Y - 0.05, 960.0 / 38.0, 64.0 / 38.0)
	_card("far_city.png", far_rect, -9.2)
	_card("near_bridge.png", near_rect, -5.6)
	water.shader = preload("res://scenes/vfx_lab_claude/canal_water.gdshader")
	water.set_shader_parameter("far_tex", load(ART + "far_city.png"))
	water.set_shader_parameter("near_tex", load(ART + "near_bridge.png"))
	water.set_shader_parameter("far_rect", far_rect)
	water.set_shader_parameter("near_rect", near_rect)
	water.set_shader_parameter("far_z", -9.2)
	water.set_shader_parameter("near_z", -5.6)
	water.set_shader_parameter("frost_noise", NOISE)
	water.set_shader_parameter("frost_spread", 3.2)
	water.set_shader_parameter("bank_w", -BANK)
	water.set_shader_parameter("bank_e", BANK)
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(36, 16.4)
	var sheet: MeshInstance3D = MeshInstance3D.new()
	sheet.mesh = plane
	sheet.material_override = water
	sheet.position = Vector3(2, WATER_Y, -1.0)
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)


func _lantern(base: Vector3, flip: bool) -> void:
	var glass: Vector3 = base + Vector3(-0.35 if flip else 0.35, 1.035, 0)
	props.spawn("prop_lantern_post_01", base, Vector3.ONE * 1.80, 180.0 if flip else 0.0, {
		"emit_center": glass, "emit_radius": 0.25, "emit_color": LAMP, "emit_energy": 1.5, "emit_threshold": 0.38,
	})
	_cover()
	props.lamp_lights.append(props.add_omni(glass + Vector3(0, -0.04, 0.20), LAMP, 1.55, 3.5, true))
	props.post.add_glow(glass, 0.27, LAMP, 0.92)
	props.add_contact_shadow(base, Vector2(0.72, 0.54))
	_glass.append(glass)


func _pillar(at: Vector3) -> void:
	props.add_lamp_pillar(at, 0.80, 0.0)
	_cover()
	props.soft_lights.back().light_energy = 0.75
	props.soft_lights.back().omni_range = 1.9
	_glass.append(at + Vector3(0, 0.56, 0))


## Props take the rime too.
func _cover() -> void:
	for mesh: Node in props._last_instance.find_children("*", "MeshInstance3D", true, false):
		stones.append(mesh as GeometryInstance3D)


func _prop(stem: String, at: Vector3, scale_by: float, turn: float) -> void:
	props.spawn(stem, at, Vector3.ONE * scale_by, turn)
	_cover()


func _dress() -> void:
	_lantern(Vector3(-2.18, 0, -1.55), false)
	_lantern(Vector3(2.18, 0, -1.55), true)
	_lantern(Vector3(8.35, 0, -1.45), true)
	_pillar(Vector3(-BANK - 0.42, 0, 1.95))
	_pillar(Vector3(BANK + 0.42, 0, 1.95))
	_pillar(Vector3(8.55, 0, 1.75))
	_prop("prop_weapon_rack_01", Vector3(-3.70, 0, -1.90), 0.87, 6.0)
	_prop("prop_barrel_cluster_01", Vector3(3.55, 0, -1.72), 0.70, 24.0)
	_prop("prop_crate_sack_stack_01", Vector3(4.10, 0, -1.55), 0.55, -18.0)
	_prop("prop_crate_sack_stack_01", Vector3(7.25, 0, -1.72), 0.62, 30.0)
	_prop("prop_fortress_corner_turret_01", Vector3(-5.05, -1.0, -2.95), 2.7, 38.0)
	_prop("prop_fortress_corner_turret_01", Vector3(10.0, -1.0, -3.0), 2.7, -38.0)
	var positions: PackedVector4Array = []
	var colors: PackedVector3Array = []
	for i: int in 8:
		var on: bool = i < _glass.size()
		var g: Vector3 = _glass[i] if on else Vector3.ZERO
		positions.append(Vector4(g.x, g.y, g.z, 1.0 if on else 0.0))
		colors.append(Vector3(1.0, 0.76, 0.44))
	water.set_shader_parameter("lamp_pos", positions)
	water.set_shader_parameter("lamp_col", colors)


func _plants() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.center_offset = Vector3(0, 0.5, 0)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://shaders/hd2d_foliage.gdshader")
	mat.set_shader_parameter("atlas", preload("res://scenes/ch01_diorama/textures/ch01_foliage_atlas.png"))
	mat.set_shader_parameter("tint", Color(0.62, 0.78, 1.0))
	# x, y, z, width, atlas cell. Ivy (7) hangs on the balustrade; low shrubs sit under the lens.
	var layout: Array[Array] = [
		[-2.95, -0.20, -2.17, 0.60, 7], [4.95, -0.22, -2.17, 0.62, 7], [6.35, -0.16, -2.17, 0.52, 7],
		[-4.05, -0.02, 2.75, 1.25, 0], [-3.35, -0.05, 3.05, 1.00, 1], [4.10, -0.02, 2.80, 1.25, 2],
		[3.40, -0.05, 3.10, 0.95, 0], [8.95, -0.02, 2.65, 1.20, 1], [2.55, -0.04, 3.20, 0.80, 1],
	]
	var leaves: MultiMesh = MultiMesh.new()
	leaves.transform_format = MultiMesh.TRANSFORM_3D
	leaves.use_custom_data = true
	leaves.mesh = quad
	leaves.instance_count = layout.size()
	for i: int in layout.size():
		var p: Array = layout[i]
		leaves.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * p[3]), Vector3(p[0], p[1], p[2])))
		leaves.set_instance_custom_data(i, Color(p[4], i * 1.7, 0.014, 0.76))
	var plants: MultiMeshInstance3D = MultiMeshInstance3D.new()
	plants.multimesh = leaves
	plants.material_override = mat
	plants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plants)


static func _clip(sheet: String, normal: String, fps: float, loop: bool, cells: int = 4, count: int = 4, hit: int = 0) -> Dictionary:
	return {"tex": load(sheet), "normal": load(normal), "cells": cells, "first": 0, "count": count, "fps": fps, "loop": loop, "hit": hit}


func _actors() -> void:
	var idle: String = ART + "alma_idle_4f"
	var cast: String = ART + "alma_cast_4f"
	add_child(alma)
	alma.setup({
		"idle": _clip(idle + ".png", idle + "_n.png", 2.6, true),
		"cast": _clip(cast + ".png", cast + "_n.png", 9.0, true),
	}, 3.0, Color.SKY_BLUE, props, 0.34)
	const DIR: String = "res://assets/sprites/celia/"
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "celia_sprite_meta.json"))
	var clips: Dictionary = {}
	for pair: Array in [["idle", "idle_4f"], ["attack", "attack_4f"]]:
		var s: Dictionary = meta.sheets[pair[1]]
		var file: String = s.file
		clips[pair[0]] = _clip(DIR + file, ART + file.get_basename() + "_n.png", s.fps, s.loop, int(s.hframes), int(s.hframes), int(s.get("hit_frame", 0)))
	add_child(celia)
	celia.setup(clips, 64.0 - float(meta.foot_y), Color.SKY_BLUE, props, 0.34)
	add_child(foe)
	const FOE: String = "res://scenes/ch01_battle/sprites/enemy_armor"
	foe.setup({"idle": _clip(FOE + ".png", FOE + "_n.png", 3.4, true, 12)}, 4.0, Color.TOMATO, props, 0.24, 0.78)
	foe.facing_left = true


func _process(delta: float) -> void:
	_clock += delta
	var strengths: PackedVector4Array = []
	for i: int in 8:
		var on: bool = i < _glass.size()
		var g: Vector3 = _glass[i] if on else Vector3.ZERO
		strengths.append(Vector4(g.x, g.y, g.z, (0.85 if i < 3 else 0.55) * lamp_level if on else 0.0))
	water.set_shader_parameter("lamp_pos", strengths)
	for i: int in lamps.size():
		var t: float = _clock + i * 1.7
		lamps[i].light_energy = _base[i] * lamp_level * (1.0 + 0.045 * sin(t * 6.2) + 0.022 * sin(t * 13.1))
