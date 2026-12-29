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

var closer: Button
var further: Button
var _battle: BattleScreen


func _init(battle: BattleScreen) -> void:
	_battle = battle


func place() -> void:
	_battle.wheel.view_bounds = VIEW
	_battle.wheel.cover(VIEW.end)
	closer = _zoom_button("+", "Closer (+)", BoardCamera.STEP)
	further = _zoom_button("-", "Further (-)", 1 / BoardCamera.STEP)
	var boxes := {
		_battle.launch: Rect2(748, 18, 230, 46),
		further: Rect2(992, 18, 56, 46),
		closer: Rect2(1056, 18, 56, 46),
		_battle.pause_button: Rect2(1126, 18, 128, 46),
		_battle.levels_button: Rect2(1126, 18, 128, 46)
	}
	for button: Button in boxes:
		var zooms := button in [closer, further]
		button.add_theme_font_size_override("font_size", 26 if zooms else 18)
		button.position = boxes[button].position
		button.size = boxes[button].size
	refresh()


## A zoom button goes grey once the camera can go no further that way.
func refresh() -> void:
	if not closer:
		return
	closer.visible = not _battle.ended
	further.visible = not _battle.ended
	closer.disabled = _battle.camera.zoom >= BoardCamera.CLOSEST
	further.disabled = not _battle.camera.is_close()


func _zoom_button(caption: String, tip: String, factor: float) -> Button:
	var button := _battle._button(Vector2.ZERO, 56, caption, _zoom.bind(factor))
	button.tooltip_text = tip
	_battle.move_child(button, _battle.launch.get_index())  # Under the settings menu
	button.get_theme_stylebox("normal").content_margin_left = 4
	return button


func _zoom(factor: float) -> void:
	if not _battle.paused and _battle.camera.zoom_by(factor):
		_battle.show_view()


## How far the details stand from their usual place. Zero beside a standard board.
func shift() -> Vector2:
	if not _battle.wide:
		return Vector2.ZERO
	var at := Vector2.ZERO
	if _battle.selected:
		at = Vector2(_battle.selected.position)
	elif _battle.inspected:
		at = _battle.inspected.grid_pos
	return LEFT if _battle.camera.center(at).x > MIDDLE else Vector2.ZERO


## True when the bar or the details lie over this point, so the board must not take the press.
func covers(point: Vector2) -> bool:
	if not _battle.wide:
		return false
	return (
		BAR.has_point(point)
		or (
			not _battle.ended
			and (_battle.selected != null or _battle.inspected != null)
			and Rect2(DETAILS.position + shift(), DETAILS.size).has_point(point)
		)
	)


## The tile under a point, or NO_TILE behind the controls, so hotkeys never build unseen.
func tile_at(point: Vector2) -> Vector2i:
	return BoardGeometry.NO_TILE if covers(point) else _battle.camera.tile_at(point)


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
