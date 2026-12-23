class_name DioramaDressing
extends RefCounted

## Everything alive or loose on the battle map that is not gameplay data: plants, extra cliff panels,
## the red runner to the throne, contact shadows, mist, embers, fireflies and drifting dust.

const FOLIAGE_SHADER: Shader = preload("res://shaders/hd2d_foliage.gdshader")
const MIST_SHADER: Shader = preload("res://shaders/hd2d_valley_mist.gdshader")
const PROP_SHADER: Shader = preload("res://shaders/hd2d_prop_pixel.gdshader")
const FOLIAGE_TEX: Texture2D = preload("res://scenes/ch01_diorama/textures/ch01_foliage_atlas.png")
const RUNNER_TEX: Texture2D = preload("res://scenes/ch01_diorama/textures/ch01_runner.png")
const NOISE_TEX: Texture2D = preload("res://assets/terrain/noise_fbm_256.png")

enum Plant { BUSH_A, BUSH_B, BUSH_C, FERN, TUFT_A, TUFT_B, REEDS, IVY }

## stem, position, scale, yaw: natural rock over the box-like banks and the crag on the right.
const EXTRA_PROPS: Array[Array] = [
	["prop_fortress_corner_turret_01", Vector3(2.15, 0.4, 0.45), Vector3(2.5, 3.1, 2.5), 40.0],
	["prop_fortress_corner_turret_01", Vector3(12.85, 0.4, 0.45), Vector3(2.5, 3.1, 2.5), 220.0],
	["prop_cliff_face_01", Vector3(0.9, -1.75, 6.95), Vector3(2.6, 1.95, 1.6), 4.0],
	["prop_cliff_face_01", Vector3(-1.6, -1.85, 6.85), Vector3(2.8, 2.1, 1.8), -8.0],
	["prop_cliff_face_01", Vector3(-4.4, -1.85, 6.95), Vector3(3.0, 1.9, 1.6), 6.0],
	["prop_cliff_face_01", Vector3(14.1, -1.75, 6.90), Vector3(2.6, 2.3, 1.9), -6.0],
	["prop_cliff_face_01", Vector3(16.6, -1.75, 6.70), Vector3(2.9, 2.9, 2.0), 7.0],
	["prop_cliff_face_01", Vector3(19.4, -1.75, 6.80), Vector3(3.1, 2.6, 2.0), -5.0],
	["prop_cliff_face_01", Vector3(14.6, 0.1, 3.0), Vector3(2.9, 2.2, 2.0), -78.0],
	["prop_cliff_face_01", Vector3(16.0, 0.3, 4.6), Vector3(3.0, 2.5, 2.0), -60.0],
	["prop_mossy_boulder_01", Vector3(1.0, -0.15, 10.75), Vector3(1.15, 1.15, 1.15), 40.0],
	["prop_mossy_boulder_01", Vector3(13.9, -0.12, 10.9), Vector3(1.35, 1.35, 1.35), -70.0],
	["prop_mossy_boulder_01", Vector3(0.7, -0.15, 5.1), Vector3(1.2, 1.2, 1.2), 100.0],
	["prop_mossy_boulder_01", Vector3(0.9, -1.35, 9.1), Vector3(1.0, 1.0, 1.0), 10.0],
	["prop_mossy_boulder_01", Vector3(13.6, -1.40, 8.9), Vector3(0.9, 0.9, 0.9), 65.0],
]

