class_name ResumeCard
extends ColorRect

## Asks a player who opens a level with an unfinished battle whether to go on with it. It
## covers the whole screen, so nothing behind it can be built or started meanwhile. Its parent
## is the BattleKeeper, which draws nothing, so it does not move with the upright board.

const PANEL := Vector2(560, 372)
const GOLD := Color("ffd585")
const MINT := Color("82ecd3")
const CREAM := Color("fff4de")
## A phone held upright shows the canvas at under half size
const TALL_SCALE := 1.25

var go_on := Button.new()
var start_again := Button.new()
var grace := InputGrace.new()
var _battle: BattleScreen
var _about: Dictionary
var _panel := Control.new()


func _init(battle: BattleScreen, about: Dictionary) -> void:
	_battle = battle
	_about = about
	name = "ResumeCard"
	color = Color("080b20d8")
	mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.size = PANEL
	_panel.draw.connect(_draw_panel)
	add_child(_panel)
	_fit(go_on, "Continue", Rect2(32, 214, 496, 64), Color("197368"), _continue)
	_fit(start_again, "Start again", Rect2(32, 288, 496, 56), Color("323b5d"), _start_again)


func _fit(button: Button, caption: String, box: Rect2, fill: Color, action: Callable) -> void:
	button.text = caption
	button.position = box.position
	button.size = box.size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 23)
	for state in ["normal", "hover", "pressed"]:
		var base := fill if state == "normal" else fill.lightened(0.12)
		button.add_theme_stylebox_override(state, RuneBox.button(base, base.lightened(0.25)))
	button.pressed.connect(action)
	_panel.add_child(button)


func layout(tall: bool) -> void:
	size = Vector2(PortraitLayout.TALL if tall else PortraitLayout.WIDE)
	_panel.scale = Vector2.ONE * (TALL_SCALE if tall else 1.0)
	_panel.position = (size - PANEL * _panel.scale) / 2


## "Wave 14" and the rest, one line each
func lines() -> Array[String]:
	var when := "being fought" if _about.fighting else "up next"
	return [
		"Wave %d, %s" % [_about.wave, when],
		"%d gold   •   shrine %d / %d" % [_about.gold, _about.shrine, _about.shrine_max],
		"Left %s. Starting again gives it up." % ago(_about.seconds)
	]


static func ago(seconds: int) -> String:
	for unit: Array in [[86400, "day"], [3600, "hour"], [60, "minute"]]:
		var count: int = seconds / unit[0]
		if count > 0:
			return "%d %s%s ago" % [count, unit[1], "" if count == 1 else "s"]
	return "just now"


func _draw_panel() -> void:
	RuneBox.paint(_panel, Rect2(Vector2.ZERO, PANEL), Color("191e37f8"), GOLD)
	var font := ThemeDB.fallback_font
	_panel.draw_string(font, Vector2(0, 54), "Battle in progress", 1, PANEL.x, 31, GOLD)
	var words := lines()
	_panel.draw_string(font, Vector2(0, 100), words[0], 1, PANEL.x, 24, CREAM)
	_panel.draw_string(font, Vector2(0, 134), words[1], 1, PANEL.x, 20, MINT)
	_panel.draw_string(font, Vector2(0, 178), words[2], 1, PANEL.x, 18, CREAM)


func _continue() -> void:
	_battle.keeper.answer(true)


func _start_again() -> void:
	_battle.keeper.answer(false)


func _input(event: InputEvent) -> void:
	if grace.blocks(event):
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed:
		return
	get_viewport().set_input_as_handled()
	if event.echo:
		return
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_continue()
	elif event.keycode == KEY_ESCAPE:
		_battle.leave()
