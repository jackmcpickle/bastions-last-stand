extends GutTest

## Quick play on the 18x9 map, whose controls sit in a bar over a board that fills the
## screen.

const SCREEN := preload("res://ui/screens/battle_screen.tscn")
const HUB := preload("res://ui/screens/main_hub.tscn")
const SCREEN_RECT := Rect2(0, 0, 1280, 720)
const LEFT_TILE := Vector2i(3, 3)
const RIGHT_TILE := Vector2i(15, 3)

var _original_level: LevelData
var _battle: BattleScreen


func before_each() -> void:
	_original_level = ProgressionManager.current_level
	ProgressionManager.current_level = null
	SceneManager.full_screen = true
	_battle = SCREEN.instantiate()
	add_child(_battle)
	_battle.game_state.gold = 5000


func after_each() -> void:
	if is_instance_valid(_battle):
		_battle.free()
	SceneManager.full_screen = false
	ProgressionManager.current_level = _original_level


func _click(point: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		_battle.board.pointer(event)


func _tap(tile: Vector2i) -> void:
	_click(BoardGeometry.center(tile))


func test_the_board_fills_the_screen_below_the_bar() -> void:
	assert_eq(BoardGeometry.board.size, Vector2(18, 9) * BoardGeometry.TILE)
	assert_true(SCREEN_RECT.encloses(BoardGeometry.board))
	assert_false(BoardGeometry.board.intersects(WideHud.BAR))
	assert_eq(_battle.terrain.get_size() * 2, BoardGeometry.board.size)


func test_the_controls_fit_in_the_bar_without_overlapping() -> void:
	var boxes: Array[Rect2] = []
	for button: Button in [
		_battle.launch, _battle.hud.further, _battle.hud.closer, _battle.pause_button
	]:
		var box := button.get_rect()
		assert_true(WideHud.BAR.encloses(box), button.text)
		for other in boxes:
			assert_false(box.intersects(other), button.text)
		boxes.append(box)
	for gone: Button in [_battle.add_button, _battle.levels_button, _battle.retry_button]:
		assert_false(gone.visible, gone.text)


func test_every_tile_maps_back_from_its_middle() -> void:
	for tile: Vector2i in [Vector2i.ZERO, Vector2i(17, 8), LEFT_TILE, RIGHT_TILE]:
		assert_eq(BoardGeometry.tile_at(BoardGeometry.center(tile)), tile)


func test_the_wheel_stays_on_screen_in_every_corner() -> void:
	for tile: Vector2i in [Vector2i(1, 0), Vector2i(17, 0), Vector2i(0, 8), Vector2i(17, 8)]:
		_tap(tile)
		_battle.wheel.advance(1.0)
		assert_eq(_battle.build_tile, tile)
		for item: Button in _battle.wheel.options:
			assert_true(SCREEN_RECT.encloses(item.get_rect()), "%s %s" % [tile, item.text])
		_battle.choose("")


func test_the_details_open_away_from_the_selected_defense() -> void:
	for tile: Vector2i in [LEFT_TILE, RIGHT_TILE]:
		_battle.buy_at(tile, "archer")
		_tap(tile)

		assert_not_null(_battle.selected)
		assert_false(_battle.hud.covers(BoardGeometry.center(tile)))
		var panel := Rect2(WideHud.DETAILS.position + _battle.hud.shift(), WideHud.DETAILS.size)
		var actions := _battle.selection_actions
		for button: Button in actions.upgrades + [actions.repair, actions.sell]:
			assert_true(panel.encloses(button.get_rect()), button.text)
		for i in _battle._options().size():
			assert_true(panel.encloses(actions.description_rect(i)))
		_battle.choose("")


func test_a_press_on_the_details_does_not_reach_the_board() -> void:
	_battle.buy_at(LEFT_TILE, "archer")
	_tap(LEFT_TILE)
	var selected := _battle.selected

	_click(WideHud.DETAILS.end - Vector2(20, 20))

	assert_same(_battle.selected, selected)
	assert_eq(_battle.build_tile, BoardGeometry.NO_TILE)


func test_a_number_key_does_not_build_behind_the_details() -> void:
	_battle.buy_at(LEFT_TILE, "archer")
	_tap(LEFT_TILE)
	var motion := InputEventMouseMotion.new()
	motion.position = WideHud.DETAILS.get_center()
	_battle.board.pointer(motion)
	assert_eq(_battle.hover, BoardGeometry.NO_TILE)
	var gold := _battle.game_state.gold
	var key := InputEventKey.new()
	key.physical_keycode = KEY_1
	key.pressed = true

	_battle.board.hotkey(key)

	assert_eq(_battle.game_state.gold, gold)
	assert_eq(_battle.game_state.towers.size(), 1)


func test_the_hub_opens_the_wide_map_and_quick_play_returns_to_the_standard_one() -> void:
	SceneManager.full_screen = false
	var visited: Array[String] = []
	var hub: Control = HUB.instantiate()
	hub.navigate = func(scene: String) -> void: visited.append(scene)
	add_child_autofree(hub)

	hub.get_node("FullScreen").pressed.emit()

	assert_true(SceneManager.full_screen)
	assert_eq(visited.size(), 1)
	var again: Control = HUB.instantiate()
	add_child_autofree(again)
	assert_false(SceneManager.full_screen)


func test_a_wave_plays_to_its_end_on_the_wide_map() -> void:
	for tile: Vector2i in [Vector2i(7, 3), Vector2i(9, 5), Vector2i(7, 5), Vector2i(9, 3)]:
		_battle.buy_at(tile, "archer")
	_battle.press_launch()
	for i in 3000:
		if not _battle.game_state.wave_in_progress:
			break
		_battle._tick()

	assert_false(_battle.game_state.wave_in_progress)
	assert_gt(_battle.game_state.enemies_killed, 0)


func test_leaving_restores_the_standard_board() -> void:
	_battle.free()

	assert_eq(BoardGeometry.board, BoardGeometry.BOARD)
	assert_eq(BoardGeometry.origin, BoardGeometry.ORIGIN)
