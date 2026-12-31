class_name EndlessRun
extends RefCounted

## Counts the waves held in one Endless battle and keeps the player's best.
##
## A wave counts once every enemy of the round is gone, so calling waves early never adds to
## the count. The best is saved after each wave: leaving or losing the app keeps it.

var held := 0
var _best_before := ProgressionManager.best_wave


func hold(wave: int) -> void:
	held = wave
	if held > ProgressionManager.best_wave:
		ProgressionManager.best_wave = held
		ProgressionManager.save_progression()


func text() -> String:
	return "You held %d wave%s" % [held, "" if held == 1 else "s"]


func best_text() -> String:
	if held > _best_before:
		return "New best!"
	return "Best: %d" % ProgressionManager.best_wave if ProgressionManager.best_wave else ""
