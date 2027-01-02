class_name CallButton
extends RefCounted

## "Call wave 5  +12 g": sends the next wave while the last enemies of this one still fight.
## During a break the launch button counts down to that wave and does the same (RoundBreak).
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
	if RoundBreak.running(_battle.game_state):
		_battle.press_launch()
	elif EarlyCall.call_wave(_battle.game_state):
		_battle._cue("start")
		_battle._refresh()


## The launch button is about to do something else: forget a press that is still held, which
## would act on release, and ignore new ones for a moment.
func drop_press() -> void:
	_battle.input_grace.restart()
	_battle.launch.disabled = true  # Godot lets go of a held button when it is disabled
	_battle.launch.disabled = false


## Names what the launch button does now: start a wave, pause it or leave the result.
func label_launch() -> void:
	var launch := _battle.launch
	var fighting := _battle.game_state.wave_in_progress and not _battle.ended
	launch.text = launch_text()
	launch.icon = UiGlyphs.icon("play")
	if _battle.ended:
		launch.text = "Next level" if _battle.following else "Retry"
		if _battle.coach:
			launch.text = _battle.coach.onward_text()
		launch.icon = null
	elif fighting:
		launch.text = "Resume" if _battle.paused else "Pause"
		launch.icon = UiGlyphs.icon("play" if _battle.paused else "pause")
	launch.get_theme_stylebox("normal").bg_color = Color("995836" if fighting else "197368")


## What the launch button says between waves
func launch_text() -> String:
	var state := _battle.game_state
	if not RoundBreak.running(state):
		return "Start wave %d" % (state.current_wave + 1)
	var words := "Next in %d s" % RoundBreak.seconds_left(state)
	var gold := RoundBreak.bonus(state)
	return words + "  +%d g" % gold if gold > 0 else words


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
