extends RefCounted
## Houses that stand in front of somebody open: roof and upper walls give way softly, the foot of the walls stays, and a faint film keeps the
## outline of the house. Whoever stands behind it, friend, enemy or wagon, chosen or not, is then seen as they are. Key H shuts all of them;
## the figures behind show as coloured shapes instead.
##
## admit(rect, bodies) one house after another, add(material) for every material with roof.gdshaderinc, run(figures, camera, delta).

const MOST: int = 8
const CUT: float = 0.55                          ## what stays of the walls, metres
const SECONDS: float = 0.35
const LINGER: float = 0.60                       ## a house stays open so long after the last one has left, so nothing flickers
const PAUSE: float = 0.10                        ## seconds between two looks round
const EDGE: float = 0.40                         ## awnings and lanterns belong to their house
const POINTS: Array[Vector2] = [Vector2(0.0, 0.15), Vector2(0.0, 0.50), Vector2(0.0, 0.85), Vector2(-1.0, 0.50), Vector2(1.0, 0.50), Vector2(-1.0, 0.12), Vector2(1.0, 0.12)]   ## aside in half widths, up in metres
const ENOUGH: int = 2                            ## so many of the seven must be hidden

var masked: Dictionary = {}                      ## figure -> how many of its points a house stands in front of
var behind: Dictionary = {}                      ## figure -> the houses in front of it
var grazed: Dictionary = {}                      ## figure -> houses that hide too little of it to open, a wheel or a sword at most
var turned: int = 0                              ## counts every house that has opened or shut: contours of tiles are looked at again
var share: PackedFloat32Array = PackedFloat32Array()   ## per house: 0 whole .. 1 open
var films: Array = []                            ## [mesh instance, its box]: the faint film, drawn only while a house under it is open
var _areas: PackedVector4Array = PackedVector4Array()  ## x0, x1, z0, z1
var _boxes: Array[AABB] = []
var _bodies: Array = []                          ## per house: its plain triangles
var _hold: PackedFloat32Array = PackedFloat32Array()
var _mats: Array[ShaderMaterial] = []
var _wait: float = 0.0
var _unrest: float = 0.0                        ## seconds for which figures still have to be told
var _last: Array = []                            ## figures and eye of the last look round
var _open_now: bool = false


func admit(area: Rect2, corners: PackedVector3Array) -> void:
	assert(share.size() < MOST)
	var body: TriangleMesh = TriangleMesh.new()
	body.create_from_faces(corners)
	var box: AABB = AABB(corners[0], Vector3.ZERO)
	for p: Vector3 in corners:
		box = box.expand(p)
	var a: Rect2 = area.grow(EDGE)
	_areas.append(Vector4(a.position.x, a.end.x, a.position.y, a.end.y))
	_boxes.append(box)
	_bodies.append(body)
	share.append(0.0)
	_hold.append(0.0)


func add(m: ShaderMaterial) -> void:
	_mats.append(m)


## Every house is known: tell the materials where they stand.
func ready() -> void:
	var at: PackedVector4Array = _areas.duplicate()
	at.resize(MOST)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("roof_at", at)
		m.set_shader_parameter("roof_cut", CUT)
	_show()


## The houses between a point and the eye.
func between(p: Vector3, eye: Vector3) -> Array[int]:
	var out: Array[int] = []
	for i: int in range(_boxes.size()):
		if _boxes[i].intersects_segment(p, eye) != null and not (_bodies[i] as TriangleMesh).intersect_segment(p, eye).is_empty():
			out.append(i)
	return out


## True when a point is still hidden now: by a whole house, or by the foot of the walls of an open one.
func hides(p: Vector3, eye: Vector3) -> bool:
	for i: int in between(p, eye):
		if share[i] < 0.5 or _leaves(i, p, eye) < CUT:
			return true
	return false


## How high the line of sight is where it comes out of the walls of a house.
func _leaves(i: int, p: Vector3, eye: Vector3) -> float:
	var b: AABB = _boxes[i]
	var t: float = 1.0
	for k: int in [0, 2]:
		var d: float = eye[k] - p[k]
		if absf(d) > 0.0001:
			t = minf(t, ((b.end[k] if d > 0.0 else b.position[k]) - p[k]) / d)
	return lerpf(p.y, eye.y, clampf(t, 0.0, 1.0))


## How far a figure is still behind something whole: 0 = every house before it is open.
func shut(who: Variant) -> float:
	var out: float = 0.0
	for i: int in behind.get(who, []) + grazed.get(who, []):
		out = maxf(out, 1.0 - share[i])
	return smoothstep(0.0, 1.0, out)


func any() -> bool:
	for s: float in share:
		if s > 0.01:
			return true
	return false


## Somebody has just been put somewhere else: look round with the next picture instead of at the next beat.
func hurry() -> void:
	_wait = 0.0


## who: gives id -> place of the feet, w = half its width; asked ten times a second, and nothing is done while nobody moves. on: houses may
## open. True while anything about the figures may have changed.
func run(who_: Callable, eye: Vector3, delta: float, on: bool) -> bool:
	_wait -= delta
	_unrest -= delta
	if on != _open_now:
		_open_now = on
		_unrest = SECONDS + 0.3
	if _wait <= 0.0:
		_wait = PAUSE
		var now: Array = [who_.call(), eye]
		if now != _last:
			_last = now
			_unrest = SECONDS + 0.3
			_look(now[0], eye)
	var moved: bool = false
	for i: int in range(share.size()):
		_hold[i] = maxf(0.0, _hold[i] - delta) if on else 0.0
	if on:
		for who: Variant in behind:
			if int(masked[who]) >= ENOUGH:
				for i: int in behind[who]:
					_hold[i] = LINGER
	for i: int in range(share.size()):
		var next: float = move_toward(share[i], 1.0 if _hold[i] > 0.0 else 0.0, delta / SECONDS)
		moved = moved or next != share[i]
		turned += int((next < 0.5) != (share[i] < 0.5))
		share[i] = next
	if moved:
		_unrest = 0.3
		_show()
	return _unrest > 0.0


func _look(figures: Dictionary, eye: Vector3) -> void:
	masked.clear()
	behind.clear()
	grazed.clear()
	for who: Variant in figures:
		var f: Vector4 = figures[who]
		var feet: Vector3 = Vector3(f.x, f.y, f.z)
		var aside: Vector3 = Vector3(eye.z - feet.z, 0.0, feet.x - eye.x).normalized()
		var count: int = 0
		var mine: Array[int] = []
		var near: Array[int] = []
		for i: int in range(_boxes.size()):                       # most stand free: one cheap question for each house
			if _boxes[i].grow(0.45).intersects_segment(feet + Vector3(0.0, 0.5, 0.0), eye) != null:
				near.append(i)
		if not near.is_empty():
			for o: Vector2 in POINTS:
				var by: Array[int] = between(feet + aside * o.x * f.w + Vector3(0.0, o.y, 0.0), eye)
				count += int(not by.is_empty())
				for i: int in by:
					if not mine.has(i):
						mine.append(i)
		masked[who] = count
		behind[who] = mine
		grazed[who] = near if count < ENOUGH else []


func _show() -> void:
	var now: PackedFloat32Array = PackedFloat32Array()
	for s: float in share:
		now.append(smoothstep(0.0, 1.0, s))
	now.resize(MOST)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("roof_gone", now)
		m.set_shader_parameter("roof_any", any())
	for f: Array in films:
		var on: bool = false
		for i: int in range(share.size()):
			on = on or share[i] > 0.0 and (f[1] as AABB).intersects(_boxes[i])
		(f[0] as MeshInstance3D).visible = on
