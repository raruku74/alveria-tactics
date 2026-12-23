class_name DioramaPropPlacer
extends RefCounted

## Places every `props` entry of the map JSON with the HD-2D matte shader, plus its lights and flames.
## LAYOUT_FIX holds presentation-only corrections (world metres). The JSON stays the source of truth for
## which prop exists and what it means; the fixes only keep walkable tiles free and the boss in sight.

const PROP_DIR: String = "res://assets/props/"
const RUBBLE_FIX: Texture2D = preload("res://assets/props/tuned_smooth/prop_stone_rubble_pillar_01_antique_smooth.png")
const PROP_SHADER: Shader = preload("res://shaders/hd2d_prop_pixel.gdshader")
const FLAME_SHADER: Shader = preload("res://shaders/hd2d_flame.gdshader")
const SHADOW_SHADER: Shader = preload("res://shaders/hd2d_contact_shadow.gdshader")
const NOISE_TEX: Texture2D = preload("res://assets/terrain/noise_fbm_256.png")

const LAMP_COLOR: Color = Color(1.0, 0.77, 0.46)
const FIRE_COLOR: Color = Color(1.0, 0.56, 0.24)
const WATER_Y: float = -1.0
const LAMP_ENERGY: float = 1.55
const FIRE_ENERGY: float = 2.1

const LAYOUT_FIX: Dictionary = {
	# Moved from tile row 2 into the wall row (y = 3) at courtyard level: the towers no longer cover the
	# walkable tiles (6,2) / (8,2), the arch opens on the stairs, and the boss tile stays visible above it.
	"gate_main": {"pos": Vector3(7.5, 1.0, 3.62), "scale": Vector3(3.0, 2.8, 1.75)},
	"turret_nw": {"pos": Vector3(2.08, -0.1, 2.60), "scale": Vector3(2.9, 3.9, 2.9)},
	"turret_ne": {"pos": Vector3(12.92, -0.1, 2.60), "scale": Vector3(2.9, 3.9, 2.9)},
	"buttress_w": {"pos": Vector3(5.5, 1.0, 3.92), "scale": Vector3(1.35, 0.80, 1.05)},
	"buttress_e": {"pos": Vector3(9.5, 1.0, 3.92), "scale": Vector3(1.35, 0.80, 1.05)},
	"ladder_east": {"pos": Vector3(11.5, 1.0, 3.90), "scale": Vector3(1.45, 1.22, 1.45)},
	"chest_east": {"rot": -14.0},
	"banner_boss_w": {"pos": Vector3(6.25, 2.0, 0.50)},
	"banner_boss_e": {"pos": Vector3(8.75, 2.0, 0.50)},
	"brazier_boss_w": {"pos": Vector3(6.0, 2.0, 1.95)},
	"brazier_boss_e": {"pos": Vector3(9.0, 2.0, 1.95)},
	"cart_courtyard": {"pos": Vector3(3.52, 1.0, 4.66), "scale": Vector3(1.22, 1.22, 1.22), "rot": 62.0},
	"bridge_arch_w": {"pos": Vector3(6.16, -1.90, 8.50), "scale": Vector3(3.0, 2.80, 2.42)},
	"bridge_arch_e": {"pos": Vector3(8.84, -1.90, 8.50), "scale": Vector3(3.0, 2.80, 2.42)},
	"parapet_w1": {"pos": Vector3(5.80, 0.0, 8.51), "scale": Vector3(0.98, 0.95, 0.94)},
	"parapet_w2": {"pos": Vector3(5.80, 0.0, 9.25), "scale": Vector3(0.50, 0.95, 0.94)},
	"parapet_e1": {"pos": Vector3(9.20, 0.0, 8.51), "scale": Vector3(0.98, 0.95, 0.82)},
	"parapet_e2": {"pos": Vector3(9.20, 0.0, 9.25), "scale": Vector3(0.50, 0.95, 0.94)},
	"lantern_w": {"pos": Vector3(5.62, 0.0, 9.76), "rot": 180.0},
	"lantern_e": {"pos": Vector3(9.38, 0.0, 9.76), "rot": 0.0},
	"boulder_w": {"pos": Vector3(3.7, -1.38, 8.35)},
	"boulder_e": {"pos": Vector3(11.4, -1.38, 8.2)},
	"cliff_w1": {"pos": Vector3(1.86, -0.60, 5.50), "scale": Vector3(3.0, 1.66, 1.30), "rot": -90.0},
	"cliff_e1": {"pos": Vector3(13.55, 0.00, 5.40), "scale": Vector3(2.8, 1.9, 2.0), "rot": -90.0},
}

