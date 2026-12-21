extends Node3D

const LANTERN_PATH: String = "res://assets/props/prop_lantern_post_01.glb"
const BARRICADE_PATH: String = "res://assets/props/prop_wooden_barricade_01.glb"
const CHEST_HD_PATH: String = "res://assets/props/prop_treasure_chest_01_hd.glb"
const GATE_HD_PATH: String = "res://assets/props/prop_fortress_gate_01_hd.glb"
const BRAZIER_PATH: String = "res://assets/props/prop_iron_brazier_01.glb"
const LADDER_PATH: String = "res://assets/props/prop_wooden_ladder_01.glb"
const RUBBLE_PATH: String = "res://assets/props/prop_stone_rubble_pillar_01.glb"

const PIXEL_SHADER_PATH: String = "res://shaders/hd2d_prop_pixel.gdshader"
const POST_PROCESSOR_SCRIPT := preload("res://scripts/presentation/hd2d_post_processor.gd")
const PIXEL_TEX_DIR: String = "res://assets/props/pixel_tex/"
const RUBBLE_SMOOTH_FIX_PATH: String = "res://assets/props/tuned_smooth/prop_stone_rubble_pillar_01_antique_smooth.png"
const HERO_REF_PATH: String = "d:/alveria-tactics/reference/hd2d-nano-banana-3-pipeline/godot_project/assets/hero_walk_0.png"
const ARTIFACT_DIR: String = "C:/Users/81808/.gemini/antigravity/brain/51f16e67-32db-46a1-a6bc-a167cfa332d7"

var _vp_3d: SubViewport
var _world_root: Node3D
var _post_processor: POST_PROCESSOR_SCRIPT

var _cam: Camera3D
var _world_env: WorldEnvironment
var _moon_light: DirectionalLight3D
var _lantern_light: OmniLight3D
var _brazier_light: OmniLight3D
var _hud_label: Label
var _diorama_root: Node3D
var _pixel_shader: Shader

var _prop_entries: Array[Dictionary] = []
var _pixel_mode: bool = true
var _capture_mode: bool = false


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--capture":
			_capture_mode = true

	_pixel_shader = load(PIXEL_SHADER_PATH) as Shader
	_setup_render_pipeline()
	_setup_environment()
	_build_diorama_scene()
	_setup_camera_and_hud()
	_apply_render_mode(_pixel_mode)
	_update_hud()

	if _capture_mode:
		call_deferred("_run_capture")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				# Phase B A/B Toggle: Post-FX OFF (Before) <-> Post-FX ON (After)
				if _post_processor != null:
					_post_processor.post_enabled = not _post_processor.post_enabled
					_update_hud()
			KEY_L:
				# Low-Spec / Mobile Power-Saving Toggle
				if _post_processor != null:
					_post_processor.low_spec_mode = not _post_processor.low_spec_mode
					_update_hud()
			KEY_P:
				# Keep existing Prop Texture Smooth <-> Pixel toggle intact
				_pixel_mode = not _pixel_mode
				_apply_render_mode(_pixel_mode)
				_update_hud()


func _setup_render_pipeline() -> void:
	_vp_3d = SubViewport.new()
	_vp_3d.name = "WorldSubViewport"
	_vp_3d.size = Vector2i(1920, 1080)
	_vp_3d.own_world_3d = true
	_vp_3d.transparent_bg = false
	_vp_3d.msaa_3d = Viewport.MSAA_DISABLED
	_vp_3d.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_vp_3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp_3d)

	_world_root = Node3D.new()
	_world_root.name = "World3D"
	_vp_3d.add_child(_world_root)

	_post_processor = get_node_or_null("HD2DPostProcessor") as POST_PROCESSOR_SCRIPT
	if _post_processor == null:
		_post_processor = POST_PROCESSOR_SCRIPT.new()
		_post_processor.name = "HD2DPostProcessor"
		add_child(_post_processor)
	_post_processor.bind_source_viewport(_vp_3d)


