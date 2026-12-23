class_name BattleFx
extends Node3D

## Short-lived combat effects in the 270p world: steel arcs (Trail3D), sparks, flashes, projectiles, debris.
## Everything is a child of this node, so clear() removes the lot at once (used by the turn rewind).

const STEEL: Color = Color(0.86, 0.94, 1.0)
const FAMILY_COLOR: Dictionary = {
	"fire": Color(1.0, 0.50, 0.16), "wind": Color(0.44, 1.0, 0.70), "thunder": Color(1.0, 0.92, 0.40),
	"ice": Color(0.56, 0.86, 1.0), "light": Color(1.0, 0.96, 0.76), "dark": Color(0.68, 0.36, 1.0), "staff": Color(0.52, 1.0, 0.62),
}

var rig: DioramaCameraRig


func clear() -> void:
	for c: Node in get_children():
		c.queue_free()


func free_later(node: Node, seconds: float) -> void:
	var t: Timer = Timer.new()
	t.one_shot = true
	t.autostart = true
	t.wait_time = seconds
	t.timeout.connect(node.queue_free)
	node.add_child(t)


## Camera-facing axes, so a slash reads the same wherever the fight happens.
func screen_basis() -> Basis:
	return rig.camera.global_transform.basis


## A crescent of steel swept through the Godot 4.8 Trail3D node.
func slash(center: Vector3, to_left: bool, color: Color, heavy: float, seconds: float) -> void:
	var b: Basis = screen_basis()
	for layer: int in range(2):  # broad cool body, thin white edge
		var t: Trail3D = Trail3D.new()
		t.mesh_alignment = LineBase3D.MESH_ALIGNMENT_LOCAL
		t.width = (0.34 if layer == 0 else 0.09) * heavy
		var w: Curve = Curve.new()
		w.add_point(Vector2(0.0, 1.0))
		w.add_point(Vector2(0.35, 0.85))
		w.add_point(Vector2(1.0, 0.0))
		t.width_curve = w
		t.lifetime = 0.17
		t.min_section_length = 0.05
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = preload("res://scenes/ch01_battle/slash_trail.gdshader")
		mat.set_shader_parameter("color", color if layer == 0 else Color(1, 1, 1, 1))
		mat.set_shader_parameter("energy", 0.92 if layer == 0 else 1.25)
		mat.render_priority = 6 + layer
		t.material_mode = LineBase3D.MATERIAL_MODE_CUSTOM
		t.material = mat
		t.layers = 2
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.set_script(preload("res://scenes/ch01_battle/slash_arc.gd"))
		t.set("center", center + b.z * 0.62)
		t.set("plane", b)
		t.set("to_left", to_left)
		t.set("radius", (0.62 if layer == 0 else 0.76) * heavy)
		t.set("seconds", seconds)
		add_child(t)
		free_later(t, seconds + 0.45)


func sparks(pos: Vector3, color: Color, amount: int, power: float, dir: Vector3 = Vector3.UP) -> void:
	var p: CPUParticles3D = _burst(amount, 0.42, color, 0.040)
	p.position = pos
	p.direction = dir
	p.spread = 62.0
	p.initial_velocity_min = power * 0.45
	p.initial_velocity_max = power
	p.gravity = Vector3(0.0, -7.5, 0.0)
	p.emitting = true


## Rising motes for healing and for the boss's announcement.
func motes(pos: Vector3, color: Color, amount: int) -> void:
	var p: CPUParticles3D = _burst(amount, 0.9, color, 0.040)
	p.explosiveness = 0.35
	p.position = pos + Vector3(0.0, 0.10, 0.0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.32, 0.05, 0.32)
	p.direction = Vector3.UP
	p.spread = 6.0
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.5
	p.gravity = Vector3.ZERO
	p.emitting = true


func flash(pos: Vector3, color: Color, energy: float, reach: float, seconds: float) -> void:
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.4
	l.position = pos
	add_child(l)
	var tw: Tween = l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, seconds).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)