## Tone matching per model: pale Tripo stone is pulled to the fortress' aged taupe.
const LOOK: Dictionary = {
	"prop_fortress_gate_01_hd": {"albedo_tint": Color(0.84, 0.80, 0.86), "joint_contrast": 1.9},
	"prop_fortress_corner_turret_01": {"albedo_tint": Color(0.82, 0.77, 0.79), "joint_contrast": 1.6},
	"prop_wall_buttress_01": {"albedo_tint": Color(0.66, 0.60, 0.62), "joint_contrast": 2.6},
	"prop_bridge_arch_pier_01": {"albedo_tint": Color(0.80, 0.73, 0.72), "joint_contrast": 1.8, "tex_saturation": 0.7},
	"prop_bridge_parapet_01": {"albedo_tint": Color(0.64, 0.58, 0.58), "joint_contrast": 2.8},
	"prop_stone_parapet_wall_01": {"albedo_tint": Color(0.72, 0.65, 0.64), "joint_contrast": 1.8, "tex_saturation": 0.7},
	"prop_cliff_face_01": {"albedo_tint": Color(0.74, 0.70, 0.78), "joint_contrast": 1.2, "moss_fix": 1.0},
	"prop_mossy_boulder_01": {"albedo_tint": Color(0.62, 0.62, 0.68), "joint_contrast": 1.2, "moss_fix": 1.0},
	"prop_lantern_post_01": {"albedo_tint": Color(0.78, 0.74, 0.75), "joint_contrast": 0.8, "moss_fix": 1.0},
	"prop_wooden_barricade_01": {"albedo_tint": Color(0.80, 0.74, 0.68), "joint_contrast": 0.8, "tex_saturation": 0.72},
	"prop_barrel_cart_01": {"albedo_tint": Color(0.68, 0.61, 0.57), "joint_contrast": 1.0, "tex_saturation": 0.70},
	"prop_wooden_ladder_01": {"albedo_tint": Color(1.00, 0.90, 0.80), "joint_contrast": 0.8, "tex_saturation": 0.75},
	"prop_enemy_war_banner_01": {"joint_contrast": 0.9, "cloth_wave": 0.035},
	"prop_frame_dead_branch_01": {"albedo_tint": Color(1.0, 0.96, 1.15), "tex_saturation": 0.35},
	"prop_stone_rubble_pillar_01": {"albedo_tint": Color(0.84, 0.86, 0.95), "tex_saturation": 0.8},
	"prop_bridge_lamp_pillar_01": {"albedo_tint": Color(0.72, 0.66, 0.68), "joint_contrast": 1.3, "tex_saturation": 0.85},
	"prop_frame_ruin_corner_01": {"albedo_tint": Color(0.50, 0.58, 0.86), "joint_contrast": 1.4, "moss_fix": 1.0, "tex_saturation": 0.6},
	"prop_wall_torch_01": {"albedo_tint": Color(0.70, 0.64, 0.66), "joint_contrast": 0.8},
	"prop_wooden_hoist_01": {"albedo_tint": Color(0.78, 0.72, 0.68), "joint_contrast": 0.9, "tex_saturation": 0.62},
	"prop_barrel_cluster_01": {"albedo_tint": Color(0.70, 0.63, 0.61), "joint_contrast": 1.0, "tex_saturation": 0.68},
	"prop_crate_sack_stack_01": {"albedo_tint": Color(0.68, 0.63, 0.62), "joint_contrast": 0.9, "tex_saturation": 0.62},
	"prop_weapon_rack_01": {"albedo_tint": Color(0.80, 0.75, 0.75), "joint_contrast": 0.9, "tex_saturation": 0.62},
	"prop_battle_debris_shields_01": {"albedo_tint": Color(0.80, 0.70, 0.68), "joint_contrast": 0.8, "tex_saturation": 0.8},
}

var world: Node3D
var post: HD2DPostProcessor
var frame_props: Array[Dictionary] = []     ## `foreground_frame` entries, handled by DioramaForeground
var landmark_materials: Dictionary = {}     ## prop id -> Array[ShaderMaterial] that can be cut away
var landmark_bounds: Dictionary = {}        ## prop id -> world AABB
var fire_lights: Array[OmniLight3D] = []
var lamp_lights: Array[OmniLight3D] = []
var fire_positions: Array[Vector3] = []
var soft_lights: Array[OmniLight3D] = []    ## shadowless flickering lights; meta "base" holds the energy
var instances: Dictionary[String, Node3D] = {}  ## map JSON prop id -> scene, for state the battle changes
var water_lamps: Array[Dictionary] = []     ## {pos, color, strength}: what the river may mirror
var placed: int = 0

