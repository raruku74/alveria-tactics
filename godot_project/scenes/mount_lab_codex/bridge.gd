extends Node3D
## World coordinates in metres. The attack line is z = 0.
const HOME := -2.25
const GOAL := 2.25
const LEDGE := 1.55
const BLOCK := HOME + 1.5
const COBBLE := preload("res://assets/terrain/terrain_cobble_64ppm.png")
const ASHLAR := preload("res://assets/terrain/terrain_ashlar_64ppm.png")
const PROPS := "res://assets/props/prop_"
const ACTOR := preload("mount_actor.gd")
var environment := Environment.new()
var sun := DirectionalLight3D.new()
var sky_mat := ShaderMaterial.new()
var lights: Array[OmniLight3D] = []
var lane := Node3D.new()
var ledge := Node3D.new()
var step := Node3D.new()
var lutz := ACTOR.new()
var dusk := true
var level := 0
var sign_x := 1.0


func build() -> void:
	var sky := Sky.new()
	sky_mat.shader = preload("sky.gdshader")
	sky_mat.set_shader_parameter("clouds", preload("res://assets/terrain/noise_fbm_256.png"))
	sky.sky_material = sky_mat
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_depth_begin = 8.8
	environment.fog_depth_end = 34.0
	environment.fog_depth_curve = 0.88
	environment.fog_sky_affect = 0.05
	environment.fog_density = 0.96
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 17.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_bias = 0.035
	sun.light_angular_distance = 0.55
	add_child(sun)
	_background()
	add_child(lane)
	lane.add_child(ledge)
	lane.add_child(step)
	_deck(lane, -8.0, LEDGE)
	_deck(ledge, LEDGE, 8.0)
	_box(step, Vector3(BLOCK, 0.47, 0), Vector3(1, 0.94, 1), ASHLAR, Color("9c8981"))
	_box(step, Vector3(BLOCK, 0.97, 0), Vector3(1.04, 0.06, 1.04), COBBLE, Color("eed5ac"))
	for side: float in [-1.0, 1.0]:
		var bank: Node3D = ledge if side > 0 else lane
		_prop(bank, "enemy_war_banner_01", Vector3(5.34 * side, 0, -1.35), 3.16)
		_prop(bank, "bridge_lamp_pillar_01", Vector3(3.92 * side, 0, -1.81), 2.04)
		_lantern(bank, Vector3(3.92 * side, 1.58, -1.52))
		_prop(bank, "iron_brazier_01", Vector3(4.73 * side, 0, 1.19), 0.85)
		_lantern(bank, Vector3(side * 4.73, 0.79, 1.23))
		# Keep the arch below both decks, including ±1 m on the defender's bank.
		_prop(lane, "bridge_arch_pier_01", Vector3(3.5 * side, -6.37, 0), 7.0)
	for i: int in range(-6, 6):
		var x := (i + 0.5) * 1.5
		_prop(ledge if x > LEDGE else lane, "bridge_parapet_01", Vector3(x, 0, -2.15), 1.47)
	lutz.infantry("lutz")
	add_child(lutz)
	set_layout(1.0, 0, false)
	lighting(true, false)


func _deck(parent: Node3D, start: float, end: float) -> void:
	var x := (end + start) * 0.5
	var span := end - start
	_box(parent, Vector3(x, -0.67, 0), Vector3(span, 1.18, 4.8), ASHLAR, Color("82798a"))
	_box(parent, Vector3(x, -0.036, 0), Vector3(span, 0.072, 4.78), COBBLE, Color("eadbcf"))
	for side: float in [-1.0, 1.0]:
		for d: float in [1.32, 1.40]:
			_box(parent, Vector3(x, 0.002, side * d), Vector3(span, 0.006, 0.016), null, Color("c6a36d"))
		_box(parent, Vector3(x, 0.01, side * 2.23), Vector3(span, 0.105, 0.34), ASHLAR, Color("c7b598"))


