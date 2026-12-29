extends RefCounted
## Where plates may stand: clear of the rounded corners and the camera hole of a phone, a tidy margin on a monitor.

const GEAR: float = 112.0                    ## the settings key owns the upper right corner of every screen

static var trial: Vector4 = Vector4.ZERO      ## extra left, top, right, bottom, for trying out a cut-out on a PC


static func rect(c: Control) -> Rect2:
	var s: Vector2 = c.size
	var side: float = 64.0 if s.x / maxf(1.0, s.y) > 1.95 else 36.0
	var r: Rect2 = Rect2(side, 24.0, s.x - side * 2.0, s.y - 48.0)
	if OS.has_feature("android") and c.is_inside_tree():
		var area: Rect2 = Rect2(DisplayServer.get_display_safe_area())
		var win: Vector2 = Vector2(c.get_window().size)
		if area.has_area() and win.x > 0.0 and win.y > 0.0:
			r = r.intersection(Rect2(area.position * s / win, area.size * s / win).grow_individual(-12.0, 0.0, -12.0, 0.0))
	return r.grow_individual(-trial.x, -trial.y, -trial.z, -trial.w)
