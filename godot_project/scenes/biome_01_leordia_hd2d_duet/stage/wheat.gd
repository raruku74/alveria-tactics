extends Node3D
## 麦畑: every stalk card near the board in one MultiMesh, and the fire that runs through it. The fire lives on a grid of tiles that reaches a
## little beyond the board; its state goes to all shaders as a small picture (burn_tex: r how far a spot is burnt, g light of the flames).
## The rule (how long a tile burns, how far it spreads) comes from the map JSON and is a proposal.

signal turned                       ## a turn of the fire is over: tiles changed

const Look := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/look.gd")
const RECT: Rect2i = Rect2i(-6, -3, 34, 28)       ## tiles the fire knows
const FINE: int = 3                                ## texels for each tile
const FLAMES_PER_TILE: int = 3

var burning: Dictionary = {}         ## tile -> turns it still burns
var burnt: Dictionary = {}           ## tile -> true
var fields: Dictionary = {}          ## tile -> true: wheat stands (or stood) there
var turn_seconds: float = 0.8
var burn_turns: int = 2
var alight: bool = false             ## the show runs or has run
var stalks: MultiMeshInstance3D = MultiMeshInstance3D.new()
var _flames: MultiMeshInstance3D
var _smoke: MultiMeshInstance3D
var _heat: PackedFloat32Array = PackedFloat32Array()      ## what the picture shows now, follows the state softly
var _glow: PackedFloat32Array = PackedFloat32Array()
var _img: Image
var _tex: ImageTexture
var _clock: float = 0.0
var _seats: Dictionary = {}          ## tile -> height of its ground
var _restless: float = 0.0


func setup(spots: PackedFloat32Array, rule: Dictionary, share: float = 1.0) -> void:
	name = "Wheat"
	turn_seconds = float(rule.get("seconds_per_turn_in_sample", 0.8))
	burn_turns = int(rule.get("burn_turns", 2))
	var n: int = spots.size() / 7
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _card()
	mm.instance_count = n
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in range(n):
		var p: Vector3 = Vector3(spots[i * 7], spots[i * 7 + 1], spots[i * 7 + 2])
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, deg_to_rad(-30.0) + spots[i * 7 + 6]), p))
		mm.set_instance_custom_data(i, Color(spots[i * 7 + 5], spots[i * 7 + 3], rng.randf(), 0.0))
		if spots[i * 7 + 4] < 1.5:
			var t: Vector2i = Vector2i(floori(p.x), floori(p.z))
			fields[t] = true
			_seats[t] = p.y
	stalks.name = "Stalks"
	stalks.multimesh = mm
	stalks.material_override = Look.make("wheat")
	stalks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stalks.custom_aabb = AABB(Vector3(-20, -2, -5), Vector3(60, 6, 40))
	add_child(stalks)
	_heat.resize(RECT.size.x * RECT.size.y)
	_glow.resize(_heat.size())
	_img = Image.create(RECT.size.x * FINE, RECT.size.y * FINE, false, Image.FORMAT_RGBA8)
	_tex = ImageTexture.create_from_image(_img)
	Look.set_all("burn_tex", _tex)
	Look.set_all("burn_rect", Vector4(RECT.position.x, RECT.position.y, RECT.size.x, RECT.size.y))
	Look.set_all("burn_on", 0.0)
	_flames = _cards("Flames", "blaze", 9, fields.size() * FLAMES_PER_TILE)
	_smoke = _cards("Fumes", "fumes", 21, fields.size())


func _cards(id: String, shader: String, priority: int, count: int) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _card()
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = id
	mi.multimesh = mm
	var m: ShaderMaterial = Look.make(shader)
	m.render_priority = priority
	mi.material_override = m
	mi.layers = 2
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-20, -2, -5), Vector3(60, 10, 40))
	add_child(mi)
	return mi


