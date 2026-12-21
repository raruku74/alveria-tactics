extends Node3D

const LANTERN_PATH: String = "res://assets/props/prop_lantern_post_01.glb"
const BARRICADE_PATH: String = "res://assets/props/prop_wooden_barricade_01.glb"
const CHEST_HD_PATH: String = "res://assets/props/prop_treasure_chest_01_hd.glb"
const HERO_REF_PATH: String = "d:/alveria-tactics/reference/hd2d-nano-banana-3-pipeline/godot_project/assets/hero_walk_0.png"
const ARTIFACT_DIR: String = "C:/Users/81808/.gemini/antigravity/brain/51f16e67-32db-46a1-a6bc-a167cfa332d7"

var _cam: Camera3D
var _world_env: WorldEnvironment
var _moon_light: DirectionalLight3D
var _studio_light: DirectionalLight3D
var _lantern_light: OmniLight3D
var _lantern_halo: Sprite3D
var _hud_label: Label
var _chest_raw_node: Node3D
var _chest_matte_node: Node3D
var _capture_mode: bool = false


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--capture":
			_capture_mode = true

	_setup_environment()
	_build_diorama_floor()
	_build_props_and_hero()
	_setup_camera_and_hud()

	if _capture_mode:
		call_deferred("_run_capture")


func _setup_environment() -> void:
	_world_env = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.055, 0.082, 0.155, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.32, 0.52, 1.0)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.fog_enabled = true
	env.fog_light_color = Color(0.11, 0.16, 0.28, 1.0)
	env.fog_density = 0.025
	_world_env.environment = env
	add_child(_world_env)

	_moon_light = DirectionalLight3D.new()
	_moon_light.light_color = Color(0.55, 0.70, 1.0, 1.0)
	_moon_light.light_energy = 0.55
	_moon_light.shadow_enabled = true
	_moon_light.shadow_bias = 0.03
	_moon_light.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
	add_child(_moon_light)

	_studio_light = DirectionalLight3D.new()
	_studio_light.light_color = Color(1.0, 0.98, 0.94, 1.0)
	_studio_light.light_energy = 0.85
	_studio_light.shadow_enabled = true
	_studio_light.rotation_degrees = Vector3(-38.0, 28.0, 0.0)
	_studio_light.visible = false
	add_child(_studio_light)


func _create_cobble_tile_texture() -> ImageTexture:
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4201

	img.fill(Color(0.17, 0.18, 0.21, 1.0))

	var rows: int = 4
	var cols: int = 4
	var cell_h: int = sz / rows
	var cell_w: int = sz / cols
	for r: int in range(rows):
		var offset_x: int = (cell_w / 2) if (r % 2 == 1) else 0
		for c: int in range(cols + 1):
			var shade: float = rng.randf_range(0.32, 0.44)
			var warm: float = rng.randf_range(-0.02, 0.03)
			var col: Color = Color(shade + warm, shade + warm * 0.5, shade + 0.03, 1.0)
			var x0: int = c * cell_w + offset_x - cell_w
			var y0: int = r * cell_h
			for py: int in range(y0 + 2, y0 + cell_h - 2):
				for px: int in range(x0 + 2, x0 + cell_w - 2):
					var wx: int = posmod(px, sz)
					var wy: int = posmod(py, sz)
					var noise: float = rng.randf_range(-0.03, 0.03)
					var bevel: float = 0.04 if (py == y0 + 2 or px == x0 + 2) else (-0.04 if (py == y0 + cell_h - 3) else 0.0)
					var fc: Color = Color(
						clampf(col.r + noise + bevel, 0.0, 1.0),
						clampf(col.g + noise + bevel, 0.0, 1.0),
						clampf(col.b + noise + bevel, 0.0, 1.0),
						1.0
					)
					img.set_pixel(wx, wy, fc)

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
			var a: float = pow(falloff, 3.0) * 0.78
			var r: float = 1.0 * a
			var g: float = lerpf(0.88, 0.42, clampf(d, 0.0, 1.0)) * a
			var b: float = lerpf(0.48, 0.06, clampf(d, 0.0, 1.0)) * a
			img.set_pixel(x, y, Color(r, g, b, a))
	return ImageTexture.create_from_image(img)


