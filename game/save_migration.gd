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
## Saves also carry `"format": SaveTransfer.FORMAT`. It is an extra key that older builds
## ignore, so it did not need a new version. `migrate` keeps it.

const VERSION := 2
const BACKUP_SUFFIX := ".bak"

const _STRING_LISTS: Array[String] = ["unlocked_levels", "unlocked_chapters", "story_seen"]


## A fresh save in the current version.
static func defaults() -> Dictionary:
	return {
		"unlocked_levels": ["ch1_lv1"],
		"completed_levels": {},
		"unlocked_chapters": ["chapter_1"],
		"total_gold": 0,
		"current_faction": "",
		"codex": {},
		"talent_ranks": {},
		"story_seen": [],
		"version": VERSION,
	}


## Returns the save in the current version without changing `data`. Anything that is not
## a save gives the defaults. A save from a newer version is returned as it is.
static func migrate(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return defaults()
	var result: Dictionary = data.duplicate(true)
	if version_of(data) > VERSION:
		return result
	result.merge(known_fields(data), true)
	result["version"] = VERSION
	return result


## The fields this version understands, with safe types. Use it to read any save,
## including a newer one that `migrate` left alone.
static func known_fields(data: Dictionary) -> Dictionary:
	var fields := defaults()
	fields.erase("version")
	for key: String in fields:
		var value: Variant = data.get(key)
		if key == "total_gold":
			if value is int or value is float:
				fields[key] = int(value)
		elif typeof(value) == typeof(fields[key]):
			fields[key] = value.duplicate(true) if value is Dictionary else value
	for key: String in _STRING_LISTS:
		fields[key] = _unique_strings(fields[key])
	fields.merge(TalentProgress.from_dict(fields).to_dict(), true)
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
