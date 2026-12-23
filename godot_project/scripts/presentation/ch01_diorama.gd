class_name Ch01Diorama
extends Node3D

## Chapter 1 "Twilight Stone Bridge & High-Ground Fortress": the production battle-map diorama.
## Built at runtime from the shared map JSON (read-only), drawn through the approved 270p PixelGrid.
##
## Mouse  move: hover   click: select   drag: pan   wheel: zoom
## Touch  tap: select   drag: pan       pinch: zoom
## Keys   1-4: views    WASD / arrows: pan   L: low-spec   K: pixel snap   Space: post-FX   H: HUD
## CLI    see DioramaDevTools (--capture, --bench, --shimmer, --picktest)

signal tile_selected(tile: Vector2i)
signal tapped_while_locked

const MAP_PATH: String = "res://data/maps/ch01_twilight_bridge.json"
const INK_SHADER: Shader = preload("res://shaders/hd2d_ink_edge.gdshader")
const WATER_SHADER: Shader = preload("res://shaders/hd2d_water.gdshader")
const CURSOR_SHADER: Shader = preload("res://shaders/hd2d_tile_cursor.gdshader")
const NOISE_TEX: Texture2D = preload("res://assets/terrain/noise_fbm_256.png")
const WATER_Y: float = -1.0
const DRAG_THRESHOLD: float = 14.0

## Off when a battle scene hosts the map: no title / view HUD, no stand-in hero, no command-line tools.
@export var standalone: bool = true

var map: DioramaMapData
var post: HD2DPostProcessor
var rig: DioramaCameraRig
var hud: DioramaHud
var foreground: DioramaForeground
var placer: DioramaPropPlacer
var selected: Vector2i = DioramaMapData.NO_TILE
var hovered: Vector2i = DioramaMapData.NO_TILE
var world_viewport: SubViewport
var input_locked: bool = false  ## a host is playing an animation: taps are reported, not acted on

var _world: Node3D
var _ink: MeshInstance3D
var _reflection_vp: SubViewport
var _reflection_cam: Camera3D
var _water_mat: ShaderMaterial
var _cursor: MeshInstance3D
var _hover_cursor: MeshInstance3D
var _cut: Dictionary = {}
var _press_pos: Vector2 = Vector2.ZERO
var _pressing: bool = false
var _dragging: bool = false
var _touches: Dictionary = {}


func _ready() -> void:
	map = DioramaMapData.load_json(MAP_PATH)
	if map == null:
		return
	_setup_pipeline()
	_setup_light()
	rig = DioramaCameraRig.new()
	rig.name = "CameraRig"
	_world.add_child(rig)
	rig.setup(post, world_viewport)
	rig.camera.cull_mask = 1 | 2

	var terrain: DioramaTerrainBuilder = DioramaTerrainBuilder.new()
	_world.add_child(terrain.build(map))
	placer = DioramaPropPlacer.new()
	placer.world = _world
	placer.post = post
	placer.place_all(map)
	var dressing: DioramaDressing = DioramaDressing.new()
	dressing.world = _world
	dressing.props = placer
	dressing.map = map
	dressing.camera_yaw = deg_to_rad(rig.yaw_deg)
	dressing.build(terrain)
	_add_accent_lights()
	_build_water()
	if standalone:
		_build_scale_hero()

	foreground = DioramaForeground.new()
	foreground.name = "Foreground"
	add_child(foreground)
	foreground.setup(rig, post, placer)
	_cursor = _make_cursor(Color(1.0, 0.84, 0.42), 0.20, 1.0)
	_hover_cursor = _make_cursor(Color(0.80, 0.90, 1.0, 0.62), 0.07, 0.0)

	hud = DioramaHud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.visible = standalone
	hud.set_title(map.display_name)
	hud.view_requested.connect(func(v: String) -> void: rig.go_to(v))
	hud.low_spec_toggled.connect(func() -> void: post.low_spec_mode = not post.low_spec_mode)
	post.quality_changed.connect(_apply_quality)
	get_window().size_changed.connect(_on_resized)
	rig.view_changed.connect(_on_view_changed)
	rig.go_to("battle", true)
	_on_resized()
	_apply_quality()
	print("[DIORAMA] %s: %d x %d tiles, %d / %d props placed" % [map.map_id, map.width, map.height, placer.placed, map.props.size()])

	if standalone and not OS.get_cmdline_user_args().is_empty():
		var tools: DioramaDevTools = DioramaDevTools.new()
		tools.scene = self
		add_child(tools)