func _build_diorama_floor() -> void:
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(8.0, 8.0)
	floor_mesh.mesh = plane

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = _create_cobble_tile_texture()
	mat.uv1_scale = Vector3(8.0, 8.0, 1.0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.90
	mat.metallic = 0.0
	mat.metallic_specular = 0.15
	floor_mesh.material_override = mat
	floor_mesh.position = Vector3(0.0, 0.0, 0.0)
	add_child(floor_mesh)

	var wall: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(8.0, 0.65, 0.35)
	wall.mesh = box
	var wall_mat: StandardMaterial3D = StandardMaterial3D.new()
	wall_mat.albedo_texture = _create_cobble_tile_texture()
	wall_mat.uv1_scale = Vector3(8.0, 0.65, 1.0)
	wall_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	wall_mat.roughness = 0.92
	wall_mat.albedo_color = Color(0.75, 0.78, 0.85, 1.0)
	wall.material_override = wall_mat
	wall.position = Vector3(0.0, 0.325, -1.65)
	add_child(wall)


func _tune_prop_materials(root_node: Node, target_roughness: float = 0.86, strip_pbr_maps: bool = false, normal_scale: float = 0.55) -> void:
	for child: Node in root_node.get_children():
		if child is MeshInstance3D:
			var mi: MeshInstance3D = child as MeshInstance3D
			var mesh: Mesh = mi.mesh
			if mesh != null:
				for s: int in range(mesh.get_surface_count()):
					var orig: Material = mi.get_active_material(s)
					if orig is StandardMaterial3D:
						var dup: StandardMaterial3D = (orig as StandardMaterial3D).duplicate() as StandardMaterial3D
						dup.roughness = target_roughness
						dup.metallic = 0.0 if strip_pbr_maps else 0.18
						dup.metallic_specular = 0.18
						if strip_pbr_maps:
							dup.metallic_texture = null
							dup.roughness_texture = null
						if dup.normal_enabled:
							dup.normal_scale = normal_scale
						mi.set_surface_override_material(s, dup)
		_tune_prop_materials(child, target_roughness, strip_pbr_maps, normal_scale)


func _print_mesh_report(label: String, node: Node3D) -> void:
	var total_verts: int = 0
	var total_tris: int = 0
	var combined_aabb: AABB = AABB()
	var has_aabb: bool = false
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var aabb: AABB = mi.get_aabb()
				if not has_aabb:
					combined_aabb = aabb
					has_aabb = true
				else:
					combined_aabb = combined_aabb.merge(aabb)
				for s: int in range(mi.mesh.get_surface_count()):
					var arrays: Array = mi.mesh.surface_get_arrays(s)
					if arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
						total_verts += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
					if arrays.size() > Mesh.ARRAY_INDEX and arrays[Mesh.ARRAY_INDEX] is PackedInt32Array:
						total_tris += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		for c: Node in cur.get_children():
			stack.append(c)
	print("[INSPECT] %s | verts=%d tris=%d | local AABB pos=%s size=%s | world_scale=%s" % [
		label, total_verts, total_tris, str(combined_aabb.position), str(combined_aabb.size), str(node.scale)
	])


func _build_props_and_hero() -> void:
	# 1) Stone Lantern Post (2.0x -> 2.0m tall)
	var lantern_scene: PackedScene = load(LANTERN_PATH) as PackedScene
	if lantern_scene != null:
		var lantern: Node3D = lantern_scene.instantiate() as Node3D
		lantern.name = "PropLanternPost"
		lantern.scale = Vector3(2.0, 2.0, 2.0)
		lantern.position = Vector3(-1.22, 0.0, -0.55)
		add_child(lantern)
		_tune_prop_materials(lantern, 0.86, true, 0.0)
		_print_mesh_report("prop_lantern_post_01", lantern)

		_lantern_light = OmniLight3D.new()
		_lantern_light.light_color = Color(1.0, 0.66, 0.28, 1.0)
		_lantern_light.light_energy = 2.6
		_lantern_light.omni_range = 8.5
		_lantern_light.omni_attenuation = 1.05
		_lantern_light.shadow_enabled = true
		_lantern_light.shadow_bias = 0.04
		_lantern_light.position = lantern.position + Vector3(0.32, 1.18, 0.16)
		add_child(_lantern_light)

		_lantern_halo = Sprite3D.new()
		_lantern_halo.texture = _create_radial_glow_texture()
		_lantern_halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_lantern_halo.pixel_size = 0.0072
		_lantern_halo.position = lantern.position + Vector3(0.28, 1.24, 0.14)
		var halo_mat: StandardMaterial3D = StandardMaterial3D.new()
		halo_mat.albedo_texture = _lantern_halo.texture
		halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		halo_mat.albedo_color = Color(1.0, 0.82, 0.50, 0.85)
		_lantern_halo.material_override = halo_mat
		add_child(_lantern_halo)

	# 2) Wooden Barricade (1.0x -> 1.0m wide)
	var barricade_scene: PackedScene = load(BARRICADE_PATH) as PackedScene
	if barricade_scene != null:
		var barricade: Node3D = barricade_scene.instantiate() as Node3D
		barricade.name = "PropWoodenBarricade"
		barricade.scale = Vector3(1.0, 1.0, 1.0)
		barricade.position = Vector3(0.95, 0.0, 0.15)
		add_child(barricade)
		_tune_prop_materials(barricade, 0.88, true, 0.0)
		_print_mesh_report("prop_wooden_barricade_01", barricade)

	# 3) Treasure Chest H3.0 (0.68x -> 0.68m wide x 0.52m tall, RPG chest scale)
	var chest_scene: PackedScene = load(CHEST_HD_PATH) as PackedScene
	if chest_scene != null:
		# Raw H3.0 PBR version (kept right in the middle for twilight shot, shifted left in close-up)
		_chest_raw_node = chest_scene.instantiate() as Node3D
		_chest_raw_node.name = "PropTreasureChestHD_RawPBR"
		_chest_raw_node.scale = Vector3(0.68, 0.68, 0.68)
		_chest_raw_node.position = Vector3(-0.08, 0.0, -0.35)
		add_child(_chest_raw_node)
		_print_mesh_report("prop_treasure_chest_01_hd", _chest_raw_node)

		# Matte-tuned H3.0 version (subtle normal map 0.55 + matte roughness 0.86, hidden in Shot 1, side-by-side in Shot 2)
		_chest_matte_node = chest_scene.instantiate() as Node3D
		_chest_matte_node.name = "PropTreasureChestHD_MatteTuned"
		_chest_matte_node.scale = Vector3(0.68, 0.68, 0.68)
		_chest_matte_node.position = Vector3(0.88, 0.0, -0.35)
		_chest_matte_node.visible = false
		add_child(_chest_matte_node)
		_tune_prop_materials(_chest_matte_node, 0.86, true, 0.55)

	# 4) 2D Pixel Hero Sprite3D Scale Reference (~1.0m tall)
	if FileAccess.file_exists(HERO_REF_PATH):
		var hero_img: Image = Image.load_from_file(HERO_REF_PATH)
		if hero_img != null:
			var hero_tex: ImageTexture = ImageTexture.create_from_image(hero_img)
			var hero_spr: Sprite3D = Sprite3D.new()
			hero_spr.name = "HeroScaleRef"
			hero_spr.texture = hero_tex
			hero_spr.centered = false
			hero_spr.offset = Vector2(-float(hero_img.get_width()) * 0.5, 0.0)
			hero_spr.pixel_size = 1.02 / float(hero_img.get_height())
			hero_spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			hero_spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			hero_spr.alpha_scissor_threshold = 0.5
			hero_spr.shaded = true
			hero_spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			hero_spr.position = Vector3(-0.62, 0.0, 0.42)
			add_child(hero_spr)


func _setup_camera_and_hud() -> void:
	_cam = Camera3D.new()
	_cam.fov = 35.0
	_cam.position = Vector3(0.0, 2.55, 4.95)
	add_child(_cam)
	_cam.look_at(Vector3(-0.08, 0.78, -0.15), Vector3.UP)
	_cam.current = true

	var cl: CanvasLayer = CanvasLayer.new()
	add_child(cl)
	_hud_label = Label.new()
	_hud_label.position = Vector2(28, 22)
	_hud_label.add_theme_font_size_override("font_size", 21)
	_hud_label.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88, 0.95))
	_hud_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_hud_label.add_theme_constant_override("shadow_offset_x", 2)
	_hud_label.add_theme_constant_override("shadow_offset_y", 2)
	_hud_label.text = "Alveria Tactics — Twilight HD-2D Harmony: Lantern (Std) + Chest (H3.0 Raw PBR 0.68x) + Barricade (Std)"
	cl.add_child(_hud_label)