var _last_bounds: AABB = AABB()
var _last_instance: Node3D


func place_all(map: DioramaMapData) -> void:
	for p: Dictionary in map.props:
		if str(p.get("role", "")) == "foreground_frame":
			frame_props.append(p)
			placed += 1
			continue
		_place(p)


func _place(p: Dictionary) -> void:
	var id: String = str(p["id"])
	var stem: String = str(p["glb"]).get_basename()
	var fix: Dictionary = LAYOUT_FIX.get(id, {})
	var pos: Vector3 = fix.get("pos", Vector3(float(p["x"]) + 0.5, float(p["elevation"]), float(p["y"]) + 0.5))
	var scl: Vector3 = fix.get("scale", Vector3.ONE * float(p["scale"]))
	var rot: float = float(fix.get("rot", p.get("rot_y_deg", 0.0)))
	var params: Dictionary = {}
	if p.has("tint"):
		var dye: Color = Color.html(str(p["tint"]))
		params["cloth_tint"] = Color(dye.r * 0.46, dye.g * 0.50 + 0.035, dye.b * 0.50 + 0.045, 1.0)
	match str(p.get("light", "")):
		"fire":
			params.merge(_fire_params(pos))
		"lamp":
			params.merge(_lamp_params(_lamp_glass(pos, scl, rot)))
	var mats: Array[ShaderMaterial] = spawn(stem, pos, scl, rot, params)
	if mats.is_empty():
		return
	placed += 1
	instances[id] = _last_instance
	if str(p.get("role", "")) == "landmark":
		landmark_materials[id] = mats
		landmark_bounds[id] = _last_bounds
	match str(p.get("light", "")):
		"fire":
			_add_fire(pos)
		"lamp":
			_add_lamp(_lamp_glass(pos, scl, rot))


## Instances a GLB with the HD-2D matte shader (AGENTS.md rule 7) and returns its materials.
func spawn(stem: String, pos: Vector3, scl: Vector3, rot_y_deg: float, extra: Dictionary = {}, layer: int = 1) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	var scn: PackedScene = load(PROP_DIR + stem + ".glb") as PackedScene
	if scn == null:
		push_error("Prop missing: " + stem)
		return out
	var inst: Node3D = scn.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees.y = rot_y_deg
	inst.scale = scl
	world.add_child(inst)
	_last_instance = inst
	var params: Dictionary = {"water_clip_y": WATER_Y, "use_sharp_bilinear": false, "joint_contrast": 0.55}
	if pos.y < WATER_Y:
		params["wet_height"] = 0.34
	params.merge(LOOK.get(stem, {}), true)
	params.merge(extra, true)
	_last_bounds = AABB()
	for node: Node in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		var box: AABB = mi.global_transform * mi.get_aabb()
		_last_bounds = box if not _last_bounds.has_surface() else _last_bounds.merge(box)
		mi.layers = layer
		for s: int in range(mi.mesh.get_surface_count()):
			var src: BaseMaterial3D = mi.get_active_material(s) as BaseMaterial3D
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = PROP_SHADER
			mat.set_shader_parameter("albedo_tex", RUBBLE_FIX_MIPS if stem == "prop_stone_rubble_pillar_01" else src.albedo_texture)
			if src.normal_enabled and src.normal_texture != null:
				mat.set_shader_parameter("use_normal_map", true)
				mat.set_shader_parameter("normal_tex", src.normal_texture)
				mat.set_shader_parameter("normal_strength", 0.55)
			for key: String in params:
				mat.set_shader_parameter(key, params[key])
			mi.set_surface_override_material(s, mat)
			out.append(mat)
	return out


static var RUBBLE_FIX_MIPS: ImageTexture = _with_mipmaps(RUBBLE_FIX)


