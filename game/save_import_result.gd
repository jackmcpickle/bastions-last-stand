class_name SaveImportResult
extends RefCounted

## What reading a save code gave: progress that is safe to apply, or the reason it was
## refused. `data` is empty unless `ok()`.

## The sentence shown to the player for each SaveTransfer.Problem. INVALID adds `detail`.
const MESSAGES := {
	SaveTransfer.Problem.NONE: "Save code is ready to import.",
	SaveTransfer.Problem.NOT_A_CODE:
	"That is not a Bastion’s Last Stand save code. Save codes start with BLS1:",
	SaveTransfer.Problem.CORRUPT:
	"This save code is damaged or incomplete. Copy the whole code and try again.",
	SaveTransfer.Problem.NEWER_VERSION:
	"This save code was made by a newer version of the game. Update the game first.",
	SaveTransfer.Problem.MISSING_DATA: "This save code has no progress in it.",
	SaveTransfer.Problem.INVALID: "This save code holds impossible progress: %s.",
	SaveTransfer.Problem.BACKUP_FAILED:
	"Your current progress could not be backed up, so nothing was changed.",
	SaveTransfer.Problem.SAVE_FAILED:
	"The imported progress could not be saved, so nothing was changed.",
}

var problem := SaveTransfer.Problem.NONE
## The save in the current version, ready to apply.
var data := {}
## For an invalid save, the first impossible thing in it.
var detail := ""


func ok() -> bool:
	return problem == SaveTransfer.Problem.NONE and not data.is_empty()


## The sentence shown to the player.
func message() -> String:
	var text: String = MESSAGES[problem]
	return text % detail if problem == SaveTransfer.Problem.INVALID else text


## "light", "dark" or "" for a save that has not picked a side.
func side() -> String:
	return data.get("current_faction", "")


func levels_cleared() -> int:
	var count := 0
	for results: Dictionary in data.get("completed_levels", {}).values():
		if results.values().any(func(band: int) -> bool: return band > 0):
			count += 1
	return count


func talent_points() -> int:
	return TalentProgress.earned(data.get("completed_levels", {}))
