extends Node3D

## HD-2D look-dev lab: Chapter 1 "Twilight Stone Bridge & High-Ground Fortress" diorama.
##
## Keys   Space: post-FX on/off   G: pixel grid 270 / 360 / HD-native   L: low-spec
##        P: HD-2D prop shader / raw smooth material   H: hide HUD
## CLI    -- --capture=<dir>   save every comparison mode as PNG, then quit (--shots=a,b limits it)
##        -- --bench           print uncapped FPS per mode, then quit

const PROP_DIR: String = "res://assets/props/"
const PIXEL_TEX_DIR: String = "res://assets/props/pixel_tex/"
const RUBBLE_FIX_PATH: String = "res://assets/props/tuned_smooth/prop_stone_rubble_pillar_01_antique_smooth.png"
## Placeholder hero from the (gitignored) reference repo; skipped when it is not present.
const HERO_REF_DIR: String = "../reference/hd2d-nano-banana-3-pipeline/godot_project/assets/"

const PROP_SHADER: Shader = preload("res://shaders/hd2d_prop_pixel.gdshader")
const TERRAIN_SHADER: Shader = preload("res://shaders/hd2d_terrain_pixel.gdshader")
const SPRITE_SHADER: Shader = preload("res://shaders/hd2d_sprite_pixel.gdshader")
const INK_SHADER: Shader = preload("res://shaders/hd2d_ink_edge.gdshader")
const FLAME_SHADER: Shader = preload("res://shaders/hd2d_flame.gdshader")
const MIST_SHADER: Shader = preload("res://shaders/hd2d_valley_mist.gdshader")
const COBBLE_TEX: Texture2D = preload("res://assets/terrain/terrain_cobble_64ppm.png")
const ASHLAR_TEX: Texture2D = preload("res://assets/terrain/terrain_ashlar_64ppm.png")
const NOISE_TEX: Texture2D = preload("res://assets/terrain/noise_fbm_256.png")

const LAMP_COLOR: Color = Color(1.0, 0.77, 0.46)
const FIRE_COLOR: Color = Color(1.0, 0.60, 0.28)
const MODE_NAMES: Array[String] = ["PixelGrid 270p (1 sprite px = 1 world px)", "PixelGrid 360p", "HD-Native + PixelTex"]

var _vp_3d: SubViewport
var _world_root: Node3D
var _post: HD2DPostProcessor
var _cam: Camera3D
var _lantern_light: OmniLight3D
var _brazier_light: OmniLight3D
var _ink: MeshInstance3D
var _hud_label: Label
var _prop_entries: Array[Dictionary] = []
var _pixel_mode: bool = true


func _ready() -> void:
	_setup_render_pipeline()
	_setup_environment()
	_build_terrain()
	_build_props()
	_build_hero(Vector3(0.30, 0.0, 0.90))
	_build_mist()
	_setup_camera_and_hud()
	_post.quality_changed.connect(_apply_render_mode)
	_apply_render_mode()

	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_run_capture.call_deferred(arg.trim_prefix("--capture="))
		elif arg == "--bench":
			_run_bench.call_deferred()


func _process(_delta: float) -> void:
	var t: float = float(Time.get_ticks_msec()) * 0.001
	if _brazier_light != null:
		_brazier_light.light_energy = 2.3 * (0.95 + 0.04 * sin(t * 7.9) + 0.03 * sin(t * 14.7 + 2.0))


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).keycode:
		KEY_SPACE:
			_post.post_enabled = not _post.post_enabled
		KEY_G:
			_post.grain_mode = ((_post.grain_mode + 1) % 3) as HD2DPostProcessor.GrainMode
		KEY_L:
			_post.low_spec_mode = not _post.low_spec_mode
		KEY_P:
			_pixel_mode = not _pixel_mode
			_apply_render_mode()
		KEY_H:
			_hud_label.visible = not _hud_label.visible
	_update_hud()


# --- Pipeline -----------------------------------------------------------------------------------

