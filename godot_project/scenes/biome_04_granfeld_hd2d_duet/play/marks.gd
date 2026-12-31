extends Node3D
## Marks on the board: blue = can walk there, red with hatching = can be struck, both with a white rim; amber corners = the chosen tile;
## glowing frames = places from which something can be moved. The frames are always there, a word to them stands only in the interface.

const Look := preload("res://scenes/biome_04_granfeld_hd2d_duet/stage/look.gd")
const Board := preload("res://scenes/biome_04_granfeld_hd2d_duet/play/board.gd")
const Stage := preload("res://scenes/biome_04_granfeld_hd2d_duet/stage/stage.gd")
const MOVE: int = 1
const STRIKE: int = 2
const CURSOR: int = 3
const FRAME: int = 4                 ## a frame of light round the place of a lever; 4 amber: the rocks, 5 jade: the lift

var board: Board
var stage: Stage
var _cells: Array[Vector2i] = []
var _kind: PackedInt32Array = PackedInt32Array()
var _born: PackedFloat32Array = PackedFloat32Array()
var _mm: MultiMesh = MultiMesh.new()
var _clock: float = 0.0
var _busy: float = 0.0
var _frames: MultiMesh = MultiMesh.new()
var _cursor: MultiMesh = MultiMesh.new()       ## one pane of its own, so that it can lie on a marked tile


func setup(b: Board, st: Stage) -> void:
	board = b
	stage = st
	for y: int in range(b.size.y):
		for x: int in range(b.size.x):
			if b.ever(Vector2i(x, y)):                                      # tiles that can be walked on in one state or another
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


## Frames of light on the floor: tile -> 0 amber, 1 jade. They stay, whatever else is shown.
func frame(spots: Dictionary) -> void:
	_frames.transform_format = MultiMesh.TRANSFORM_3D
	_frames.use_custom_data = true
	_frames.mesh = _mm.mesh
	_frames.instance_count = spots.size()
	var i: int = 0
	for t: Vector2i in spots:
		_frames.set_instance_transform(i, seat(t))
		_frames.set_instance_custom_data(i, Color(float(FRAME + int(spots[t])), 9.0, 0.14, 0.0))
		i += 1
	_sheet("Frames", "pane", 2, _frames)
	_sheet("HiddenFrames", "pane_hidden", 2, _frames)


## A pane as large as the tile: flat, or leaning with stairs and slopes.
func seat(t: Vector2i) -> Transform3D:
	var p: Vector3 = stage.seat(t)
	return Transform3D(Basis(Vector3(1.0, p.y, 0.0), Vector3.UP, Vector3(0.0, p.z, 1.0)), Vector3(float(t.x) + 0.5, p.x + 0.035, float(t.y) + 0.5))


## The lift has moved: its panes lie where its floor is now.
func settle() -> void:
	for i: int in range(_cells.size()):
		if stage.rides(_cells[i]):
			_mm.set_instance_transform(i, seat(_cells[i]))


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


## Stairs, the islet and the root are uneven: marks there float a little higher.
func _rough(t: Vector2i) -> bool:
	return board.symbol(t) in "sSLgk"
