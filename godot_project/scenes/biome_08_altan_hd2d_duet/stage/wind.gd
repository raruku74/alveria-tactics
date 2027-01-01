extends RefCounted
## 風: one wind for grass, flags, smoke, dust, seeds and the shadows of clouds. Call step() every frame. A wind that turns swings round in a few seconds;
## what it has carried so far is added up, so nothing on the plain ever jumps.

const Look := preload("res://scenes/biome_08_altan_hd2d_duet/stage/look.gd")
const SPEED: float = 3.4             ## metres a second that gusts run over the grass

var angle: float = 0.0               ## the way it blows: 0 east, 90 south
var blown: Vector2 = Vector2.ZERO
var _from: float = 0.0
var _goal: float = 0.0
var _t: float = 1.0
var _seconds: float = 1.0


func dir() -> Vector2:
	return Vector2(cos(angle), sin(angle))


## to = the way it blows from now on, (x, z). seconds 0: at once.
func turn(to: Vector2, seconds: float = 2.6) -> void:
	_from = angle
	_goal = angle + angle_difference(angle, to.angle())
	_seconds = maxf(seconds, 0.001)
	_t = 0.0 if seconds > 0.0 else 1.0
	if seconds <= 0.0:
		angle = _goal
	step(0.0)


func turning() -> bool:
	return _t < 1.0


func step(delta: float) -> void:
	if _t < 1.0:
		_t = minf(_t + delta / _seconds, 1.0)
		angle = lerpf(_from, _goal, smoothstep(0.0, 1.0, _t))
	blown += dir() * SPEED * delta
	Look.set_all("wind_dir", dir())
	Look.set_all("blown", blown)
