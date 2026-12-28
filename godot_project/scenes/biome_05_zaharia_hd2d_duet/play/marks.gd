extends Node3D
## Marks on the board: blue = can walk there, red with hatching = can be struck. Both have a white rim.

const Look := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/look.gd")
const Board := preload("res://scenes/biome_05_zaharia_hd2d_duet/play/board.gd")
const Stage := preload("res://scenes/biome_05_zaharia_hd2d_duet/stage/stage.gd")
const MOVE: int = 1
const STRIKE: int = 2

var board: Board
var stage: Stage
var _cells: Array[Vector2i] = []
var _kind: PackedInt32Array = PackedInt32Array()
var _born: PackedFloat32Array = PackedFloat32Array()
var _mm: MultiMesh = MultiMesh.new()
var _clock: float = 0.0
var _busy: float = 0.0


func setup(b: Board, st: Stage) -> void:
	board = b
	stage = st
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
	_sheet("Panes", "pane", 4)
	_sheet("HiddenPanes", "pane_hidden", 3)          # the same marks, faint, behind walls and awnings
	visible = false


func _sheet(id: String, shader: String, priority: int) -> void:
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = id
	mi.multimesh = _mm
	var m: ShaderMaterial = Look.make(shader)
	m.render_priority = priority
	mi.material_override = m
	mi.layers = 2
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## A pane as large as the tile: flat, or leaning with stairs, ramps and sand.
func seat(t: Vector2i) -> Transform3D:
	var p: Vector3 = stage.seat(t)
	return Transform3D(Basis(Vector3(1.0, p.y, 0.0), Vector3.UP, Vector3(0.0, p.z, 1.0)), Vector3(float(t.x) + 0.5, p.x + 0.035, float(t.y) + 0.5))


## kinds: tile -> one of the constants above; steps let the panes spread outwards.
func paint(kinds: Dictionary, steps: Dictionary) -> void:
	for i: int in range(_cells.size()):
		var k: int = int(kinds.get(_cells[i], 0))
		if k != _kind[i]:
			_born[i] = _clock + float(steps.get(_cells[i], 0)) * 0.03
			_kind[i] = k
	visible = not kinds.is_empty()
	_busy = 1.2
	_write()


func kind_of(t: Vector2i) -> int:
	var i: int = _cells.find(t)
	return _kind[i] if i >= 0 else 0


func _process(delta: float) -> void:
	_clock += delta
	_busy -= delta
	if _busy > 0.0:
		_write()


func _write() -> void:
	for i: int in range(_cells.size()):
		var s: String = board.symbol(_cells[i])
		_mm.set_instance_custom_data(i, Color(float(_kind[i]), clampf(_clock - _born[i], 0.0, 9.0), 0.32 if s in "sSr" else (0.20 if s in ".,:;gPpw" else 0.05), 0.0))
