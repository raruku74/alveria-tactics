extends RefCounted
## What the player can set in the game: lines of the 3D world, frame cap, light mode, volumes, pace. Kept in user://.
## A phone starts at 900 lines and 60 frames; --mobile-test makes a PC take exactly the phone's path.

const PATH: String = "user://map_v8_hd2d_options.cfg"
const LINES: PackedInt32Array = [1080, 900, 720]
const FPS: PackedInt32Array = [60, 120]

static var mobile: bool = false
static var lines: int = 1080
static var fps: int = 60
static var low: bool = false
static var brisk: bool = false
static var auto_end: bool = true      ## the turn ends by itself once everybody has acted
static var bgm: float = 0.8
static var se: float = 0.8
static var conquest: bool = true      ## which battle: the hard one (units_map_v8_conquest.json) or the usual one
static var keep: bool = true           ## checks and captures never touch the player's file


static func open() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args() + OS.get_cmdline_args()
	mobile = OS.has_feature("mobile") or "--mobile-test" in args
	lines = 900 if mobile else 1080
	fps = 60
	low = false
	brisk = false
	auto_end = true
	bgm = 0.8
	se = 0.8
	conquest = keep                     # checks play the usual battle unless they ask for the other one
	if not keep:
		_named(args)
		for a: String in args:             # captures and measurements set the picture on the command line
			if a.begins_with("--lines="):
				lines = int(a.get_slice("=", 1))
		low = "--low" in args
		return
	var f: ConfigFile = ConfigFile.new()
	if f.load(PATH) != OK:
		_named(args)
		return
	var part: String = "phone" if mobile else "pc"
	var l: int = int(f.get_value(part, "lines", lines))
	lines = l if l in LINES else lines
	var c: int = int(f.get_value(part, "fps", fps))
	fps = c if c in FPS else fps
	low = f.get_value(part, "low", low) == true
	brisk = f.get_value(part, "brisk", brisk) == true
	auto_end = f.get_value(part, "auto_end", auto_end) == true
	bgm = clampf(float(f.get_value(part, "bgm", bgm)), 0.0, 1.0)
	se = clampf(float(f.get_value(part, "se", se)), 0.0, 1.0)
	conquest = f.get_value("battle", "conquest", conquest) == true
	_named(args)


## A battle named on the command line is the one that starts.
static func _named(args: PackedStringArray) -> void:
	if "--conquest" in args:
		conquest = true
	elif "--normal" in args:
		conquest = false


## Lines of the 3D world as it is drawn: light mode never draws more than 720.
static func drawn_lines() -> int:
	return mini(lines, 720) if low else lines


static func save() -> void:
	if not keep:
		return
	var f: ConfigFile = ConfigFile.new()
	f.load(PATH)                       # the other device's half stays as it is
	var part: String = "phone" if mobile else "pc"
	for pair: Array in [["lines", lines], ["fps", fps], ["low", low], ["brisk", brisk], ["auto_end", auto_end], ["bgm", bgm], ["se", se]]:
		f.set_value(part, pair[0], pair[1])
	f.set_value("battle", "conquest", conquest)
	if f.save(PATH) != OK:
		push_warning("設定を保存できませんでした")
