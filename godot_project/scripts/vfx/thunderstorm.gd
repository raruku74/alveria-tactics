extends "res://scripts/vfx/sequence.gd"
## Wind the seal, draw a pilot channel down from the sky, then fire return strokes.
const Bolt := preload("res://scripts/vfx/bolt.gd")
const Sparks := preload("res://scripts/vfx/sparks.gd")
const Impact := preload("res://scripts/vfx/impact.gd")
var _sigil: MeshInstance3D
var _seal_mat: ShaderMaterial
var _bolts: Array[Bolt] = []
var _impact: Impact
var _rising: Sparks
var _focus: MeshInstance3D
var _focus_mat: ShaderMaterial


func build() -> void:
	_seal_mat = Fx.material(preload("res://scripts/vfx/storm_seal.gdshader"), 3)
	_sigil = Fx.floor_disc(self, 2.38, _seal_mat)
	_focus_mat = Fx.material(Impact.FLARE, 13, {"hue": cue.accent, "rays": 1.0})
	_focus = Fx.card(self, Vector2(1.43, 1.07), _focus_mat, origin + right * 0.12 + Vector3.UP * 0.91 + plane.z * 0.21, plane)
	_rising = Sparks.new(self, cue, rng, false, true)
	_impact = Impact.new(self, cue, rng, plane, false)
	_bolts.append(Bolt.new(self, plane, rng, -0.55, 0.092))
	for i: int in cue.echoes.size():
		_bolts.append(Bolt.new(self, plane, rng, (0.95 if i % 2 == 0 else -1.19), 0.076))


func sample(time: float, hit: float) -> void:
	var focus: float = window(hit, -contact, -0.32, -0.20, -0.075)
	_focus.visible = focus > 0.02
	_focus_mat.set_shader_parameter("power", focus * 0.68)
	_focus_mat.set_shader_parameter("spin", time * 2.15)
	caster_flash = focus * 0.055 + impulse(hit, 7.0) * 0.045
	_sigil.visible = hit < 0.58
	var seal: float = window(hit, -contact, -0.31, 0.04, 0.58)
	_sigil.scale = Vector3.ONE * (0.52 + 0.48 * smoothstep(0.0, 0.35, time) + smoothstep(0.0, 0.5, hit) * 0.43)
	_seal_mat.set_shader_parameter("phase", time * 0.91 + time * time * 0.98)
	_seal_mat.set_shader_parameter("power", seal * (0.73 + 0.12 * sin(time * 20.0)) * (1.0 - impulse(hit, 8.0) * 0.42))
	_rising.sample(time, low)
	_bolts[0].sample(hit, low)
	var flash: float = impulse(hit, 12.0)
	for i: int in cue.echoes.size():
		var echo: float = hit - cue.echoes[i]
		_bolts[i + 1].sample(echo, low)
		flash += 0.71 * impulse(echo, 16.0)
	light_envelope = 0.105 * seal + flash * 0.96 + window(hit, 0.32, 0.46, 0.57, 0.96) * 0.052
	light_position = Vector3(0, 0.52 + flash * 0.26, 0.21)
	_impact.sample(hit, low, flash, origin)
