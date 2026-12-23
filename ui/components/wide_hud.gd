class_name WideHud
extends RefCounted

## The battle's controls when the map fills the screen: a bar along the top, and the
## details of a selected defense or inspected enemy over the half of the board it is not in.
## The panel draws at its usual place beside the standard board, moved by `shift()`.

const BAR := Rect2(16, 6, 1248, 70)
const DETAILS := Rect2(852, 206, 396, 392)
## Moves the details to the left half of the board
const LEFT := Vector2(-820, 0)
## The wheel and its notices may use the whole screen
const VIEW := Rect2(4, 4, 1272, 712)
const MIDDLE := 640.0

var _battle: BattleScreen


func _init(battle: BattleScreen) -> void:
	_battle = battle


func place() -> void:
	_battle.wheel.view_bounds = VIEW
	_battle.wheel.cover(VIEW.end)
	var boxes := {
		_battle.launch: Rect2(748, 18, 210, 46),
		_battle.pace: Rect2(968, 18, 104, 46),
		_battle.pause_button: Rect2(1082, 18, 86, 46),
		_battle.levels_button: Rect2(1178, 18, 76, 46)
	}
	for button: Button in boxes:
		button.add_theme_font_size_override("font_size", 18 if button == _battle.launch else 15)
		button.position = boxes[button].position
		button.size = boxes[button].size
	_battle.levels_button.text = "Levels"


## How far the details stand from their usual place. Zero beside a standard board.
func shift() -> Vector2:
	if not _battle.wide:
		return Vector2.ZERO
	var at := Vector2.ZERO
	if _battle.selected:
		at = Vector2(_battle.selected.position)
	elif _battle.inspected:
		at = _battle.inspected.grid_pos
	return LEFT if BoardGeometry.center(at).x > MIDDLE else Vector2.ZERO


## True when the details lie over this point, so the board must not take the press.
func covers(point: Vector2) -> bool:
	return (
		_battle.wide
		and not _battle.ended
		and (_battle.selected != null or _battle.inspected != null)
		and Rect2(DETAILS.position + shift(), DETAILS.size).has_point(point)
	)


## The tile under a point, or NO_TILE behind the details, so hotkeys never build unseen.
func tile_at(point: Vector2) -> Vector2i:
	return BoardGeometry.NO_TILE if covers(point) else BoardGeometry.tile_at(point)


func draw(wave: int, label: String, guide: String) -> void:
	var s := _battle.game_state
	RuneBox.paint(_battle, BAR, Color("16192ff7"), _battle.GOLD)
	_battle._text(36, 36, "Full screen", 20)
	_battle._text(36, 62, label if s.wave_in_progress or _battle.ended else guide, 15, _battle.MINT)
	_battle._text(390, 36, "Wave  %d / %d" % [wave, s.wave_data.get_total_waves()], 19)
	_battle._text(390, 62, "%d gold" % s.gold, 19, _battle.GOLD)
	_battle._text(540, 36, "Shrine  %d / %d" % [s.shrine.hp, s.shrine.max_hp], 18)
	_battle._meter(Rect2(540, 48, 188, 10), float(s.shrine.hp) / s.shrine.max_hp, _battle.MINT)
	if _battle.ended or not (_battle.selected or _battle.inspected):
		return
	RuneBox.paint(
		_battle, Rect2(DETAILS.position + shift(), DETAILS.size), Color("16192ff7"), _battle.GOLD
	)
	_battle.draw_set_transform(shift())
	_battle._draw_details(wave)
	_battle.draw_set_transform(Vector2.ZERO)
