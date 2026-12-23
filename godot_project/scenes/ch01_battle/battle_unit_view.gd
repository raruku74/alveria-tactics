class_name BattleUnitView
extends DioramaUnitSprite

## One battle unit on the board: the pixel sprite plus the values its markers show.
## `shown_*` follows the animation; the rules engine is never written to.

const SHEETS: String = "res://scenes/ch01_battle/sprites/"
const HERO_SHADER: Shader = preload("res://scenes/ch01_battle/sprites/hero_sprite.gdshader")  ## keeps the drawn colours
const ALLY_TONE: Color = Color(0.42, 0.74, 1.0, 0.62)
const ENEMY_TONE: Color = Color(1.0, 0.36, 0.30, 0.62)

var id: String
var team: String
var title: String
var family: String = ""
var squad: String = ""
var hero: BattleHero
var official: PackedStringArray = PackedStringArray()  ## clips that play production sheets
var is_boss: bool = false
var tile: Vector2i
var max_hp: int = 1
var shown_hp: float = 1.0
var max_shields: int = 0
var shown_shields: int = 0
var shown_broken: bool = false
var shown_acted: bool = false
var alive: bool = true


## `who` is null for units that are not in the portrait manifest.
func bind(unit: RefCounted, cast: Dictionary, squads: Dictionary, placer: DioramaPropPlacer, who: BattleHero) -> void:
	id = unit.id
	name = id.to_pascal_case()
	team = unit.team
	title = str(unit.title).replace("(仮)", "")
	squad = str(squads.get(unit.squad, ""))
	max_hp = int(unit.stats.hp)
	max_shields = unit.max_shields
	is_boss = max_shields > 0
	var art: Dictionary = BattleSpriteBank.load_character(who.id, self) if who != null else {}
	var produced: bool = not art.is_empty()
	if produced:
		official = art["official"]
	setup(art["clips"] if produced else _stand_in_clips(cast["sheet"]), art["feet"] if produced else 4.0,
		ALLY_TONE if team == "player" else ENEMY_TONE, placer, float(cast.get("self_fill", 0.24 if produced else 0.17)), 0.80 if is_boss else 0.62)
	if produced:
		_mat.shader = HERO_SHADER
	hero = who if who != null else BattleHero.new()
	if hero.fierce == null:
		hero.short_name = title
		hero.full_name = title
		hero.use_sprite(clips["attack"], team != "player")
	_time = float(hash(id) % 100) * 0.01  # nobody breathes in step
	facing_left = team == "player"  # the two sides face each other across the bridge


## Generated sheets: idle x 4, walk x 4, attack x 4 in one row.
static func _stand_in_clips(sheet: String) -> Dictionary:
	var tex: Texture2D = load(SHEETS + sheet + ".png")
	var nrm: Texture2D = load(SHEETS + sheet + "_n.png")
	var out: Dictionary = {}
	for c: Array in [["idle", 0, 3.4, true], ["walk", 4, 7.0, true], ["attack", 8, 8.0, false]]:
		out[c[0]] = {"tex": tex, "normal": nrm, "cells": 12, "first": c[1], "count": 4, "fps": c[2], "loop": c[3], "hit": 2}
	return out


## Jumps to the state of a snapshot entry without any animation.
func sync(state: Dictionary, map: DioramaMapData, weapon_family: String) -> void:
	tile = state["pos"]
	alive = str(state["lost"]) == "" and int(state["hp"]) > 0
	visible = alive
	position = DioramaTileSurface.stand_point(map, tile)
	shown_hp = float(state["hp"])
	shown_shields = int(state["shields"])
	shown_broken = int(state["broken"]) > 0
	shown_acted = bool(state["acted"]) and team == "player"
	family = weapon_family
	set_spent(shown_acted)
	set_flash(Color(1, 1, 1, 0))
	set_nudge(Vector2.ZERO)
	set_dissolve(0.0)
	if clip != "idle":
		play("idle", _time)
	speed = 1.0
