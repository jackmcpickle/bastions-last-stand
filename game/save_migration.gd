class_name SaveMigration
extends RefCounted

## Turns parsed save data of any known version into the current layout. Pure, apart from
## `backup`, which copies a file.
##
## Version 1 had no talents and no story flags. Version 2 adds `talent_ranks` and
## `story_seen`; the side stays in `current_faction`. Talent points are never stored: they
## are derived from `completed_levels`. Stored stars are kept as they are, so a level
## cleared at 75% or more under the old scale keeps its three stars.
##
## Version 3 keeps one campaign per side so both can be played:
## {"active_side", "campaigns": {side: campaign}, "codex", "version"}. A campaign holds
## the CAMPAIGN_KEYS fields. `campaigns` always has the active side's campaign; the "" key
## is progress made before any side was chosen and only exists while no side is active.
## The codex is shared because both sides build the same towers and meet the same enemies.
## A version 1 or 2 save becomes the campaign of its saved side, which becomes active.
##
## `best_wave` is the most waves held in Endless play, shared by both sides because talents
## never count there. A save without it has 0. Older builds ignore it, so it needed no new
## version, but they drop it when they save. `lessons_done`, the ids of the lessons won in
## Learn to play, works the same way.
##
## Saves also carry `"format": SaveTransfer.FORMAT`. It is an extra key that older builds
## ignore, so it did not need a new version. `migrate` keeps it.

const VERSION := 3
const BACKUP_SUFFIX := ".bak"
## The keys of `campaigns`: no side yet, then the two sides.
const CAMPAIGN_SIDES: Array[String] = ["", "light", "dark"]

const _STRING_LISTS: Array[String] = ["unlocked_levels", "unlocked_chapters", "story_seen"]


## A fresh save in the current version.
static func defaults() -> Dictionary:
	return {
		"active_side": "",
		"campaigns": {"": campaign_defaults()},
		"codex": {},
		"best_wave": 0,
		"lessons_done": [],
		"version": VERSION,
	}


## A side's campaign before its first battle.
static func campaign_defaults() -> Dictionary:
	return {
		"unlocked_levels": ["ch1_lv1"],
		"completed_levels": {},
		"unlocked_chapters": ["chapter_1"],
		"total_gold": 0,
		"talent_ranks": {},
		"story_seen": [],
	}


## Returns the save in the current version without changing `data`. Anything that is not
## a save gives the defaults. A save from a newer version is returned as it is.
static func migrate(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return defaults()
	var result: Dictionary = data.duplicate(true)
	if version_of(data) > VERSION:
		return result
	if version_of(data) < 3:
		result = single_side(data)
	result.merge(known_fields(result), true)
	result["version"] = VERSION
	return result


## A version 1 or 2 save, which holds one side's progress, in the version 3 layout. The
## saved side becomes the active one; the other side has not started.
static func single_side(data: Dictionary) -> Dictionary:
	var side: Variant = data.get("current_faction")
	if not (side is String and side in CAMPAIGN_SIDES):
		side = ""
	var result: Dictionary = data.duplicate(true)
	var campaign := {}
	for key: String in campaign_defaults():
		if result.has(key):
			campaign[key] = result[key]
			result.erase(key)
	result.erase("current_faction")
	result["active_side"] = side
	result["campaigns"] = {side: campaign}
	return result


## The fields this version understands, with safe types. Use it to read any save,
## including a newer one that `migrate` left alone.
static func known_fields(data: Dictionary) -> Dictionary:
	var side: Variant = data.get("active_side")
	if not (side is String and side in CAMPAIGN_SIDES):
		side = ""
	var codex: Variant = data.get("codex")
	var best: Variant = data.get("best_wave")
	var lessons: Variant = data.get("lessons_done")
	var saved: Variant = data.get("campaigns")
	var campaigns := {}
	for each: String in CAMPAIGN_SIDES:
		var campaign: Variant = saved.get(each) if saved is Dictionary else null
		if campaign is Dictionary and (each != "" or side == ""):
			campaigns[each] = campaign_fields(campaign, each)
	if side not in campaigns:
		campaigns[side] = campaign_defaults()
	return {
		"active_side": side,
		"campaigns": campaigns,
		"codex": codex.duplicate(true) if codex is Dictionary else {},
		"best_wave": maxi(int(best), 0) if best is int or best is float else 0,
		"lessons_done": _unique_strings(lessons) if lessons is Array else [],
	}


## One side's campaign with safe types. Ranks of the other side are dropped.
static func campaign_fields(data: Dictionary, side: String) -> Dictionary:
	var fields := campaign_defaults()
	for key: String in fields:
		var value: Variant = data.get(key)
		if key == "total_gold":
			if value is int or value is float:
				fields[key] = int(value)
		elif typeof(value) == typeof(fields[key]):
			fields[key] = value.duplicate(true) if value is Dictionary else value
	for key: String in _STRING_LISTS:
		fields[key] = _unique_strings(fields[key])
	var talents := TalentProgress.from_dict(
		{"current_faction": side, "talent_ranks": fields.talent_ranks}
	)
	fields.talent_ranks = talents.ranks()
	return fields


## The save's version. A missing or unreadable version is version 1.
static func version_of(data: Dictionary) -> int:
	var version: Variant = data.get("version")
	if (version is int or version is float) and version >= 1:
		return int(version)
	return 1


## True when writing over the parsed file would lose data: it is not a save, or it comes
## from a newer version.
static func needs_backup(data: Variant) -> bool:
	return not data is Dictionary or version_of(data) > VERSION


## Copies the file to `path` + ".bak", replacing an older backup.
static func backup(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.copy_absolute(path, path + BACKUP_SUFFIX) == OK


static func _unique_strings(values: Array) -> Array:
	var strings := []
	for value: Variant in values:
		if value is String and value not in strings:
			strings.append(value)
	return strings
