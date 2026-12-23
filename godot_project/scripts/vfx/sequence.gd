extends Node3D
## All geometry is created in a world-aligned space local to the target's feet.
## Subclasses supply choreography only. The director owns time, light, shake and the target.
const Cue := preload("res://scripts/vfx/vfx_cue.gd")
const Fx := preload("res://scripts/vfx/geometry.gd")

var cue: Cue
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var origin: Vector3
var plane: Basis
var right: Vector3
var contact: float
var low: bool
var mount_type: StringName = &"infantry"
var recoil_scale: float = 1.0
var caster_offset: Vector3
var caster_flash: float
var light_envelope: float
var light_position: Vector3


func configure(definition: Cue, source: Vector3, camera_basis: Basis, timing: float, seed_value: int) -> void:
	cue = definition
	origin = source
	plane = camera_basis
	right = plane.x if plane.x.dot(origin) <= 0 else -plane.x
	contact = timing
	rng.seed = seed_value


func build() -> void:
	pass


func sample(_time: float, _since_hit: float) -> void:
	pass


func retire() -> void:
	pass


static func window(t: float, start: float, peak: float, decay: float, end: float) -> float:
	return smoothstep(start, peak, t) * (1.0 - smoothstep(decay, end, t))


## A pulse that is already at full power on the first frozen frame.
static func impulse(age: float, falloff: float) -> float:
	return exp(-age * falloff) if age >= 0.0 else 0.0
