class_name BattleDirector
extends Node

## Plays the prototype's events on the 3D board, one action after another. The rules engine is already
## finished when an event arrives: this node only shows it, then settles every view on the snapshot.
## cancel() drops everything at once; a rewind uses it, so restored states never replay an attack.

signal idle
signal began

const WALK_SPEED: float = 4.4      ## tiles per second
const HIT_STOP: float = 0.05
const CRITICAL_STOP: float = 0.11
const RIGHT: Vector2 = Vector2(0.866, 0.5)

var diorama: Ch01Diorama
var views: Dictionary[String, BattleUnitView] = {}
var fx: BattleFx
var props: BattleProps
var marks: BattleMarks
var cutin: BattleCutin
var game: RefCounted
var free_center: Callable          ## -> Rect2: board area that no panel covers, in canvas units
var pace: float = 1.0:             ## a tap during an animation raises this until the queue is empty
	set(v):
		pace = v
		cutin.pace = v * base_speed
var base_speed: float = 1.0:       ## below 1 only while the cut-in preview plays slowly
	set(v):
		base_speed = v
		cutin.pace = pace * v
		Engine.time_scale = v

var _queue: Array[Dictionary] = []
var _busy: bool = false
var _generation: int = 0
var _obstacles: Dictionary = {}
var _combat_home: Array = []       ## camera [focus, ppm] to return to after a fight


func is_busy() -> bool:
	return _busy


func push(snapshot: Dictionary, events: Array) -> void:
	_queue.append({"snapshot": snapshot, "events": events})
	if not _busy:
		_run()


## Instant state change: new battle, resumed battle or turn rewind.
func cancel(snapshot: Dictionary) -> void:
	_generation += 1
	_queue.clear()
	Engine.time_scale = base_speed
	diorama.rig.shake = Vector2i.ZERO
	if not _combat_home.is_empty():
		diorama.rig.set_target(_combat_home[0], _combat_home[1])
		_combat_home = []
	diorama.rig.refresh()
	fx.clear()
	props.cancel_tweens()
	marks.clear_popups()
	cutin.stop()
	_settle(snapshot)
	pace = 1.0
	if _busy:
		_busy = false
		idle.emit()


func _settle(snapshot: Dictionary) -> void:
	for id: String in views:
		var state: Dictionary = snapshot["units"][id]
		views[id].sync(state, diorama.map, _family(state))
	props.sync(snapshot)
	_obstacles = (snapshot["obstacles"] as Dictionary).duplicate()


func _family(state: Dictionary) -> String:
	var slot: int = int(state["equipped"])
	var bag: Array = state["inventory"]
	return str(game.data.weapons.get(bag[slot]["id"], {}).get("family", "")) if slot >= 0 and slot < bag.size() else ""


func _run() -> void:
	_busy = true
	began.emit()
	var gen: int = _generation
	while not _queue.is_empty():
		var job: Dictionary = _queue.pop_front()
		await _play_all(job["events"], gen)
		if gen != _generation:
			return
		_settle(job["snapshot"])
	pace = 1.0
	_busy = false
	idle.emit()


func _play_all(events: Array, gen: int) -> void:
	for i: int in range(events.size()):
		var e: Dictionary = events[i]
		var kind: String = e["kind"]
		if not kind in ["strike", "lost", "retreat", "cancel"]:
			await _camera_home(gen)
			if gen != _generation:
				return
		match kind:
			"move", "canto":
				await _walk(views[e["unit"]], e["to"], gen)
			"strike":
				await _strike(e, gen)
			"heal":
				await _heal(e, gen)
			"regen":
				var v: BattleUnitView = views[e["unit"]]
				_heal_effect(v, int(e["amount"]))
				await _wait(0.35, gen)
			"status":
				await _status(e, gen)
			"barricade":
				await _barricade(e, gen)
			"chest":
				await _look_at(views[e["unit"]].position, gen)
				if gen != _generation:
					return
				props.open_chest(views[e["unit"]].tile)
				await _wait(0.8, gen)
			"telegraph":
				await _telegraph(e, gen)
			"ultimate":
				await _ultimate(e, gen)
			"cancel":
				fx.ring(_chest_of(views[e["unit"]]), Color(0.5, 0.8, 1.0), 1.1, 0.45)
				await _wait(0.30, gen)
			"lost", "retreat":
				await _fall(views[e["unit"]], kind == "retreat", gen)
			"supply", "repair":
				fx.motes(views[e["unit"]].position, Color(1.0, 0.86, 0.5), 14)
				await _wait(0.35, gen)
		if gen != _generation:
			return
	await _camera_home(gen)


