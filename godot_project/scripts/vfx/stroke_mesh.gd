extends MeshInstance3D
## One surface for the moving weapon, cut-paper facets, wakes and mount accents.
## All positions are in metres relative to the target. The scene still occludes the marks.
const Fx := preload("res://scripts/vfx/geometry.gd")
const PAPER: Color = Color("fff9df")
const INK: Color = Color("19152e")
const GOLD: Color = Color("ffc454")

var _surface: ImmediateMesh = ImmediateMesh.new()
var _drawing: bool
var view: Basis


func _init(parent: Node3D, camera: Basis) -> void:
	view = camera
	mesh = _surface
	material_override = Fx.material(preload("res://scripts/vfx/stroke.gdshader"), 13)
	layers = 2
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(self)


func begin() -> void:
	_surface.clear_surfaces()
	_drawing = false


func end() -> void:
	if _drawing:
		_surface.surface_end()
	visible = _drawing


func _paint(color: Color) -> void:
	if not _drawing:
		_surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_drawing = true
	_surface.surface_set_color(color)


func tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	_paint(color)
	_surface.surface_add_vertex(a)
	_surface.surface_add_vertex(b)
	_surface.surface_add_vertex(c)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	tri(a, b, c, color)
	_surface.surface_add_vertex(a)
	_surface.surface_add_vertex(c)
	_surface.surface_add_vertex(d)


func line(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var n: Vector3 = view.z.cross(b - a).normalized() * width * 0.5
	quad(a + n, b + n, b - n, a - n, color)


func kite(p: Vector3, x: Vector3, y: Vector3, color: Color) -> void:
	quad(p + x, p + y, p - x, p - y, color)


func star(p: Vector3, x: Vector3, y: Vector3, color: Color) -> void:
	kite(p, x, y * 0.15, color)
	kite(p, x * 0.10, y, color)


## Use two independent radii so a ring can lie flat on the ground, or curl around a lance.
func arc(center: Vector3, x: Vector3, y: Vector3, start: float, sweep: float,
		width: float, color: Color, steps: int = 18) -> void:
	var prev: Vector3 = center + x * cos(start) + y * sin(start)
	var edge: Vector3 = Vector3.ZERO
	for i: int in range(1, steps + 1):
		var t: float = float(i) / steps
		var a: float = start + sweep * t
		var pt: Vector3 = center + x * cos(a) + y * sin(a)
		var side: Vector3 = view.z.cross(y * cos(a) - x * sin(a)).normalized()
		side *= width * (0.05 + 0.95 * sin(PI * t)) * 0.5
		quad(prev - edge, prev + edge, pt + side, pt - side, color)
		prev = pt
		edge = side


## A tapered, slightly curved speed line with a bright edge.
func flick(a: Vector3, b: Vector3, bend: Vector3, width: float, color: Color) -> void:
	var mid: Vector3 = a.lerp(b, 0.54) + bend
	var n: Vector3 = view.z.cross(b - a).normalized() * width * 0.5
	tri(a, mid - n, mid + n, color)
	tri(mid - n, b, mid + n, color)
