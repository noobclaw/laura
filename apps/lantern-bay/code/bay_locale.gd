extends RefCounted

static var cache: Dictionary = {}

static func choices() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/locales.json"))

static func normalize(code: String) -> String:
	var value := code.replace("-", "_")
	if value.begins_with("zh"):
		return "zh_TW" if "TW" in value or "HK" in value or "Hant" in value else "zh"
	if value.begins_with("pt"): return "pt_BR"
	var short := value.get_slice("_",0)
	for option in choices():
		if option.id == short: return short
	return "en"

static func face(code: String) -> Font:
	var key := normalize(code)
	if cache.has(key): return cache[key]
	var paths: Array = ["BayText", "BayJP", "BayKR", "BayTC"]
	var preferred: String = {"ja":"BayJP", "ko":"BayKR", "zh_TW":"BayTC"}.get(key, "BayText")
	var result := FontVariation.new()
	result.base_font = load("res://assets/fonts/"+preferred+".ttf")
	for name in paths:
		if name != preferred: result.fallbacks.append(load("res://assets/fonts/"+name+".ttf"))
	cache[key] = result
	return result
