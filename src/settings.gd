extends RefCounted
## Remembers the menu choices between sessions (user:// works in the browser via IndexedDB).
const PATH := "user://settings.cfg"
const LEVELS := ["easy", "medium", "hard"]
const POINTS := [7, 11, 21]
const VENUES := ["gym", "arena"]

## Pure validation so a corrupted/edited file can never put the game in a bad state.
static func sanitize(level: Variant, points: Variant, venue: Variant, assist: Variant = null) -> Dictionary:
	return {
		"level": level if level is String and level in LEVELS else "medium",
		"points": points if points is int and points in POINTS else 11,
		"venue": venue if venue is String and venue in VENUES else "gym",
		"assist": assist if assist is bool else true,
	}

static func load_prefs() -> Dictionary:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return sanitize(null, null, null)
	return sanitize(cf.get_value("menu", "level", null), cf.get_value("menu", "points", null),
		cf.get_value("menu", "venue", null), cf.get_value("menu", "assist", null))

static func save_prefs(level: String, points: int, venue: String, assist := true) -> void:
	var cf := ConfigFile.new()
	cf.set_value("menu", "level", level)
	cf.set_value("menu", "points", points)
	cf.set_value("menu", "venue", venue)
	cf.set_value("menu", "assist", assist)
	cf.save(PATH)
