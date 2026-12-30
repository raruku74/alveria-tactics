extends Node3D
## What is announced and what has to be held, laid on the board for as long as it is true: the two places of the defence, the four tiles whose
## water is about to change, the tiles where a wave will step in. It shows a battle state (read), or what an event says before the state arrives.

const Ground := preload("res://scenes/map_r4_hd2d/field/play/ground.gd")
const PANE: Shader = preload("res://scenes/map_r4_hd2d/field/shaders/omen.gdshader")
const L_OVERLAY: int = 2
const BASE: int = 1
const FLOOD: int = 2                 ## the water comes
const DRAIN: int = 3                 ## the water goes
const WAVE: int = 4                  ## enemies come
const LEVER: int = 5

var ground: Ground
var bases: Dictionary = {}           ## id -> tile
var captured: String = ""
var warnings: Array = []             ## as the rules write them
var turn: int = 1                    ## the turn that is shown
var preview: bool = false:           ## the chosen one could turn the water now
	set(v):
		if v != preview:
			preview = v
			_lay()
var threatened: Dictionary = {}:     ## id of a place -> true while enemies are close
	set(v):
		if v != threatened:
			threatened = v
			_lay()
var _panes: Array[MeshInstance3D] = []
var _changes: Array = []


func setup(g: Ground, places: Dictionary) -> void:
	ground = g
	bases = places


func read(field: Dictionary, now: int) -> void:
	captured = str(field["captured"])
	warnings = (field["warnings"] as Array).duplicate(true)
	turn = now
	_lay()


func warn(e: Dictionary) -> void:
	warnings.append(e.duplicate(true))
	_lay()


func forget(type: String) -> void:
	warnings = warnings.filter(func(w: Dictionary) -> bool: return w["type"] != type)
	_lay()


## This one has arrived.
func come(unit: String) -> void:
	warnings = warnings.filter(func(w: Dictionary) -> bool: return str(w.get("unit", "")) != unit)
	_lay()


## Everything that is marked now: {tile, kind, due, unit, faint}. The words on the screen are written from the same list.
func marks() -> Array:
	var out: Array = []
	var flow: Dictionary = {}
	for w: Dictionary in warnings:
		if w["type"] == "water":
			for c: Dictionary in w["changes"]:
				flow[Vector2i(int(c["x"]), int(c["y"]))] = true
				out.append({"tile": Vector2i(int(c["x"]), int(c["y"])), "kind": _kind(str(c["tile"])), "due": int(w["due"]), "unit": "", "faint": false})
		else:
			for t: Vector2i in w["area"]:
				out.append({"tile": t, "kind": WAVE, "due": int(w["due"]), "unit": str(w["unit"]), "faint": false})
	if preview and flow.is_empty():
		for c: Dictionary in _changes:
			out.append({"tile": Vector2i(int(c["x"]), int(c["y"])), "kind": _kind(str(c["tile"])), "due": turn + 1, "unit": "", "faint": true})
	return out


func know(changes: Array) -> void:
	_changes = changes


static func _kind(symbol: String) -> int:
	return DRAIN if symbol == "d" else FLOOD


func _lay() -> void:
	if ground == null:
		return
	var list: Array = []
	for id: String in bases:
		list.append([bases[id], BASE, false, 1.0 if threatened.has(id) or captured == id else 0.0])
	for m: Dictionary in marks():
		list.append([m["tile"], m["kind"], m["faint"], 0.0])
	while _panes.size() < list.size():
		var p: MeshInstance3D = MeshInstance3D.new()
		var quad: PlaneMesh = PlaneMesh.new()
		quad.size = Vector2.ONE
		p.mesh = quad
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = PANE
		mat.render_priority = 2
		p.material_override = mat
		p.layers = L_OVERLAY
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_panes.append(p)
	for i: int in range(_panes.size()):
		var p: MeshInstance3D = _panes[i]
		p.visible = i < list.size()
		if not p.visible:
			continue
		var t: Vector2i = list[i][0]
		var wide: float = 1.30 if list[i][1] == BASE else 1.0
		p.transform = Transform3D(Basis.from_scale(Vector3(wide, 1.0, wide)), Vector3(float(t.x) + 0.5, ground.pane(t) + 0.045, float(t.y) + 0.5))
		var mat: ShaderMaterial = p.material_override
		mat.set_shader_parameter("kind", list[i][1])
		mat.set_shader_parameter("faint", 0.62 if list[i][2] else 1.0)
		mat.set_shader_parameter("alarm", list[i][3])
