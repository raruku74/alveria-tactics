extends "res://scripts/vfx/sequence.gd"

const Trail := preload("res://scripts/vfx/flame_trail.gd")
const Pillar := preload("res://scripts/vfx/flame_pillar.gd")
const Sparks := preload("res://scripts/vfx/sparks.gd")
const Impact := preload("res://scripts/vfx/impact.gd")
var _trail: Trail
var _pillar: Pillar
var _embers: Sparks
var _impact: Impact
var _lunge: Vector3
var _glint: MeshInstance3D
var _glint_mat: ShaderMaterial


func build() -> void:
	_lunge = -origin * clampf(1.0 - 0.76 / maxf(origin.length(), 0.01), 0.0, 1.0)
	var pivot: Vector3 = origin + _lunge - right * 0.19 + Vector3.UP * 0.39 + plane.z * 0.21
	_trail = Trail.new(self, pivot, right, plane)
	_pillar = Pillar.new(self, rng)
	_impact = Impact.new(self, cue, rng, plane, true)
	_embers = Sparks.new(self, cue, rng, true, true)
	_glint_mat = Fx.material(Impact.FLARE, 13, {"hue": cue.accent, "rays": 1.0, "spin": -0.69})
	_glint = Fx.card(self, Vector2(1.46, 0.87), _glint_mat, origin, plane)


func retire() -> void:
	_trail.reset()


func sample(time: float, hit: float) -> void:
	var brace: float = window(hit, -contact, -0.26, -0.19, -0.09)
	var drive: float = window(hit, -0.21, -0.006, 0.20, 0.57)
	caster_offset = _lunge * drive - right * brace * 0.085
	caster_flash = brace * 0.13 + impulse(hit, 6.0) * 0.024
	_pillar.sample(hit, low)
	_impact.sample(hit, low, impulse(hit, 12.0), origin + caster_offset)
	_embers.position = origin + caster_offset * 0.54
	_embers.sample((time / contact) * 0.89, low)
	var tip: Vector3 = right * 0.32 + Vector3.UP * 0.18
	if time < cue.windup:
		tip = right * 0.16 + Vector3.UP * 0.40
	if hit >= -0.125 and hit < 0.0:
		tip = right * 0.13 + Vector3.UP * 0.84
	_glint.position = origin + caster_offset + tip + plane.z * 0.15
	_trail.sample(hit, _glint.position)
	_glint.visible = hit < 0.12
	_glint_mat.set_shader_parameter("power", maxf(brace * 0.82, window(hit, -0.14, -0.095, -0.012, 0.12) * 0.68))
	var kindle: float = window(hit, -contact, -0.18, -0.09, 0.01)
	light_position = (origin + caster_offset).lerp(Vector3.ZERO, smoothstep(-0.15, 0.0, hit)) + Vector3(0, 0.53, 0.16)
	light_envelope = 0.19 * kindle + impulse(hit, 8.0) * 0.91 + window(hit, -0.11, 0.12, 0.26, 0.80) * 0.53