func _setup_environment() -> void:
	_world_env = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.075, 0.145, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.32, 0.52, 1.0)
	env.ambient_light_energy = 0.58
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.fog_enabled = true
	env.fog_light_color = Color(0.10, 0.15, 0.27, 1.0)
	env.fog_density = 0.018
	_world_env.environment = env
	_world_root.add_child(_world_env)

	_moon_light = DirectionalLight3D.new()
	_moon_light.light_color = Color(0.55, 0.70, 1.0, 1.0)
	_moon_light.light_energy = 0.52
	_moon_light.shadow_enabled = true
	_moon_light.shadow_bias = 0.03
	_moon_light.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	_world_root.add_child(_moon_light)


func _create_cobble_tile_texture() -> ImageTexture:
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4201
	img.fill(Color(0.16, 0.17, 0.20, 1.0))

	var rows: int = 4
	var cols: int = 4
	var cell_h: int = sz / rows
	var cell_w: int = sz / cols
	for r: int in range(rows):
		var offset_x: int = (cell_w / 2) if (r % 2 == 1) else 0
		for c: int in range(cols + 1):
			var shade: float = rng.randf_range(0.32, 0.43)
			var warm: float = rng.randf_range(-0.02, 0.03)
			var col: Color = Color(shade + warm, shade + warm * 0.5, shade + 0.03, 1.0)
			var x0: int = c * cell_w + offset_x - cell_w
			var y0: int = r * cell_h
			for py: int in range(y0 + 1, y0 + cell_h - 1):
				for px: int in range(x0 + 1, x0 + cell_w - 1):
					var wx: int = posmod(px, sz)
					var wy: int = posmod(py, sz)
					var noise: float = rng.randf_range(-0.025, 0.025)
					var bevel: float = 0.045 if (py == y0 + 1 or px == x0 + 1) else (-0.045 if (py == y0 + cell_h - 2) else 0.0)
					img.set_pixel(wx, wy, Color(
						clampf(col.r + noise + bevel, 0.0, 1.0),
						clampf(col.g + noise + bevel, 0.0, 1.0),
						clampf(col.b + noise + bevel, 0.0, 1.0),
						1.0
					))

	var grid_col: Color = Color(0.55, 0.64, 0.78, 1.0)
	for i: int in range(sz):
		img.set_pixel(i, 0, img.get_pixel(i, 0).lerp(grid_col, 0.35))
		img.set_pixel(0, i, img.get_pixel(0, i).lerp(grid_col, 0.35))

	return ImageTexture.create_from_image(img)


func _create_radial_glow_texture() -> ImageTexture:
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var d: float = Vector2(float(x) - half + 0.5, float(y) - half + 0.5).length() / half
			var falloff: float = clampf(1.0 - d, 0.0, 1.0)
			var a: float = pow(falloff, 3.0) * 0.75
			var r: float = 1.0 * a
			var g: float = lerpf(0.86, 0.36, clampf(d, 0.0, 1.0)) * a
			var b: float = lerpf(0.42, 0.05, clampf(d, 0.0, 1.0)) * a
			img.set_pixel(x, y, Color(r, g, b, a))
	return ImageTexture.create_from_image(img)


func _load_image_tex(res_path: String) -> ImageTexture:
	var global_p: String = ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(global_p):
		return null
	var img: Image = Image.load_from_file(global_p)
	if img == null:
		return null
	return ImageTexture.create_from_image(img)


