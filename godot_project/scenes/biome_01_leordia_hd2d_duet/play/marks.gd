extends Node3D
## Marks on the board: blue = can walk there, red with hatching = can be struck, both with a white rim; amber corners = the chosen tile.

const Look := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/look.gd")
const Board := preload("res://scenes/biome_01_leordia_hd2d_duet/play/board.gd")
const Stage := preload("res://scenes/biome_01_leordia_hd2d_duet/stage/stage.gd")
const MOVE: int = 1
const STRIKE: int = 2
const CURSOR: int = 3
const EVENT: int = 4                 ## green corners: a chest, a door or a house that can still be used

var board: Board
var stage: Stage
var _cells: Array[Vector2i] = []
var _kind: PackedInt32Array = PackedInt32Array()
var _born: PackedFloat32Array = PackedFloat32Array()
var _mm: MultiMesh = MultiMesh.new()
var _clock: float = 0.0
var _busy: float = 0.0
var _cursor: MultiMesh = MultiMesh.new()       ## one pane of its own, so that it can lie on a marked tile


func setup(b: Board, st: Stage) -> void:
	board = b
	stage = st
	for y: int in range(b.size.y):
		for x: int in range(b.size.x):
			if b.symbol(Vector2i(x, y)) not in "#TML~no":            # tiles that can ever be walked on, whatever river and doors do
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
	_sheet("HiddenPanes", "pane_hidden", 3)          # the same marks, faint, behind walls and buildings
	_cursor.transform_format = MultiMesh.TRANSFORM_3D
	_cursor.use_custom_data = true
	_cursor.mesh = pane
	_cursor.instance_count = 1
	_cursor.set_instance_transform(0, Transform3D.IDENTITY)
	_cursor.visible_instance_count = 0
	_sheet("Cursor", "pane", 5, _cursor)
	_sheet("HiddenCursor", "pane_hidden", 5, _cursor)


func _sheet(id: String, shader: String, priority: int, what: MultiMesh = _mm) -> void:
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = id
	mi.multimesh = what
	var m: ShaderMaterial = Look.make(shader)
	m.render_priority = priority
	mi.material_override = m
	mi.layers = 2
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## A pane as large as the tile: flat, or leaning with stairs and the back of the bridge.
func seat(t: Vector2i) -> Transform3D:
	var p: Vector3 = stage.seat(t)
	return Transform3D(Basis(Vector3(1.0, p.y, 0.0), Vector3.UP, Vector3(0.0, p.z, 1.0)), Vector3(float(t.x) + 0.5, p.x + 0.035, float(t.y) + 0.5))


## The amber corners round the chosen tile; Board.NONE takes them away.
func point(t: Vector2i) -> void:
	_cursor.visible_instance_count = 0 if t == Board.NONE else 1
	if t != Board.NONE:
		_cursor.set_instance_transform(0, seat(t))
		_cursor.set_instance_custom_data(0, Color(CURSOR, 9.0, 0.34 if _rough(t) else 0.06, 0.0))


func pointed() -> bool:
	return _cursor.visible_instance_count == 1


## kinds: tile -> one of the constants above; steps let the panes spread outwards.
func paint(kinds: Dictionary, steps: Dictionary) -> void:
	for i: int in range(_cells.size()):
		var k: int = int(kinds.get(_cells[i], 0))
		if k != _kind[i]:
			_born[i] = _clock + float(steps.get(_cells[i], 0)) * 0.03
			_kind[i] = k
	(get_node("Panes") as Node3D).visible = not kinds.is_empty()
	(get_node("HiddenPanes") as Node3D).visible = not kinds.is_empty()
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
		_mm.set_instance_custom_data(i, Color(float(_kind[i]), clampf(_clock - _born[i], 0.0, 9.0), 0.34 if _rough(_cells[i]) else 0.10, 0.0))


## Stairs, slopes, stubble and pebbles are uneven: marks there float a little higher.
func _rough(t: Vector2i) -> bool:
	return board.symbol(t) in "sSabcdwW,g-v02"