func _setup_render_pipeline() -> void:
	_vp_3d = SubViewport.new()
	_vp_3d.name = "WorldSubViewport"
	_vp_3d.own_world_3d = true
	_vp_3d.transparent_bg = true  # alpha separates world from the soft HD backdrop
	_vp_3d.msaa_3d = Viewport.MSAA_DISABLED
	_vp_3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp_3d)
	_world_root = Node3D.new()
	_world_root.name = "World3D"
	_vp_3d.add_child(_world_root)

	_post = get_node_or_null("HD2DPostProcessor") as HD2DPostProcessor
	if _post == null:
		_post = HD2DPostProcessor.new()
		_post.name = "HD2DPostProcessor"
		add_child(_post)
	_post.bind_source_viewport(_vp_3d)


func _setup_environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.40, 0.44, 0.72)
	env.ambient_light_energy = 0.36
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 2.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.27, 0.22, 0.38)
	env.fog_density = 0.016
	env.fog_sky_affect = 0.0
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	_world_root.add_child(world_env)

	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.light_color = Color(0.62, 0.70, 1.0)
	moon.light_energy = 0.40
	moon.shadow_enabled = true
	moon.shadow_bias = 0.03
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.directional_shadow_max_distance = 18.0
	moon.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	_world_root.add_child(moon)

	# Afterglow from the horizon behind the fortress: warm rim on tops and left/right edges.
	var dusk: DirectionalLight3D = DirectionalLight3D.new()
	dusk.name = "AfterglowRim"
	dusk.light_color = Color(1.0, 0.56, 0.42)
	dusk.light_energy = 0.20
	dusk.rotation_degrees = Vector3(-24.0, 152.0, 0.0)
	_world_root.add_child(dusk)

	_ink = MeshInstance3D.new()
	_ink.name = "InkEdge"
	_ink.mesh = QuadMesh.new()
	_ink.extra_cull_margin = 16384.0
	_ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink_mat: ShaderMaterial = ShaderMaterial.new()
	ink_mat.shader = INK_SHADER
	ink_mat.render_priority = -10
	_ink.material_override = ink_mat
	_world_root.add_child(_ink)


# --- Diorama ------------------------------------------------------------------------------------

func _add_block(block_name: String, size: Vector3, centre: Vector3, mat: Material) -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = block_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = centre
	_world_root.add_child(mi)


func _build_terrain() -> void:
	var ground: ShaderMaterial = ShaderMaterial.new()
	ground.shader = TERRAIN_SHADER
	ground.set_shader_parameter("top_tex", COBBLE_TEX)
	ground.set_shader_parameter("side_tex", ASHLAR_TEX)
	ground.set_shader_parameter("edge_fade_x", 3.6)
	ground.set_shader_parameter("top_tint", Color(0.80, 0.83, 0.86))
	ground.set_shader_parameter("side_tint", Color(0.80, 0.78, 0.82))
	var wall: ShaderMaterial = ground.duplicate() as ShaderMaterial
	wall.set_shader_parameter("top_tex", ASHLAR_TEX)
	wall.set_shader_parameter("grid_strength", 0.0)
	wall.set_shader_parameter("side_tint", Color(0.78, 0.76, 0.80))
	wall.set_shader_parameter("top_tint", Color(0.95, 0.94, 0.96))

	_add_block("LowerGround", Vector3(14.0, 0.5, 12.0), Vector3(0.0, -0.25, 0.0), ground)
	_add_block("Terrace", Vector3(12.0, 1.0, 4.0), Vector3(0.0, 0.5, -3.25), ground)
	_add_block("TerraceLip", Vector3(12.0, 0.125, 0.125), Vector3(0.0, 0.94, -1.20), wall)

	# Low curtain wall tying the free-standing gate into a fortress line.
	for side: float in [-1.0, 1.0]:
		var x0: float = 0.15 + side * 1.55
		_add_block("Curtain", Vector3(4.4, 0.75, 0.40), Vector3(x0 + side * 2.2, 1.375, -3.05), wall)
		for i: int in range(6):
			_add_block("Merlon", Vector3(0.42, 0.28, 0.40), Vector3(x0 + side * (0.35 + 0.75 * float(i)), 1.89, -3.05), wall)