## Set dressing (#20-#25): stem, position, scale, yaw, contact shadow. Everything hugs walls, corners or
## impassable tiles, so tile centres stay free; picking is pure maths and never sees these meshes.
const CAMP_PROPS: Array[Array] = [
	# Supply corner by the cart, against the west wall
	["prop_barrel_cluster_01", Vector3(2.50, 1.0, 4.42), 0.74, 28.0, Vector2(0.95, 0.80)],
	["prop_crate_sack_stack_01", Vector3(4.28, 1.0, 4.34), 0.50, -24.0, Vector2(0.68, 0.60)],
	# Second pile at the foot of the east ladder wall
	["prop_crate_sack_stack_01", Vector3(12.58, 1.0, 4.42), 0.66, 16.0, Vector2(0.86, 0.78)],
	["prop_barrel_cluster_01", Vector3(12.66, 1.0, 5.20), 0.50, 140.0, Vector2(0.66, 0.56)],
	# Garrison racks along the back parapet of the rampart
	["prop_weapon_rack_01", Vector3(4.55, 2.0, 0.17), 0.84, 0.0, Vector2(0.86, 0.42)],
	["prop_weapon_rack_01", Vector3(10.05, 2.0, 0.17), 0.84, 0.0, Vector2(0.86, 0.42)],
	# Hoist on the (impassable) wall walk, arm over the courtyard supplies
	["prop_wooden_hoist_01", Vector3(4.42, 2.0, 3.36), 1.42, 24.0, Vector2(0.90, 0.80)],
	# Traces of the first assault: bridgehead and barricade
	["prop_battle_debris_shields_01", Vector3(4.86, 0.0, 10.30), 0.56, 24.0, Vector2(0.62, 0.52)],
	["prop_battle_debris_shields_01", Vector3(8.96, 1.0, 5.93), 0.42, -38.0, Vector2(0.48, 0.40)],
]

var world: Node3D
var props: DioramaPropPlacer
var map: DioramaMapData
var camera_yaw: float = 0.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _plants: Array[Dictionary] = []


func build(terrain: DioramaTerrainBuilder) -> void:
	_rng.seed = 20261223
	for e: Array in EXTRA_PROPS:
		# Rock beyond the map edge sinks into dusk so it frames the battlefield instead of competing with it.
		var x: float = (e[1] as Vector3).x
		var dim: float = 1.0 - 0.42 * smoothstep(13.2, 17.0, x) - 0.30 * smoothstep(1.5, -4.0, x)
		var tint: Color = DioramaPropPlacer.LOOK[e[0]]["albedo_tint"]
		props.spawn(e[0], e[1], e[2], e[3], {"albedo_tint": Color(tint.r * dim * 0.92, tint.g * dim * 0.97, tint.b * dim)})
	for c: Array in CAMP_PROPS:
		props.spawn(c[0], c[1], Vector3.ONE * float(c[2]), c[3])
		props.add_contact_shadow(c[1], c[4])
	for x: float in [4.78, 10.36]:
		props.add_lamp_pillar(Vector3(x, -1.18, 7.55), 1.58, 0.0)
	for t: Vector3 in [Vector3(6.38, 1.50, 4.17), Vector3(8.62, 1.50, 4.17), Vector3(3.62, 1.12, 4.06), Vector3(10.42, 1.12, 4.06)]:
		props.add_wall_torch(t, 0.62)
	_plant_tiles()
	_plant_wilds(terrain)
	_plant_ivy()
	_commit_plants()
	_add_runner()
	_add_contact_shadows()
	_add_mist()
	for f: Vector3 in props.fire_positions:
		_add_embers(f + Vector3(0.0, 0.95, 0.0))
	_add_motes()
	_add_drift()


# --- Plants -------------------------------------------------------------------------------------

func _plant(kind: Plant, pos: Vector3, metres: float, bright: float = 1.0, sway: float = 0.03, yaw_offset: float = 0.0) -> void:
	_plants.append({"kind": kind, "pos": pos, "size": metres, "bright": bright, "sway": sway, "yaw": camera_yaw + yaw_offset, "flip": _rng.randf() < 0.5 and kind != Plant.IVY})


