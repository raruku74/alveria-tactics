extends Node
## Stages finished rule events on the board, one action after another: walking, duels without a scene change, arts,
## spells, the commander's blow. The rules engine is already done when an event arrives; at the end every figure
## settles on the snapshot. cancel() drops everything at once, so a rewind never replays an attack.

signal idle
signal began
signal banner(title: String, family: String, foe: bool)
signal duel(a: Actor, b: Actor)        ## both null: the duel is over
signal landed(target: Actor)
signal spanned                         ## the bridge has begun to move, and again when it is at rest: the ways are others now

const Kit := preload("res://scenes/map_v8_hd2d/field/world/kit.gd")
const Actor := preload("res://scenes/map_v8_hd2d/field/play/actor.gd")
const Fx := preload("res://scenes/map_v8_hd2d/field/play/fx.gd")
const Sound := preload("res://scenes/map_v8_hd2d/kit/sound.gd")
const Marks := preload("res://scenes/map_v8_hd2d/field/play/marks.gd")
const Signs := preload("res://scenes/map_v8_hd2d/field/play/signs.gd")
const Wagon := preload("res://scenes/map_v8_hd2d/field/play/wagon.gd")
const Tiles := preload("res://scenes/map_v8_hd2d/field/play/tiles.gd")
const Ground := preload("res://scenes/map_v8_hd2d/field/play/ground.gd")
const Cutin := preload("res://scenes/map_v8_hd2d/field/play/cutin.gd")
const Player := preload("res://scripts/vfx/vfx_player.gd")
const WALK: float = 4.3                ## tiles per second
const MELEE: Dictionary = {"sword": &"sword_slash", "lance": &"lance_thrust", "axe": &"axe_cleave"}
const SPIRIT: Dictionary = {"storm_sword": "thunder", "flame_lance": "fire", "gale_axe": "wind"}      ## magic weapons: from afar they cast
const THROWN: Dictionary = {"lance": &"lance_throw", "axe": &"axe_throw", "bow": &"bow_shot", "crossbow": &"bow_shot", "hidden": &"shuriken_throw"}
const SPELLS: Array = ["fire", "wind", "thunder", "ice", "dark"]
const AFTER: Array = ["poison_strike", "seal_def", "lunge", "post_combat_heal", "push", "drain"]      ## what a fight leaves behind: still seen from close by
const ROLL: float = 2.6                ## tiles per second of a wagon
## The last picture: the pier, the ship that takes the load, the sun on the water.
const KEEP: Dictionary = {"at": Vector3(20.6, 0.9, 7.6), "ppm": 27.0, "yaw": -30.0, "pitch": 30.0}
const HOLD: Vector3 = Vector3(25.5, 0.0, 7.5)      ## where the ship stows the load
const CLOSE_UP: float = 100.0         ## world pixels per metre at which one texel is exactly two pixels
const NIGHT: Vector3 = Vector3(0.20, 0.25, 0.42)

var stage: Node3D
var ground: Ground
var actors: Dictionary = {}
var fx: Fx
var vfx: Player
var marks: Marks
var tiles: Tiles
var signs: Signs
var cutin: Cutin
var screen: ShaderMaterial             ## full-screen accents
var game: RefCounted
var heroes: Dictionary = {}            ## unit id -> BattleHero for the cut-in
var pace: float = 1.0                  ## a tap while something plays raises this until the queue is empty
var brisk: bool = false                ## player setting: every fight runs faster
var still: bool = false                ## tests: no cinematic camera

var _queue: Array[Dictionary] = []
var _busy: bool = false
var _gen: int = 0
var _blocked: Dictionary = {}
var _home: Dictionary = {}
var _dark: float = 0.0
var _dark_to: float = 0.0
var _dark_speed: float = 6.0
var _night: Vector3 = NIGHT
var _near: bool = false                ## the present duel is a close-up
var _shake: float = 0.0
var _shake_t: float = 0.0
var _va: Actor
var _vb: Actor
var _carry: bool = true                ## the effect moves its attacker
var _struck: bool = false
var _act: String = "attack"            ## the clip of this blow: the whole performance, or the short one for a follow-up
var _bags: Dictionary = {}             ## how much everybody carries: a weapon that is gone has broken
var _flash: float = 0.0
var _rays: float = 0.0
var _close: float = 0.0
var _close_to: float = 0.0
var _ghost: Dictionary = {}
var _cargo: Array[MeshInstance3D] = []  ## crates in the air between a wagon and the ship


func setup() -> void:
	vfx.sampled.connect(_on_sampled)
	vfx.impact.connect(func(_id: StringName) -> void: _struck = true)
	vfx.reset_pose.connect(_on_reset)


## The figures are about to be replaced.
func forget() -> void:
	_va = null
	_vb = null
	_ghost = {}
	_bags = {}


func busy() -> bool:
	return _busy


func push(snapshot: Dictionary, events: Array) -> void:
	_queue.append({"snapshot": snapshot, "events": events})
	if not _busy:
		_run()


## Instant state change: new battle, resumed battle or turn rewind.
func cancel(snapshot: Dictionary) -> void:
	_gen += 1
	_queue.clear()
	Engine.time_scale = 1.0
	vfx.cancel()
	fx.clear()
	marks.clear_pops()
	marks.focus = {}
	cutin.stop()
	_ghost = {}
	_shake = 0.0
	stage.eye.shake = Vector2.ZERO
	_dark_to = 0.0
	_close_to = 0.0
	_flash = 0.0
	_rays = 0.0
	if not _home.is_empty():
		stage.eye.frame(_home)
		_home = {}
	duel.emit(null, null)
	_settle(snapshot)
	_note_bags(snapshot, false)
	pace = 1.0
	if _busy:
		_busy = false
		idle.emit()


func _settle(snapshot: Dictionary) -> void:
	var down: bool = snapshot["bridges"]["canal"]
	if ground.span(game.state.bridges["canal"].cells, str(game.state.bridges["canal"].deck), down):
		tiles.reseat()
	if stage.down != down or stage.raised() != (0.0 if down else 1.0):
		stage.bridge(down)
	stage.pull(down, true)
	_clear_cargo()
	var over: bool = str(snapshot["result"]) == "victory"
	signs.warn((snapshot.get("field", {}) as Dictionary).get("warnings", []), int(snapshot["turn"]))
	for id: String in actors:
		if not (snapshot["units"] as Dictionary).has(id):            # still on the way, or on the way again after a turn back in time
			(actors[id] as Actor).alive = false
			(actors[id] as Actor).visible = false
			continue
		var s: Dictionary = snapshot["units"][id]
		(actors[id] as Actor).sync(s, ground, _family(s))
		if actors[id] is Wagon:
			var orders: Dictionary = snapshot["escorts"][id]
			(actors[id] as Wagon).waiting = orders["paused"]
			if orders["arrived"]:                                    # its load is on board
				(actors[id] as Actor).alive = false
				(actors[id] as Actor).visible = false
		if over:
			(actors[id] as Actor).set_spent(false)
			if (actors[id] as Actor).team == "enemy":            # they have turned back
				(actors[id] as Actor).alive = false
				(actors[id] as Actor).visible = false
	_blocked = (snapshot["obstacles"] as Dictionary).duplicate()


func _note_bags(snapshot: Dictionary, aloud: bool) -> void:
	for id: String in snapshot["units"]:
		var n: int = (snapshot["units"][id]["inventory"] as Array).filter(func(i: Dictionary) -> bool: return game.data.weapons.has(i["id"])).size()
		if aloud and n < int(_bags.get(id, n)) and (actors[id] as Actor).alive:
			Sound.se("se_weapon_broken")
		_bags[id] = n


func _family(s: Dictionary) -> String:
	var slot: int = int(s["equipped"])
	var bag: Array = s["inventory"]
	return str(game.data.weapons.get(bag[slot]["id"], {}).get("family", "")) if slot >= 0 and slot < bag.size() else ""


func _run() -> void:
	_busy = true
	began.emit()
	var gen: int = _gen
	while not _queue.is_empty():
		var job: Dictionary = _queue.pop_front()
		await _play_all(job["events"], job["snapshot"]["units"], gen)
		if gen != _gen:
			return
		if str(job["snapshot"]["result"]) == "victory":
			await _finale(gen)
			if gen != _gen:
				return
		_settle(job["snapshot"])
		_note_bags(job["snapshot"], true)
	pace = 1.0
	_busy = false
	idle.emit()


func _play_all(events: Array, units: Dictionary, gen: int) -> void:
	var i: int = 0
	while i < events.size():
		var e: Dictionary = events[i]
		var kind: String = e["kind"]
		if not kind in ["strike", "lost", "retreat", "cancel", "heal", "status"] and not kind in AFTER:
			await _go_home(gen)
			if gen != _gen:
				return
		match kind:
			"move", "canto":
				await _walk(actors[e["unit"]], e["to"], gen)
			"strike":
				await _strike(e, gen)
			"heal":
				await _heal(e, gen)
			"regen":
				var v: Actor = actors[e["unit"]]
				await _look_at(v.position, gen)
				Sound.se("se_staff_heal")
				_mend(v, int(e["amount"]))
				await _wait(0.45, gen)
			"item":
				await _use(e, gen)
			"poison":
				var v: Actor = actors[e["unit"]]
				await _look_at(v.position, gen)
				Sound.se("se_debuff")
				fx.motes(v.position, Color(0.72, 0.42, 0.95), 18, 0.36)
				_drain(v, int(e["amount"]))
				await _wait(0.45, gen)
			"status":
				await _hinder(e, gen)
			"bridge":
				await _span(e, gen)
			"poison_strike":
				await _venom(e, gen)
			"seal_def":
				await _seal(e, gen)
			"lunge":
				await _pass(e, gen)
			"push":
				await _shove(e, gen)
			"post_combat_heal", "drain":
				Sound.se("se_staff_heal")
				_mend(actors[e["unit"]], int(e["amount"]))
				await _wait(0.40, gen)
			"telegraph":
				if not e.has("type"):                    # a commander raises his weapon
					await _threaten(e, gen)
				else:
					var said: Array = [e]
					while i + 1 < events.size() and events[i + 1]["kind"] == "telegraph" and events[i + 1].has("type"):
						i += 1
						said.append(events[i])
					await _forewarn(said, gen)
			"reinforcement":
				var wave: Array = [e]
				while i + 1 < events.size() and events[i + 1]["kind"] == "reinforcement":
					i += 1
					wave.append(events[i])
				await _arrive(wave, units, gen)
			"ultimate":
				var blows: Array = []
				while i + 1 < events.size() and events[i + 1]["kind"] in ["strike", "lost", "retreat"]:
					i += 1
					blows.append(events[i])
				await _ultimate(e, blows, gen)
			"escort_order":
				await _tell(e, gen)
			"escort":
				await _drive(e, gen)
			"timeout":
				await _late(gen)
			"cancel":
				var c: Actor = actors[e["unit"]]
				c.shown_charge = false
				Sound.se("se_effective_hit")
				fx.glass(c.chest(), 40, 1.2)
				fx.halo(c.chest(), Color(0.55, 0.85, 1.0), 1.6, 0.5)
				await _wait(0.35, gen)
			"level_up":                        # the rules of this build have no experience yet; the sounds are ready for it
				Sound.se("se_level_up")
				for n: int in range((e.get("gains", {}) as Dictionary).size()):
					_cue("se_stat_up", 0.9 + 0.16 * float(n), gen)
				await _wait(1.4, gen)
			"lost", "retreat":
				await _fall(actors[e["unit"]], kind == "retreat", gen)
			"supply", "repair":
				Sound.se("ui_item_get")
				fx.motes((actors[e["unit"]] as Actor).position, Color(1.0, 0.86, 0.5), 18)
				await _wait(0.4, gen)
		if gen != _gen:
			return
		i += 1
	await _go_home(gen)