func _build_props() -> void:
	_spawn_prop("prop_fortress_gate_01_hd", Vector3(0.15, 1.0, -2.55), 3.2, 0.0, {"albedo_tint": Color(1.05, 0.98, 0.95), "joint_contrast": 1.7})
	_spawn_prop("prop_wooden_ladder_01", Vector3(-1.65, 0.0, -1.06), 1.42)
	_spawn_prop("prop_stone_rubble_pillar_01", Vector3(-0.75, 0.0, 0.65), 1.05, 12.0, {}, RUBBLE_FIX_PATH)
	_spawn_prop("prop_wooden_barricade_01", Vector3(1.45, 0.0, 0.55), 1.0, -8.0, {"albedo_tint": Color(0.88, 0.78, 0.66), "joint_contrast": 0.35, "tex_saturation": 1.0})
	_spawn_prop("prop_treasure_chest_01_hd", Vector3(2.30, 0.0, -0.35), 0.68, -22.0)

	var brazier_pos: Vector3 = Vector3(2.25, 1.0, -1.75)
	_spawn_prop("prop_iron_brazier_01", brazier_pos, 0.78, 0.0, {
		"emit_center": brazier_pos + Vector3(0.0, 0.72, 0.0), "emit_radius": 0.42,
		"emit_color": FIRE_COLOR, "emit_energy": 1.3, "emit_threshold": 0.45,
	})
	_brazier_light = _add_omni(brazier_pos + Vector3(0.0, 1.05, 0.12), FIRE_COLOR, 2.5, 6.5, true)
	_add_flame(brazier_pos + Vector3(0.0, 0.66, 0.06), Vector2(0.46, 0.62))
	_add_sparks(brazier_pos + Vector3(0.0, 0.95, 0.0))
	_post.add_glow(brazier_pos + Vector3(0.0, 0.92, 0.0), 0.34, FIRE_COLOR, 0.85)

	var lantern_pos: Vector3 = Vector3(-2.35, 0.0, 0.25)
	var lamp_glass: Vector3 = lantern_pos + Vector3(0.36, 1.10, 0.10)
	_spawn_prop("prop_lantern_post_01", lantern_pos, 2.0, 0.0, {
		"albedo_tint": Color(0.80, 0.76, 0.76),
		"emit_center": lamp_glass, "emit_radius": 0.26,
		"emit_color": LAMP_COLOR, "emit_energy": 1.25, "emit_threshold": 0.40,
	})
	_lantern_light = _add_omni(lamp_glass + Vector3(0.10, -0.05, 0.42), LAMP_COLOR, 1.7, 5.6, true)
	_post.add_glow(lamp_glass, 0.32, LAMP_COLOR, 0.75)


func _add_omni(pos: Vector3, color: Color, energy: float, reach: float, shadows: bool) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.1
	l.shadow_enabled = shadows
	l.shadow_bias = 0.04
	l.position = pos
	_world_root.add_child(l)
	return l


func _add_quad(pos: Vector3, size: Vector2, mat: Material) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_root.add_child(mi)
	return mi


func _add_flame(base: Vector3, size: Vector2) -> void:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = FLAME_SHADER
	mat.set_shader_parameter("noise_tex", NOISE_TEX)
	_add_quad(base + Vector3(0.0, size.y * 0.5, 0.0), size, mat)


func _add_sparks(pos: Vector3) -> void:
	var p: CPUParticles3D = CPUParticles3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.018, 0.018)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = Color(1.0, 0.66, 0.26)
	quad.material = mat
	p.mesh = quad
	p.amount = 14
	p.lifetime = 2.2
	p.preprocess = 2.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.16
	p.direction = Vector3.UP
	p.spread = 22.0
	p.gravity = Vector3(0.10, 0.12, 0.0)
	p.initial_velocity_min = 0.20
	p.initial_velocity_max = 0.55
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = pos
	_world_root.add_child(p)


func _build_mist() -> void:
	# [position, size, opacity, seed]: behind the curtain wall, then a thin veil at the terrace foot.
	var cards: Array[Array] = [
		[Vector3(0.0, 1.45, -4.9), Vector2(15.0, 2.3), 0.80, 0.13],
		[Vector3(0.0, 1.15, -4.2), Vector2(14.0, 0.9), 0.55, 0.81],
		[Vector3(0.0, 0.20, -0.95), Vector2(13.0, 0.95), 0.34, 0.57],
	]
	for c: Array in cards:
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = MIST_SHADER
		mat.set_shader_parameter("noise_tex", NOISE_TEX)
		mat.set_shader_parameter("opacity", c[2])
		mat.set_shader_parameter("seed", c[3])
		_add_quad(c[0], c[1], mat)


