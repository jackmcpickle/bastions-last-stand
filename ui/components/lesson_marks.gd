class_name LessonMarks
extends Control

## Gold marks on everything the current card of a lesson asks the player to tap. They stay up
## until it is done, whatever else the player selects or opens meanwhile. Once the player has
## tapped one, LessonCoach puts a gold edge on the button that comes next instead.

const GOLD := BattleScreen.GOLD
const INK := BattleScreen.INK

var _battle: BattleScreen
var _progress: LessonProgress


func _init(battle: BattleScreen, progress: LessonProgress) -> void:
	name = "Marks"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# An empty Control whose corner is off screen is not drawn, as on the upright screen
	size = Vector2(1360, 1360)
	_battle = battle
	_progress = progress


## Where the marks are, in the battle's points
func spots() -> Array[Vector2]:
	var found: Array[Vector2] = []
	if _battle.ended:
		return found
	var camera := _battle.camera
	var busy: Array[Vector2i] = [_battle.build_tile]
	if _battle.selected:
		busy.append(_battle.selected.position)
	for tile in _progress.places():
		if tile not in busy:
			found.append(camera.center(tile))
	if _progress.card().get("goal") == "inspect" and not _battle.game_state.enemies.is_empty():
		var enemy := _battle.game_state.enemies[0]
		found.append(camera.to_screen(_battle.painter.enemy_point(enemy)))
	var details := _details()
	return found.filter(
		func(at: Vector2) -> bool: return camera.view.has_point(at) and not details.has_point(at)
	)


## What the details of a selection or an enemy lie over
func _details() -> Rect2:
	if _battle.portrait:
		return _battle.tall_hud.details_box()
	if not (_battle.selected or _battle.inspected):
		return Rect2()
	return Rect2(WideHud.DETAILS.position + _battle.hud.shift(), WideHud.DETAILS.size)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var clock: float = _battle.painter.beat_clock()
	var reach := _battle.camera.tile_size() / 2
	for at in spots():
		draw_rect(Rect2(at, Vector2.ZERO).grow(reach - 3), Color(GOLD, 0.2 + 0.08 * sin(clock * 4)))
		var half := reach - 3 + roundf(sin(clock * 4) * 2)
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			for arm: Vector2 in [Vector2(16, 5), Vector2(5, 16)]:
				var box := Rect2(at + corner * half, -arm * corner).abs()
				draw_rect(box.grow(1), INK)
				draw_rect(box, GOLD)
		var tip := at - Vector2(0, reach + 12 + roundf(absf(sin(clock * 3)) * 6))
		UiGlyphs.draw_arrow(self, tip + Vector2(0, 2), 26, INK, Vector2.DOWN)
		UiGlyphs.draw_arrow(self, tip, 22, GOLD, Vector2.DOWN)
