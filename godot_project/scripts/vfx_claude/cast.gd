extends Node3D
## One skill. Subclasses build geometry once and pose it from two clocks:
## `t` seconds since the button, `h` seconds since contact (negative before it). Both stop during a hold.
## They never read or write the scene; everything they want from it is left in the fields below and carried out
## by CastDirector, which also puts it back.
const Kit := preload("res://scripts/vfx_claude/kit.gd")

# Fixed by configure()
var title: String
var caption: String
var tone: Color
var contact: float
var tail: float
## [seconds after contact, seconds the picture stands still]. The first one is the hit itself.
var holds: Array[Vector2] = [Vector2(0.0, 0.08)]
var target_layer_light: bool = true

# Inputs
var from: Vector3
var to: Vector3
var dir: Vector3        ## flat, caster -> target
var reach: float
var view: Basis
var height_at: Callable ## (Vector3) -> float, floor height for effects that run along the ground
var strike_delay: float
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var low: bool

# Outputs, rewritten by every sample()
var caster_offset: Vector3
var caster_nudge: Vector2
var caster_clip: StringName
var caster_flash: Color
var target_offset: Vector3
var target_flash: Color
var target_sway: float
var dim: float
var lamps: float = 1.0
var light: Color
var light_at: Vector3
var light_power: float
var light_range: float = 4.0
var glow_from: Vector4       ## xyz + power: small light at the caster, mirrored by water
var shake: Vector2
var framing: Vector2
var mono: float
var shock_age: float = -1.0
var shock_power: float
var frost: Dictionary = {}
var title_time: float


func configure() -> void:
	pass


func build() -> void:
	pass


func sample(_t: float, _h: float) -> void:
	pass


func ground(p: Vector3) -> Vector3:
	return Vector3(p.x, height_at.call(p) if height_at.is_valid() else to.y, p.z)
