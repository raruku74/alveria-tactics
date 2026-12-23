extends Node3D
## Reusable contact elements at a foot position, independent of the active spell.
const Fx := preload("res://scripts/vfx/geometry.gd")
const Sparks := preload("res://scripts/vfx/sparks.gd")
const Cue := preload("res://scripts/vfx/vfx_cue.gd")
const FLARE: Shader = preload("res://scripts/vfx/flare.gdshader")
var _ring: MeshInstance3D
var _star: MeshInstance3D
var _dust: Sparks
var _shards: Sparks
var _ring_mat: ShaderMaterial
var _star_mat: ShaderMaterial
var _scar_mat: ShaderMaterial
var _scar: MeshInstance3D


func _init(parent: Node3D, cue: Cue, rng: RandomNumberGenerator, plane: Basis, fire: bool) -> void:
	parent.add_child(self)
	_ring_mat = Fx.material(preload("res://scripts/vfx/ground_wave.gdshader"), 4, {
		"hue": cue.light_color, "noise_tex": preload("res://assets/terrain/noise_fbm_256.png"),
	})
	_ring = Fx.floor_disc(self, 4.1, _ring_mat, 0.036)
	_scar_mat = Fx.material(preload("res://scripts/vfx/residue.gdshader"), 2, {
		"fire": fire, "noise_tex": preload("res://assets/terrain/noise_fbm_256.png"),
	})
	_scar = Fx.floor_disc(self, 2.32, _scar_mat, 0.021)
	_star_mat = Fx.material(FLARE, 15, {"hue": cue.accent, "rays": 1.12, "spin": -0.14 if fire else 0.10})
	_star = Fx.card(self, Vector2(3.55, 1.90), _star_mat, Vector3.UP * 0.24 + plane.z * 0.46, plane)
	_dust = Sparks.new(self, cue, rng, fire)
	var shard_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	shard_rng.seed = rng.seed + 19
	_shards = Sparks.new(self, cue, shard_rng, fire, false, true)


func sample(age: float, low: bool, flash: float, caster: Vector3) -> void:
	visible = age >= 0.0
	if visible:
		_ring.visible = age < 0.52
		_ring_mat.set_shader_parameter("age", age)
		_scar.visible = age > 0.08 and age < 1.0
		_scar_mat.set_shader_parameter("age", age)
		_star.visible = flash > 0.01
		_star_mat.set_shader_parameter("power", flash * 0.60)
		_dust.sample(age, low, caster)
		_shards.sample(age, low, caster)