# --- Movement -----------------------------------------------------------------------------------

func _walk(v: BattleUnitView, to: Vector2i, gen: int) -> void:
	if v.tile == to:
		return
	var blocked: Dictionary = {}
	for id: String in views:
		var o: BattleUnitView = views[id]
		if o != v and o.alive:
			blocked[o.tile] = o.team != v.team
	for t: Vector2i in _obstacles:
		blocked[t] = true
	var unit: RefCounted = game.state.units[v.id]
	var tiles: Array[Vector2i] = game.state.grid.path(v.tile, to, unit.job.movement, 9999, blocked)
	if tiles.size() < 2:
		tiles = [v.tile, to]
	await _look_at((diorama.map.tile_center(v.tile) + diorama.map.tile_center(to)) * 0.5, gen)
	if gen != _generation:
		return
	var pts: PackedVector3Array = DioramaTileSurface.walk_line(diorama.map, tiles)
	v.play("walk")
	for i: int in range(1, pts.size()):
		var a: Vector3 = v.position
		var b: Vector3 = pts[i]
		var across: float = Vector2(b.x - a.x, b.z - a.z).dot(RIGHT)
		if absf(across) > 0.05:
			v.facing_left = across < 0.0
		var length: float = a.distance_to(b)
		var ok: bool = await _animate(length / WALK_SPEED, gen, func(k: float) -> void: v.position = a.lerp(b, k))
		if not ok:
			return
	v.tile = to
	v.play("idle")
	await _wait(0.06, gen)


# --- Fighting -----------------------------------------------------------------------------------

func _strike(e: Dictionary, gen: int) -> void:
	var a: BattleUnitView = views[e["unit"]]
	var b: BattleUnitView = views[e["target"]]
	var family: String = str(game.data.weapons.get(e["item"], {}).get("family", "sword"))
	var magic: bool = BattleFx.FAMILY_COLOR.has(family)
	var hit: bool = e["hit"]
	var critical: bool = hit and bool(e["critical"])
	var heavy: float = 1.35 if critical else (1.15 if str(e.get("art", "")) != "" else 1.0)
	_face_each_other(a, b)
	var gap: float = Vector2(a.position.x - b.position.x, a.position.z - b.position.z).length()
	var ranged: bool = magic or family in ["bow", "crossbow", "hidden"] or gap > 1.6
	var fly: float = clampf(gap * 0.055, 0.12, 0.38) if ranged else 0.0
	if critical:
		# The camera moves in behind the picture, and the swing starts there too: the blow lands as it opens.
		cutin.start(a.hero, func() -> Array: return [_on_canvas(a), _on_canvas(b)])
	await _camera_fight(a, b, gen, critical)
	# Two frames ahead: the waits below each end on the first frame after their time.
	while critical and gen == _generation and cutin.time_left() > a.hit_time() + fly + 2.0 * get_process_delta_time() / Engine.time_scale:
		Engine.time_scale = base_speed * cutin.world_speed()
		await get_tree().process_frame
	if gen != _generation:
		return
	Engine.time_scale = base_speed
	a.play("attack")
	a.speed = pace
	await _wait(a.hit_time() - (0.0 if ranged else 0.07), gen)
	if gen != _generation:
		return
	var dir: float = -1.0 if a.facing_left else 1.0
	var target: Vector3 = _chest_of(b)
	if ranged:
		fx.projectile(_chest_of(a) + Vector3(RIGHT.x, 0.0, RIGHT.y) * dir * 0.35, target, family, fly / pace)
		await _wait(fly, gen)
	else:
		a.set_nudge(Vector2(9.0 * dir, 0.0))
		var steel: Color = Color(0.66, 0.85, 1.0) if a.team == "player" else Color(1.0, 0.66, 0.52)
		var where: Vector3 = _chest_of(a).lerp(target, 0.62) + Vector3(-RIGHT.x * dir * 0.26, 0.05, -RIGHT.y * dir * 0.26)
		fx.slash(where, a.facing_left, steel, heavy, 0.11 / pace)
		await _wait(0.07, gen)
	if gen != _generation:
		return
	if hit:
		await _impact(a, b, e, family, magic, critical, heavy, target, dir, gen)
	else:
		marks.popup(b.position, "MISS", Color(0.78, 0.86, 1.0), 2)
		await _animate(0.10, gen, func(k: float) -> void: b.set_nudge(Vector2(dir * 9.0 * k, 0.0)))
		if gen != _generation:
			return
		await _wait(0.12, gen)
		if gen == _generation:
			await _animate(0.12, gen, func(k: float) -> void: b.set_nudge(Vector2(dir * 9.0 * (1.0 - k), 0.0)))
	if gen != _generation:
		return
	await _animate(0.12, gen, func(k: float) -> void: a.set_nudge(Vector2(9.0 * dir * (1.0 - k), 0.0) if not ranged else Vector2.ZERO))
	if gen != _generation:
		return
	await _wait(0.10, gen)
	if gen == _generation:
		a.play("idle")