# --- Movement -----------------------------------------------------------------------------------------------

func _walk(v: Actor, to: Vector2i, gen: int) -> void:
	if v.tile == to:
		return
	var closed: Dictionary = {}
	for id: String in actors:
		var o: Actor = actors[id]
		if o != v and o.alive and not (o is Wagon and v is Wagon):
			closed[o.tile] = o.team != v.team
	for t: Vector2i in _blocked:
		closed[t] = true
	var unit: RefCounted = game.state.units[v.id]
	var way: Array[Vector2i] = []
	way.assign(game.state.grid.path(v.tile, to, unit.job.movement, 9999, closed))
	if way.size() < 2:
		way = [v.tile, to]
	await _look_at(ground.stand(v.tile).lerp(ground.stand(to), 0.55), gen, way.size() > 3)
	if gen != _gen:
		return
	var pts: Array[Dictionary] = ground.line(way)
	v.play("walk")
	var step: float = 0.0
	for i: int in range(1, pts.size()):
		var a: Vector3 = v.position
		var b: Vector3 = pts[i]["at"]
		var s0: float = v.sink
		var s1: float = pts[i]["sink"]
		_turn(v, b - a)
		var climb: bool = pts[i]["climb"] or pts[i - 1]["climb"]
		var flat: float = Vector2(b.x - a.x, b.z - a.z).length()
		var seconds: float = maxf(a.distance_to(b), 0.05) / (WALK * (0.55 if climb else (0.80 if b.y < -0.05 else 1.0)))
		var hop: float = absf(b.y - a.y) if not climb and flat < 0.75 and absf(b.y - a.y) > 0.25 else 0.0
		if ground.wet(Vector2i(floori(b.x), floori(b.z))) and a.y > -0.02 and b.y < -0.05:
			fx.splash(b, 1.1)
		if hop > 0.0 or climb:
			_step_sound(v)
		var ok: bool = await _animate(seconds, gen, func(k: float) -> void:
			v.position = a.lerp(b, k)
			v.lift = sin(k * PI) * hop * 0.5
			v.sink = lerpf(s0, s1, k))
		if not ok:
			return
		step += flat
		if step > 0.42:
			step = 0.0
			_step_sound(v)
			if ground.wet(Vector2i(floori(v.position.x), floori(v.position.z))):
				stage.ripple(v.position, 0.55)
				fx.emit(4, Vector3(v.position.x, -0.06, v.position.z), [Color(0.8, 0.98, 1.0), Color(0.45, 0.8, 0.82)], {"cone": 40.0, "speed": Vector2(0.6, 1.4), "fall": 7.0, "life": Vector2(0.2, 0.35), "solid": 0.7, "floor": 0.0})
			elif not climb:
				fx.dust(v.position, 2, 0.6)
	v.lift = 0.0
	v.tile = to
	v.sink = ground.sink(to)
	v.play("idle")
	await _wait(0.05, gen)


## One footfall. Heavy armour rings, leather clicks on the paving and thuds on planks.
func _step_sound(v: Actor) -> void:
	var heavy: bool = game.state.units[v.id].has_trait("armor")
	Sound.se("map_foot_armor" if heavy else ("map_foot_infantry" if ground.wood(v.tile) else "map_foot_stone"))


## A sound whose loudest moment has to fall on a contact that is still to come.
func _cue(id: String, after: float, gen: int) -> void:
	if after > 0.0:
		await _wait(after, gen)
	if gen == _gen:
		Sound.se(id)


func _swish(family: String, a: Actor, b: Actor, contact: float, gen: int) -> void:
	var far: bool = Vector2(a.position.x - b.position.x, a.position.z - b.position.z).length() > 1.2      # two tiles, also around a corner
	match family:
		"lance":
			_cue("se_javelin_throw" if far else "se_spear_thrust", contact - (0.05 if far else 0.15), gen)
		"axe":
			_cue("se_handaxe_throw" if far else "se_axe_heavy", contact - (0.05 if far else 0.09), gen)
		"bow":
			_cue("se_bow_shoot", contact - 0.42, gen)
		"crossbow":
			_cue("se_crossbow_shoot", contact - 0.05, gen)
		"hidden":
			_cue("se_shuriken_throw" if far else "se_katana_slash", contact - (0.10 if far else 0.09), gen)
		"gauntlet":
			_cue("se_fist_punch", contact - 0.05, gen)
		_:
			_cue("se_katana_slash" if a.who == "enemy_myrmidon" else "se_sword_slash", contact - 0.09, gen)


func _turn(v: Actor, d: Vector3) -> void:
	var r: Vector3 = stage.eye.camera.global_basis.x
	var across: float = d.x * r.x + d.z * r.z
	if absf(across) > 0.05:
		v.facing_left = across < 0.0


func _face(a: Actor, b: Actor) -> void:
	_turn(a, b.position - a.position)
	_turn(b, a.position - b.position)


# --- Duels --------------------------------------------------------------------------------------------------

func _strike(e: Dictionary, gen: int) -> void:
	var a: Actor = actors[e["unit"]]
	var b: Actor = actors[e["target"]]
	var family: String = str(game.data.weapons.get(e["item"], {}).get("family", "sword"))
	var art: String = str(e.get("art", ""))
	var hit: bool = e["hit"]
	var critical: bool = hit and bool(e["critical"])
	var grand: bool = art != "" or critical
	_act = "quick" if bool(e.get("follow", false)) or brisk else "attack"
	var gap: float = Vector2(a.position.x - b.position.x, a.position.z - b.position.z).length()
	if gap > 1.2 and SPIRIT.has(e["item"]):                 # two tiles, also around a corner
		family = SPIRIT[e["item"]]
	var tone: Color = Fx.TONE.get(family, Color.WHITE)
	_face(a, b)
	if art != "":
		Sound.se("se_combat_art")
		banner.emit(str(game.data.arts[art]["name"]), family, a.team == "enemy")
	elif critical and not heroes.has(a.id):
		Sound.se("se_critical_flash")
		banner.emit("必殺の一撃", family, a.team == "enemy")
	if critical and heroes.has(a.id):
		_go_duel(a, b, true, gen, true)
		Sound.se("se_critical_flash")
		cutin.start(heroes[a.id], func() -> Array: return [marks.spot(a.chest()), marks.spot(b.chest())])
		while gen == _gen and cutin.time_left() > 0.16:
			Engine.time_scale = cutin.world_speed()
			await get_tree().process_frame
		Engine.time_scale = 1.0
	else:
		await _go_duel(a, b, grand, gen, false, 0.32 if family in SPELLS else 0.0)
	if gen != _gen:
		return
	if family in SPELLS:
		await _cast(a, b, e, family, tone, grand, gen)
	elif family in ["bow", "crossbow"] or gap > 1.2:
		await _shoot(a, b, e, family, tone, grand, gen)
	elif grand and hit:
		await _vault(a, b, e, family, tone, critical, gen)
	else:
		await _swing(a, b, e, family, tone, gen)
	if gen != _gen:
		return
	await _wait(0.16, gen)


## The plain blow: the drawn attack, the official weapon trail, and a lunge that belongs to both.
func _swing(a: Actor, b: Actor, e: Dictionary, family: String, tone: Color, gen: int) -> void:
	var hit: bool = e["hit"]
	var contact: float = a.mark("hit", _act)
	a.play(_act)
	if contact > 0.46:                   # the drawn wind-up is long: come in where the weapon starts to rise
		a._time = contact - 0.46
		contact = 0.46
	_swish(family, a, b, contact, gen)
	if hit:
		await _trail(MELEE.get(family, &"sword_slash"), a, b, contact, true, gen)
		if gen != _gen:
			return
		await _land(a, b, e, tone, 1.0, gen)
	else:
		var d: Vector3 = _flat(b.position - a.position)
		await _animate(contact, gen, func(k: float) -> void: a.shift = d * 0.30 * smoothstep(0.62, 1.0, k))
		if gen != _gen:
			return
		var c: Vector3 = a.chest() + d * 0.46
		if family == "lance":
			fx.ribbon(PackedVector3Array([c - d * 0.5, c, c + d * 0.75]), tone, 0.07, 0.22)
		else:
			var arc: PackedVector3Array = PackedVector3Array()
			for i: int in range(9):
				var t: float = lerpf(-0.9, 1.15, float(i) / 8.0)
				arc.append(c + d * 0.52 * cos(t) - d * 0.22 + Vector3(0.0, -0.58 * sin(t), 0.0))
			fx.ribbon(arc, tone, 0.10, 0.24)
		await _dodge(a, b, gen)
	if gen != _gen:
		return
	await _recover(a, gen)