func _process(delta: float) -> void:
	var t: float = float(Time.get_ticks_msec()) * 0.001
	for i: int in range(placer.fire_lights.size()):
		placer.fire_lights[i].light_energy = DioramaPropPlacer.FIRE_ENERGY * (0.94 + 0.05 * sin(t * 7.9 + float(i) * 2.4) + 0.04 * sin(t * 14.7 + float(i)))
	for i: int in range(placer.lamp_lights.size()):
		placer.lamp_lights[i].light_energy = DioramaPropPlacer.LAMP_ENERGY * (0.98 + 0.02 * sin(t * 5.3 + float(i) * 1.7))
	for i: int in range(placer.soft_lights.size()):
		var l: OmniLight3D = placer.soft_lights[i]
		l.light_energy = float(l.get_meta("base")) * (0.95 + 0.04 * sin(t * 8.3 + float(i) * 1.9) + 0.03 * sin(t * 15.1 + float(i) * 0.7))
	var axis: Vector2 = Vector2.ZERO
	axis.x = float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	axis.y = float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	if axis != Vector2.ZERO:
		rig.pan_by_axis(axis, delta)
	for id: String in placer.landmark_materials:
		var goal: float = float(_cut.get(id, 0.0))
		for m: ShaderMaterial in placer.landmark_materials[id]:
			var now: float = float(m.get_shader_parameter("cutaway") if m.get_shader_parameter("cutaway") != null else 0.0)
			if absf(now - goal) > 0.001:
				m.set_shader_parameter("cutaway", move_toward(now, goal, delta * 4.0))
	hud.set_fps("%d fps%s" % [Engine.get_frames_per_second(), "　軽量モード" if post.low_spec_mode else ""])


# --- Pipeline -----------------------------------------------------------------------------------

func _setup_pipeline() -> void:
	world_viewport = SubViewport.new()
	world_viewport.name = "WorldSubViewport"
	world_viewport.own_world_3d = true
	world_viewport.transparent_bg = true
	world_viewport.msaa_3d = Viewport.MSAA_DISABLED
	world_viewport.positional_shadow_atlas_size = 2048
	world_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(world_viewport)
	_world = Node3D.new()
	_world.name = "World3D"
	world_viewport.add_child(_world)
	post = get_node("HD2DPostProcessor") as HD2DPostProcessor
	post.bind_source_viewport(world_viewport)


func _setup_light() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.37, 0.80)
	env.ambient_light_energy = 0.54
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 2.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.25, 0.25, 0.43)
	env.fog_density = 0.010
	env.fog_sky_affect = 0.0
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	_world.add_child(we)

	# Key: the last sun from the west, low enough for long shadows across every tier.
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "SunsetKey"
	sun.light_color = Color(1.0, 0.66, 0.38)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.86
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 40.0
	sun.look_at_from_position(Vector3(-8.0, 5.0, 1.6), Vector3.ZERO, Vector3.UP)
	_world.add_child(sun)
	_add_tree_shadows(sun)

	# Fill: cool sky from the front right models the faces the sun never reaches.
	var sky: DirectionalLight3D = DirectionalLight3D.new()
	sky.name = "SkyFill"
	sky.light_color = Color(0.40, 0.60, 1.0)
	sky.light_energy = 0.36
	sky.look_at_from_position(Vector3(4.0, 6.0, 7.0), Vector3.ZERO, Vector3.UP)
	_world.add_child(sky)

	_ink = MeshInstance3D.new()
	_ink.name = "InkEdge"
	_ink.mesh = QuadMesh.new()
	_ink.extra_cull_margin = 16384.0
	_ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ink.layers = 2
	var ink_mat: ShaderMaterial = ShaderMaterial.new()
	ink_mat.shader = INK_SHADER
	ink_mat.render_priority = -10
	_ink.material_override = ink_mat
	_world.add_child(_ink)


