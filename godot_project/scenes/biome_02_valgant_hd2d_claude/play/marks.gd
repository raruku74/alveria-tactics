extends Node3D
## Glass panes on the board: blue = can walk there, red with hatching = can be struck, burning red = the pour is announced.
## Every pane has a white rim three centimetres wide.

const Look := preload("res://scenes/biome_02_valgant_hd2d_claude/stage/look.gd")
const Board := preload("res://scenes/biome_02_valgant_hd2d_claude/play/board.gd")
const MOVE: int = 1
const STRIKE: int = 2
const DOOM: int = 3

var board: Board
var _cells: Array[Vector2i] = []
var _kind: PackedInt32Array = PackedInt32Array()
var _born: PackedFloat32Array = PackedFloat32Array()
var _mm: MultiMesh = MultiMesh.new()
var _clock: float = 0.0
var _busy: float = 0.0


func setup(b: Board) -> void:
	board = b
	for y: int in range(b.size.y):
		for x: int in range(b.size.x):
			if b.passable(Vector2i(x, y)):
				_cells.append(Vector2i(x, y))
	var pane: PlaneMesh = PlaneMesh.new()
	pane.size = Vector2.ONE
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = pane
	_mm.instance_count = _cells.size()
	_kind.resize(_cells.size())
	_born.resize(_cells.size())
	for i: int in range(_cells.size()):
		_mm.set_instance_transform(i, seat(_cells[i]))
		_mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = "Panes"
	mi.multimesh = _mm
	var m: ShaderMaterial = Look.make("pane")
	m.render_priority = 4
	mi.material_override = m
	mi.layers = 2
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## A pane as large as the tile: flat, or leaning with stairs, ramps and ladders.
func seat(t: Vector2i) -> Transform3D:
	var e: Vector2 = board.edges(t)
	var lift: float = 0.05 if board.plain(t) in ".fo" else 0.03
	return Transform3D(Basis(Vector3.RIGHT, Vector3.UP, Vector3(0.0, e.y - e.x, 1.0)), Vector3(float(t.x) + 0.5, (e.x + e.y) * 0.5 + lift, float(t.y) + 0.5))


## kinds: tile -> MOVE / STRIKE / DOOM; origin tiles let the panes spread outwards.
func paint(kinds: Dictionary, steps: Dictionary) -> void:
	for i: int in range(_cells.size()):
		var k: int = int(kinds.get(_cells[i], 0))
		if k != _kind[i]:
			_born[i] = _clock + float(steps.get(_cells[i], 0)) * 0.03
			_kind[i] = k
	_busy = 1.2
	_write()


func kind_of(t: Vector2i) -> int:
	var i: int = _cells.find(t)
	return _kind[i] if i >= 0 else 0


func _process(delta: float) -> void:
	_clock += delta
	if _busy > 0.0:
		_busy -= delta
		_write()


func _write() -> void:
	for i: int in range(_cells.size()):
		var s: String = board.plain(_cells[i])
		_mm.set_instance_custom_data(i, Color(float(_kind[i]), clampf(_clock - _born[i], 0.0, 9.0), 0.30 if s in "usvrLl" else (0.05 if s in ".foOPcknwaQF" else 0.0), 0.0))