## Arts and criticals: gather light, leave the ground, come down on the target.
func _vault(a: Actor, b: Actor, e: Dictionary, family: String, tone: Color, critical: bool, gen: int) -> void:
	var d: Vector3 = _flat(b.position - a.position)
	var from: Vector3 = Vector3.ZERO
	var near: Vector3 = (b.position - a.position) - d * 0.62
	var contact: float = a.mark("hit", _act)
	var wait_at: float = maxf(0.05, contact - 0.17)
	a.play(_act)
	if not critical:
		fx.circle(a.position, tone, 1.9, 0.26, 0.30, 0.28, 0.24)
		fx.motes(a.position, tone, 26, 0.45)
		fx.glow(a.chest(), tone, 1.6, 3.0, 0.25, 0.25, 0.35)
		await _wait(minf(wait_at, 0.42), gen)
		if gen != _gen:
			return
		if wait_at < 0.42:
			a.speed = 0.0
			await _wait(0.42 - wait_at, gen)
		a.speed = 0.0
	else:
		a._time = wait_at
		a.speed = 0.0
	if gen != _gen:
		return
	var high: float = 0.0 if family == "lance" else (1.55 if critical else 1.25) * (0.66 if _near else 1.0)
	if family == "lance":       # a lancer coils back and lets go
		await _animate(0.14, gen, func(k: float) -> void: a.shift = -d * 0.42 * (1.0 - pow(1.0 - k, 2.0)))
		if gen != _gen:
			return
		from = a.shift
	if ground.wet(a.tile):
		fx.splash(a.position, 1.8)
	else:
		fx.dust(a.position, 14, 1.5)
		fx.wave(a.position, Color(1.0, 0.94, 0.82), 0.8, 0.3, 0.7)
	_ghost = {"who": a, "tone": tone, "t": 0.0}
	var air: float = 0.15 if family == "lance" else (0.40 if critical else 0.46)
	var fall: float = 0.165
	var lag: float = maxf(0.0, air - fall)
	var eye: Node3D = stage.eye
	var aim: Vector3 = eye.goal()["at"]
	var ok: bool = await _animate(lag, gen, func(k: float) -> void:
		var t: float = k * lag / air
		a.shift = from.lerp(near, t)
		a.lift = _arc(t) * high
		eye.frame({"at": aim + Vector3(0.0, a.lift * 0.42, 0.0)}))
	if not ok:
		return
	a.speed = 1.0
	a._time = maxf(a._time, contact - fall)
	_swish(family, a, b, fall, gen)
	_struck = false
	_carry = false
	_va = a
	_vb = b
	vfx.play(MELEE.get(family, &"sword_slash"), a.position + near, b.position, {"strike_delay": maxf(0.0, fall - vfx.CATALOG.effects[MELEE.get(family, &"sword_slash")].windup), "seed": 5})
	ok = await _animate(fall, gen, func(k: float) -> void:
		var t: float = lerpf(lag / air, 1.0, k)
		a.shift = from.lerp(near, t)
		a.lift = _arc(t) * high
		eye.frame({"at": aim + Vector3(0.0, a.lift * 0.42, 0.0)}))
	if not ok:
		return
	a.lift = 0.0
	_ghost = {}
	if critical:
		cutin.strike()
	fx.halo(b.chest(), tone.lightened(0.3), 1.15, 0.30, 0.12)
	fx.glass(b.chest(), 34 if critical else 20, 1.1)
	_ground_burst(b, tone, 1.25)
	await _land(a, b, e, tone, 1.6 if critical else 1.3, gen)
	if gen != _gen:
		return
	a.play("idle")
	var back: Vector3 = a.shift
	await _animate(0.24, gen, func(k: float) -> void:
		a.shift = back * (1.0 - k)
		a.lift = sin(k * PI) * 0.26)
	if gen == _gen:
		a.shift = Vector3.ZERO
		a.lift = 0.0
		if ground.wet(a.tile):
			fx.splash(a.position, 0.9)


## Rises fast, hangs, and drops like a hammer.
static func _arc(t: float) -> float:
	return sin(pow(clampf(t, 0.0, 1.0), 0.72) * PI)


func _shoot(a: Actor, b: Actor, e: Dictionary, family: String, tone: Color, grand: bool, gen: int) -> void:
	var id: StringName = THROWN.get(family, &"bow_shot")
	var cue: Resource = vfx.CATALOG.effects[id]
	var release: float = a.mark("release", _act)
	var contact: float = release + float(cue.flight)
	if grand:
		fx.circle(a.position, tone, 1.7, 0.24, 0.30, 0.24, 0.4)
		fx.motes(a.position, tone, 22, 0.4)
		fx.glow(a.chest(), tone, 1.5, 2.8, 0.25, 0.20, 0.30)
		_rays = 0.0
	a.play(_act)
	if grand:
		var hold: float = maxf(0.05, release - 0.10)
		await _wait(hold, gen)
		if gen != _gen:
			return
		a.speed = 0.0
		await _wait(0.26, gen)
		if gen != _gen:
			return
		a.speed = 1.0
		contact -= hold
		_swish(family, a, b, release - hold, gen)
	else:
		_swish(family, a, b, release, gen)
	if not e["hit"]:
		await _wait(contact - 0.10, gen)
		if gen == _gen:
			fx.ribbon(PackedVector3Array([a.chest(), a.chest().lerp(b.chest(), 0.5) + Vector3(0, 0.22, 0), b.chest() + _flat(b.position - a.position) * 0.9]), tone, 0.05, 0.24)
			await _dodge(a, b, gen)
	else:
		await _trail(id, a, b, contact, false, gen)
		if gen != _gen:
			return
		if grand:
			fx.ribbon(PackedVector3Array([a.chest(), a.chest().lerp(b.chest(), 0.5) + Vector3(0, 0.10, 0), b.chest() + _flat(b.position - a.position) * 1.2]), tone, 0.16, 0.30, false, 2.0)
			fx.halo(b.chest(), tone.lightened(0.3), 1.0, 0.28, 0.12)
			_ground_burst(b, tone, 0.8)
		await _land(a, b, e, tone, 1.3 if grand else 1.0, gen)
	if gen == _gen:
		await _recover(a, gen)


func _cast(a: Actor, b: Actor, e: Dictionary, family: String, tone: Color, grand: bool, gen: int) -> void:
	var item: String = str(game.data.weapons[e["item"]]["name"])
	banner.emit(item, family, a.team == "enemy")
	var release: float = a.mark("release", _act)
	a.play(_act)
	Sound.se("se_magic_cast")
	fx.circle(a.position, tone, 1.8, 0.34, release * 0.7, 0.30, 0.55)
	fx.motes(a.position, tone, 24, 0.45)
	fx.glow(a.chest() + Vector3(0.0, 0.2, 0.0), tone, 1.7, 3.2, release * 0.8, 0.05, 0.25)
	await _wait(maxf(0.0, release - 0.12), gen)
	if gen != _gen:
		return
	var foot: Vector3 = b.position
	var size: float = 2.3 if grand else 2.0
	fx.circle(foot, tone, size, 0.24, 0.42, 0.42, 0.75)
	await _wait(0.12, gen)
	if gen != _gen:
		return
	var roar: String = "se_%s_%s" % [family, "large" if grand else "small"]
	if not e["hit"]:
		Sound.se("se_%s_small" % family)
		await _wait(0.16, gen)
		if gen == _gen:
			_burst(family, foot + _flat(a.position - b.position).cross(Vector3.UP) * 0.55, tone, 0.6)
			await _dodge(a, b, gen)
			await _recover(a, gen)
		return
	match family:
		"fire":
			var sun: float = 0.60 if grand else 0.48
			fx.orb(foot + Vector3(0.0, 1.30, 0.0), foot + Vector3(0.0, 0.45, 0.0), sun, 0.44, 0.13)
			fx.glow(foot + Vector3(0.0, 1.5, 0.3), tone, 2.0, 4.8, 0.40, 0.2, 0.2)
			_cue(roar, 0.30, gen)
			await _wait(0.40, gen)
			if gen != _gen:
				return
		"wind":
			Sound.se(roar)
			for i: int in range(3):
				fx.spiral(foot, tone, 0.62, 1.35, 1.5, TAU * float(i) / 3.0, 0.085, 0.62)
			fx.pillar(foot, tone, 0.62, 1.7, 0.85, 1.6, 0.26)
			fx.petals(foot + Vector3(0.0, 0.4, 0.0), 22, Vector3(0.5, 0.3, 0.4))
			await _wait(0.14, gen)
			if gen != _gen:
				return
		"thunder":
			_cue(roar, 0.02, gen)
			fx.motes(foot, tone, 14, 0.5)
		"ice":                                   # the air freezes from the ground up
			_cue(roar, 0.06, gen)
			fx.motes(foot, Color(0.86, 0.97, 1.0), 26, 0.5)
			fx.pillar(foot, tone, 0.56, 1.5, 0.75, -0.5, 0.34)
			for i: int in range(2):
				fx.spiral(foot, tone, 0.58, 1.1, 1.2, TAU * float(i) / 2.0, 0.07, 0.5)
			await _wait(0.12, gen)
			if gen != _gen:
				return
		"dark":                                  # everything is drawn to the middle first
			_cue(roar, 0.10, gen)
			for i: int in range(4):
				fx.spiral(foot, tone, 0.78, 1.25, -1.7, TAU * float(i) / 4.0, 0.10, 0.6)
			fx.halo(b.chest(), tone, 1.5, 0.45, 0.10)
			fx.motes(foot, Color(0.50, 0.24, 0.86), 24, 0.55)
			await _wait(0.22, gen)
			if gen != _gen:
				return
	fx.glow(b.chest() + Vector3(0.0, 0.35, 0.0), tone, 1.5 if family == "wind" else 2.9, 4.6, 0.20, 0.12, 0.70)
	await _wait(0.20, gen)
	if gen != _gen:
		return
	_burst(family, foot, tone, 1.25 if grand else 1.0)
	if grand and cutin.active():
		cutin.strike()
	await _land(a, b, e, tone, 1.35 if grand else 1.1, gen)
	if gen == _gen:
		await _recover(a, gen)