func _plant_tiles() -> void:
	for y: int in range(map.height):
		for x: int in range(map.width):
			var t: Vector2i = Vector2i(x, y)
			var h: float = map.elevation(t)
			var o: Vector3 = Vector3(float(x), h, float(y))
			match map.symbol(t):
				"m", "M":
					# Bushes hug the back and the sides; the middle stays open so a unit remains readable.
					_plant(Plant.BUSH_A, o + Vector3(0.36, 0.0, 0.20), 1.05, 0.95)
					_plant(Plant.BUSH_C, o + Vector3(0.80, 0.0, 0.36), 0.90, 0.90)
					_plant(Plant.FERN, o + Vector3(0.18, 0.0, 0.66), 0.62, 1.0)
					_plant(Plant.BUSH_B, o + Vector3(0.66, -0.10, 0.93), 0.72, 1.05)
					_plant(Plant.TUFT_A, o + Vector3(0.24, 0.0, 0.95), 0.62)
				"0":
					var wild: float = smoothstep(1.4, 4.0, absf(float(x) + 0.5 - 7.5))
					for i: int in range(6):
						if _rng.randf() < wild * 0.62:
							_plant(Plant.TUFT_A if _rng.randf() < 0.5 else Plant.TUFT_B, o + Vector3(_rng.randf(), 0.0, _rng.randf()), _rng.randf_range(0.42, 0.66), _rng.randf_range(0.85, 1.1))
				"1", "P", "R":
					var near_wall: bool = map.symbol(t + Vector2i.UP) == "W" or x == 2 or x == 12
					for i: int in range(3):
						if _rng.randf() < (0.62 if near_wall else 0.16):
							var off: Vector3 = Vector3(_rng.randf(), 0.0, _rng.randf_range(0.06, 0.24) if near_wall else _rng.randf())
							_plant(Plant.TUFT_B, o + off, _rng.randf_range(0.36, 0.55), 0.85)
	for x: float in [2.3, 3.0, 3.35, 4.6, 5.2, 9.8, 10.4, 11.9, 12.6]:
		_plant(Plant.REEDS, Vector3(x + _rng.randf_range(-0.15, 0.15), -1.06, 7.16 + _rng.randf() * 0.12), _rng.randf_range(0.62, 0.95), 0.85, 0.05)
	for x: float in [3.1, 5.3, 9.9, 12.2]:
		_plant(Plant.TUFT_A, Vector3(x, 0.0, 9.98), 0.55, 0.9)


func _plant_wilds(terrain: DioramaTerrainBuilder) -> void:
	for i: int in range(520):
		var x: float = _rng.randf_range(-9.0, 24.0)
		var z: float = _rng.randf_range(-1.0, 15.5)
		if (x > 1.9 and x < 13.1 and z < 12.1) or (z > 6.6 and z < 10.35):
			continue
		var h: float = terrain.wild_height(x, z)
		var slope: float = absf(terrain.wild_height(x + 0.4, z) - h) + absf(terrain.wild_height(x, z + 0.4) - h)
		if slope > 0.55:
			continue
		var r: float = _rng.randf()
		var dim: float = 1.0 - 0.35 * smoothstep(3.0, 10.0, maxf(-x, x - 15.0))
		if r < 0.22 and (x < 1.2 or x > 13.8):
			_plant([Plant.BUSH_A, Plant.BUSH_B, Plant.BUSH_C][_rng.randi() % 3], Vector3(x, h - 0.06, z), _rng.randf_range(0.8, 1.35), dim * _rng.randf_range(0.72, 0.95))
		elif r < 0.36:
			_plant(Plant.FERN, Vector3(x, h - 0.03, z), _rng.randf_range(0.5, 0.8), dim * 0.9)
		else:
			_plant(Plant.TUFT_A if r < 0.7 else Plant.TUFT_B, Vector3(x, h - 0.02, z), _rng.randf_range(0.45, 0.75), dim)