func _impact(a: BattleUnitView, b: BattleUnitView, e: Dictionary, family: String, magic: bool, critical: bool, heavy: float, at: Vector3, dir: float, gen: int) -> void:
	var broken: String = str(e.get("break", ""))
	var push_dir: Vector3 = (Vector3(RIGHT.x, 0.0, RIGHT.y) * dir + Vector3(0.0, 0.7, 0.0)).normalized()
	var front: Vector3 = at + fx.screen_basis().z * 0.45
	if critical:
		cutin.strike()
	b.set_flash(Color(1.0, 1.0, 1.0, 0.92))
	if magic:
		fx.magic_burst(front, family, heavy)
	else:
		fx.sparks(front, Color(1.0, 0.93, 0.66), int(16.0 * heavy), 4.4 * heavy, push_dir)
		fx.sparks(front, Color(1.0, 0.56, 0.18), int(12.0 * heavy), 3.0 * heavy, push_dir)
		fx.flash(front + Vector3(0.0, 0.25, 0.0), Color(1.0, 0.84, 0.60), 5.5 * heavy, 3.0, 0.16)
	if critical:
		fx.ring(front, Color(1.0, 0.80, 0.36), 1.25, 0.34)
	var tone: Color = Color(1.0, 0.86, 0.34) if critical else Color(1.0, 0.98, 0.92)
	# A critical freezes on this frame for long: its digits are all there from the start
	marks.popup(b.position, str(int(e["amount"])), tone, 4 if critical else 3, -0.13 if critical else 0.0)
	if critical:
		marks.popup(b.position, "CRITICAL!", Color(1.0, 0.62, 0.22), 1, 0.05, 34.0)
	match broken:
		"break":
			b.shown_broken = true
			marks.popup(b.position, "BREAK!", Color(1.0, 0.58, 0.18), 2, 0.10, 30.0)
			fx.ring(front, Color(1.0, 0.56, 0.20), 0.72, 0.36)
			fx.shards(front, Color(1.0, 0.72, 0.34), 14, Vector3(0.09, 0.09, 0.02), 4.6)
		"shield", "shield_break":
			fx.shards(at + Vector3(0.0, 0.55, 0.0), Color(1.0, 0.80, 0.32), 10 if broken == "shield" else 26, Vector3(0.12, 0.12, 0.025), 4.0)
			fx.ring(at + Vector3(0.0, 0.45, 0.0), Color(1.0, 0.82, 0.36), 0.6 if broken == "shield" else 1.3, 0.40)
			b.shown_shields = int(e["shields"])
			if broken == "shield_break":
				marks.popup(b.position, "SHIELD BREAK!", Color(1.0, 0.80, 0.26), 2, 0.10, 40.0)
				fx.flash(front + Vector3(0.0, 0.5, 0.0), Color(1.0, 0.86, 0.44), 9.0, 5.0, 0.45)
	# Hit stop: the whole world freezes on the contact frame, twice as long on a critical
	Engine.time_scale = 0.02
	await get_tree().create_timer((CRITICAL_STOP if critical else HIT_STOP) / base_speed, true, false, true).timeout
	if gen != _generation:
		return
	Engine.time_scale = base_speed
	var from_hp: float = b.shown_hp
	var to_hp: float = float(e["hp"])
	var kick: float = 7.0 * heavy
	var rattle: int = 5 if critical else (3 if broken == "shield_break" else 1)
	await _animate(0.24, gen, func(k: float) -> void:
		b.set_flash(Color(1.0, 0.86, 0.72, maxf(0.0, 0.8 - k * 2.6)))
		b.set_nudge(Vector2(dir * kick * sin(minf(1.0, k * 1.3) * PI), 0.0))
		b.shown_hp = lerpf(from_hp, to_hp, minf(1.0, k * 1.4))
		var amp: float = float(rattle) * (1.0 - k)
		diorama.rig.shake = Vector2i(roundi(sin(k * 47.0) * amp), roundi(cos(k * 39.0) * amp))
		diorama.rig.refresh())
	if gen != _generation:
		return
	diorama.rig.shake = Vector2i.ZERO
	diorama.rig.refresh()
	b.set_flash(Color(1, 1, 1, 0))
	b.set_nudge(Vector2.ZERO)
	b.shown_hp = to_hp
	if broken in ["break", "shield_break"] or critical:
		await _wait(0.42, gen)