func _burst(family: String, foot: Vector3, tone: Color, k: float) -> void:
	match family:
		"fire":
			fx.pillar(foot, tone, 0.62 * k, 2.6 * k, 0.70, 0.35, 1.1)
			for i: int in range(9):
				var ang: float = TAU * float(i) / 9.0
				fx.flame(foot + Vector3(cos(ang) * 0.60, 0.0, sin(ang) * 0.48) * k, Vector2(0.42, 0.80) * k * (1.0 + 0.25 * float(i % 3)), 0.80, 0.02 * float(i))
			fx.emit(int(54.0 * k), foot + Vector3(0.0, 0.3, 0.0), [Color(1.0, 0.92, 0.62), Color(1.0, 0.56, 0.18), Color(0.96, 0.26, 0.10)], {"spread": Vector3(0.4, 0.2, 0.3), "cone": 42.0, "speed": Vector2(1.2, 4.2), "fall": -0.8, "drag": 1.9, "life": Vector2(0.45, 1.2), "size": Vector2(1, 3)})
		"wind":
			for i: int in range(4):
				var ang: float = TAU * float(i) / 4.0 + 0.5
				var o: Vector3 = Vector3(cos(ang), 0.55, sin(ang)) * 0.95 * k
				fx.ribbon(PackedVector3Array([foot + Vector3(0, 0.5, 0) - o, foot + Vector3(0, 0.62, 0), foot + Vector3(0, 0.5, 0) + o]), tone, 0.10, 0.26, true, 1.5)
			fx.petals(foot + Vector3(0.0, 0.6, 0.0), 26, Vector3(0.3, 0.3, 0.3))
			fx.emit(int(40.0 * k), foot + Vector3(0.0, 0.4, 0.0), [Color(0.92, 1.0, 0.96), Color(0.5, 1.0, 0.74)], {"spread": Vector3(0.3, 0.3, 0.3), "cone": 95.0, "speed": Vector2(2.0, 5.0), "drag": 3.0, "life": Vector2(0.25, 0.6)})
		"thunder":
			var top: Vector3 = foot + Vector3(-0.8, 7.5, -0.6)
			fx.bolt(top, foot + Vector3(0.0, 0.1, 0.0), tone, 0.34 * k, 0.34, 0.42)
			fx.bolt(top + Vector3(1.2, 0.0, 0.0), foot + Vector3(0.3, 0.1, 0.1), tone, 0.16, 0.24, 0.5)
			for i: int in range(5):
				var ang: float = TAU * float(i) / 5.0
				fx.bolt(foot + Vector3(0, 0.15, 0), foot + Vector3(cos(ang) * 1.1, 0.12, sin(ang) * 0.9), tone, 0.08, 0.30, 0.10)
			fx.sparks(foot + Vector3(0.0, 0.3, 0.0), Vector3.UP, int(40.0 * k), 1.2, tone)
			_flash = 0.55
		"ice":
			fx.glass(foot + Vector3(0.0, 0.45, 0.0), int(46.0 * k), 1.25 * k)
			fx.halo(foot + Vector3(0.0, 0.5, 0.0), tone, 1.35 * k, 0.34, 0.12)
			fx.emit(int(40.0 * k), foot + Vector3(0.0, 0.2, 0.0), [Color(1.0, 1.0, 1.0), Color(0.66, 0.90, 1.0), Color(0.36, 0.66, 0.96)], {"spread": Vector3(0.35, 0.1, 0.3), "cone": 55.0, "speed": Vector2(1.6, 4.2), "fall": 7.0, "life": Vector2(0.35, 0.8), "size": Vector2(2, 4), "shape": 1.0, "solid": 0.5})
		"dark":
			fx.pillar(foot, tone, 0.60 * k, 2.5 * k, 0.75, -0.9, 0.9)
			fx.halo(foot + Vector3(0.0, 0.5, 0.0), Color(0.86, 0.66, 1.0), 1.7 * k, 0.4, 0.14)
			fx.emit(int(48.0 * k), foot + Vector3(0.0, 0.35, 0.0), [Color(0.90, 0.72, 1.0), Color(0.62, 0.30, 0.98), Color(0.30, 0.12, 0.52)], {"spread": Vector3(0.35, 0.3, 0.3), "cone": 100.0, "speed": Vector2(1.2, 4.0), "fall": -0.6, "drag": 2.4, "life": Vector2(0.4, 1.0), "size": Vector2(1, 3)})
	_ground_burst_at(foot, tone, 1.2 * k)


## Runs the official weapon effect and returns at its contact frame.
func _trail(id: StringName, a: Actor, b: Actor, contact: float, carry: bool, gen: int) -> void:
	_va = a
	_vb = b
	_carry = carry
	_struck = false
	var windup: float = float(vfx.CATALOG.effects[id].windup)
	if contact > windup:
		pass
	vfx.speed = pace
	a.speed = pace
	if not vfx.play(id, a.position, b.position, {"strike_delay": maxf(0.0, contact - windup), "seed": 3 + absi(hash(a.id)) % 7}):
		await _wait(contact, gen)
		return
	var limit: float = contact + 1.0
	while not _struck and gen == _gen and limit > 0.0:
		await get_tree().process_frame
		limit -= get_process_delta_time() * (0.0 if get_tree().paused else 1.0)


func _on_sampled() -> void:
	if _va == null or vfx.sequence == null:
		return
	if _carry:
		_va.shift = vfx.sequence.caster_offset
	_vb.shift = vfx.target_offset * 1.15


func _on_reset() -> void:
	if _va != null and _carry:
		_va.shift = Vector3.ZERO
	if _vb != null:
		_vb.shift = Vector3.ZERO
	_va = null
	_vb = null


## Everything that happens in the instant of the blow.
func _land(a: Actor, b: Actor, e: Dictionary, tone: Color, heavy: float, gen: int) -> void:
	var broken: String = str(e.get("break", ""))
	var critical: bool = e["critical"]
	var d: Vector3 = _flat(b.position - a.position)
	_hit_sound(b, e)
	b.set_flash(Color(1.0, 1.0, 1.0, 0.95))
	fx.sparks(b.chest(), d + Vector3(0.0, 0.7, 0.0), int(20.0 * heavy), heavy, tone)
	if vfx.active_id == &"" or heavy > 1.2:
		fx.glow(b.chest() + Vector3(0.0, 0.2, 0.0) - d * 0.3, tone.lightened(0.15), 2.2 * heavy, 2.6 * heavy, 0.0, 0.05, 0.40)
	if ground.wet(b.tile):
		fx.splash(b.position, 0.9 * heavy)
	marks.pop(b, str(int(e["amount"])), "gold" if critical else ("white" if b.team == "enemy" else "red"), 0.0, 0, 1.5 if critical else (1.25 if heavy > 1.2 else 1.0))
	if critical:
		marks.pop(b, "critical", "gold", 0.02, 1)
	match broken:
		"break":
			b.shown_broken = true
			marks.pop(b, "break", "red", 0.10, 1 if not critical else 2)
			fx.glass(b.chest(), 24, 1.0)
			fx.halo(b.chest(), Color(1.0, 0.50, 0.30), 1.2, 0.4)
		"shield", "shield_break":
			b.shown_shields = int(e["shields"])
			fx.emit(18 if broken == "shield" else 46, b.chest() + Vector3(0.0, 0.3, 0.0), [Color(1.0, 0.88, 0.48), Color(1.0, 0.66, 0.24), Color(1.0, 1.0, 0.9)], {"cone": 95.0, "speed": Vector2(1.4, 4.4), "fall": 6.0, "life": Vector2(0.4, 0.9), "size": Vector2(2, 4), "shape": 1.0, "solid": 0.5})
			fx.halo(b.chest(), Color(1.0, 0.80, 0.36), 1.1 if broken == "shield" else 2.4, 0.45)
			if broken == "shield_break":
				b.shown_broken = true
				b.shown_charge = false
				marks.pop(b, "shield_break", "gold", 0.10, 1 if not critical else 2)
				_flash = maxf(_flash, 0.4)
	if heavy > 1.2:
		_flash = maxf(_flash, 0.42)
		_rays = 1.0
	_shake = maxf(_shake, (2.2 if heavy <= 1.05 else 3.4) * heavy)
	_shake_t = 0.0
	landed.emit(b)
	var push: float = signf(d.dot(stage.eye.camera.global_basis.x)) * (6.0 if heavy <= 1.05 else (9.0 if not critical else 12.0))
	b.set_lean(push)
	await _freeze(0.055 if heavy <= 1.05 else (0.10 if not critical else 0.13), gen)
	if gen != _gen:
		return
	var hp0: float = b.shown_hp
	var hp1: float = float(e["hp"])
	var own: bool = vfx.active_id != &"" and _vb == b
	var ok: bool = await _animate(0.30, gen, func(k: float) -> void:
		b.set_flash(Color(1.0, 0.90, 0.78, maxf(0.0, 0.85 - k * 3.2)))
		b.shown_hp = lerpf(hp0, hp1, minf(1.0, k * 1.6))
		b.set_lean(push * cos(minf(1.0, k * 1.15) * PI * 0.5) * (1.0 - k * 0.3) if k < 0.87 else 0.0)
		if not own:
			b.shift = d * 0.20 * heavy * sin(minf(1.0, k * 1.35) * PI))
	if not ok:
		return
	b.set_flash(Color(1, 1, 1, 0))
	if not own:
		b.shift = Vector3.ZERO
	b.shown_hp = hp1
	if broken in ["break", "shield_break"] or critical:
		await _wait(0.10, gen)


## The one frame of contact: flesh or plate, then whatever else broke in it.
func _hit_sound(b: Actor, e: Dictionary) -> void:
	var mail: bool = game.state.units[b.id].has_trait("armor")
	if int(e["amount"]) <= 0:
		Sound.se("se_hit_nodamage")
	elif bool(e["critical"]):
		Sound.se("se_critical_hit")
	else:
		Sound.se("se_hit_armor" if mail else "se_hit_flesh")
	for trait_: String in game.data.weapons[e["item"]].get("effective", []):
		if game.state.units[b.id].has_trait(trait_):
			Sound.se("se_effective_hit")
			break
	match str(e.get("break", "")):
		"break":
			Sound.se("se_break")
		"shield":
			Sound.se("se_shield_crack")
		"shield_break":
			Sound.se("se_shield_break")


func _dodge(a: Actor, b: Actor, gen: int) -> void:
	var d: Vector3 = _flat(b.position - a.position)
	var side: Vector3 = (d * 0.30 + Vector3(-d.z, 0.0, d.x) * 0.26) * (0.25 if b is Wagon else 1.0)
	Sound.se("se_weapon_miss")
	marks.pop(b, "miss", "blue")
	b.afterimage(Color(0.60, 0.82, 1.0), 0.32)
	fx.dust(b.position, 6, 1.0) if not ground.wet(b.tile) else fx.splash(b.position, 0.6)
	await _animate(0.12, gen, func(k: float) -> void:
		b.shift = side * (1.0 - pow(1.0 - k, 3.0))
		b.lift = sin(k * PI) * (0.0 if b is Wagon else 0.10))
	if gen != _gen:
		return
	b.afterimage(Color(0.60, 0.82, 1.0), 0.28)
	await _wait(0.16, gen)
	if gen != _gen:
		return
	await _animate(0.16, gen, func(k: float) -> void: b.shift = side * (1.0 - k))
	if gen == _gen:
		b.shift = Vector3.ZERO
		b.lift = 0.0


func _recover(a: Actor, gen: int) -> void:
	var s: Vector3 = a.shift
	if s.length() > 0.01 and _va != a:
		await _animate(0.12, gen, func(k: float) -> void: a.shift = s * (1.0 - k))
	else:
		await _wait(0.12, gen)
	if gen == _gen:
		if _va != a:
			a.shift = Vector3.ZERO
		a.play("idle")


func _ground_burst(b: Actor, tone: Color, k: float) -> void:
	_ground_burst_at(b.position, tone, k)


