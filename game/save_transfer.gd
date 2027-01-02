class_name SaveTransfer
extends RefCounted

## Save codes a player can copy, email or paste on another device. Pure: no files, no
## autoloads.
##
## A code is PREFIX followed by base64 of a JSON envelope:
## {"format", "version", "exported_at_game_version", "checksum", "data"}. `data` is the
## dictionary the save file holds and `checksum` is the first 16 hex digits of the SHA-256
## of `data` written as sorted JSON with whole numbers as ints. `import_code` checks the
## code, refuses newer versions, migrates older ones and rejects impossible progress, so a
## result that is `ok()` can be applied as it is.
##
## A version 3 code carries both sides' campaigns and the active side. A code from
## version 1 or 2 holds one side; its result is not a `whole_save`.

enum Problem {
	NONE, NOT_A_CODE, CORRUPT, NEWER_VERSION, MISSING_DATA, INVALID, BACKUP_FAILED, SAVE_FAILED
}

const FORMAT := "bastions-last-stand-save"
const PREFIX := "BLS1:"
## Importing copies the current save to its path + this suffix first.
const BACKUP_SUFFIX := ".before-import"
## Fields every campaign has: the top level of a version 1 or 2 code, or each campaign of
## a version 3 code. A code without them holds no progress.
const REQUIRED: Array[String] = [
	"unlocked_levels", "completed_levels", "unlocked_chapters", "total_gold"
]


## The code for `data`, the dictionary ProgressionManager saves. The same data always
## gives the same code.
static func export_code(data: Dictionary) -> String:
	var clean: Dictionary = canonical(data)
	var envelope := {
		"format": FORMAT,
		"version": SaveMigration.VERSION,
		"exported_at_game_version": game_version(),
		"checksum": checksum(clean),
		"data": clean,
	}
	return PREFIX + Marshalls.utf8_to_base64(JSON.stringify(envelope))


## Reads a pasted code. Whitespace anywhere in it is ignored. On any problem the result
## holds no data, so nothing can be partly applied.
static func import_code(code: String) -> SaveImportResult:
	var result := SaveImportResult.new()
	var envelope: Variant = _envelope_of(RegEx.create_from_string("\\s+").sub(code, "", true))
	if envelope is int:
		result.problem = envelope
		return result
	result.problem = _envelope_problem(envelope)
	if result.problem != Problem.NONE:
		return result
	var data: Dictionary = canonical(envelope.data)
	result.detail = _impossible(data)
	if result.detail != "":
		result.problem = Problem.INVALID
		return result
	result.data = SaveMigration.migrate(data)
	result.data.format = FORMAT
	result.whole_save = SaveMigration.version_of(data) >= 3
	return result


static func checksum(data: Dictionary) -> String:
	return JSON.stringify(canonical(data)).sha256_text().left(16)


## A deep copy with whole floats turned into ints, as JSON reads every number as a float.
static func canonical(value: Variant) -> Variant:
	if value is float and is_finite(value) and value == floorf(value) and absf(value) < 1e15:
		return int(value)
	if value is Dictionary:
		var copy := {}
		for key: Variant in value:
			copy[key] = canonical(value[key])
		return copy
	if value is Array:
		var items := []
		for item: Variant in value:
			items.append(canonical(item))
		return items
	return value


## The game's version from the project settings, or "dev" when none is set.
static func game_version() -> String:
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	return version if version != "" else "dev"


# The parsed envelope, or a Problem
static func _envelope_of(text: String) -> Variant:
	if not text.begins_with(PREFIX):
		var newer := RegEx.create_from_string("^BLS(\\d+):").search(text)
		return (
			Problem.NEWER_VERSION if newer and int(newer.get_string(1)) > 1 else Problem.NOT_A_CODE
		)
	var body := text.substr(PREFIX.length())
	var base64 := RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$")
	if body.length() % 4 != 0 or not base64.search(body):
		return Problem.CORRUPT
	var bytes := Marshalls.base64_to_raw(body)
	var json := JSON.new()
	# Export writes UTF-8, so read UTF-8; bytes that do not survive a round trip are not text
	var text_body := bytes.get_string_from_utf8()
	if bytes.is_empty() or _has_nul(bytes) or text_body.to_utf8_buffer() != bytes:
		return Problem.CORRUPT
	if json.parse(text_body):
		return Problem.CORRUPT
	var format: Variant = json.data.get("format") if json.data is Dictionary else null
	return json.data if format is String and format == FORMAT else Problem.NOT_A_CODE


