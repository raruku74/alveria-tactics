class_name BattleHero
extends RefCounted

## Who a unit is on screen: names, theme colour, portraits and where the eyes are in them.
## Party members come from portraits_manifest.json; everyone else borrows a pixel sprite as the picture.

const DIR: String = "res://assets/portraits/"
const MANIFEST: String = DIR + "portraits_manifest.json"
const ENEMY_THEME: Color = Color8(104, 22, 30)

var id: String = ""
var short_name: String = ""
var full_name: String = ""
var theme: Color = ENEMY_THEME
var calm: Texture2D                ## 00_default, with mipmaps: cards and roster
var fierce: Texture2D              ## 01_serious at its own size: cut-ins
var eye_left: Vector2 = Vector2(280, 185)
var eye_right: Vector2 = Vector2(350, 185)
var chin: float = 306.0             ## picture height of the chin: head size
var hair_mid: float = 315.0        ## middle of the hair at eye level
var look: float = 1.0              ## -1 faces left, 1 faces right
var region: Rect2 = Rect2(0, 0, 683, 1024)
var pixel_art: bool = false
var flip: bool = false


static func read_manifest() -> Dictionary:
	if not FileAccess.file_exists(MANIFEST):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	return parsed.get("characters", {}) if parsed is Dictionary else {}


static func of_party(who: String, manifest: Dictionary, face: Dictionary) -> BattleHero:
	var info: Dictionary = manifest.get(who, {})
	var h: BattleHero = BattleHero.new()
	h.id = who
	h.short_name = str(info.get("short_ja", ""))
	h.full_name = str(info.get("name_ja", h.short_name))
	var rgb: Array = info.get("theme_rgb", [40, 60, 96])
	h.theme = Color8(int(rgb[0]), int(rgb[1]), int(rgb[2]))
	var files: Dictionary = info.get("expressions", {})
	h.calm = _mipmapped(_portrait(files, "default"))
	h.fierce = _portrait(files, "serious")
	if h.fierce == null:
		h.fierce = _portrait(files, "default")
	if h.fierce != null:
		h.region = Rect2(Vector2.ZERO, h.fierce.get_size())
	if face.has("left"):
		h.eye_left = Vector2(face["left"][0], face["left"][1])
		h.eye_right = Vector2(face["right"][0], face["right"][1])
		h.look = float(face.get("look", 1))
		h.chin = float(face.get("chin", h.eyes().y + 121.0))
		h.hair_mid = float(face.get("hair_mid", h.eyes().x))
	return h


## A unit without a portrait: the second attack frame of its sprite, enlarged as it is.
func use_sprite(attack: Dictionary, faces_left: bool) -> void:
	fierce = attack["tex"]
	region = Rect2(float(int(attack["first"]) + 1) * 64.0, 0, 64, 64)
	eye_left = Vector2(33.0, 21.0)
	eye_right = Vector2(38.0, 21.0)
	chin = 33.0
	hair_mid = 32.0
	pixel_art = true
	flip = faces_left
	look = -1.0 if faces_left else 1.0


func has_portrait() -> bool:
	return calm != null


## The theme colours of the manifest are deep cloth tones; light, edges and lettering need the lit version.
func glow() -> Color:
	return Color.from_hsv(theme.h, clampf(theme.s * 1.25, 0.0, 0.84), 0.88)


## Texels from the eyes to the chin: 121 for a full-size portrait.
func head() -> float:
	return chin - eyes().y


func eyes() -> Vector2:
	return (eye_left + eye_right) * 0.5


static func _portrait(files: Dictionary, expression: String) -> Texture2D:
	var path: String = DIR + str(files.get(expression, ""))
	return load(path) if files.has(expression) and ResourceLoader.exists(path) else null


## The files are imported without mipmaps, and a 683 px portrait in a 130 px box sparkles without them.
static func _mipmapped(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var img: Image = tex.get_image()
	img.decompress()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
