class_name CallButton
extends RefCounted

## "Call wave 5  +12 g": sends the next wave while the last enemies of this one still fight.
## Only shown while EarlyCall allows it. It stands under the launch button, or on a tall
## screen in half of the settings button's row.

const TALL := Rect2(446, 824, 334, 74)
const TALL_SETTINGS := Vector2(334, 680)  # Settings width beside this button and alone

var button: Button
var _battle: BattleScreen


static func adopt(battle: BattleScreen) -> CallButton:
	var made := CallButton.new()
	made._battle = battle
	made.button = battle._button(Vector2.ZERO, 230, "", made.press)
	made.button.tooltip_text = "Fight the next wave at once for extra gold.\nKey  N"
	return made


func press() -> void:
	if _battle.paused or _battle.ended or _battle.leave_dialog.visible:
		return
	if EarlyCall.call_wave(_battle.game_state):
		_battle._cue("start")
		_battle._refresh()


func covers(point: Vector2) -> bool:
	return button.visible and button.get_rect().has_point(point)


## The bonus grows with every kill, so this runs every tick of a wave.
func refresh() -> void:
	var state := _battle.game_state
	button.visible = not _battle.ended and not _battle.paused and EarlyCall.can_call(state)
	if button.visible:
		button.text = "Call wave %d   +%d g" % [state.current_wave + 1, EarlyCall.bonus(state)]
	if _battle.portrait:
		_battle.pause_button.size.x = TALL_SETTINGS.x if button.visible else TALL_SETTINGS.y


func layout_tall() -> void:
	button.position = TALL.position
	button.size = TALL.size
	button.add_theme_font_size_override("font_size", 22)