func _heal(e: Dictionary, gen: int) -> void:
	var a: BattleUnitView = views[e["unit"]]
	var b: BattleUnitView = views[e["target"]]
	_face_each_other(a, b)
	await _camera_fight(a, b, gen)
	if gen != _generation:
		return
	a.play("attack")
	await _wait(a.hit_time(), gen)
	if gen != _generation:
		return
	_heal_effect(b, int(e["amount"]))
	await _wait(0.62, gen)
	if gen == _generation:
		a.play("idle")


func _heal_effect(v: BattleUnitView, amount: int) -> void:
	fx.motes(v.position, Color(0.50, 1.0, 0.62), 26)
	fx.flash(v.position + Vector3(0.0, 0.8, 0.3), Color(0.46, 1.0, 0.62), 3.2, 2.6, 0.55)
	marks.popup(v.position, "+%d" % amount, Color(0.54, 1.0, 0.62), 2)
	v.shown_hp = minf(float(v.max_hp), v.shown_hp + float(amount))


func _status(e: Dictionary, gen: int) -> void:
	var a: BattleUnitView = views[e["unit"]]
	var b: BattleUnitView = views[e["target"]]
	_face_each_other(a, b)
	a.play("attack")
	await _wait(a.hit_time(), gen)
	if gen != _generation:
		return
	if bool(e["hit"]):
		fx.magic_burst(_chest_of(b), "ice", 1.0)
	else:
		marks.popup(b.position, "MISS", Color(0.78, 0.86, 1.0), 2)
	await _wait(0.5, gen)
	if gen == _generation:
		a.play("idle")


func _barricade(e: Dictionary, gen: int) -> void:
	var a: BattleUnitView = views[e["unit"]]
	var tile: Vector2i = e["to"]
	var at: Vector3 = diorama.map.tile_center(tile)
	a.facing_left = Vector2(at.x - a.position.x, at.z - a.position.z).dot(RIGHT) < 0.0
	await _look_at((a.position + at) * 0.5, gen)
	if gen != _generation:
		return
	var dir: float = -1.0 if a.facing_left else 1.0
	var family: String = a.family
	var far: bool = a.position.distance_to(at) > 1.7 or BattleFx.FAMILY_COLOR.has(family)
	a.play("attack")
	await _wait(a.hit_time() - (0.0 if far else 0.07), gen)
	if gen != _generation:
		return
	if far:
		fx.projectile(_chest_of(a), at + Vector3(0.0, 0.4, 0.0), family, 0.2 / pace)
		await _wait(0.2, gen)
	else:
		fx.slash(_chest_of(a).lerp(at + Vector3(0.0, 0.45, 0.0), 0.62), a.facing_left, Color(0.66, 0.85, 1.0), 1.0, 0.11 / pace)
		await _wait(0.07, gen)
	if gen != _generation:
		return
	marks.popup(at, str(int(e["amount"])), Color(1.0, 0.90, 0.70), 3)
	fx.flash(at + Vector3(0.0, 0.7, 0.5), Color(1.0, 0.84, 0.60), 5.0, 3.0, 0.16)
	if int(e["hp"]) <= 0:
		props.break_barricade(tile)
		_obstacles.erase(tile)
	else:
		fx.sparks(at + Vector3(0.0, 0.5, 0.3), Color(0.92, 0.70, 0.42), 18, 3.4)
	await _wait(0.62, gen)
	if gen == _generation:
		a.play("idle")


func _telegraph(e: Dictionary, gen: int) -> void:
	var v: BattleUnitView = views[e["unit"]]
	await _look_at(v.position, gen)
	if gen != _generation:
		return
	fx.motes(v.position, Color(1.0, 0.22, 0.16), 30)
	fx.flash(v.position + Vector3(0.0, 0.8, 0.4), Color(1.0, 0.18, 0.12), 6.0, 4.0, 0.8)
	fx.ring(_chest_of(v), Color(1.0, 0.24, 0.16), 1.5, 0.55)
	marks.popup(v.position, "!!", Color(1.0, 0.36, 0.22), 3, 0.0, 30.0)
	await _wait(0.85, gen)


