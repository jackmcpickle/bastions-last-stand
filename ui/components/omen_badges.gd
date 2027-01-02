class_name OmenBadges
extends Control

## The omens in force, as emblems beside the level's name. Pointing at one explains it;
## tapping one opens the same words for players without a mouse.

const SIDE := 44.0
const STEP := 46
## Right end of the row, on a tall screen and under the bar of controls
const TALL := Vector2(542, -108)
const UNDER_BAR := Vector2(1256, 84)
const NOTE := Vector2(340, 176)
## The words are larger on a phone held upright, and start at the left edge there
const TALL_NOTE := 1.5

var badges: Array[Button] = []
## The omen whose words are open, or ""
var open := ""
var _battle: BattleScreen
var _note := Control.new()


func _init(battle: BattleScreen) -> void:
	_battle = battle
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.size = NOTE
	_note.draw.connect(_draw_note)
	add_child(_note)


func refresh() -> void:
	var taken := _battle.game_state.omens.taken
	while badges.size() < taken.size():
		badges.append(_badge(taken[badges.size()]))
	position = TALL if _battle.portrait else UNDER_BAR
	for i in badges.size():
		badges[i].position = Vector2((i - badges.size()) * STEP, 0)
	_note.scale = Vector2.ONE * (TALL_NOTE if _battle.portrait else 1.0)
	_note.position = Vector2(72 - TALL.x if _battle.portrait else -NOTE.x, SIDE + 8)
	_show("")


func _badge(id: String) -> Button:
	var badge := Button.new()
	badge.size = Vector2(SIDE, SIDE)
	badge.focus_mode = Control.FOCUS_NONE
	badge.flat = true
	badge.tooltip_text = (
		"%s\nPower: %s\nThreat: %s" % [OmenText.title(id), OmenText.power(id), OmenText.threat(id)]
	)
	badge.draw.connect(func() -> void: OmenArt.paint(badge, id, Rect2(0, 0, SIDE, SIDE)))
	badge.pressed.connect(func() -> void: _show("" if open == id else id))
	add_child(badge)
	return badge


func _show(id: String) -> void:
	open = id
	_note.visible = not id.is_empty()
	_note.queue_redraw()


func _draw_note() -> void:
	RuneBox.paint(_note, Rect2(Vector2.ZERO, NOTE), Color("10142bfa"), OmenCard.GOLD)
	var font := ThemeDB.fallback_font
	_note.draw_string(font, Vector2(16, 32), OmenText.title(open), 0, -1, 20, OmenCard.GOLD)
	var y := 58
	for line: Array in [
		["Power: " + OmenText.power(open), OmenCard.MINT],
		["Threat: " + OmenText.threat(open), OmenCard.CORAL],
	]:
		_note.draw_multiline_string(font, Vector2(16, y), line[0], 0, NOTE.x - 32, 16, 3, line[1])
		y += int(font.get_multiline_string_size(line[0], 0, NOTE.x - 32, 16, 3).y) + 4