func _load_ref_texture(file: String) -> ImageTexture:
	var path: String = ProjectSettings.globalize_path("res://").path_join(HERO_REF_DIR + file).simplify_path()
	if not FileAccess.file_exists(path):
		return null
	return ImageTexture.create_from_image(Image.load_from_file(path))


func _build_hero(feet: Vector3) -> void:
	var sheet: ImageTexture = _load_ref_texture("hero_walk_sheet.png")
	if sheet == null:
		return
	const METRES_PER_PX: float = 1.02 / 64.0
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SPRITE_SHADER
	mat.set_shader_parameter("albedo_tex", sheet)
	mat.set_shader_parameter("normal_tex", _load_ref_texture("hero_normal_sheet.png"))
	mat.set_shader_parameter("emissive_tex", _load_ref_texture("hero_emissive_sheet.png"))
	mat.set_shader_parameter("metres_per_px", METRES_PER_PX)
	var hero: MeshInstance3D = _add_quad(feet, Vector2.ONE, mat)
	hero.name = "Hero"
	hero.extra_cull_margin = 1.0

	# Separate shadow-only card: the visible quad is screen-snapped, its shadow must stay in world space.
	var caster: Sprite3D = Sprite3D.new()
	caster.texture = sheet
	caster.hframes = 4
	caster.pixel_size = METRES_PER_PX
	caster.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	caster.shaded = true
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	caster.position = feet + Vector3(0.0, 0.48, 0.0)
	_world_root.add_child(caster)

	_add_omni(feet + Vector3(0.36, 0.36, 0.22), LAMP_COLOR, 0.55, 1.7, false)


func _collect_meshes(node: Node, out_list: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out_list.append(node as MeshInstance3D)
	for c: Node in node.get_children():
		_collect_meshes(c, out_list)


func _with_mipmaps(path: String) -> ImageTexture:
	var img: Image = (load(path) as Texture2D).get_image()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _spawn_prop(stem: String, pos: Vector3, scl: float, rot_y_deg: float = 0.0, shader_params: Dictionary = {}, master_override: String = "") -> Node3D:
	var scn: PackedScene = load(PROP_DIR + stem + ".glb") as PackedScene
	if scn == null:
		return null
	var inst: Node3D = scn.instantiate() as Node3D
	inst.position = pos
	inst.scale = Vector3.ONE * scl
	inst.rotation_degrees.y = rot_y_deg
	_world_root.add_child(inst)

	var override_tex: Texture2D = _with_mipmaps(master_override) if master_override != "" else null
	var pixel_tex: Texture2D = load(PIXEL_TEX_DIR + stem + "_pixel.png") as Texture2D
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(inst, meshes)
	for mi: MeshInstance3D in meshes:
		for s: int in range(mi.mesh.get_surface_count()):
			var orig: StandardMaterial3D = mi.get_active_material(s) as StandardMaterial3D
			if orig == null:
				continue
			# Mandatory HD-2D matte override (AGENTS.md rule 7)
			var smooth_mat: StandardMaterial3D = orig.duplicate() as StandardMaterial3D
			smooth_mat.metallic = 0.0
			smooth_mat.metallic_texture = null
			smooth_mat.roughness_texture = null
			smooth_mat.roughness = 0.86
			smooth_mat.metallic_specular = 0.18
			smooth_mat.normal_scale = 0.55
			if override_tex != null:
				smooth_mat.albedo_texture = override_tex

			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = PROP_SHADER
			if orig.normal_enabled and orig.normal_texture != null:
				mat.set_shader_parameter("use_normal_map", true)
				mat.set_shader_parameter("normal_tex", orig.normal_texture)
				mat.set_shader_parameter("normal_strength", 0.55)
			for key: String in shader_params:
				mat.set_shader_parameter(key, shader_params[key])
			_prop_entries.append({
				"mi": mi, "surface": s, "smooth_mat": smooth_mat, "hd2d_mat": mat,
				"master_tex": smooth_mat.albedo_texture, "pixel_tex": pixel_tex,
				"joint": float(shader_params.get("joint_contrast", 0.55)),
			})
	return inst


func _apply_render_mode() -> void:
	var grid: bool = _post.is_pixel_grid()
	for e: Dictionary in _prop_entries:
		var mat: ShaderMaterial = e["hd2d_mat"]
		mat.set_shader_parameter("albedo_tex", e["master_tex"] if grid else e["pixel_tex"])
		mat.set_shader_parameter("use_sharp_bilinear", not grid)
		mat.set_shader_parameter("joint_contrast", float(e["joint"]) if grid else 0.0)
		(e["mi"] as MeshInstance3D).set_surface_override_material(int(e["surface"]), mat if _pixel_mode else e["smooth_mat"])
	_ink.visible = grid and not _post.low_spec_mode
	_brazier_light.shadow_enabled = not _post.low_spec_mode
	_update_hud()


# --- Camera, HUD, tooling -----------------------------------------------------------------------

func _setup_camera_and_hud() -> void:
	_cam = Camera3D.new()
	_cam.fov = 36.0
	_cam.position = Vector3(0.15, 3.65, 6.20)
	_world_root.add_child(_cam)
	_cam.look_at(Vector3(0.05, 1.05, -0.75), Vector3.UP)
	_cam.current = true

	var hud: CanvasLayer = CanvasLayer.new()
	hud.name = "HUDLayer"
	hud.layer = 20
	add_child(hud)
	_hud_label = Label.new()
	_hud_label.position = Vector2(28, 22)
	_hud_label.add_theme_font_size_override("font_size", 21)
	_hud_label.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88, 0.95))
	_hud_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_hud_label.add_theme_constant_override("shadow_offset_x", 2)
	_hud_label.add_theme_constant_override("shadow_offset_y", 2)
	hud.add_child(_hud_label)


