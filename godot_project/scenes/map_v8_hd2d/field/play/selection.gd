extends "res://scenes/battle_prototype/battle_selection.gd"
## The shared selection with a weapon that is only tried on. Until the wait is confirmed the choice lives here and nowhere else:
## going back drops it together with the walk, and the rules, the history and the turns back never hear of it.

const KEEP: int = -1                     ## nothing was chosen: a wait leaves the bag as it is

var gear: int = KEEP                     ## what the wait will put on: a place in the bag, Battle.UNEQUIP or KEEP


func reset() -> void:
	super()
	gear = KEEP


## The place in the bag that counts as worn right now. Below zero: empty hands.
func hand() -> int:
	return gear if gear != KEEP or unit == null else unit.equipped


## Tries something on. Choosing what is really worn takes the trial back. False: the rules would not allow it.
func wear(what: int) -> bool:
	if not actionable():
		return false
	var wanted: int = KEEP if what == unit.equipped or what == Battle.UNEQUIP and unit.equipped < 0 else what
	var at: Vector2i = destination if destination != Grid.NONE else unit.pos
	if game.preview(unit.id, at, Grid.NONE, wanted).is_empty():
		return false
	gear = wanted
	slot = hand()
	art = ""
	_refresh_preview()
	return true


func pick(pos: Vector2i) -> bool:
	var done: bool = super(pos)
	_settle()
	return done


func _refresh_preview() -> void:
	super()
	_settle()


## A wait never carries the weapon that was only looked at in a forecast: it puts on what was chosen, or nothing new.
func _settle() -> void:
	if actionable() and destination != Grid.NONE and (pending.is_empty() or pending.kind == "wait"):
		pending = game.preview(unit.id, destination, Grid.NONE, gear)


## Nothing but the wait itself is left to confirm after something was tried on before walking.
func waits() -> bool:
	return pending.get("kind", "") == "wait" or actionable() and gear != KEEP and pending.is_empty()


func confirm() -> bool:
	if actionable() and gear != KEEP and pending.is_empty():
		pick(unit.pos)
	return super()


func back() -> void:
	if pending.get("kind", "") == "wait":
		gear = KEEP
	if unit != null:
		slot = hand()                        # the weapon of a forecast that was put away is not in hand any more
		art = ""
	super()