static func _envelope_problem(envelope: Dictionary) -> Problem:
	var data: Variant = envelope.get("data")
	if _is_newer(envelope) or (data is Dictionary and _is_newer(data)):
		return Problem.NEWER_VERSION
	if not data is Dictionary or _campaigns_of(data).is_empty():
		return Problem.MISSING_DATA
	for campaign: Variant in _campaigns_of(data).values():
		if not campaign is Dictionary or REQUIRED.any(_missing.bind(campaign)):
			return Problem.MISSING_DATA
	var stored: Variant = envelope.get("checksum")
	if not (stored is String and stored == checksum(data)):
		return Problem.CORRUPT
	return Problem.NONE


static func _missing(key: String, campaign: Dictionary) -> bool:
	return key not in campaign


static func _is_newer(data: Dictionary) -> bool:
	return SaveMigration.version_of(data) > SaveMigration.VERSION


static func _has_nul(bytes: PackedByteArray) -> bool:
	return bytes.has(0)


# The campaigns in a code: side -> campaign. Version 1 and 2 codes hold one at the top.
static func _campaigns_of(data: Dictionary) -> Dictionary:
	if SaveMigration.version_of(data) < 3:
		return {data.get("current_faction", ""): data}
	var campaigns: Variant = data.get("campaigns")
	return campaigns if campaigns is Dictionary else {}


# The first impossible thing in the save, worded for the player, or ""
static func _impossible(data: Dictionary) -> String:
	var found: Array[String] = []
	var active: Variant = data.get("active_side", "")
	if not (active is String and active in SaveMigration.CAMPAIGN_SIDES):
		found.append("an unknown side")
	if not _is_codex(data.get("codex", {})):
		found.append("a damaged codex")
	var best: Variant = data.get("best_wave", 0)
	if not best is int or best < 0:
		found.append("an impossible best wave")
	if not _is_string_list(data.get("lessons_done", [])):
		found.append("damaged lesson progress")
	var campaigns := _campaigns_of(data)
	for key: Variant in campaigns:
		var side: String = key if key is String and key in SaveMigration.CAMPAIGN_SIDES else ""
		if side != key:
			found.append("an unknown side")
		found.append_array(_campaign_problems(campaigns[key], side))
	if SaveMigration.version_of(data) >= 3 and active is String and active not in campaigns:
		found.append("no progress for the active side")
	return found[0] if not found.is_empty() else ""


static func _campaign_problems(data: Dictionary, side: String) -> Array[String]:
	var found: Array[String] = []
	var gold: Variant = data.get("total_gold")
	if not gold is int:
		found.append("gold that is not a whole number")
	elif gold < 0:
		found.append("negative gold")
	for key: String in ["unlocked_levels", "unlocked_chapters"]:
		if not _is_string_list(data[key]):
			found.append("a damaged level list")
	if not _is_string_list(data.get("story_seen", [])):
		found.append("damaged story progress")
	if not _are_bands(data.completed_levels):
		found.append("an impossible star rating")
	found.append_array(_talent_problems(data.get("talent_ranks", {}), side, data))
	return found


static func _talent_problems(ranks: Variant, side: String, data: Dictionary) -> Array[String]:
	if not ranks is Dictionary:
		return ["damaged talent ranks"]
	for talent_id: Variant in ranks:
		var problem := _rank_problem(talent_id, ranks[talent_id], side)
		if problem != "":
			return [problem]
	var levels: Variant = data.completed_levels
	var earned := TalentProgress.earned(levels) if levels is Dictionary else 0
	if Talents.spent(ranks) > earned:
		return ["more talent points spent than earned"]
	return []


static func _rank_problem(talent_id: Variant, rank: Variant, side: String) -> String:
	if not (talent_id is String and TalentTable.TALENTS.has(talent_id)):
		return "an unknown talent"
	if Talents.side_of(talent_id) != side:
		return "a talent from the other side"
	if not rank is int or rank < 1:
		return "a talent rank below 1"
	if rank > TalentTable.COSTS.size():
		return "a talent rank above %d" % TalentTable.COSTS.size()
	return ""


static func _is_string_list(value: Variant) -> bool:
	return value is Array and value.all(func(item: Variant) -> bool: return item is String)


static func _is_codex(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	return value.values().all(_is_string_list)


static func _are_bands(levels: Variant) -> bool:
	if not levels is Dictionary:
		return false
	for results: Variant in levels.values():
		if not results is Dictionary:
			return false
		for band: Variant in results.values():
			if not (band is int and band >= 0 and band <= TalentProgress.MAX_BAND):
				return false
	return true
