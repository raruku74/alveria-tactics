extends Resource
## Typed id → cue registry. Adding another use of an existing sequence only requires data.
const Cue := preload("res://scripts/vfx/vfx_cue.gd")
@export var effects: Dictionary[StringName, Cue] = {}
