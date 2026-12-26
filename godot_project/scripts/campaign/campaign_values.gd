extends RefCounted
## JSON 由来の整数を正規化。64 bit の乱数状態は別途十進文字列で扱う。

const LIMIT := 9007199254740991


static func parse_object(text: String) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(text) != OK or not parser.data is Dictionary:
		return {}
	return _normalize(parser.data)


static func read_object(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	return parse_object(file.get_as_text()) if file else {}


static func _normalize(value: Variant) -> Variant:
	if value is Dictionary:
		for key: String in value:
			value[key] = _normalize(value[key])
	elif value is Array:
		for i: int in value.size():
			value[i] = _normalize(value[i])
	elif value is float and absf(value) <= LIMIT and floorf(value) == value:
		return int(value)
	return value


static func number(value: Variant, low: int = 0, high: int = LIMIT) -> bool:
	return value is int and value >= low and value <= high


static func identifier(value: Variant) -> bool:
	return value is String and not value.strip_edges().is_empty()


static func ids(value: Variant, allowed: Variant = null) -> bool:
	if not value is Array:
		return false
	var seen: Dictionary = {}
	for key: Variant in value:
		if not identifier(key) or seen.has(key) or (allowed != null and not key in allowed):
			return false
		seen[key] = true
	return true


static func integers(value: Variant, low: int = 0, high: int = LIMIT) -> bool:
	if not value is Dictionary:
		return false
	for key: Variant in value:
		if not identifier(key) or not number(value[key], low, high):
			return false
	return true