func _ground_burst_at(at: Vector3, tone: Color, k: float) -> void:
	var t: Vector2i = Vector2i(floori(at.x), floori(at.z))
	fx.wave(at, tone, 1.7 * k, 0.45)
	if ground.wet(t):
		fx.crown(at, 0.95 * k)
	else:
		fx.chips(at + Vector3(0.0, 0.05, 0.0), int(18.0 * k), 0.9 * k)
		fx.dust(at, int(12.0 * k), 1.7 * k)


# --- Support ------------------------------------------------------------------------------------------------

func _heal(e: Dictionary, gen: int) -> void:
	var a: Actor = actors[e["unit"]]
	var b: Actor = actors[e["target"]]
	_face(a, b)
	banner.emit("癒しの祈り", "staff", a.team == "enemy")
	await _go_duel(a, b, false, gen)
	if gen != _gen:
		return
	var tone: Color = Fx.TONE["staff"]
	if a.who != "finn":                  # his only drawn blow is one with a dagger: he prays standing
		a.play("attack")
	fx.circle(a.position, tone, 1.6, 0.30, 0.4, 0.3, 0.4)
	fx.motes(a.position, tone, 16, 0.4)
	_cue("se_staff_heal", a.mark("hit") - 0.20, gen)
	await _wait(a.mark("hit"), gen)
	if gen != _gen:
		return
	fx.circle(b.position, Color(1.0, 0.92, 0.62), 2.0, 0.24, 0.5, 0.5, 0.65)
	fx.pillar(b.position, Color(0.72, 1.0, 0.70), 0.46, 2.6, 1.0, 0.12, 0.8)
	_mend(b, int(e["amount"]))
	await _wait(0.80, gen)
	if gen == _gen:
		await _recover(a, gen)


## Somebody drinks or sprinkles what they carry: the name over the field, light from the ground, the number, the bar.
func _use(e: Dictionary, gen: int) -> void:
	var v: Actor = actors[e["unit"]]
	var item: Dictionary = game.data.items[e["item"]]
	var use: Dictionary = item["battle"]
	banner.emit(str(item["name"]), str(e["item"]), v.team == "enemy")
	await _look_at(v.position, gen)
	if gen != _gen:
		return
	var tone: Color = Color(0.72, 1.0, 0.70)
	if use.has("buff"):
		tone = Color(0.62, 0.84, 1.0)
	elif use.has("cure"):
		tone = Color(0.86, 0.74, 1.0)
	fx.circle(v.position, tone, 1.7, 0.24, 0.4, 0.4, 0.55)
	fx.motes(v.position, tone, 18, 0.4)
	Sound.se("se_staff_shield" if use.has("buff") else ("se_staff_cure" if use.has("cure") else "se_staff_heal"))
	await _wait(0.34, gen)
	if gen != _gen:
		return
	fx.pillar(v.position, tone, 0.46, 2.4, 0.9, 0.12, 0.7)
	if use.has("heal"):
		_mend(v, int(e["amount"]))
	else:
		fx.motes(v.position, tone, 30, 0.36)
		fx.glow(v.chest() + Vector3(0.0, 0.4, 0.0), tone, 1.8, 3.0, 0.15, 0.35, 0.6)
		if use.has("buff"):
			fx.halo(v.chest(), tone, 1.2, 0.5)
			marks.pop(v, "魔防%+d" % int(e["amount"]), "blue", 0.08, 0, 0.72)
		else:
			marks.pop(v, "毒が消えた", "green", 0.08, 0, 0.72)
	await _wait(0.95, gen)


func _drain(v: Actor, amount: int) -> void:
	marks.pop(v, "毒 -%d" % amount, "red", 0.08, 0, 0.8)
	var tw: Tween = create_tween()
	tw.tween_method(func(x: float) -> void: v.shown_hp = x, v.shown_hp, maxf(1.0, v.shown_hp - float(amount)), 0.35)


func _mend(v: Actor, amount: int) -> void:
	fx.motes(v.position, Color(0.66, 1.0, 0.70), 34, 0.36)
	fx.petals(v.position + Vector3(0.0, 1.3, 0.0), 10, Vector3(0.4, 0.2, 0.3))
	fx.glow(v.chest() + Vector3(0.0, 0.4, 0.0), Color(0.74, 1.0, 0.66), 1.8, 3.0, 0.15, 0.35, 0.6)
	marks.pop(v, "+%d" % amount, "green", 0.08)
	var from: float = v.shown_hp
	var to: float = minf(float(v.max_hp), from + float(amount))
	var tw: Tween = create_tween()
	tw.tween_method(func(x: float) -> void: v.shown_hp = x, from, to, 0.45)


func _hinder(e: Dictionary, gen: int) -> void:
	var a: Actor = actors[e["unit"]]
	var b: Actor = actors[e["target"]]
	_face(a, b)
	await _go_duel(a, b, false, gen)
	if gen != _gen:
		return
	a.play("attack")
	fx.circle(a.position, Color(0.70, 0.52, 1.0), 1.6, 0.3, 0.4, 0.3)
	await _wait(a.mark("hit"), gen)
	if gen != _gen:
		return
	if bool(e["hit"]):
		Sound.se("se_debuff")
		fx.circle(b.position, Color(0.70, 0.52, 1.0), 1.9, 0.2, 0.5, 0.4)
		for i: int in range(3):
			fx.spiral(b.position, Color(0.70, 0.52, 1.0), 0.5, 1.3, -1.4, TAU * float(i) / 3.0, 0.12, 0.6)
		if int((game.state.units[b.id].timed.get("mov", {}) as Dictionary).get("amount", 0)) > 0:      # rooted to the spot
			fx.circle(b.position, Color(0.62, 0.90, 1.0), 1.5, 0.15, 0.6, 0.5, 0.6)
			fx.glass(b.position + Vector3(0.0, 0.25, 0.0), 24, 0.8)
			b.set_flash(Color(0.62, 0.90, 1.0, 0.6))
			marks.pop(b, "移動不可", "blue", 0.10, 0, 0.72)
			_animate(0.5, gen, func(k: float) -> void: b.set_flash(Color(0.62, 0.90, 1.0, 0.6 * (1.0 - k))))
	else:
		await _dodge(a, b, gen)
	await _wait(0.6, gen)
	if gen == _gen:
		await _recover(a, gen)


# --- After the blows ----------------------------------------------------------------------------------------------

## Venom on the blade: the life that goes after the fight, never the last point of it. The number and the bar come from the rules.
func _venom(e: Dictionary, gen: int) -> void:
	var b: Actor = actors[e["target"]]
	var green: Color = Color(0.62, 0.92, 0.26)
	var violet: Color = Color(0.64, 0.26, 0.96)
	await _look_at(b.position, gen)
	await _wait(0.10, gen)
	if gen != _gen:
		return
	Sound.se("se_debuff")
	fx.circle(b.position, violet, 1.7, 0.16, 0.45, 0.4, 0.7)
	fx.motes(b.position, violet, 22, 0.36)
	fx.motes(b.position, green, 18, 0.30)
	fx.halo(b.chest(), green, 1.0, 0.40, 0.12)
	fx.glow(b.chest() + Vector3(0.0, 0.2, 0.2), violet, 2.0, 2.8, 0.06, 0.25, 0.4)
	for i: int in range(3):
		fx.spiral(b.position, green if i == 1 else violet, 0.42, 1.2, 1.3, TAU * float(i) / 3.0, 0.09, 0.55)
	marks.pop(b, "蛇毒 -%d" % int(e["amount"]), "venom", 0.05, 0, 0.9)
	var from: float = b.shown_hp
	var to: float = float(e["hp"])
	var ok: bool = await _animate(0.55, gen, func(k: float) -> void:
		b.set_flash(Color(green.lerp(violet, 0.5 - 0.5 * cos(k * TAU * 1.5)), 0.85 * (1.0 - k)))
		b.set_lean(2.5 * sin(k * PI * 5.0) * (1.0 - k))
		b.shown_hp = lerpf(from, to, minf(1.0, k * 1.5)))
	if not ok:
		return
	b.set_flash(Color(1, 1, 1, 0))
	b.set_lean(0.0)
	b.shown_hp = to
	await _wait(0.25, gen)


## The guard gives way for a turn.
func _seal(e: Dictionary, gen: int) -> void:
	var b: Actor = actors[e["target"]]
	var tone: Color = Color(0.56, 0.48, 1.0)
	await _look_at(b.position, gen)
	await _wait(0.06, gen)
	if gen != _gen:
		return
	Sound.se("se_debuff")
	fx.halo(b.chest(), tone, 1.5, 0.42, 0.12)
	fx.glass(b.chest(), 18, 0.7)
	fx.circle(b.position, tone, 1.6, 0.14, 0.40, 0.4, 0.6)
	fx.motes(b.position, tone, 16, 0.34)
	marks.pop(b, "守備 -%d" % int(e["amount"]), "seal", 0.05, 0, 0.8)
	var ok: bool = await _animate(0.45, gen, func(k: float) -> void: b.set_flash(Color(tone, 0.7 * (1.0 - k))))
	if ok:
		b.set_flash(Color(1, 1, 1, 0))
		await _wait(0.22, gen)


## Both change places at the same time, each a little to one side so that they pass. The places are real all the way: rings, life bars and the
## houses that open follow the feet, and both tiles belong to their new owners when they arrive.
func _pass(e: Dictionary, gen: int) -> void:
	var a: Actor = actors[e["unit"]]
	var b: Actor = actors[e["target"]]
	var a0: Vector3 = ground.stand(e["from"])
	var b0: Vector3 = ground.stand(e["target_from"])
	var a1: Vector3 = ground.stand(e["to"])
	var b1: Vector3 = ground.stand(e["target_to"])
	var sinks: Array[float] = [a.sink, ground.sink(e["to"]), b.sink, ground.sink(e["target_to"])]
	var d: Vector3 = _flat(a1 - a0)
	var side: Vector3 = Vector3(-d.z, 0.0, d.x) * 0.30
	var tone: Color = Color(0.60, 0.86, 1.0) if a.team == "player" else Color(1.0, 0.52, 0.34)
	banner.emit("切り込み ─ 位置が入れ替わる", "", a.team == "enemy")
	await _look_at((a0 + a1) * 0.5, gen)
	await _wait(0.08, gen)
	if gen != _gen:
		return
	Sound.se("se_weapon_miss")
	_step_sound(a)
	fx.dust(a0, 8, 1.1)
	fx.dust(b0, 6, 0.9)
	a.play("walk")
	b.play("walk")
	a.tile = e["to"]
	b.tile = e["target_to"]
	var trail: Array[float] = [0.0]
	var ok: bool = await _animate(0.46, gen, func(k: float) -> void:
		var s: float = k * k * (3.0 - 2.0 * k)
		var out: Vector3 = side * sin(s * PI)
		a.position = a0.lerp(a1, s) + out
		b.position = b0.lerp(b1, s) - out
		a.sink = lerpf(sinks[0], sinks[1], s)
		b.sink = lerpf(sinks[2], sinks[3], s)
		if k - trail[0] > 0.14 and k < 0.9:
			trail[0] = k
			a.afterimage(tone, 0.26)
			stage.roofs.hurry())
	if not ok:
		return
	a.position = a1
	b.position = b1
	a.play("idle")
	b.play("idle")
	_face(a, b)
	stage.roofs.hurry()
	_step_sound(b)
	fx.dust(a1, 6, 0.9)
	fx.wave(a1, tone, 0.8, 0.32, 0.8)
	await _wait(0.30, gen)