## A card of one metre whose foot is its origin.
static func _card() -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 1, 0), Vector3(0.5, 1, 0), Vector3(0.5, 0, 0), Vector3(-0.5, 0, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


# --- the fire ---------------------------------------------------------------------------------------------------------------------

func ignite(tiles: Array[Vector2i]) -> void:
	for t: Vector2i in tiles:
		if fields.has(t) and not burnt.has(t):
			burning[t] = burn_turns
	alight = true
	_clock = 0.0
	_restless = 3.0
	Look.set_all("burn_on", 1.0)


## One turn: what burnt long enough lies in ashes, its neighbours catch fire.
func step() -> void:
	var next: Dictionary = {}
	for t: Vector2i in burning:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = t + d
			if fields.has(n) and not burning.has(n) and not burnt.has(n):
				next[n] = burn_turns
		burning[t] = int(burning[t]) - 1
	for t: Vector2i in burning.keys():
		if int(burning[t]) <= 0:
			burning.erase(t)
			burnt[t] = true
	burning.merge(next)
	_restless = 3.0
	turned.emit()


func heal() -> void:
	burning.clear()
	burnt.clear()
	alight = false
	_restless = 3.0


## Straight to the end of a state, for pictures and tests: 0 whole, 1 in full blaze after `turns` turns, 2 burnt down.
func jump(turns: int) -> void:
	for i: int in range(turns):
		step()
	for i: int in range(_heat.size()):
		var t: Vector2i = RECT.position + Vector2i(i % RECT.size.x, i / RECT.size.x)
		_heat[i] = _want(t)
		_glow[i] = 1.0 if burning.has(t) else 0.0
	_clock = 0.0
	_paint()


func state_of(t: Vector2i) -> String:
	return "burning" if burning.has(t) else ("burnt" if burnt.has(t) else ("standing" if fields.has(t) else ""))


func _want(t: Vector2i) -> float:
	if burnt.has(t):
		return 1.0
	return 0.22 + 0.62 * (1.0 - float(burning[t]) / float(burn_turns)) if burning.has(t) else 0.0


## People who stand in a field: the stalks round their feet give way.
func part(feet: Array[Vector3]) -> void:
	var list: PackedVector4Array = PackedVector4Array()
	for p: Vector3 in feet.slice(0, 8):
		list.append(Vector4(p.x, p.y, p.z, 1.0))
	list.resize(8)
	(stalks.material_override as ShaderMaterial).set_shader_parameter("stood", list)


func _process(delta: float) -> void:
	if not burning.is_empty():
		_clock += delta
		if _clock >= turn_seconds:
			_clock -= turn_seconds
			step()
	if _restless <= 0.0:
		return
	_restless -= delta
	for i: int in range(_heat.size()):
		var t: Vector2i = RECT.position + Vector2i(i % RECT.size.x, i / RECT.size.x)
		var w: float = _want(t)
		_heat[i] = move_toward(_heat[i], w, delta * (1.1 if w > _heat[i] else 2.0))
		_glow[i] = move_toward(_glow[i], 1.0 if burning.has(t) else 0.0, delta * 1.6)
	_paint()
	if _restless <= 0.0 and not alight:
		Look.set_all("burn_on", 0.0)


func _paint() -> void:
	var w: int = RECT.size.x
	var h: int = RECT.size.y
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(w * FINE * h * FINE * 4)
	var halo: PackedFloat32Array = PackedFloat32Array()          # the light reaches two tiles
	halo.resize(w * h)
	var fires: Array[Vector2i] = []
	for i: int in range(w * h):
		if _glow[i] > 0.01:
			fires.append(Vector2i(i % w, i / w))
	for f: Vector2i in fires:
		for dy: int in range(-3, 4):
			for dx: int in range(-3, 4):
				var x: int = f.x + dx
				var y: int = f.y + dy
				if x >= 0 and y >= 0 and x < w and y < h:
					halo[y * w + x] += _glow[f.y * w + f.x] * maxf(0.0, 1.0 - sqrt(float(dx * dx + dy * dy)) / 3.4) * 0.16
	var k: int = 0
	for y: int in range(h * FINE):
		for x: int in range(w * FINE):
			var c: int = (y / FINE) * w + x / FINE
			bytes[k] = int(clampf(_heat[c], 0.0, 1.0) * 255.0)
			bytes[k + 1] = int(clampf(halo[c], 0.0, 1.0) * 255.0)
			bytes[k + 3] = 255
			k += 4
	_img.set_data(w * FINE, h * FINE, false, Image.FORMAT_RGBA8, bytes)
	_tex.update(_img)
	var a: int = 0
	var b: int = 0
	for f: Vector2i in fires:
		var t: Vector2i = f + RECT.position
		var g: float = _glow[f.y * w + f.x]
		var y0: float = float(_seats.get(t, 0.0))
		for q: int in range(FLAMES_PER_TILE):
			var s: float = fposmod(sin(float(t.x * 37 + t.y * 91 + q * 53)) * 43758.5, 1.0)
			var u: float = fposmod(sin(float(t.x * 71 + t.y * 23 + q * 17)) * 24634.6, 1.0)
			_flames.multimesh.set_instance_transform(a, Transform3D(Basis(Vector3.UP, deg_to_rad(-30.0)), Vector3(float(t.x) + 0.15 + 0.7 * s, y0 + 0.05, float(t.y) + (float(q) + 0.2 + 0.6 * u) / FLAMES_PER_TILE)))
			_flames.multimesh.set_instance_custom_data(a, Color(s, 0.75 + 0.55 * u, g, 0.0))
			a += 1
		_smoke.multimesh.set_instance_transform(b, Transform3D(Basis(Vector3.UP, deg_to_rad(-30.0)), Vector3(float(t.x) + 0.5, y0 + 0.6, float(t.y) + 0.5)))
		_smoke.multimesh.set_instance_custom_data(b, Color(fposmod(float(t.x) * 0.37 + float(t.y) * 0.61, 1.0), 1.0, g, 0.0))
		b += 1
	_flames.multimesh.visible_instance_count = a
	_smoke.multimesh.visible_instance_count = b