static func _with_mipmaps(tex: Texture2D) -> ImageTexture:
	var img: Image = tex.get_image()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func add_contact_shadow(pos: Vector3, size: Vector2, strength: float = 0.75) -> MeshInstance3D:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADOW_SHADER
	mat.set_shader_parameter("strength", strength)
	mat.render_priority = -20
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = mat
	mi.position = pos + Vector3(0.0, 0.012, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 2
	world.add_child(mi)
	return mi


# --- Lights -------------------------------------------------------------------------------------

func _lamp_glass(pos: Vector3, scl: Vector3, rot: float) -> Vector3:
	return pos + (Vector3(0.195, 0.575, 0.0) * scl).rotated(Vector3.UP, deg_to_rad(rot))


func _fire_params(pos: Vector3) -> Dictionary:
	return {
		"emit_center": pos + Vector3(0.0, 0.72, 0.0), "emit_radius": 0.42,
		"emit_color": FIRE_COLOR, "emit_energy": 1.3, "emit_threshold": 0.45,
	}


func _lamp_params(glass: Vector3) -> Dictionary:
	return {
		"emit_center": glass, "emit_radius": 0.27,
		"emit_color": LAMP_COLOR, "emit_energy": 1.35, "emit_threshold": 0.40,
	}


func _add_fire(pos: Vector3) -> void:
	fire_lights.append(add_omni(pos + Vector3(0.0, 1.05, 0.10), FIRE_COLOR, FIRE_ENERGY, 5.0, true))
	fire_positions.append(pos)
	add_flame(pos + Vector3(0.0, 0.66, 0.05), Vector2(0.50, 0.70))
	post.add_glow(pos + Vector3(0.0, 0.95, 0.0), 0.30, FIRE_COLOR, 0.85)


## Flame card standing on `foot`.
func add_flame(foot: Vector3, size: Vector2) -> void:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = FLAME_SHADER
	mat.set_shader_parameter("noise_tex", NOISE_TEX)
	mat.set_shader_parameter("grid", (size * 40.0).round())
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	var flame: MeshInstance3D = MeshInstance3D.new()
	flame.mesh = quad
	flame.material_override = mat
	flame.position = foot + Vector3(0.0, size.y * 0.5, 0.0)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(flame)


func _add_lamp(glass: Vector3) -> void:
	lamp_lights.append(add_omni(glass + Vector3(0.0, -0.05, 0.22), LAMP_COLOR, LAMP_ENERGY, 5.4, true))
	post.add_glow(glass, 0.28, LAMP_COLOR, 0.80)
	water_lamps.append({"pos": glass, "color": LAMP_COLOR, "strength": 0.45})


## #18 lamp pillar standing in the river: lights the arch, the bank and the water.
func add_lamp_pillar(pos: Vector3, scl: float, rot: float) -> void:
	var glass: Vector3 = pos + Vector3(0.0, 0.70 * scl, 0.0)
	spawn("prop_bridge_lamp_pillar_01", pos, Vector3.ONE * scl, rot, {
		"emit_center": glass, "emit_radius": 0.25 * scl, "emit_color": LAMP_COLOR, "emit_energy": 0.72, "emit_threshold": 0.55,
	})
	_soft_light(glass + Vector3(0.0, 0.05, 0.0), LAMP_COLOR, 1.5, 3.0)
	post.add_glow(glass, 0.22, LAMP_COLOR, 0.55)
	water_lamps.append({"pos": glass, "color": LAMP_COLOR, "strength": 1.0})


## #19 wall torch; the back plate touches the wall at `pos`, the arm points to +Z.
func add_wall_torch(pos: Vector3, scl: float) -> void:
	spawn("prop_wall_torch_01", pos + Vector3(0.0, 0.0, 0.28 * scl), Vector3.ONE * scl, 0.0)
	var tip: Vector3 = pos + Vector3(0.0, 0.97 * scl, 0.44 * scl)
	add_flame(tip - Vector3(0.0, 0.05, 0.0), Vector2(0.26, 0.40))
	_soft_light(tip + Vector3(0.0, 0.12, 0.16), FIRE_COLOR, 1.15, 2.4)
	post.add_glow(tip + Vector3(0.0, 0.12, 0.0), 0.17, FIRE_COLOR, 0.70)


func _soft_light(pos: Vector3, color: Color, energy: float, reach: float) -> void:
	var l: OmniLight3D = add_omni(pos, color, energy, reach, false)
	l.set_meta("base", energy)
	soft_lights.append(l)


func add_omni(pos: Vector3, color: Color, energy: float, reach: float, shadows: bool) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.1
	l.shadow_enabled = shadows
	l.shadow_bias = 0.04
	l.position = pos
	world.add_child(l)
	return l