## Arrow, thrown weapon or spell. The caller waits `seconds` for the impact.
func projectile(from: Vector3, to: Vector3, family: String, seconds: float) -> void:
	var magic: bool = FAMILY_COLOR.has(family)
	var color: Color = FAMILY_COLOR.get(family, Color(0.95, 0.90, 0.78))
	var holder: Node3D = Node3D.new()
	holder.position = from
	add_child(holder)
	var t: Trail3D = Trail3D.new()
	t.width = 0.30 if magic else 0.07
	var w: Curve = Curve.new()
	w.add_point(Vector2(0.0, 1.0))
	w.add_point(Vector2(1.0, 0.0))
	t.width_curve = w
	t.lifetime = 0.22 if magic else 0.12
	t.min_section_length = 0.05
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://scenes/ch01_battle/slash_trail.gdshader")
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("energy", 1.5)
	t.material_mode = LineBase3D.MATERIAL_MODE_CUSTOM
	t.material = mat
	t.layers = 2
	holder.add_child(t)
	var head: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.17, 0.17) if magic else Vector2(0.09, 0.09)
	quad.material = _glow_material(color.lightened(0.45))
	head.mesh = quad
	head.layers = 2
	holder.add_child(head)
	if magic:
		var l: OmniLight3D = OmniLight3D.new()
		l.light_color = color
		l.light_energy = 1.8
		l.omni_range = 2.2
		holder.add_child(l)
	var lift: float = 0.25 if magic else clampf(from.distance_to(to) * 0.16, 0.12, 0.6)
	var tw: Tween = holder.create_tween()
	tw.tween_method(func(k: float) -> void: holder.position = from.lerp(to, k) + Vector3(0.0, sin(k * PI) * lift, 0.0), 0.0, 1.0, seconds)
	tw.tween_callback(head.hide)
	free_later(holder, seconds + 0.3)


func magic_burst(pos: Vector3, family: String, heavy: float) -> void:
	var color: Color = FAMILY_COLOR.get(family, Color.WHITE)
	sparks(pos, color.lightened(0.25), int(22.0 * heavy), 3.0)
	sparks(pos, color, int(16.0 * heavy), 1.6)
	ring(pos, color, 0.75 * heavy, 0.28)
	flash(pos + Vector3(0.0, 0.3, 0.0), color, 4.5, 3.4, 0.30)


## Expanding pixel ring facing the camera (spell impact, break, shield break).
func ring(pos: Vector3, color: Color, radius: float, seconds: float) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	mi.mesh = quad
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://scenes/ch01_battle/impact_ring.gdshader")
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("cells", roundf(radius * 2.0 * 34.0))
	mat.render_priority = 5
	mi.material_override = mat
	mi.layers = 2
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.basis = screen_basis()  # this node sits at the origin of the world
	mi.position = pos + screen_basis().z * 0.5
	add_child(mi)
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(k: float) -> void: mat.set_shader_parameter("progress", k), 0.0, 1.0, seconds)
	tw.tween_callback(mi.queue_free)


## Splintered planks of a destroyed barricade, or the shards of a broken shield.
func shards(pos: Vector3, color: Color, amount: int, size: Vector3, power: float) -> void:
	var p: CPUParticles3D = _burst(amount, 0.95, color, 1.0)
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	mat.metallic_specular = 0.1
	box.material = mat
	p.mesh = box
	p.position = pos
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.35, 0.22, 0.12)
	p.direction = Vector3(0.0, 1.0, 0.3)
	p.spread = 70.0
	p.initial_velocity_min = power * 0.4
	p.initial_velocity_max = power
	p.gravity = Vector3(0.0, -8.5, 0.0)
	p.angular_velocity_min = -420.0
	p.angular_velocity_max = 420.0
	p.particle_flag_rotate_y = true
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.emitting = true


func _burst(amount: int, life: float, color: Color, size: float) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = _glow_material(color)
	p.mesh = quad
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.96
	p.emitting = false
	p.layers = 2
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade: Curve = Curve.new()
	fade.add_point(Vector2(0.0, 1.0))
	fade.add_point(Vector2(0.6, 0.9))
	fade.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = fade
	add_child(p)
	free_later(p, life + 0.3)
	return p


func _glow_material(color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_color = color
	mat.disable_fog = true
	return mat