## Off-screen trees to the west: leafy shadows push the flanks into blue dusk and leave a lit lane
## bridge -> stairs -> gate, so the eye follows the attack route.
func _add_tree_shadows(sun: DirectionalLight3D) -> void:
	var to_sun: Vector3 = sun.global_transform.basis.z
	# [shaded ground point, canopy size, atlas cell]
	for c: Array in [
		[Vector3(3.3, 1.0, 6.4), 2.2, 0], [Vector3(11.9, 1.0, 6.5), 2.1, 2], [Vector3(2.8, 0.0, 11.4), 2.8, 1],
		[Vector3(12.6, 0.0, 11.2), 3.0, 0], [Vector3(4.2, 2.0, 1.2), 1.8, 2],
	]:
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = DioramaDressing.FOLIAGE_TEX
		atlas.region = Rect2(64.0 * float(c[2]), 0.0, 64.0, 64.0)
		var leaf: Sprite3D = Sprite3D.new()
		leaf.texture = atlas
		leaf.pixel_size = float(c[1]) / 46.0
		leaf.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		leaf.transform = Transform3D(sun.global_transform.basis, (c[0] as Vector3) + to_sun * 9.0)
		_world.add_child(leaf)


## The path of light: bridge lanterns -> gate arch -> throne fires. The chest gets only a glint.
func _add_accent_lights() -> void:
	placer.add_omni(Vector3(7.5, 2.55, 3.0), Color(1.0, 0.66, 0.34), 2.0, 2.6, false)
	placer.add_omni(Vector3(7.5, 3.1, 0.9), Color(1.0, 0.46, 0.26), 0.9, 3.0, false)
	placer.add_omni(Vector3(11.5, 2.9, 1.9), Color(1.0, 0.80, 0.46), 0.7, 1.7, false)