func _update_hud() -> void:
	if _hud_label == null:
		return
	_hud_label.text = "%s | Post %s%s | %s   [Space: Post  G: Grain  L: Low-Spec  P: Props  H: HUD]" % [
		MODE_NAMES[_post.grain_mode],
		"ON" if _post.post_enabled else "OFF",
		" / LOW-SPEC" if _post.low_spec_mode else "",
		"HD-2D props" if _pixel_mode else "Smooth props",
	]


func _set_mode(grain: HD2DPostProcessor.GrainMode, low_spec: bool, post_on: bool) -> void:
	_post.grain_mode = grain
	_post.low_spec_mode = low_spec
	_post.post_enabled = post_on
	_update_hud()


func _run_capture(out_dir: String) -> void:
	_hud_label.visible = false
	var shots: Dictionary = {
		"grid270": [HD2DPostProcessor.GrainMode.PIXEL_270, false, true],
		"grid360": [HD2DPostProcessor.GrainMode.PIXEL_360, false, true],
		"hd_native": [HD2DPostProcessor.GrainMode.HD_NATIVE, false, true],
		"grid270_lowspec": [HD2DPostProcessor.GrainMode.PIXEL_270, true, true],
		"grid270_post_off": [HD2DPostProcessor.GrainMode.PIXEL_270, false, false],
		"smooth_props": [HD2DPostProcessor.GrainMode.HD_NATIVE, false, true, false],
	}
	var wanted: PackedStringArray = PackedStringArray()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			wanted = arg.trim_prefix("--shots=").split(",")
	for shot: String in shots:
		if not wanted.is_empty() and not wanted.has(shot):
			continue
		var m: Array = shots[shot]
		_pixel_mode = m.size() < 4
		_set_mode(m[0], m[1], m[2])
		for _i: int in range(10):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var err: Error = get_viewport().get_texture().get_image().save_png(out_dir.path_join(shot + ".png"))
		print("[CAPTURE] %s.png %s" % [shot, error_string(err)])
	get_tree().quit()


func _run_bench() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for grain: int in range(3):
		for low: bool in [false, true]:
			_set_mode(grain as HD2DPostProcessor.GrainMode, low, true)
			for _i: int in range(30):
				await get_tree().process_frame
			var t0: int = Time.get_ticks_usec()
			var frames: int = 0
			while Time.get_ticks_usec() - t0 < 4_000_000:
				await get_tree().process_frame
				frames += 1
			var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0 / float(frames)
			print("[BENCH] %-44s low=%s  %.2f ms  %.0f fps" % [MODE_NAMES[grain], low, ms, 1000.0 / ms])
	get_tree().quit()