func _plant_ivy() -> void:
	# [x, top y, z, size, yaw]: hangs 1-2 px in front of the masonry, faces the wall's own direction.
	for i: Array in [
		[5.05, 1.86, 4.075, 0.70, 0.0], [2.85, 2.02, 4.075, 0.95, 0.0], [9.98, 1.80, 4.075, 0.60, 0.0], [12.35, 1.90, 4.075, 0.90, 0.0],
		[2.75, 1.02, 7.10, 1.15, 0.0], [3.72, 1.01, 7.10, 0.85, 0.0], [11.22, 1.01, 7.10, 1.00, 0.0], [12.20, 1.02, 7.10, 1.20, 0.0],
	]:
		var s: float = i[3]
		_plants.append({"kind": Plant.IVY, "pos": Vector3(i[0], float(i[1]) - s, i[2]), "size": s, "bright": 0.92, "sway": 0.012, "yaw": deg_to_rad(i[4]), "flip": false})


func _commit_plants() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	quad.center_offset = Vector3(0.0, 0.5, 0.0)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = _plants.size()
	for i: int in range(_plants.size()):
		var p: Dictionary = _plants[i]
		var s: float = p["size"]
		var b: Basis = Basis(Vector3.UP, float(p["yaw"])).scaled_local(Vector3(-s if p["flip"] else s, s, s))
		mm.set_instance_transform(i, Transform3D(b, p["pos"]))
		mm.set_instance_custom_data(i, Color(float(p["kind"]), _rng.randf() * TAU, float(p["sway"]) / s, float(p["bright"])))
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = FOLIAGE_SHADER
	mat.set_shader_parameter("atlas", FOLIAGE_TEX)
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "Foliage"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mmi)


# --- Ground details -----------------------------------------------------------------------------

func _add_runner() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(0.72, 1.98)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = PROP_SHADER
	mat.set_shader_parameter("albedo_tex", RUNNER_TEX)
	mat.set_shader_parameter("albedo_tint", Color(0.46, 0.56, 0.60))
	mat.set_shader_parameter("use_sharp_bilinear", false)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "ThroneRunner"
	mi.mesh = plane
	mi.material_override = mat
	mi.position = Vector3(7.5, 2.012, 1.99)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)


func _add_contact_shadows() -> void:
	for s: Array in [
		[Vector3(4.5, 1.0, 5.5), Vector2(1.35, 1.2)], [Vector3(10.5, 1.0, 5.5), Vector2(1.35, 1.2)],
		[Vector3(3.52, 1.0, 4.66), Vector2(1.5, 1.15)], [Vector3(9.5, 1.0, 5.5), Vector2(1.35, 1.05)],
		[Vector3(11.5, 2.0, 1.5), Vector2(0.95, 0.75)], [Vector3(6.0, 2.0, 1.95), Vector2(0.95, 0.9)],
		[Vector3(9.0, 2.0, 1.95), Vector2(0.95, 0.9)], [Vector3(6.25, 2.0, 0.5), Vector2(0.6, 0.5)],
		[Vector3(8.75, 2.0, 0.5), Vector2(0.6, 0.5)], [Vector3(11.5, 1.0, 3.95), Vector2(0.8, 0.4)],
	]:
		props.add_contact_shadow(s[0], s[1])


# --- Air ----------------------------------------------------------------------------------------