func _build_water() -> void:
	_reflection_vp = SubViewport.new()
	_reflection_vp.name = "WaterReflection"
	_reflection_vp.world_3d = world_viewport.find_world_3d()
	_reflection_vp.transparent_bg = true
	_reflection_vp.positional_shadow_atlas_size = 512  # 0 would also drop all ambient light in gl_compatibility
	_reflection_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_reflection_vp)
	_reflection_cam = Camera3D.new()
	_reflection_cam.cull_mask = 1
	_reflection_vp.add_child(_reflection_cam)
	_reflection_cam.current = true

	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WATER_SHADER
	_water_mat.set_shader_parameter("noise_tex", NOISE_TEX)
	_water_mat.set_shader_parameter("reflection_tex", _reflection_vp.get_texture())
	_water_mat.set_shader_parameter("foam_src", PackedVector4Array([
		Vector4(5.80, 7.35, 0.40, 3.2), Vector4(5.80, 9.62, 0.40, 3.2),
		Vector4(3.62, 8.35, 0.36, 0.30), Vector4(11.32, 8.2, 0.38, 0.30), Vector4(0.9, 9.1, 0.26, 0.2), Vector4(13.6, 8.9, 0.24, 0.2),
		Vector4(4.78, 7.55, 0.22, 0.45), Vector4(10.36, 7.55, 0.22, 0.45),
	]))
	var lamps: PackedVector4Array = PackedVector4Array()
	var tones: PackedVector3Array = PackedVector3Array()
	for i: int in range(8):
		var l: Dictionary = placer.water_lamps[i] if i < placer.water_lamps.size() else {"pos": Vector3.ZERO, "color": Color.BLACK, "strength": 0.0}
		var p: Vector3 = l["pos"]
		var c: Color = l["color"]
		lamps.append(Vector4(p.x, p.y, p.z, float(l["strength"])))
		tones.append(Vector3(c.r, c.g, c.b))
	_water_mat.set_shader_parameter("lamp_pos", lamps)
	_water_mat.set_shader_parameter("lamp_col", tones)
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(48.0, 3.0)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "River"
	mi.mesh = plane
	mi.material_override = _water_mat
	mi.position = Vector3(7.5, WATER_Y, 8.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 2
	_world.add_child(mi)


## Mirrors the battle camera at the water plane. Keeping "right" fixed flips the image vertically,
## which hd2d_water undoes by sampling (u, 1 - v).
func _update_reflection() -> void:
	var c: Camera3D = rig.camera
	_reflection_cam.fov = c.fov
	_reflection_cam.near = c.near
	_reflection_cam.far = c.far
	var p: Vector3 = c.global_position
	_reflection_cam.global_position = Vector3(p.x, 2.0 * WATER_Y - p.y, p.z)
	_reflection_cam.global_rotation = Vector3(-c.global_rotation.x, c.global_rotation.y, 0.0)


func _on_resized() -> void:
	var s: Vector2i = world_viewport.size
	_reflection_vp.size = Vector2i(maxi(2, s.x / 2), maxi(2, s.y / 2)) if post.low_spec_mode else s
	rig.refresh()


func _apply_quality() -> void:
	var low: bool = post.low_spec_mode
	_ink.visible = post.is_pixel_grid() and not low
	for l: OmniLight3D in placer.fire_lights + placer.lamp_lights:
		l.shadow_enabled = not low
	_reflection_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if low else SubViewport.UPDATE_ALWAYS
	_water_mat.set_shader_parameter("use_reflection", not low)
	_on_resized()


## Elias on his JSON spawn tile: shows the 1 texel = 1 world pixel scale when the map runs on its own.
func _build_scale_hero() -> void:
	if map.player_spawns.is_empty():
		return
	var u: Dictionary = map.player_spawns[0]
	var hero: DioramaUnitSprite = DioramaUnitSprite.new()
	hero.name = "Elias"
	hero.position = map.tile_center(Vector2i(int(u["x"]), int(u["y"])))
	_world.add_child(hero)
	hero.setup(DioramaUnitSprite.elias_clips(), DioramaUnitSprite.elias_feet_px(), Color(0.45, 0.75, 1.0, 0.6), placer)


# --- Tile picking -------------------------------------------------------------------------------

## Root-canvas position (mouse or touch) -> tile, through the pixel-grid viewport.
func tile_at(canvas_pos: Vector2) -> Vector2i:
	var px: Vector2 = post.screen_to_world_viewport(canvas_pos)
	return map.pick(rig.camera.project_ray_origin(px), rig.camera.project_ray_normal(px))


## Where the walkable surface of a tile appears on the root canvas.
func canvas_position_of(world_pos: Vector3) -> Vector2:
	return post.world_viewport_to_screen(rig.camera.unproject_position(world_pos))


func select_tile(t: Vector2i) -> void:
	if not map.in_bounds(t):
		return
	var reference: Vector2i = selected
	if reference == DioramaMapData.NO_TILE:
		reference = Vector2i(int(map.player_spawns[0]["x"]), int(map.player_spawns[0]["y"])) if not map.player_spawns.is_empty() else t
	selected = t
	_shape_cursor(_cursor, t)
	hud.show_tile(map, t, reference)
	_reveal(t)
	tile_selected.emit(t)


## Moves the cursor without reporting a tap (NO_TILE hides it).
func mark_tile(t: Vector2i) -> void:
	selected = t
	_cursor.visible = map.in_bounds(t)
	_cut.clear()
	if _cursor.visible:
		_shape_cursor(_cursor, t)
		_reveal(t)


func world_root() -> Node3D:
	return _world


func hover_tile(t: Vector2i) -> void:
	if t == hovered:
		return
	hovered = t
	_hover_cursor.visible = map.in_bounds(t) and t != selected
	if _hover_cursor.visible:
		_shape_cursor(_hover_cursor, t)


## Dissolves a landmark that stands between the camera and the chosen tile, and clears the frame layer.
func _reveal(t: Vector2i) -> void:
	_cut.clear()
	var eye: Vector3 = rig.camera.global_position
	for id: String in placer.landmark_materials:
		var box: AABB = placer.landmark_bounds[id]
		for lift: float in [0.15, 0.75]:
			if box.intersects_segment(map.tile_center(t) + Vector3(0.0, lift, 0.0), eye) != null:
				_cut[id] = 0.62
	_on_view_changed()


func _on_view_changed() -> void:
	# The far tilt-shift band only belongs to views that look at the near half of the map.
	post.dof_top_end = 0.17 * smoothstep(4.5, 8.0, rig.focus.y) * smoothstep(30.0, 42.0, rig.ppm)
	post.backdrop_pan = Vector2((rig.focus.x - 7.5) * 0.02, 0.0)
	_update_reflection()
	if selected != DioramaMapData.NO_TILE:
		foreground.keep_clear(canvas_position_of(map.tile_center(selected)) / get_viewport().get_visible_rect().size)


func _make_cursor(color: Color, fill: float, pulse: float) -> MeshInstance3D:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = CURSOR_SHADER
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("fill", fill)
	mat.set_shader_parameter("pulse", pulse)
	mat.render_priority = 5
	var ghost_shader: Shader = Shader.new()
	ghost_shader.code = CURSOR_SHADER.code.replace("shadows_disabled", "shadows_disabled, depth_test_disabled")
	var ghost: ShaderMaterial = mat.duplicate() as ShaderMaterial
	ghost.shader = ghost_shader
	ghost.set_shader_parameter("opacity", 0.30)
	ghost.render_priority = 4
	mat.next_pass = ghost
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 2
	mi.visible = false
	_world.add_child(mi)
	return mi


## Lays the cursor on the tile surface; on stairs and ladders it follows the slope.
func _shape_cursor(mi: MeshInstance3D, t: Vector2i) -> void:
	var lift: float = 0.12 if map.is_ramp(t) else 0.025
	var north: float = map.ramp_range(t).y if map.is_ramp(t) else map.elevation(t)
	var south: float = map.ramp_range(t).x if map.is_ramp(t) else map.elevation(t)
	var x: float = float(t.x)
	var z: float = float(t.y)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3(x, north + lift, z), Vector3(x + 1.0, north + lift, z), Vector3(x + 1.0, south + lift, z + 1.0), Vector3(x, south + lift, z + 1.0),
	])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mi.mesh = mesh
	mi.visible = true