func _box(parent: Node3D, pos: Vector3, extent: Vector3, tex: Texture2D, tint: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = extent
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	if tex:
		mat.albedo_texture = tex
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3.ONE * 0.45
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.roughness = 0.85
	var block := MeshInstance3D.new()
	block.mesh = mesh
	block.material_override = mat
	block.position = pos
	parent.add_child(block)


func _prop(parent: Node3D, id: String, pos: Vector3, span: float, far_prop: bool = false) -> void:
	var scene := load(PROPS + id + ".glb") as PackedScene
	var node := scene.instantiate() as Node3D
	parent.add_child(node)
	node.position = pos
	node.scale = Vector3.ONE * span
	if id == "enemy_war_banner_01":
		for child: Node in node.find_children("*", "MeshInstance3D", true, false):
			var mesh := child as MeshInstance3D
			var fabric := ShaderMaterial.new()
			fabric.shader = preload("banner.gdshader")
			fabric.set_shader_parameter("cloth", (mesh.get_active_material(0) as StandardMaterial3D).albedo_texture)
			mesh.material_override = fabric
	if far_prop:
		for child: Node in node.find_children("*", "MeshInstance3D", true, false):
			(child as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _lantern(parent: Node3D, pos: Vector3) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ff8436")
	lamp.omni_range = 2.8
	lamp.position = pos
	parent.add_child(lamp)
	lights.append(lamp)
	var glow := MeshInstance3D.new()
	glow.mesh = QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("glow.gdshader")
	glow.material_override = mat
	glow.position = pos + Vector3.BACK * 0.025
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(glow)


func _background() -> void:
	# Distant curtain wall, gate and a second viaduct span the gorge.
	for i: int in range(-3, 4):
		_prop(self, "bridge_arch_pier_01", Vector3(i * 7.0, -6.45, -12.7), 7.0, true)
	for i: int in range(-8, 9):
		_prop(self, "bridge_parapet_01", Vector3(i * 1.65, -1.90, -12.7), 1.64, true)
		if i % 3 == 0:
			_prop(self, "bridge_lamp_pillar_01", Vector3(i * 1.65, -1.90, -12.2), 1.99, true)
	for side: float in [-1.0, 1.0]:
		_prop(self, "fortress_corner_turret_01", Vector3(7.75 * side, -6.45, -8.85), 10.6, true)
		_prop(self, "fortress_corner_turret_01", Vector3(13.2 * side, -7.2, -15.7), 12.0, true)
		_prop(self, "enemy_war_banner_01", Vector3(7.8 * side, 3.46, -8.85), 3.3, true)
	_prop(self, "fortress_gate_01_hd", Vector3(-3.86, -5.3, -19.8), 11.5, true)
	for i: int in range(-4, 5):
		_prop(self, "cliff_face_01", Vector3(i * 6.0, -8.5 + sin(i * 3.6), -17), 9.0, true)


func set_layout(direction: float, elevation: int, obstacle: bool) -> void:
	sign_x = direction
	lane.scale.x = direction
	level = elevation
	ledge.position.y = elevation
	step.visible = obstacle
	lutz.position = Vector3(-4.49 * direction, 0, -0.97)


func floor_at(x: float, z: float) -> float:
	var local := x * sign_x
	if step.visible and absf(local - BLOCK) <= 0.52 and absf(z) <= 0.52:
		return 1.0
	return float(level) if local >= LEDGE else 0.0


func lighting(evening: bool, low: bool) -> void:
	dusk = evening
	sky_mat.set_shader_parameter("dusk", dusk)
	sun.rotation_degrees = Vector3(-30, -143, 0) if dusk else Vector3(-48, -38, 0)
	sun.light_color = Color("ffd195") if dusk else Color("ffedd4")
	sun.light_energy = 1.53 if dusk else 0.97
	environment.ambient_light_color = Color("a5a0d9") if dusk else Color("bbc9ed")
	environment.ambient_light_energy = 0.79 if dusk else 0.76
	environment.fog_light_color = Color("e89d88") if dusk else Color("98bad8")
	for lamp: OmniLight3D in lights:
		lamp.light_energy = 1.72 if dusk else 0.45
		lamp.visible = not low