func _add_mist() -> void:
	# [position, size, opacity, seed, colour]
	for c: Array in [
		[Vector3(6.0, 1.2, -3.2), Vector2(34.0, 4.6), 0.85, 0.13, Color(0.60, 0.47, 0.66)],
		[Vector3(9.0, 0.6, -1.4), Vector2(30.0, 3.2), 0.62, 0.81, Color(0.70, 0.50, 0.62)],
		[Vector3(1.0, -0.55, 7.55), Vector2(17.0, 1.15), 0.42, 0.57, Color(0.76, 0.60, 0.70)],
		[Vector3(14.0, -0.55, 7.75), Vector2(15.0, 1.15), 0.42, 0.29, Color(0.55, 0.54, 0.76)],
		[Vector3(-1.5, -0.45, 9.1), Vector2(13.0, 1.0), 0.32, 0.91, Color(0.80, 0.60, 0.66)],
		[Vector3(16.5, -0.45, 9.2), Vector2(14.0, 1.0), 0.30, 0.44, Color(0.52, 0.53, 0.78)],
	]:
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = MIST_SHADER
		mat.set_shader_parameter("noise_tex", NOISE_TEX)
		mat.set_shader_parameter("opacity", c[2])
		mat.set_shader_parameter("seed", c[3])
		mat.set_shader_parameter("mist_color", c[4])
		var quad: QuadMesh = QuadMesh.new()
		quad.size = c[1]
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.position = c[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 2
		world.add_child(mi)


func _particles(pos: Vector3, amount: int, life: float, color: Color, size: float) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(size, size)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = color
	mat.disable_fog = true
	quad.material = mat
	p.mesh = quad
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.layers = 2
	p.position = pos
	var fade: Curve = Curve.new()
	fade.add_point(Vector2(0.0, 0.0))
	fade.add_point(Vector2(0.15, 1.0))
	fade.add_point(Vector2(0.75, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = fade
	world.add_child(p)
	return p


## Sparks that left the fires and ride the evening wind across the whole stage, plus slow ash.
func _add_drift() -> void:
	var e: CPUParticles3D = _particles(Vector3(7.5, 2.6, 3.4), 26, 6.5, Color(1.0, 0.50, 0.18), 0.024)
	e.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	e.emission_box_extents = Vector3(4.5, 0.5, 2.4)
	e.gravity = Vector3(0.05, 0.03, 0.05)
	e.direction = Vector3(0.5, 0.35, 0.8)
	e.spread = 35.0
	e.initial_velocity_min = 0.12
	e.initial_velocity_max = 0.42
	var a: CPUParticles3D = _particles(Vector3(7.5, 0.1, 8.0), 22, 8.0, Color(0.55, 0.66, 0.95), 0.020)
	a.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	a.emission_box_extents = Vector3(7.0, 0.8, 1.2)
	a.gravity = Vector3.ZERO
	a.direction = Vector3(1.0, 0.12, 0.0)
	a.spread = 25.0
	a.initial_velocity_min = 0.05
	a.initial_velocity_max = 0.18


func _add_embers(pos: Vector3) -> void:
	var p: CPUParticles3D = _particles(pos, 16, 2.4, Color(1.0, 0.62, 0.22), 0.026)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.16
	p.direction = Vector3.UP
	p.spread = 24.0
	p.gravity = Vector3(0.16, 0.14, 0.0)
	p.initial_velocity_min = 0.22
	p.initial_velocity_max = 0.65


func _add_motes() -> void:
	# Fireflies over the south bank bushes, golden dust in the light above the courtyard.
	for f: Array in [[Vector3(2.6, 0.7, 10.6), 9], [Vector3(12.5, 0.7, 10.7), 9]]:
		var p: CPUParticles3D = _particles(f[0], f[1], 5.0, Color(0.80, 1.0, 0.46), 0.032)
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(1.2, 0.5, 0.9)
		p.gravity = Vector3.ZERO
		p.direction = Vector3(1.0, 0.4, 0.2)
		p.spread = 180.0
		p.initial_velocity_min = 0.04
		p.initial_velocity_max = 0.16
	var d: CPUParticles3D = _particles(Vector3(6.5, 2.2, 6.0), 34, 7.0, Color(1.0, 0.78, 0.56), 0.020)
	d.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	d.emission_box_extents = Vector3(6.0, 1.3, 4.0)
	d.gravity = Vector3.ZERO
	d.direction = Vector3(1.0, -0.15, 0.1)
	d.spread = 20.0
	d.initial_velocity_min = 0.08
	d.initial_velocity_max = 0.22
