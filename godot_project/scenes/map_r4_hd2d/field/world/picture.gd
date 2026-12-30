extends HD2DPostProcessor
## The shared HD-2D compositor at native resolution: only the 3D world is capped to 1080, 900 or 720 lines. The canvas,
## its lettering and portraits always stay at the resolution of the screen.

const Options := preload("res://scenes/map_r4_hd2d/kit/options.gd")


func _init() -> void:
	grain_mode = GrainMode.HD_NATIVE


func set_lines(_n: int) -> void:
	_sync_viewport_scale()
	quality_changed.emit()


func world_size() -> Vector2i:
	var win: Vector2 = Vector2(_window_px())
	var k: float = minf(1.0, float(Options.drawn_lines()) / win.y)
	return Vector2i((win * k).round()).max(Vector2i(2, 2))


func _sync_viewport_scale() -> void:
	super()
	if _source_viewport == null or _mat == null or not is_inside_tree():
		return
	var px: Vector2i = world_size()
	if _source_viewport.size != px:
		_source_viewport.size = px
	_mat.set_shader_parameter("u_source_size", Vector2(px))