## Driven back by the blow.
func _shove(e: Dictionary, gen: int) -> void:
	var v: Actor = actors[e["target"]]
	var from: Vector3 = v.position
	var to: Vector3 = ground.stand(e["to"])
	var s0: float = v.sink
	var s1: float = ground.sink(e["to"])
	v.tile = e["to"]
	fx.dust(from, 10, 1.2)
	var ok: bool = await _animate(0.24, gen, func(k: float) -> void:
		v.position = from.lerp(to, 1.0 - pow(1.0 - k, 2.0))
		v.sink = lerpf(s0, s1, k))
	if ok:
		stage.roofs.hurry()
		fx.dust(to, 6, 0.8)
		await _wait(0.18, gen)


# --- The captain's announced blow ------------------------------------------------------------------------------

## He raises the axe and the light turns to blood; the tiles he means stay marked until it falls.
func _threaten(e: Dictionary, gen: int) -> void:
	var v: Actor = actors[e["unit"]]
	_leave_home()
	_dark_to = 0.62
	_night = Vector3(0.46, 0.17, 0.20)
	_close_to = 0.55
	duel.emit(v, null)
	marks.focus = {"": true}
	_spotlight([v])
	if not still:
		stage.eye.smoothing = 9.0
		stage.eye.frame({"at": v.position + Vector3(0.0, 0.62, 0.0), "ppm": CLOSE_UP, "yaw": -30.0, "pitch": 22.0})
	banner.emit("奥義予告 ─ %s" % _finest(v), "axe", true)
	await _wait(0.55, gen)
	if gen != _gen:
		return
	v.play("attack")
	v.speed = 0.75
	await _wait(maxf(0.1, (v.mark("hit") - 0.32) / 0.75), gen)
	if gen != _gen:
		return
	v.speed = 0.0
	v.shown_charge = true
	Sound.se("se_dark_small")
	fx.circle(v.position, Color(1.0, 0.20, 0.12), 3.0, 0.4, 0.8, 0.5, 0.15)
	fx.pillar(v.position + Vector3(0.0, 0.0, -0.25), Color(1.0, 0.24, 0.14), 0.8, 3.0, 1.4, 0.5, 0.42)
	fx.motes(v.position, Color(1.0, 0.30, 0.18), 60, 0.7)
	fx.glow(v.chest() + Vector3(0.0, 0.8, 0.3), Color(1.0, 0.26, 0.14), 1.9, 5.0, 0.25, 0.6, 0.6)
	fx.halo(v.chest(), Color(1.0, 0.30, 0.18), 2.4, 0.6)
	_shake = 2.0
	_shake_t = 0.0
	await _wait(0.95, gen)
	if gen != _gen:
		return
	v.speed = 1.0
	v.play("idle")
	for cell: Vector2i in e["area"]:
		fx.wave(ground.center(cell), Color(1.0, 0.26, 0.14), 0.7, 0.5)
	await _wait(0.30, gen)


func _finest(v: Actor) -> String:
	return str(game.data.arts[game.state.units[v.id].ultimate.art_id]["name"])


## One leap, one blow over all the announced tiles, whoever still stands there.
func _ultimate(e: Dictionary, blows: Array, gen: int) -> void:
	var v: Actor = actors[e["unit"]]
	var mid: Vector3 = Vector3.ZERO
	for cell: Vector2i in e["area"]:
		mid += ground.center(cell)
	mid /= maxf(1.0, float((e["area"] as Array).size()))
	_leave_home()
	_dark_to = 0.72
	_night = Vector3(0.42, 0.18, 0.22)
	_close_to = 0.6
	duel.emit(v, null)
	marks.focus = {"": true}
	var lit: Array = [v]
	for s: Dictionary in blows:
		if s["kind"] == "strike":
			marks.focus[s["target"]] = true
			lit.append(actors[s["target"]])
	_spotlight(lit)
	_turn(v, mid - v.position)
	banner.emit(_finest(v), "axe", true)
	if not still:
		stage.eye.smoothing = 9.0
		stage.eye.frame({"at": (v.position * 1.6 + mid * 0.4) * 0.5 + Vector3(0.0, 0.55, 0.0), "ppm": 84.0, "yaw": -30.0, "pitch": 26.0})
	v.shown_charge = false
	v.play("attack")
	v.speed = 0.8
	Sound.se("se_combat_art")
	fx.circle(v.position, Color(1.0, 0.24, 0.12), 2.6, 0.3, 0.4, 0.3, 0.1)
	fx.motes(v.position, Color(1.0, 0.36, 0.18), 50, 0.6)
	fx.glow(v.chest() + Vector3(0.0, 0.8, 0.3), Color(1.0, 0.24, 0.10), 2.6, 5.0, 0.3, 0.3, 0.3)
	await _wait(maxf(0.1, v.mark("hit") - 0.18) / 0.8, gen)
	if gen != _gen:
		return
	v.speed = 0.0
	_ghost = {"who": v, "tone": Color(1.0, 0.36, 0.22), "t": 0.0}
	var near: Vector3 = _flat(mid - v.position) * 0.42
	if not still:
		stage.eye.smoothing = 8.0
		stage.eye.frame({"at": (v.position + mid) * 0.5 + Vector3(0.0, 1.5, 0.0), "ppm": 58.0, "yaw": -30.0, "pitch": 28.0})
	var ok: bool = await _animate(0.52, gen, func(k: float) -> void:
		v.lift = _arc(k) * 1.7
		v.shift = near * k
		if k > 0.66:
			v.speed = 1.0)
	if not ok:
		return
	_ghost = {}
	v.lift = 0.0
	Sound.se("map_gate_break")
	for cell: Vector2i in e["area"]:
		var p: Vector3 = ground.center(cell)
		_ground_burst_at(p, Color(1.0, 0.42, 0.18), 1.2)
		fx.pillar(p, Color(1.0, 0.44, 0.18), 0.5, 2.8, 0.7, 0.6, 1.2)
		fx.chips(p, 16, 1.6)
	fx.glass(mid + Vector3(0.0, 0.5, 0.0), 60, 1.5)
	fx.wave(mid, Color(1.0, 0.70, 0.40), 3.6, 0.6, 1.8)
	fx.glow(mid + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.46, 0.18), 3.2, 6.0, 0.0, 0.12, 0.8)
	_flash = 0.50
	_rays = 1.0
	_shake = 7.0
	_shake_t = 0.0
	var deaths: Array = []
	var last: Dictionary = {}
	for s: Dictionary in blows:
		if s["kind"] != "strike":
			deaths.append(s)
			continue
		var b: Actor = actors[s["target"]]
		if not bool(s["hit"]):
			marks.pop(b, "miss", "blue")
			continue
		_hit_sound(b, s)
		b.set_flash(Color(1, 1, 1, 0.95))
		marks.pop(b, str(int(s["amount"])), "red", 0.0, 0, 1.4)
		if str(s.get("break", "")) == "break":
			b.shown_broken = true
			marks.pop(b, "break", "red", 0.1, 1)
		last[b] = float(s["hp"])
	await _freeze(0.16, gen)
	if gen != _gen:
		return
	var before: Dictionary = {}
	for b: Actor in last:
		before[b] = b.shown_hp
	ok = await _animate(0.5, gen, func(k: float) -> void:
		for b: Actor in last:
			b.set_flash(Color(1.0, 0.85, 0.72, maxf(0.0, 0.9 - k * 2.4)))
			b.shown_hp = lerpf(before[b], last[b], minf(1.0, k * 1.6))
			b.shift = _flat(b.position - v.position) * 0.34 * sin(minf(1.0, k * 1.3) * PI))
	if not ok:
		return
	for b: Actor in last:
		b.shift = Vector3.ZERO
		b.shown_hp = last[b]
		b.set_flash(Color(1, 1, 1, 0))
	await _wait(0.35, gen)
	if gen != _gen:
		return
	var back: Vector3 = v.shift
	v.play("idle")
	ok = await _animate(0.26, gen, func(k: float) -> void:
		v.shift = back * (1.0 - k)
		v.lift = sin(k * PI) * 0.3)
	if not ok:
		return
	v.lift = 0.0
	v.shift = Vector3.ZERO
	for s: Dictionary in deaths:
		await _fall(actors[s["unit"]], s["kind"] == "retreat", gen)
		if gen != _gen:
			return


# --- Reinforcements ----------------------------------------------------------------------------------------------

## Where somebody will step in next: the frames light up on the floor and stay; the whole wave is shown once.
func _forewarn(list: Array, gen: int) -> void:
	var box: Rect2 = Rect2()
	var first: bool = true
	for e: Dictionary in list:
		signs.add_warning(e)
		for t: Vector2i in e["area"]:
			var p: Vector2 = Vector2(float(t.x) + 0.5, float(t.y) + 0.5)
			box = Rect2(p, Vector2.ZERO) if first else box.expand(p)
			first = false
	Sound.se("ui_danger_toggle")
	banner.emit("増援の予告　%d 部隊が次のターンに出現" % list.size(), "", true)
	_leave_home()
	if not still:
		stage.eye.smoothing = 5.0
		stage.eye.look(Vector3(box.get_center().x, 0.3, box.get_center().y), clampf(230.0 / maxf(6.0, maxf(box.size.x, box.size.y) + 3.0), 17.0, 34.0))
	for e: Dictionary in list:
		for t: Vector2i in e["area"]:
			fx.wave(ground.center(t), Color(1.0, 0.35, 0.45), 0.9, 0.6)
	await _wait(1.35, gen)