# --- Input --------------------------------------------------------------------------------------
# One finger arrives here as an emulated left mouse button, so tap / drag share the mouse path.

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
		if _touches.size() >= 2:
			_pressing = false
	elif event is InputEventScreenDrag:
		_pinch(event as InputEventScreenDrag)
	elif event is InputEventMouseButton:
		_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion:
		_mouse_motion(event as InputEventMouseMotion)
	elif event is InputEventKey and event.pressed and not event.echo:
		_key((event as InputEventKey).keycode)


func _pinch(e: InputEventScreenDrag) -> void:
	if _touches.size() == 2 and _touches.has(e.index):
		var other: Vector2 = Vector2.ZERO
		for i: int in _touches:
			if i != e.index:
				other = _touches[i]
		var before: float = (_touches[e.index] as Vector2).distance_to(other)
		if before > 1.0:
			rig.zoom_by(e.position.distance_to(other) / before)
	_touches[e.index] = e.position


func _mouse_button(e: InputEventMouseButton) -> void:
	match e.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if e.pressed:
				rig.zoom_by(1.12)
		MOUSE_BUTTON_WHEEL_DOWN:
			if e.pressed:
				rig.zoom_by(1.0 / 1.12)
		MOUSE_BUTTON_LEFT:
			if e.pressed:
				_pressing = _touches.size() < 2
				_dragging = false
				_press_pos = e.position
			elif _pressing:
				_pressing = false
				if _dragging:
					return
				if input_locked:
					tapped_while_locked.emit()
				else:
					select_tile(tile_at(e.position))


func _mouse_motion(e: InputEventMouseMotion) -> void:
	if _pressing:
		if not _dragging and e.position.distance_to(_press_pos) > DRAG_THRESHOLD:
			_dragging = true
			_hover_cursor.visible = false
			hovered = DioramaMapData.NO_TILE
		if _dragging:
			rig.pan_by_screen(e.relative)
	elif _touches.is_empty():
		hover_tile(tile_at(e.position))


func _key(code: Key) -> void:
	if not standalone and code in [KEY_K, KEY_SPACE, KEY_H]:
		return
	match code:
		KEY_1: rig.go_to("overview")
		KEY_2: rig.go_to("battle")
		KEY_3: rig.go_to("bridge")
		KEY_4: rig.go_to("fortress")
		KEY_L: post.low_spec_mode = not post.low_spec_mode
		KEY_K:
			rig.pixel_snap = not rig.pixel_snap
			rig.refresh()
		KEY_SPACE: post.post_enabled = not post.post_enabled
		KEY_H: hud.visible = standalone and not hud.visible