func _collect_meshes(node: Node, out_list: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out_list.append(node as MeshInstance3D)
	for c: Node in node.get_children():
		_collect_meshes(c, out_list)


func _spawn_prop(parent: Node3D, prop_stem: String, path: String, pos: Vector3, scl: float, rot_y_deg: float = 0.0, smooth_override_path: String = "") -> Node3D:
	var scn: PackedScene = load(path) as PackedScene
	if scn == null:
		return null
	var inst: Node3D = scn.instantiate() as Node3D
	inst.position = pos
	inst.scale = Vector3(scl, scl, scl)
	inst.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	parent.add_child(inst)

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(inst, meshes)

	var smooth_tex_override: ImageTexture = _load_image_tex(smooth_override_path) if smooth_override_path != "" else null
	var pixel_tex: ImageTexture = _load_image_tex(PIXEL_TEX_DIR + prop_stem + "_pixel.png")

	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		for s: int in range(mi.mesh.get_surface_count()):
			var orig: Material = mi.get_active_material(s)
			if not (orig is StandardMaterial3D):
				continue
			var orig_std: StandardMaterial3D = orig as StandardMaterial3D

			var smooth_mat: StandardMaterial3D = orig_std.duplicate() as StandardMaterial3D
			smooth_mat.metallic = 0.0
			smooth_mat.metallic_texture = null
			smooth_mat.roughness_texture = null
			smooth_mat.roughness = 0.86
			smooth_mat.metallic_specular = 0.18
			if smooth_tex_override != null:
				smooth_mat.albedo_texture = smooth_tex_override
			if smooth_mat.normal_enabled:
				smooth_mat.normal_scale = 0.55

			var pixel_mat: ShaderMaterial = ShaderMaterial.new()
			pixel_mat.shader = _pixel_shader
			pixel_mat.set_shader_parameter("albedo_tex", pixel_tex if pixel_tex != null else smooth_mat.albedo_texture)
			pixel_mat.set_shader_parameter("use_sharp_bilinear", true)
			pixel_mat.set_shader_parameter("matte_roughness", 0.86)
			pixel_mat.set_shader_parameter("matte_specular", 0.18)
			if orig_std.normal_enabled and orig_std.normal_texture != null:
				pixel_mat.set_shader_parameter("use_normal_map", true)
				pixel_mat.set_shader_parameter("normal_tex", orig_std.normal_texture)
				pixel_mat.set_shader_parameter("normal_strength", 0.45)
			else:
				pixel_mat.set_shader_parameter("use_normal_map", false)

			_prop_entries.append({
				"mi": mi,
				"surface": s,
				"smooth_mat": smooth_mat,
				"pixel_mat": pixel_mat,
			})
	return inst


func _apply_render_mode(use_pixel: bool) -> void:
	for entry: Dictionary in _prop_entries:
		var mi: MeshInstance3D = entry["mi"] as MeshInstance3D
		var surf: int = int(entry["surface"])
		mi.set_surface_override_material(surf, entry["pixel_mat"] if use_pixel else entry["smooth_mat"])


func _update_hud() -> void:
	if _hud_label == null or _post_processor == null:
		return
	var post_tag: String = "[A] BEFORE (Post-FX OFF)"
	if _post_processor.post_enabled:
		if _post_processor.low_spec_mode:
			post_tag = "[B-LOW] AFTER Phase B (Low-Spec 0.75x + Fast 5-Tap)"
		else:
			post_tag = "[B] AFTER Phase B (HD-2D Tilt-Shift + Bloom + Vignette + Grade)"
	var tex_tag: String = "PixelTex" if _pixel_mode else "SmoothTex"
	_hud_label.text = "HD2D-PhaseB | %s | %s  [Space: A/B  L: Low-Spec  P: Tex]" % [post_tag, tex_tag]


func _make_floor_plane(parent: Node3D, cobble_tex: ImageTexture, sz: Vector2, pos: Vector3) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = sz
	mi.mesh = pm
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = cobble_tex
	mat.uv1_scale = Vector3(sz.x, sz.y, 1.0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.90
	mat.metallic = 0.0
	mat.metallic_specular = 0.15
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


func _build_diorama_scene() -> void:
	_diorama_root = Node3D.new()
	_diorama_root.name = "DioramaShowcase"
	_world_root.add_child(_diorama_root)

	var cobble_tex: ImageTexture = _create_cobble_tile_texture()
	_make_floor_plane(_diorama_root, cobble_tex, Vector2(12.0, 12.0), Vector3(0.0, 0.0, 0.0))

	var terrace: MeshInstance3D = MeshInstance3D.new()
	var tbox: BoxMesh = BoxMesh.new()
	tbox.size = Vector3(10.0, 1.0, 4.0)
	terrace.mesh = tbox
	var tmat: StandardMaterial3D = StandardMaterial3D.new()
	tmat.albedo_texture = cobble_tex
	tmat.uv1_scale = Vector3(10.0, 4.0, 1.0)
	tmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	tmat.roughness = 0.92
	tmat.albedo_color = Color(0.84, 0.85, 0.90, 1.0)
	terrace.material_override = tmat
	terrace.position = Vector3(0.0, 0.5, -3.25)
	_diorama_root.add_child(terrace)

	_spawn_prop(_diorama_root, "prop_fortress_gate_01_hd", GATE_HD_PATH, Vector3(0.15, 1.0, -2.55), 3.2, 0.0)
	_spawn_prop(_diorama_root, "prop_wooden_ladder_01", LADDER_PATH, Vector3(-1.65, 0.0, -1.06), 1.42, 0.0)

	var brazier: Node3D = _spawn_prop(_diorama_root, "prop_iron_brazier_01", BRAZIER_PATH, Vector3(2.25, 1.0, -1.75), 0.78, 0.0)
	if brazier != null:
		_brazier_light = OmniLight3D.new()
		_brazier_light.light_color = Color(1.0, 0.54, 0.18, 1.0)
		_brazier_light.light_energy = 3.2
		_brazier_light.omni_range = 8.0
		_brazier_light.omni_attenuation = 1.15
		_brazier_light.shadow_enabled = true
		_brazier_light.shadow_bias = 0.04
		_brazier_light.position = brazier.position + Vector3(0.0, 0.88, 0.05)
		_diorama_root.add_child(_brazier_light)

		var b_halo: Sprite3D = Sprite3D.new()
		b_halo.texture = _create_radial_glow_texture()
		b_halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		b_halo.pixel_size = 0.0068
		b_halo.position = brazier.position + Vector3(0.0, 0.78, 0.05)
		var b_mat: StandardMaterial3D = StandardMaterial3D.new()
		b_mat.albedo_texture = b_halo.texture
		b_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		b_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		b_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		b_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		b_mat.albedo_color = Color(1.0, 0.65, 0.25, 0.85)
		b_halo.material_override = b_mat
		_diorama_root.add_child(b_halo)

	var lantern: Node3D = _spawn_prop(_diorama_root, "prop_lantern_post_01", LANTERN_PATH, Vector3(-2.35, 0.0, 0.25), 2.0, 0.0)
	if lantern != null:
		_lantern_light = OmniLight3D.new()
		_lantern_light.light_color = Color(1.0, 0.68, 0.30, 1.0)
		_lantern_light.light_energy = 2.8
		_lantern_light.omni_range = 8.5
		_lantern_light.omni_attenuation = 1.1
		_lantern_light.shadow_enabled = true
		_lantern_light.shadow_bias = 0.04
		_lantern_light.position = lantern.position + Vector3(0.32, 1.18, 0.16)
		_diorama_root.add_child(_lantern_light)

		var l_halo: Sprite3D = Sprite3D.new()
		l_halo.texture = _create_radial_glow_texture()
		l_halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l_halo.pixel_size = 0.0068
		l_halo.position = lantern.position + Vector3(0.28, 1.24, 0.14)
		var l_mat: StandardMaterial3D = StandardMaterial3D.new()
		l_mat.albedo_texture = l_halo.texture
		l_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		l_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		l_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		l_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		l_mat.albedo_color = Color(1.0, 0.82, 0.50, 0.82)
		l_halo.material_override = l_mat
		_diorama_root.add_child(l_halo)

	_spawn_prop(_diorama_root, "prop_stone_rubble_pillar_01", RUBBLE_PATH, Vector3(-0.75, 0.0, 0.65), 1.05, 12.0, RUBBLE_SMOOTH_FIX_PATH)
	_spawn_prop(_diorama_root, "prop_wooden_barricade_01", BARRICADE_PATH, Vector3(1.45, 0.0, 0.55), 1.0, -8.0)
	_spawn_prop(_diorama_root, "prop_treasure_chest_01_hd", CHEST_HD_PATH, Vector3(2.30, 0.0, -0.35), 0.68, -22.0)

	if FileAccess.file_exists(HERO_REF_PATH):
		var hero_img: Image = Image.load_from_file(HERO_REF_PATH)
		if hero_img != null:
			var hero_tex: ImageTexture = ImageTexture.create_from_image(hero_img)
			var hero_spr: Sprite3D = Sprite3D.new()
			hero_spr.texture = hero_tex
			hero_spr.centered = false
			hero_spr.offset = Vector2(-float(hero_img.get_width()) * 0.5, 0.0)
			hero_spr.pixel_size = 1.02 / float(hero_img.get_height())
			hero_spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			hero_spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			hero_spr.alpha_scissor_threshold = 0.5
			hero_spr.shaded = true
			hero_spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			hero_spr.position = Vector3(0.30, 0.0, 0.90)
			_diorama_root.add_child(hero_spr)


func _setup_camera_and_hud() -> void:
	_cam = Camera3D.new()
	_cam.fov = 36.0
	_cam.position = Vector3(0.15, 3.65, 6.20)
	_world_root.add_child(_cam)
	_cam.look_at(Vector3(0.05, 1.05, -0.75), Vector3.UP)
	_cam.current = true

	var cl: CanvasLayer = CanvasLayer.new()
	cl.name = "HUDLayer"
	cl.layer = 20
	add_child(cl)
	_hud_label = Label.new()
	_hud_label.position = Vector2(28, 22)
	_hud_label.add_theme_font_size_override("font_size", 21)
	_hud_label.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88, 0.95))
	_hud_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_hud_label.add_theme_constant_override("shadow_offset_x", 2)
	_hud_label.add_theme_constant_override("shadow_offset_y", 2)
	cl.add_child(_hud_label)


