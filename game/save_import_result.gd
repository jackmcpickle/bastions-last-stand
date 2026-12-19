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
## False for a code from before version 3, which holds one side and leaves the other alone.
var whole_save := true


func ok() -> bool:
	return problem == SaveTransfer.Problem.NONE and not data.is_empty()


## The sentence shown to the player.
func message() -> String:
	var text: String = MESSAGES[problem]
	return text % detail if problem == SaveTransfer.Problem.INVALID else text


## The active side: "light", "dark" or "" for a save that has not picked a side.
func side() -> String:
	return data.get("active_side", "")


## The sides with a campaign in the code, Light first.
func sides() -> Array[String]:
	var started: Array[String] = []
	for each: String in TalentTable.SIDES:
		if data.get("campaigns", {}).has(each):
			started.append(each)
	return started


func levels_cleared(of_side: String) -> int:
	return TalentProgress.cleared(_campaign(of_side).get("completed_levels", {}))


func talent_points(of_side: String) -> int:
	return TalentProgress.earned(_campaign(of_side).get("completed_levels", {}))


func _campaign(of_side: String) -> Dictionary:
	return data.get("campaigns", {}).get(of_side, {})
