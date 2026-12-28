extends SceneTree

## Renders 4-angle turntable screenshots (Front-3/4, Front, Side, Back-3/4) for GLB props
## Usage:
##   Godot --path D:\alveria-tactics\godot_project --script D:\alveria-tactics\tools\render_glb_turntable.gd -- --out=<dir> <glb1> <glb2> ...

var _out_dir: String = ""
var _glb_paths: Array[String] = []
var _started: bool = false


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--out="):
			_out_dir = arg.trim_prefix("--out=")
		elif not arg.begins_with("--"):
			_glb_paths.append(arg)
	if _out_dir.is_empty() or _glb_paths.is_empty():
		printerr("Usage: -- --out=<dir> <glb1> [glb2 ...]")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run_all()
	return false


func _compute_aabb(node: Node, parent_xform: Transform3D = Transform3D.IDENTITY) -> AABB:
	var local_xform: Transform3D = parent_xform
	if node is Node3D:
		local_xform = parent_xform * (node as Node3D).transform
	var result := AABB()
	var has_box := false
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var mesh_aabb: AABB = local_xform * mi.mesh.get_aabb()
			result = mesh_aabb
			has_box = true
	for child in node.get_children():
		var ca: AABB = _compute_aabb(child, local_xform)
		if ca.size != Vector3.ZERO:
			if has_box:
				result = result.merge(ca)
			else:
				result = ca
				has_box = true
	return result


func _run_all() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 512)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	# Neutral studio lighting so flaws, holes, and textures are 100% clear
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.18, 0.22, 0.29)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.88, 0.95)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-42.0, 35.0, 0.0)
	key_light.light_energy = 0.72
	key_light.shadow_enabled = true
	vp.add_child(key_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(-25.0, -140.0, 0.0)
	rim_light.light_energy = 0.55
	rim_light.light_color = Color(0.82, 0.90, 1.0)
	vp.add_child(rim_light)

	# Subtle ground disc to check grounding (y=0)
	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = 0.85
	floor_mesh.bottom_radius = 0.85
	floor_mesh.height = 0.015
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.26, 0.30, 0.36)
	floor_mat.roughness = 0.95
	var floor_mi := MeshInstance3D.new()
	floor_mi.mesh = floor_mesh
	floor_mi.material_override = floor_mat
	floor_mi.position = Vector3(0.0, -0.008, 0.0)
	vp.add_child(floor_mi)

	var cam := Camera3D.new()
	cam.fov = 34.0
	cam.near = 0.05
	cam.far = 100.0
	vp.add_child(cam)
	cam.current = true

	var angles := [
		{"tag": "front34", "yaw": 35.0, "pitch": 22.0},
		{"tag": "front",   "yaw": 0.0,  "pitch": 6.0},
		{"tag": "side",    "yaw": 90.0, "pitch": 14.0},
		{"tag": "back34",  "yaw": 148.0,"pitch": 24.0},
	]

	for glb_path in _glb_paths:
		var stem: String = glb_path.get_file().get_basename()
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err: int = doc.append_from_file(glb_path, state)
		if err != OK:
			printerr("Failed to load GLB: %s (err=%d)" % [glb_path, err])
			continue
		var model: Node = doc.generate_scene(state)
		if model == null:
			printerr("Failed to generate scene: %s" % glb_path)
			continue
		vp.add_child(model)
		await process_frame
		await process_frame

		var box: AABB = _compute_aabb(model)
		var center: Vector3 = box.get_center()
		var radius: float = max(box.size.length() * 0.5, 0.25)
		var dist: float = radius / sin(deg_to_rad(cam.fov * 0.5)) * 1.15
		print("LOADED %s: size=%s center=%s" % [stem, str(box.size), str(center)])

		for a in angles:
			var yaw: float = deg_to_rad(a["yaw"])
			var pitch: float = deg_to_rad(a["pitch"])
			var offset := Vector3(
				sin(yaw) * cos(pitch),
				sin(pitch),
				cos(yaw) * cos(pitch)
			) * dist
			cam.look_at_from_position(center + offset, center, Vector3.UP)
			await process_frame
			await process_frame
			await process_frame
			var img: Image = vp.get_texture().get_image()
			var save_path: String = _out_dir.path_join("%s_%s.png" % [stem, a["tag"]])
			img.save_png(save_path)
			print("  Saved %s" % save_path)

		vp.remove_child(model)
		model.queue_free()
		await process_frame

	print("ALL DONE")
	quit(0)