func set_phase_b_mode(post_on: bool, low_spec: bool) -> void:
	if _post_processor != null:
		_post_processor.post_enabled = post_on
		_post_processor.low_spec_mode = low_spec
	_update_hud()


func _run_capture() -> void:
	# [A] BEFORE: Phase B Post-FX OFF (exact same camera & scene baseline)
	set_phase_b_mode(false, false)
	for _i: int in range(8):
		await get_tree().process_frame
	var img_a: Image = get_viewport().get_texture().get_image()
	img_a.save_png(ARTIFACT_DIR + "/phase_b_A_before.png")
	print("[CAPTURE] Saved phase_b_A_before.png")

	# [B] AFTER: Phase B HD-2D Post-FX ON (HIGH quality)
	set_phase_b_mode(true, false)
	for _i: int in range(6):
		await get_tree().process_frame
	var img_b: Image = get_viewport().get_texture().get_image()
	img_b.save_png(ARTIFACT_DIR + "/phase_b_B_after_high.png")
	print("[CAPTURE] Saved phase_b_B_after_high.png")

	# [B-LOW] AFTER: Phase B Low-Spec / Mobile Power-Saving Mode
	set_phase_b_mode(true, true)
	for _i: int in range(6):
		await get_tree().process_frame
	var img_low: Image = get_viewport().get_texture().get_image()
	img_low.save_png(ARTIFACT_DIR + "/phase_b_B_after_lowspec.png")
	print("[CAPTURE] Saved phase_b_B_after_lowspec.png")

	get_tree().quit(0)