func _run_capture() -> void:
	for _i: int in range(8):
		await get_tree().process_frame

	# Shot 1: HD-2D Twilight Diorama View (All 3 props + 2D Hero + Warm OmniLight3D)
	var img1: Image = get_viewport().get_texture().get_image()
	var out1: String = ARTIFACT_DIR + "/godot_chest_hd_twilight.png"
	img1.save_png(out1)
	print("[CAPTURE] Saved: ", out1)

	# Shot 2: Close-Up Side-by-Side Comparison (Left: H3.0 Raw PBR | Right: H3.0 Matte-Tuned + Normal 0.55)
	_world_env.environment.background_color = Color(0.16, 0.19, 0.24, 1.0)
	_world_env.environment.ambient_light_color = Color(0.75, 0.78, 0.85, 1.0)
	_world_env.environment.ambient_light_energy = 0.42
	_world_env.environment.fog_enabled = false
	_moon_light.visible = false
	_studio_light.light_energy = 0.85
	_studio_light.visible = true
	if _lantern_light != null:
		_lantern_light.light_energy = 1.6
	if _lantern_halo != null:
		_lantern_halo.visible = false

	# Position both chests cleanly side-by-side in front center for direct inspection
	if _chest_raw_node != null and _chest_matte_node != null:
		_chest_raw_node.position = Vector3(-0.48, 0.0, 0.55)
		_chest_raw_node.rotation_degrees = Vector3(0.0, 18.0, 0.0)
		_chest_matte_node.visible = true
		_chest_matte_node.position = Vector3(0.42, 0.0, 0.55)
		_chest_matte_node.rotation_degrees = Vector3(0.0, -18.0, 0.0)

	_cam.fov = 28.0
	_cam.position = Vector3(-0.02, 0.92, 2.55)
	_cam.look_at(Vector3(-0.02, 0.30, 0.50), Vector3.UP)
	_hud_label.text = "H3.0 Chest Close-Up | LEFT: Raw PBR (Normal+MR)  vs  RIGHT: Matte-Tuned (Roughness 0.86 + Normal 0.55)"

	for _i: int in range(6):
		await get_tree().process_frame

	var img2: Image = get_viewport().get_texture().get_image()
	var out2: String = ARTIFACT_DIR + "/godot_chest_hd_closeup_compare.png"
	img2.save_png(out2)
	print("[CAPTURE] Saved: ", out2)

	get_tree().quit(0)
