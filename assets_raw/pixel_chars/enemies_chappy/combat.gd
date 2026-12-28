extends AnimatedSprite2D
signal released
signal impact
@export var release_frame := 18
@export var impact_frame := 18
@export var show_effect := true
@onready var effect := get_node_or_null("Effect") as Sprite2D
var last_event := -1

func _ready():
 frame_changed.connect(sync_attack)
 animation_changed.connect(sync_attack)
 animation_finished.connect(finish)
 sync_attack()

func sync_attack():
 if animation != &"attack":
  if effect: effect.hide()
  last_event = -1
  return
 if effect:
  effect.visible = show_effect
  effect.frame = frame
  effect.flip_h = flip_h
  effect.position.x = 64 if flip_h else -64
 if frame == last_event: return
 last_event = frame
 if frame == release_frame: released.emit()
 if frame == impact_frame: impact.emit()

func finish():
 if animation == &"attack":
  play("idle")
