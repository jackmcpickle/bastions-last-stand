class_name CastleTalents
extends RefCounted

## Tapping the castle in a campaign battle opens the talents. Talents apply when a battle
## starts, so the castle opens them only while no progress would be lost: before the first
## wave with nothing built, or once the battle has ended. Back on the talents screen
## returns to the battle the launch button offers, the next level after a win.

const TALENTS_SCENE := "res://ui/screens/talents.tscn"

## Tests set this to see where the battle sends the player without changing scene.
var navigate := Callable()
var _battle: BattleScreen


func _init(screen: BattleScreen) -> void:
	_battle = screen


func can_open() -> bool:
	return _battle.level != null and (_battle.ended or _battle.untouched())


## Opens the talents, or says above the castle when it will.
func tap() -> void:
	if _battle.paused or _battle.leave_dialog.visible:
		return
	if not can_open():
		var reason := "Endless play teaches a talent every 5 waves"
		if _battle.coach:
			reason = "Talents come with the campaign"
		elif _battle.level:
			reason = "Change talents before wave 1 or after the battle"
		_battle.wheel.note(_center(), reason)
		return
	if _battle.ended and _battle.following:
		ProgressionManager.current_level = _battle.following
	ProgressionManager.talents_from_battle = true
	SceneManager.go_to(ComicLibrary.route(_battle.comic, TALENTS_SCENE), navigate)


## A press on the castle tile, for the ended board, which no longer passes input on
func pressed(event: InputEvent) -> bool:
	if event.device == InputEvent.DEVICE_ID_EMULATION or not event.is_pressed():
		return false
	var press: bool = (
		event is InputEventScreenTouch
		or event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	)
	return press and _battle.camera.tile_at(event.position) == _battle.game_state.shrine.position


## The end banner's line, naming any points left to spend
func prompt() -> String:
	var unspent := ProgressionManager.talent_points_available()
	if unspent <= 0:
		return "Tap the castle to change talents"
	return "Tap the castle to spend %s on talents" % TalentText.points(unspent)


## Points to spend while the castle can still open the talents before this battle
func waiting() -> bool:
	return not _battle.ended and can_open() and ProgressionManager.talent_points_available() > 0


func _center() -> Vector2:
	return _battle.camera.center(_battle.game_state.shrine.position)