## They step out of the frames that have announced them.
func _arrive(wave: Array, units: Dictionary, gen: int) -> void:
	var new: Array[Actor] = []
	var box: Rect2 = Rect2()
	for e: Dictionary in wave:
		var a: Actor = actors[e["unit"]]
		var s: Dictionary = (units[e["unit"]] as Dictionary).duplicate(true)
		s["pos"] = e["to"]
		signs.come(e["unit"])
		a.sync(s, ground, _family(s))
		a.set_dissolve(1.0)
		a.facing_left = float((e["to"] as Vector2i).x) > 6.0
		var p: Vector2 = Vector2(a.position.x, a.position.z)
		box = Rect2(p, Vector2.ZERO) if new.is_empty() else box.expand(p)
		new.append(a)
	stage.roofs.hurry()
	_leave_home()
	if not still:
		stage.eye.smoothing = 5.0
		stage.eye.look(Vector3(box.get_center().x, 0.3, box.get_center().y), clampf(230.0 / maxf(6.0, maxf(box.size.x, box.size.y) + 3.0), 17.0, 34.0))
	await _wait(0.3, gen)
	if gen != _gen:
		return
	banner.emit("敵の増援が到着　%d 部隊" % wave.size(), "", true)
	Sound.se("map_foot_armor")
	for a: Actor in new:
		fx.dust(a.position, 14, 1.4)
		fx.wave(a.position, Color(1.0, 0.45, 0.40), 1.0, 0.5)
	var ok: bool = await _animate(0.75, gen, func(k: float) -> void:
		for a: Actor in new:
			a.set_dissolve(1.0 - k))
	if ok:
		for a: Actor in new:
			a.set_dissolve(0.0)
		await _wait(0.55, gen)


# --- The bridge, the wagons, the end ----------------------------------------------------------------------------

## The hand on the lever, the winch, and both leaves come down or stand up.
func _span(e: Dictionary, gen: int) -> void:
	var on: bool = e["down"]
	var v: Actor = actors[e["unit"]]
	var bridge: Dictionary = game.state.bridges["canal"]
	var mid: Vector3 = Vector3.ZERO
	for t: Vector2i in bridge.cells:
		mid += Vector3(float(t.x) + 0.5, 0.0, float(t.y) + 0.5) / float(bridge.cells.size())
	_leave_home()
	if not still:
		stage.eye.smoothing = 5.0
		stage.eye.look(mid + Vector3(-0.9, 0.3, 0.2), 58.0)
	_turn(v, mid - v.position)
	await _wait(0.35, gen)
	if gen != _gen:
		return
	var foe: bool = v.team == "enemy"
	banner.emit(("敵が" if foe else "") + ("跳ね橋を下ろした" if on else "跳ね橋を上げた"), "", foe)
	stage.pull(on)
	if on:                                       # the ways of the wagons change with the first movement
		ground.span(bridge.cells, str(bridge.deck), on)
	spanned.emit()
	Sound.se("map_chest_open")
	fx.dust(ground.center(bridge.lever), 6, 0.6)
	if on:                                       # whoever looks at the board sees the way open when the planks lie
		stage.bridge(true, 1.25)
		await _wait(1.02, gen)
		if gen != _gen:
			return
		Sound.se("map_barricade_break")
		for t: Vector2i in bridge.cells:
			fx.dust(Vector3(float(t.x) + 0.5, 0.06, float(t.y) + 0.5), 6, 0.9)
		stage.ripple(mid + Vector3(-0.3, -0.8, 0.4), 1.0)
		stage.ripple(mid + Vector3(0.3, -0.8, -0.5), 0.8)
		_shake = 1.8
		_shake_t = 0.0
	else:
		stage.bridge(false, 1.35)
		await _wait(1.15, gen)
	if gen != _gen:
		return
	ground.span(bridge.cells, str(bridge.deck), on)
	tiles.reseat()
	spanned.emit()
	await _wait(0.45, gen)


## Somebody beside a wagon gives it a sign.
func _tell(e: Dictionary, gen: int) -> void:
	var v: Actor = actors[e["unit"]]
	var w: Wagon = actors[e["target"]]
	var stop: bool = e["paused"]
	_turn(v, w.position - v.position)
	await _look_at(w.position, gen)
	if gen != _gen:
		return
	banner.emit("%s ─ %s" % [w.title, "待機" if stop else "進行"], "", false)
	Sound.se("ui_cancel" if stop else "ui_confirm")
	fx.wave(w.position, w.band, 1.0, 0.45)
	if not stop:
		fx.dust(w.position, 6, 0.8)
	w.waiting = stop
	await _wait(0.85, gen)


## One wagon rolls along the way the rules have chosen. Corners are rounded, the shaft follows the way.
func _drive(e: Dictionary, gen: int) -> void:
	var w: Wagon = actors[e["unit"]]
	var way: Array = e["path"]
	if way.size() < 2:
		return
	signs.leave(e["unit"])
	var line: Curve3D = Curve3D.new()
	line.bake_interval = 0.05
	for i: int in range(way.size()):
		var c: Vector3 = ground.stand(way[i])
		if i == 0 or i == way.size() - 1:
			line.add_point(c)
			continue
		var a: Vector3 = ground.stand(way[i - 1])
		var b: Vector3 = ground.stand(way[i + 1])
		if (c - a).normalized().dot((b - c).normalized()) > 0.9:
			line.add_point(c)
		else:                                    # a quarter turn from the middle of one side to the middle of the next
			var p: Vector3 = a.lerp(c, 0.56)
			var q: Vector3 = c.lerp(b, 0.44)
			line.add_point(p, Vector3.ZERO, (c - p) * 0.58)
			line.add_point(q, (c - q) * 0.58, Vector3.ZERO)
	var whole: float = line.get_baked_length()
	await _look_at(line.sample_baked(whole * 0.6), gen, way.size() > 3)
	if gen != _gen:
		return
	w.rolling = true
	var said: Array[float] = [0.0]
	var ok: bool = await _animate(whole / ROLL + 0.35, gen, func(k: float) -> void:
		var s: float = whole * _ease(k)
		var at: Vector3 = line.sample_baked(s)
		var on: Vector3 = line.sample_baked(minf(whole, s + 0.10)) - line.sample_baked(maxf(0.0, s - 0.02))
		w.position = at
		w.aim(on)
		if s - said[0] > 0.55:
			said[0] = s
			Sound.se("map_foot_horse")
			fx.dust(at, 2, 0.5))
	w.rolling = false
	if not ok:
		return
	w.tile = way[-1]
	w.position = ground.stand(w.tile)
	if e["arrived"]:
		await _load(w, gen)
	else:
		await _wait(0.12, gen)


## Starts gently and stops gently.
static func _ease(k: float) -> float:
	return k * k * (3.0 - 2.0 * k) * 0.45 + k * 0.55


## The load goes over the gangway into the ship, crate by crate, and the empty wagon leaves the board.
func _load(w: Wagon, gen: int) -> void:
	_leave_home()
	if not still:
		stage.eye.smoothing = 5.0
		stage.eye.look(w.position + Vector3(0.7, 0.3, 0.0), 50.0)
	banner.emit("%s が桟橋に到着" % w.title, "", false)
	Sound.se("ui_item_get")
	fx.circle(w.position, w.band, 1.9, 0.3, 0.9, 0.5, 0.7)
	fx.motes(w.position, w.band, 20, 0.45)
	await _wait(0.45, gen)
	if gen != _gen:
		return
	var from: Vector3 = w.position + Vector3(0.0, 0.42, 0.0)
	for i: int in range(5):
		var c: MeshInstance3D = _crate(i, w.band)
		c.position = from
		c.visible = false
		_cargo.append(c)
	var spin: float = 0.0
	var ok: bool = await _animate(1.30, gen, func(k: float) -> void:
		for i: int in range(_cargo.size()):
			var t: float = clampf((k * 1.30 - 0.17 * float(i)) / 0.60, 0.0, 1.0)
			var to: Vector3 = HOLD + Vector3(0.34 * float(i % 3) - 0.3, 0.02, 0.32 * float(i % 2) - 0.1)
			_cargo[i].visible = t > 0.0 and t < 1.0
			_cargo[i].position = from.lerp(to, t) + Vector3(0.0, 1.05 * sin(t * PI), 0.0)
			_cargo[i].rotation = Vector3(t * 2.4, spin + float(i) + t * 1.6, 0.0))
	if not ok:
		return
	_clear_cargo()
	Sound.se("map_chest_close")
	fx.dust(HOLD, 6, 0.8)
	fx.pillar(w.position, w.band, 0.52, 2.2, 0.9, 0.12, 0.6)
	fx.glow(w.chest(), w.band, 1.7, 2.8, 0.1, 0.25, 0.5)
	ok = await _animate(0.65, gen, func(k: float) -> void:
		w.set_dissolve(k)
		w.set_flash(Color(w.band, 0.5 * sin(minf(1.0, k * 2.0) * PI))))
	if ok:
		w.alive = false
		w.visible = false
		await _wait(0.25, gen)


func _crate(i: int, tone: Color) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.22, 0.18, 0.18) if i % 2 == 0 else Vector3(0.17, 0.17, 0.22)
	mi.mesh = box
	mi.material_override = _wood(Color(0.42, 0.27, 0.15))
	for side: float in [-1.0, 1.0]:                 # two straps, one in the colour of the wagon
		var strap: MeshInstance3D = MeshInstance3D.new()
		var ring: BoxMesh = BoxMesh.new()
		ring.size = Vector3(0.028, box.size.y + 0.012, box.size.z + 0.012)
		strap.mesh = ring
		strap.position.x = side * box.size.x * 0.32
		strap.material_override = _wood(tone.darkened(0.25) if side > 0.0 else Color(0.20, 0.14, 0.10))
		mi.add_child(strap)
	stage.add_child(mi)
	return mi


