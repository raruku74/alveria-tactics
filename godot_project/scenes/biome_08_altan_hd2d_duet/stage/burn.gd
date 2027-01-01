extends RefCounted
## 焼け跡: one small picture, a dot for every tile, that tells all shaders what burns, what is burnt, what lies trodden and where smoke rises (burn_tex in
## shaders/air.gdshaderinc). show() names the state of a tile, step() lets it grow and die down.

const Look := preload("res://scenes/biome_08_altan_hd2d_duet/stage/look.gd")
## state -> [burnt, in flames, trodden, smoke], and seconds until it is so
const LOOKS: Dictionary = {"": [0.0, 0.0, 0.0, 0.0], "burning": [0.75, 1.0, 0.0, 1.0], "burnt": [1.0, 0.0, 0.0, 0.10], "flat": [0.0, 0.0, 1.0, 0.0]}
const SPEED: Array[float] = [0.55, 2.6, 4.0, 0.9]         ## share of the way in a second, for each of the four

var size: Vector2i
var _now: PackedFloat32Array = PackedFloat32Array()
var _goal: PackedFloat32Array = PackedFloat32Array()
var _img: Image
var _tex: ImageTexture
var _awake: bool = true


## The board lies at (0, 0) .. size; one dot more on every side.
func setup(board: Vector2i) -> void:
	size = board + Vector2i(2, 2)
	_now.resize(size.x * size.y * 4)
	_goal.resize(size.x * size.y * 4)
	_img = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	_img.fill(Color(0, 0, 0, 0))
	_tex = ImageTexture.create_from_image(_img)
	Look.set_all("burn_tex", _tex)
	Look.set_all("burn_rect", Vector4(-1.0, -1.0, float(size.x), float(size.y)))


func show(t: Vector2i, state: String, at_once: bool = false) -> void:
	var i: int = ((t.y + 1) * size.x + t.x + 1) * 4
	for c: int in range(4):
		_goal[i + c] = LOOKS[state][c]
		if at_once:
			_now[i + c] = _goal[i + c]
	_awake = true


func value(t: Vector2i) -> Color:
	var i: int = ((t.y + 1) * size.x + t.x + 1) * 4
	return Color(_now[i], _now[i + 1], _now[i + 2], _now[i + 3])


func step(delta: float) -> void:
	if not _awake:
		return
	_awake = false
	for i: int in range(_now.size()):
		if _now[i] != _goal[i]:
			var c: int = i % 4
			var v: float = SPEED[c] * (0.16 if c == 3 and _goal[i] < _now[i] else (2.5 if _goal[i] == 0.0 and c == 0 else 1.0))       # smoke hangs on for a while
			_now[i] = move_toward(_now[i], _goal[i], delta * v)
			_awake = true
	var raw: PackedByteArray = PackedByteArray()
	raw.resize(_now.size())
	for i: int in range(_now.size()):
		raw[i] = int(_now[i] * 255.0 + 0.5)
	_img.set_data(size.x, size.y, false, Image.FORMAT_RGBA8, raw)
	_tex.update(_img)
