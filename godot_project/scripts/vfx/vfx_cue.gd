extends Resource
## One catalog entry. All times are local seconds, except stop which holds this clock.
@export var title: String
@export var category: String
@export var motif: StringName
@export var choreography: Script
@export var seed_value: int
@export var mounted: bool = false
@export var show_banner: bool = true
@export_range(0.0, 0.15) var zoom: float = 0.0
@export_group("Timing")
@export var windup: float
@export var sync_attack: bool
@export var strike_delay: float
## Time in flight before contact. Zero denotes a melee attack.
@export var flight: float = 0.0
@export_range(0.05, 0.08, 0.001) var stop: float = 0.06
@export var tail: float = 1.0
@export var echoes: PackedFloat32Array
@export_group("Impact")
@export var accent: Color
@export var light_color: Color
@export var light_power: float
@export var light_radius: float = 3.5
@export var shake_px: float = 3.0
@export var shockwave: bool = true
@export_range(0.0, 1.0) var flash: float = 0.31
@export var recoil: float = 0.14
@export var dim: float = 0.5
@export var particles: int = 84
@export var low_particles: int = 32