static func _wood(c: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 1.0
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = 0.35
	return mat


func _clear_cargo() -> void:
	for c: MeshInstance3D in _cargo:
		c.queue_free()
	_cargo.clear()


## Both loads are on board. Whoever is left of the enemy gives up the quay.
func _finale(gen: int) -> void:
	Sound.stop_bgm(1.4)
	_leave_home()
	banner.emit("護送完了 ─ 荷馬車は船へ", "", false)
	if not still:
		stage.eye.smoothing = 1.9
		stage.eye.frame(KEEP)
	for t: Vector2i in game.state.escort_goals:
		var at: Vector3 = ground.stand(t)
		fx.pillar(at, Color(1.0, 0.86, 0.52), 0.42, 3.4, 1.8, 0.2, 0.4)
	fx.circle(Vector3(23.0, ground.PIER, 8.0), Color(1.0, 0.88, 0.58), 3.0, 0.5, 1.2, 0.8, 0.8)
	var routed: Array = actors.values().filter(func(o: Actor) -> bool: return o.alive and o.team == "enemy")
	var ok: bool = await _animate(1.6, gen, func(k: float) -> void:
		for i: int in range(routed.size()):
			(routed[i] as Actor).set_dissolve(clampf(k * 1.9 - 0.06 * float(i), 0.0, 1.0)))
	if not ok:
		return
	for o: Actor in routed:
		o.alive = false
		o.visible = false
	_home = {}
	await _wait(0.4, gen)


## Twelve turns are over and the ship cannot wait any longer.
func _late(gen: int) -> void:
	Sound.stop_bgm(1.6)
	_leave_home()
	if not still:
		stage.eye.smoothing = 3.0
		stage.eye.look(Vector3(22.4, 0.4, 7.8), 34.0)
	banner.emit("時間切れ ─ 船は荷を待てない", "", true)
	Sound.se("se_ally_lost")
	await _wait(1.6, gen)


func _fall(v: Actor, retreat: bool, gen: int) -> void:
	var tone: Color = Color(0.62, 0.84, 1.0) if v.team == "player" else Color(1.0, 0.60, 0.36)
	if str(game.state.result) == "defeat" and v.id == game.state.hero_id:
		Sound.stop_bgm(1.6)
	Sound.se("se_ally_lost" if v.team == "player" else "se_unit_defeat")
	fx.motes(v.position, tone, 34, 0.3)
	fx.glow(v.chest(), tone, 1.6, 2.6, 0.1, 0.2, 0.5)
	if v is Wagon:                               # planks and dust
		Sound.stop_bgm(1.6)
		Sound.se("map_gate_break")
		fx.chips(v.position + Vector3(0.0, 0.3, 0.0), 40, 1.3)
		fx.dust(v.position, 18, 1.6)
		_shake = 3.0
		_shake_t = 0.0
	var ok: bool = await _animate(0.62, gen, func(k: float) -> void:
		v.set_dissolve(k)
		v.set_flash(Color(tone, 0.55 * sin(minf(1.0, k * 2.0) * PI))))
	if ok:
		fx.glass(v.chest(), 14, 0.7) if not retreat else fx.petals(v.chest(), 14, Vector3(0.2, 0.3, 0.2))
		v.alive = false
		v.visible = false


func won() -> bool:
	return game.state != null and str(game.state.result) == "victory"


# --- Camera -------------------------------------------------------------------------------------------------

## The free part of the screen decides whether the camera has to move at all.
func _look_at(world: Vector3, gen: int, always: bool = false) -> void:
	if not _home.is_empty():
		return
	var at: Vector2 = marks.spot(world)
	var room: Rect2 = Rect2(Vector2.ZERO, marks.size).grow_individual(-marks.size.x * 0.24, -marks.size.y * 0.24, -marks.size.x * 0.24, -marks.size.y * 0.32)
	if room.has_point(at) and not always:
		return
	stage.eye.smoothing = 7.0
	stage.eye.look(world)
	if not room.has_point(at):
		await _wait(0.26, gen)


func _leave_home() -> void:
	if _home.is_empty():
		_home = stage.eye.goal()


## Push in on the two, turn a little so that they stand side by side, let the room fall into the dark.
func _go_duel(a: Actor, b: Actor, grand: bool, gen: int, cut: bool = false, head: float = 0.0) -> void:
	var first: bool = _home.is_empty()
	_leave_home()
	_night = NIGHT
	_dark_to = 0.66 if grand else 0.42
	_close_to = 0.62 if grand else 0.34
	marks.focus = {"": true}             # the plates below show their life
	_spotlight([a, b])
	duel.emit(a, b)
	if still:
		return
	var d: Vector3 = b.position - a.position
	var gap: float = Vector2(d.x, d.z).length()
	var yaw: float = -30.0
	var best: float = -1.0
	for i: int in range(14):     # the angle from which the two stand side by side, without turning further than needed
		var y: float = -56.0 + 4.0 * float(i)
		var score: float = absf(d.x * cos(deg_to_rad(y)) - d.z * sin(deg_to_rad(y))) / maxf(gap, 0.01) - 0.0045 * absf(y + 30.0) - 0.30 * float(_in_the_way(a, b, y).size())
		if score > best:
			best = score
			yaw = y
	var ppm: float = clampf(250.0 / maxf(gap + 1.6, 2.6), 40.0, 66.0)
	_near = gap < 3.4 and absf(d.y) < 1.3
	var front: Array = _in_the_way(a, b, yaw) if _near else []
	for o: Actor in actors.values():
		o.set_thin(0.72 if front.has(o) else 0.0)
	stage.eye.smoothing = 11.0
	if _near:
		stage.eye.frame({"at": _fit(a, b, yaw, 0.42 + head), "ppm": CLOSE_UP, "yaw": yaw, "pitch": 24.0}, cut)
	else:
		stage.eye.frame({"at": (a.position + b.position) * 0.5 + Vector3(0.0, 0.52, 0.0), "ppm": ppm, "yaw": yaw, "pitch": 29.0}, cut)
	_face_on(a, b, yaw)
	if cut:
		return
	if first:
		await _wait(0.36 if not grand else 0.42, gen)
	else:
		await _wait(0.06, gen)


## Where to aim a close-up so that both pairs of feet stay above the plates and both heads below the frame.
func _fit(a: Actor, b: Actor, yaw: float, up: float) -> Vector3:
	var mid: Vector3 = (a.position + b.position) * 0.5 + Vector3(0.0, up, 0.0)
	var back: Vector3 = Vector3(sin(deg_to_rad(yaw)), 0.0, cos(deg_to_rad(yaw)))
	var low: float = -1e9
	var high: float = 1e9
	for v: Actor in [a, b]:              # metres below the middle of the picture
		var foot: float = (v.position - mid).dot(back) * sin(deg_to_rad(24.0)) - (v.position.y - mid.y) * cos(deg_to_rad(24.0))
		low = maxf(low, foot)
		high = minf(high, foot)
	var down: float = 0.0
	if high < -0.20:
		down = high + 0.20
	if low - down > 0.74:
		down = low - 0.74
	return mid - Vector3(0.0, down / cos(deg_to_rad(24.0)), 0.0)


## Bystanders who would stand between the lens and one of the two.
func _in_the_way(a: Actor, b: Actor, yaw: float) -> Array:
	var r: Vector2 = Vector2(cos(deg_to_rad(yaw)), -sin(deg_to_rad(yaw)))
	var back: Vector2 = Vector2(sin(deg_to_rad(yaw)), cos(deg_to_rad(yaw)))
	var found: Array = []
	for o: Actor in actors.values():
		if o == a or o == b or not o.alive:
			continue
		for v: Actor in [a, b]:
			var p: Vector2 = Vector2(o.position.x - v.position.x, o.position.z - v.position.z)
			if p.dot(back) > 0.15 and p.dot(back) < 2.4 and absf(p.dot(r)) < 0.62 and not found.has(o):
				found.append(o)
	return found


func _face_on(a: Actor, b: Actor, yaw: float) -> void:
	var r: Vector3 = Vector3(cos(deg_to_rad(yaw)), 0.0, -sin(deg_to_rad(yaw)))
	var across: float = (b.position - a.position).dot(r)
	if absf(across) > 0.02:
		a.facing_left = across < 0.0
		b.facing_left = across > 0.0


## Everybody who is not part of the blow follows the stage into the dark.
func _spotlight(who: Array) -> void:
	for a: Actor in actors.values():
		a.set_share(0.10 if who.has(a) else 0.78)
	stage.set_pool((who[0] as Actor).position, (who[-1] as Actor).position)


func _go_home(gen: int) -> void:
	if _home.is_empty():
		return
	_dark_to = 0.0
	_close_to = 0.0
	for o: Actor in actors.values():
		o.set_thin(0.0)
	marks.focus = {}
	duel.emit(null, null)
	if won():                            # stay at the pier; a new battle finds the way home through cancel()
		return
	stage.eye.smoothing = 7.0
	stage.eye.frame(_home)
	_home = {}
	await _wait(0.30, gen)


# --- Clock --------------------------------------------------------------------------------------------------

static func _flat(v: Vector3) -> Vector3:
	var f: Vector3 = Vector3(v.x, 0.0, v.z)
	return f.normalized() if f.length_squared() > 1e-6 else Vector3.RIGHT


func _freeze(seconds: float, gen: int) -> void:
	Engine.time_scale = 0.03
	await get_tree().create_timer(seconds / pace, true, false, true).timeout
	if gen == _gen:
		Engine.time_scale = 1.0


func _wait(seconds: float, gen: int) -> void:
	var t: float = 0.0
	while t < seconds and gen == _gen:
		await get_tree().process_frame
		t += get_process_delta_time() * _rate()


func _animate(seconds: float, gen: int, step: Callable) -> bool:
	var t: float = 0.0
	while t < seconds:
		await get_tree().process_frame
		if gen != _gen:
			return false
		t += get_process_delta_time() * _rate()
		step.call(clampf(t / seconds, 0.0, 1.0))
	return true


func _rate() -> float:
	if get_tree().paused:                # the settings are open
		return 0.0
	return pace * (1.35 if brisk else 1.0)


func _process(delta: float) -> void:
	var real: float = minf(delta / maxf(Engine.time_scale, 0.03), 0.05)
	if absf(_dark - _dark_to) > 0.002:
		_dark = lerpf(_dark, _dark_to, 1.0 - exp(-_dark_speed * real))
		if absf(_dark - _dark_to) <= 0.002:
			_dark = _dark_to
		stage.set_dusk(Vector3.ONE.lerp(_night, _dark))
		stage.set_pool_strength(minf(1.0, _dark / 0.42) * 0.80)
	if _shake > 0.05:
		_shake_t += real
		var amp: float = _shake * exp(-_shake_t * 9.0)
		stage.eye.shake = Vector2(sin(_shake_t * 71.0), cos(_shake_t * 93.0)) * amp
		if amp < 0.08:
			_shake = 0.0
			stage.eye.shake = Vector2.ZERO
		stage.eye.refresh()
	_flash = maxf(0.0, _flash - real * 5.0)
	_rays = maxf(0.0, _rays - real * 3.4)
	_close = lerpf(_close, _close_to, 1.0 - exp(-7.0 * real))
	screen.set_shader_parameter("flash", Color(1.0, 0.97, 0.90, _flash))
	screen.set_shader_parameter("rays", _rays)
	screen.set_shader_parameter("seed", floorf(_rays * 9.0))
	screen.set_shader_parameter("close_in", _close)
	if not _ghost.is_empty():
		_ghost["t"] += delta
		if _ghost["t"] > 0.045:
			_ghost["t"] = 0.0
			(_ghost["who"] as Actor).afterimage(_ghost["tone"], 0.26)
