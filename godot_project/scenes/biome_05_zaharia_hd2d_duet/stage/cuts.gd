extends RefCounted
## 断面カット: opens walls, gate and awnings that stand between the camera and a figure (or a marked tile).
## Reusable: give it materials and boxes. A thing with a height is sliced there and shows a cut face; a cloth without one folds away.
## The shadows of what is cut stay, because separate plain bodies throw them.

const SECONDS: float = 0.38

var auto: bool = true                ## key H
var names: Array[String] = []
var _mats: Dictionary = {}           ## name -> materials with cut_y / gone
var _spec: Dictionary = {}           ## name -> {"y": height or null, "floor": ..., "box": ...}
var _boxes: Array = []               ## [name, AABB]
var _open: Dictionary = {}           ## name -> 0 whole .. 1 open
var _hold: Dictionary = {}           ## name -> seconds it still stays open, so that nothing flickers


func setup(spec: Dictionary, boxes: Array) -> void:
	for key: String in spec:
		admit(key, spec[key])
	for b: Array in boxes:
		if spec.has(b[0]):
			_boxes.append([b[0], AABB(Vector3(b[1], b[2], b[3]), Vector3(b[4] - b[1], b[5] - b[2], b[6] - b[3]))])


## One more thing that can open. spec: "y" = height of the cut in metres (null: it folds away like a cloth), "floor" = where it stands.
func admit(id: String, spec: Dictionary, boxes: Array[AABB] = []) -> void:
	names.append(id)
	_spec[id] = spec
	_open[id] = 0.0
	_hold[id] = 0.0
	_mats[id] = []
	for b: AABB in boxes:
		_boxes.append([id, b])


func add(id: String, m: ShaderMaterial) -> void:
	(_mats[id] as Array).append(m)
	m.set_shader_parameter("floor_y", float(_spec[id]["floor"]))


## Everything between this point and the camera.
func between(p: Vector3, to_eye: Vector3) -> Dictionary:
	var out: Dictionary = {}
	for b: Array in _boxes:
		if not out.has(b[0]) and not (b[1] as AABB).has_point(p) and (b[1] as AABB).intersects_segment(p, p + to_eye * 30.0) != null:
			out[b[0]] = true
	return out


func opened(id: String) -> float:
	return _open[id]


## True while anything is open or about to be.
func any() -> bool:
	return _open.values().any(func(v: float) -> bool: return v > 0.01)


func run(wanted: Dictionary, delta: float) -> void:
	for id: String in names:
		if wanted.has(id) and auto:
			_hold[id] = 0.6
		else:
			_hold[id] = maxf(0.0, float(_hold[id]) - delta) if auto else 0.0
		var goal: float = 1.0 if float(_hold[id]) > 0.0 else 0.0
		if _open[id] == goal:
			continue
		_open[id] = move_toward(_open[id], goal, delta / SECONDS)
		_show(id)


func _show(id: String) -> void:
	var k: float = smoothstep(0.0, 1.0, _open[id])
	var s: Dictionary = _spec[id]
	for m: ShaderMaterial in _mats[id]:
		if s["y"] == null:
			m.set_shader_parameter("gone", k)
		else:
			m.set_shader_parameter("cut_y", 1000.0 if k <= 0.0 else lerpf(float(s["floor"]) + 9.6, float(s["y"]), pow(k, 0.55)))