func _ultimate(e: Dictionary, gen: int) -> void:
	var v: BattleUnitView = views[e["unit"]]
	await _look_at(v.position, gen)
	if gen != _generation:
		return
	v.play("attack")
	await _wait(v.hit_time(), gen)
	if gen != _generation:
		return
	for cell: Vector2i in e["area"]:
		var p: Vector3 = diorama.map.tile_center(cell) + Vector3(0.0, 0.1, 0.0)
		fx.sparks(p, Color(1.0, 0.36, 0.18), 14, 4.6)
		fx.ring(p + Vector3(0.0, 0.3, 0.0), Color(1.0, 0.30, 0.16), 0.8, 0.40)
	fx.flash(v.position + Vector3(0.0, 0.8, 1.2), Color(1.0, 0.34, 0.16), 9.0, 5.0, 0.5)
	await _animate(0.35, gen, func(k: float) -> void:
		diorama.rig.shake = Vector2i(roundi(sin(k * 60.0) * 3.0 * (1.0 - k)), roundi(cos(k * 50.0) * 3.0 * (1.0 - k)))
		diorama.rig.refresh())
	if gen == _generation:
		diorama.rig.shake = Vector2i.ZERO
		diorama.rig.refresh()
		v.play("idle")


func _fall(v: BattleUnitView, retreat: bool, gen: int) -> void:
	fx.motes(v.position, Color(0.62, 0.80, 1.0) if retreat else Color(1.0, 0.52, 0.30), 22)
	var ok: bool = await _animate(0.55, gen, func(k: float) -> void: v.set_dissolve(k))
	if ok:
		v.alive = false
		v.visible = false


# --- Camera -------------------------------------------------------------------------------------

func _look_at(world: Vector3, gen: int) -> void:
	var safe: Rect2 = (free_center.call() as Rect2).grow_individual(-190.0, -210.0, -190.0, -170.0)
	if safe.has_point(diorama.canvas_position_of(world)):
		return
	diorama.rig.set_target(Vector2(world.x, world.z), diorama.rig.ppm)
	await _wait(0.30, gen)


## A small push-in on the duel; the view the player had chosen comes back afterwards.
func _camera_fight(a: BattleUnitView, b: BattleUnitView, gen: int, at_once: bool = false) -> void:
	var first: bool = _combat_home.is_empty()
	if first:
		_combat_home = [diorama.rig.focus, diorama.rig.ppm]
	var mid: Vector3 = (a.position + b.position) * 0.5
	var lifted: Vector2 = Vector2(mid.x, mid.z) - Vector2(-0.5, 0.866) * (mid.y - 0.6)
	diorama.rig.set_target(lifted, clampf(float(_combat_home[1]) * 1.28, 40.0, 58.0))
	if not at_once:
		await _wait(0.26 if first else 0.05, gen)


func _camera_home(gen: int) -> void:
	if _combat_home.is_empty():
		return
	diorama.rig.set_target(_combat_home[0], _combat_home[1])
	_combat_home = []
	await _wait(0.18, gen)


# --- Helpers ------------------------------------------------------------------------------------

func _face_each_other(a: BattleUnitView, b: BattleUnitView) -> void:
	var across: float = Vector2(b.position.x - a.position.x, b.position.z - a.position.z).dot(RIGHT)
	if absf(across) > 0.05:
		a.facing_left = across < 0.0
		b.facing_left = across > 0.0


func _on_canvas(v: BattleUnitView) -> Vector2:
	return diorama.canvas_position_of(_chest_of(v))


func _chest_of(v: BattleUnitView) -> Vector3:
	return v.position + Vector3(0.0, 0.52, 0.0)


func _wait(seconds: float, gen: int) -> void:
	var t: float = 0.0
	while t < seconds and gen == _generation:
		await get_tree().process_frame
		t += get_process_delta_time() * pace


## Calls `step` with 0..1 every frame. Returns false when the animation was cancelled.
func _animate(seconds: float, gen: int, step: Callable) -> bool:
	var t: float = 0.0
	while t < seconds:
		await get_tree().process_frame
		if gen != _generation:
			return false
		t += get_process_delta_time() * pace
		step.call(clampf(t / seconds, 0.0, 1.0))
	return true
