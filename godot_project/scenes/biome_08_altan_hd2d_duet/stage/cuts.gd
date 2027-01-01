extends RefCounted
## 断面カット: opens a window in whatever hides a figure, only there and only as large as the figure. Nothing opens for a marked tile, for a
## figure that merely stands near a wall, or for one of whom enough can still be seen. A wall is never taken away as a whole.
##
## Reusable: admit(name, bodies) tells what can hide somebody (plain triangles, as the shadow bodies are), add(name, material) which
## materials get the windows, run(figures, camera, delta) does the rest. Shadows stay whole, because separate plain bodies throw them.

const SECONDS: float = 0.30
const MOST: int = 4                  ## windows at a time; the nearest to the middle of the picture win
const POINTS: Array[float] = [0.20, 0.55, 0.90]      ## metres above the feet: feet, chest, head
const ENOUGH: int = 2                ## so many of the three must be hidden

var auto: bool = true                ## key H
var names: Array[String] = []
var _mats: Dictionary = {}           ## name -> materials with the uniform "window"
var _bodies: Array = []              ## [name, box, TriangleMesh, where it stands]
var _open: Dictionary = {}           ## figure -> [0 closed .. 1 open, chest, names of all that hides it]
var _hold: Dictionary = {}           ## figure -> seconds it still stays open, so that nothing flickers
var covered: Dictionary = {}         ## figure -> true while a building hides it, cut or not
var _shown: Dictionary = {}          ## name -> what its materials show now
var _skins: Array = []               ## [mesh, name, material with windows, plain material, box in the world]
var close: float = 0.0               ## metres: what comes so near to the camera wears the material that can fade


## One more thing that can hide somebody: its plain triangles, three corners each.
func admit(id: String, corners: PackedVector3Array, at: Transform3D = Transform3D.IDENTITY) -> void:
	if not _mats.has(id):
		names.append(id)
		_mats[id] = []
	if corners.is_empty():
		return
	var body: TriangleMesh = TriangleMesh.new()
	body.create_from_faces(corners)
	var box: AABB = AABB(corners[0], Vector3.ZERO)
	for p: Vector3 in corners:
		box = box.expand(p)
	_bodies.append([id, at * box, body, at.affine_inverse()])


func add(id: String, m: ShaderMaterial) -> void:
	(_mats[id] as Array).append(m)
	m.set_shader_parameter("window", _four([]))


## A mesh that wears `plain` as long as it is whole, and `cut` only while a window is open in it. A material that can throw pixels away keeps the
## graphics chip from sorting out hidden ones early, so nothing wears it without need.
func skin(mi: MeshInstance3D, id: String, cut: Material, plain: Material, box: AABB) -> void:
	mi.material_override = plain
	_skins.append([mi, id, cut, plain, box])


func _wear(eye: Vector3) -> void:
	var need: Dictionary = {"": false}
	for id: String in names:
		need[id] = opened(id) > 0.0
	for s: Array in _skins:
		var want: Material = s[2] if need[s[1]] or (close > 0.0 and (s[4] as AABB).grow(close).has_point(eye)) else s[3]
		if (s[0] as MeshInstance3D).material_override != want:
			(s[0] as MeshInstance3D).material_override = want


static func _four(list: Array) -> PackedVector4Array:
	var out: PackedVector4Array = PackedVector4Array()
	for w: Array in list.slice(0, MOST):
		out.append(Vector4(w[1].x, w[1].y, w[1].z, smoothstep(0.0, 1.0, float(w[0]))))
	out.resize(MOST)
	return out


## Name of the first body between a point and the eye, "" when the view is free. only: ask about one name.
func hides(p: Vector3, eye: Vector3, only: String = "") -> String:
	for b: Array in _bodies:
		if (only == "" or b[0] == only) and (b[1] as AABB).intersects_segment(p, eye) != null:
			var back: Transform3D = b[3]
			if not (b[2] as TriangleMesh).intersect_segment(back * p, back * eye).is_empty():
				return b[0]
	return ""


## What hides a figure whose feet stand at this place: a name when at least two of its three points are covered, else "".
func behind(feet: Vector3, eye: Vector3) -> String:
	var count: int = 0
	var last: String = ""
	for h: float in POINTS:
		var id: String = hides(feet + Vector3(0.0, h, 0.0), eye)
		if id != "":
			count += 1
			last = id
	return last if count >= ENOUGH else ""


## Everything that stands between such a figure and the eye: two buildings in a row must both open.
func blockers(feet: Vector3, eye: Vector3) -> Array[String]:
	var out: Array[String] = []
	for id: String in names:
		if (_mats[id] as Array).is_empty():                             # a ship: it covers, its crew shows as a silhouette, but nobody cuts it
			continue
		if POINTS.any(func(h: float) -> bool: return hides(feet + Vector3(0.0, h, 0.0), eye, id) != ""):
			out.append(id)
	return out


## True while anything is open or about to be.
func any() -> bool:
	return _open.values().any(func(v: Array) -> bool: return float(v[0]) > 0.01)


## How far the windows of one building are open: 0 when it is whole.
func opened(id: String) -> float:
	var out: float = 0.0
	for v: Array in _open.values():
		if id in v[2]:
			out = maxf(out, float(v[0]))
	return out


## figures: anything -> place of its feet. look: false = nothing opens now (the low view, or nobody asked).
func run(figures: Dictionary, eye: Vector3, delta: float, look: bool = true) -> void:
	for who: Variant in figures:
		var feet: Vector3 = figures[who]
		var real: String = behind(feet, eye)
		covered[who] = real != ""
		var id: String = real if auto and look and real != "" and not blockers(feet, eye).is_empty() else ""
		_hold[who] = 0.25 if id != "" else maxf(0.0, float(_hold.get(who, 0.0)) - delta) * (1.0 if auto and look else 0.0)
		var now: Array = _open.get(who, [0.0, feet, []])
		now[1] = feet + Vector3(0.0, 0.52, 0.0)
		if id != "":
			now[2] = blockers(feet, eye)
		now[0] = move_toward(float(now[0]), 1.0 if float(_hold[who]) > 0.0 else 0.0, delta / SECONDS)
		_open[who] = now
	for who: Variant in _open.keys():
		if not figures.has(who) or float(_open[who][0]) <= 0.0 and float(_hold.get(who, 0.0)) <= 0.0:
			_open.erase(who)
			_hold.erase(who)
	var mine: Dictionary = {}
	for v: Array in _open.values():
		for id: String in v[2]:
			mine.get_or_add(id, []).append(v)
	for id: String in names:
		var list: Array = mine.get(id, [])
		list.sort_custom(func(a: Array, b: Array) -> bool: return a[1].distance_squared_to(eye) < b[1].distance_squared_to(eye))
		var want: PackedVector4Array = _four(list)
		if want != _shown.get(id):
			_shown[id] = want
			for m: ShaderMaterial in _mats[id]:
				m.set_shader_parameter("window", want)
	_wear(eye)
