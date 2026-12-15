class_name CodexProgress
extends RefCounted

## What the player has discovered for the codex. Towers and walls are recorded
## when first built, upgrades when first bought, enemies when first spawned.

const CATEGORIES: Array[String] = ["towers", "upgrades", "enemies"]

var _known := {"towers": {}, "upgrades": {}, "enemies": {}}


static func from_dict(data: Dictionary) -> CodexProgress:
	var codex := CodexProgress.new()
	for category in CATEGORIES:
		var ids = data.get(category, [])
		if ids is Array:
			for id in ids:
				if id is String:
					codex.record(category, id)
	return codex


func record(category: String, id: String) -> bool:
	## Returns true when this is a new discovery
	if not _known.has(category) or _known[category].has(id):
		return false
	_known[category][id] = true
	return true


func knows(category: String, id: String) -> bool:
	return _known.has(category) and _known[category].has(id)


func count(category: String) -> int:
	return _known[category].size() if _known.has(category) else 0


func to_dict() -> Dictionary:
	var data := {}
	for category in CATEGORIES:
		var ids: Array = _known[category].keys()
		ids.sort()
		data[category] = ids
	return data
