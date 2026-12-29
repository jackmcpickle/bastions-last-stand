extends GutTest

## Moving around the full-screen map: pinch, drag, wheel, keys and buttons.

const SCREEN := preload("res://ui/screens/battle_screen.tscn")
const TILE := Vector2i(12, 5)
const SPOT := Vector2(700, 400)

var _sandbox := ProgressionSandbox.new("user://test_board_camera.save")
var _reduced := false
var _battle: BattleScreen


func before_each() -> void:
	_sandbox.enter()
	_reduced = SceneManager.reduced_motion
	SceneManager.reduced_motion = false
	_battle = _open(ProgressionManager.campaign_levels()[0])


func after_each() -> void:
	if is_instance_valid(_battle):
		_battle.free()
	SceneManager.reduced_motion = _reduced
	_sandbox.leave()


func _open(level: LevelData) -> BattleScreen:
	## Without a level, the small test board
	ProgressionManager.current_level = level
	var battle: BattleScreen = SCREEN.instantiate() if level else SmallBattle.create()
	battle.kit = BattleScreen.CAMPAIGN.kit_for(0)  # Every defense, as in quick play
	add_child(battle)
	battle.game_state.gold = 5000
	return battle


func _touch(index: int, point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	_battle._gui_input(event)


func _slide(index: int, point: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	_battle._gui_input(event)


func _mouse(button: MouseButton, point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = point
	event.pressed = down
	_battle._gui_input(event)


func _move(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	_battle._gui_input(event)


func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	_battle.board.hotkey(event)


func test_it_starts_on_the_whole_board_and_goes_no_further_out() -> void:
	var camera := _battle.camera

	assert_eq(camera.transform(), Transform2D.IDENTITY)
	assert_false(camera.zoom_by(0.5))
	assert_false(camera.pan(Vector2(50, 50)))
	assert_true(_battle.hud.further.disabled)
	assert_false(_battle.hud.closer.disabled)


func test_zoom_keeps_the_ground_under_the_pointer_and_stops_at_the_closest_view() -> void:
	var camera := _battle.camera
	var held := camera.to_board(SPOT)

	assert_true(camera.zoom_by(1.5, SPOT))
	assert_almost_eq(camera.to_screen(held), SPOT, Vector2.ONE * 0.01)
	camera.zoom_by(100.0, SPOT)

	assert_eq(camera.zoom, BoardCamera.CLOSEST)
	assert_false(camera.zoom_by(2.0, SPOT))


func test_the_view_never_leaves_the_board() -> void:
	var camera := _battle.camera
	camera.zoom_by(2.0)
	for way: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1)]:
		camera.pan(way * 9000)

		var frame := BoardGeometry.board.grow(BoardCamera.FRAME)
		var on_screen := Rect2(camera.to_screen(frame.position), frame.size * camera.zoom)
		assert_true(on_screen.grow(0.01).encloses(BoardCamera.VIEW), str(way))


func test_a_map_larger_than_the_screen_fits_at_first() -> void:
	var map := TestMap.create()
	map.width = 40
	map.height = 24
	BoardGeometry.fit(map)
	var camera := BoardCamera.new()
	camera.fit(true)

	assert_lt(camera.zoom, 1.0)
	assert_true(BoardCamera.VIEW.grow(0.01).encloses(camera.shown()))
	assert_eq(camera.tile_at(camera.center(Vector2(39, 23))), Vector2i(39, 23))
	camera.zoom_by(3.0)
	assert_true(camera.is_close())


func test_a_tap_builds_on_the_tile_under_the_finger_when_close() -> void:
	_battle.camera.zoom_by(2.0, _battle.camera.center(TILE))
	_battle.show_view()
	var point := _battle.camera.center(TILE)

	_touch(3, point, true)
	_touch(3, point, false)

	assert_eq(_battle.build_tile, TILE)
	_battle.buy_at(_battle.build_tile, "archer")
	assert_not_null(_battle.game_state.structure_at(TILE))


func test_the_wheel_stays_on_screen_when_close() -> void:
	_battle.camera.zoom_by(2.5, Vector2(1264, 716))
	_battle.show_view()
	var point := _battle.camera.center(Vector2i(17, 8))
	_touch(0, point, true)
	_touch(0, point, false)
	_battle.wheel.advance(1.0)

	assert_true(_battle.wheel.opened)
	for item: Button in _battle.wheel.options:
		assert_true(Rect2(0, 0, 1280, 720).encloses(item.get_rect()), item.text)
	for rect: Rect2 in _battle.wheel.option_rects():
		assert_true(BoardCamera.VIEW.grow(1).encloses(rect), str(rect))


func test_the_wheel_grows_with_the_tiles_and_never_shrinks_below_its_usual_size() -> void:
	var usual := 0.0
	for zoom: float in [1.0, 1.5, 2.0]:
		_battle.camera.zoom_by(zoom / _battle.camera.zoom, _battle.camera.center(TILE))
		_battle.show_view()
		_battle.board._on_wheel_held(_battle.camera.center(TILE))
		_battle.wheel.advance(1.0)
		var option: Button = _battle.wheel.options[0]
		if zoom == 1.0:
			usual = _battle.wheel.radius

		assert_almost_eq(_battle.wheel.radius, usual * zoom, 0.1, "ring at %s" % zoom)
		assert_almost_eq(option.scale.x, zoom, 0.01, "options at %s" % zoom)
		var rim: Vector2 = _battle.wheel.center + _battle.wheel.slots[option]
		assert_same(_battle.wheel.option_at(rim + Vector2(0, -30 * zoom)), option)
		_battle.wheel.cancel()

	_battle.wheel.tile = BoardGeometry.TILE * 0.5
	_battle.wheel.open(SPOT, BoardCamera.VIEW, _battle.wheel.items.values(), true)
	assert_eq(_battle.wheel.grown, 1.0)


func test_the_grown_wheel_leaves_room_on_screen_at_the_closest_view() -> void:
	_battle.camera.zoom_by(100.0, _battle.camera.center(TILE))
	_battle.show_view()
	_battle.board._on_wheel_held(_battle.camera.center(TILE))

	assert_gt(_battle.wheel.grown, 1.9)
	assert_lte(_battle.wheel._reach() * 2, BoardCamera.VIEW.size.y * 0.8 + 0.1)


func test_two_fingers_zoom_and_never_build() -> void:
	_touch(4, SPOT - Vector2(50, 0), true)
	_touch(9, SPOT + Vector2(50, 0), true)
	_slide(9, SPOT + Vector2(100, 0))
	_slide(4, SPOT - Vector2(100, 0))
	assert_almost_eq(_battle.camera.zoom, 2.0, 0.01)
	_touch(9, SPOT + Vector2(100, 0), false)
	_battle.wheel.advance(1.0)
	_slide(4, SPOT)
	_touch(4, SPOT, false)

	assert_false(_battle.wheel.opened)
	assert_eq(_battle.build_tile, BoardGeometry.NO_TILE)
	_touch(5, SPOT, true)
	_touch(5, SPOT, false)
	assert_true(_battle.wheel.opened, "The next tap builds again")


func test_a_pinch_reaches_the_board_through_the_window() -> void:
	_battle.free()
	var view: SubViewport = add_child_autofree(SubViewport.new())
	view.size = Vector2i(1280, 720)
	_battle = SCREEN.instantiate()
	view.add_child(_battle)
	for index in 2:
		var touch := InputEventScreenTouch.new()
		touch.index = index
		touch.position = SPOT + Vector2(100 * index, 0)
		touch.pressed = true
		view.push_input(touch)
	var slide := InputEventScreenDrag.new()
	slide.index = 1
	slide.position = SPOT + Vector2(180, 0)
	view.push_input(slide)

	assert_almost_eq(_battle.camera.zoom, 1.8, 0.01)
	assert_false(_battle.wheel.opened)


func test_a_second_finger_closes_a_wheel_held_open() -> void:
	_touch(0, SPOT, true)
	_battle.wheel.advance(0.25)
	assert_true(_battle.wheel.opened)

	_touch(1, SPOT + Vector2(80, 0), true)

	assert_false(_battle.wheel.opened)


func test_one_finger_drags_the_ground_when_close() -> void:
	_battle.camera.zoom_by(2.0)
	_battle.show_view()
	var held := _battle.camera.to_board(SPOT)
	_touch(0, SPOT, true)
	_slide(0, SPOT + Vector2(40, 10))
	_slide(0, SPOT + Vector2(90, 30))
	_touch(0, SPOT + Vector2(90, 30), false)

	assert_almost_eq(_battle.camera.to_screen(held), SPOT + Vector2(90, 30), Vector2.ONE * 0.01)
	assert_false(_battle.wheel.opened)
	assert_false(_battle.board.gestures.dragging)


func test_holding_still_opens_the_wheel_when_close() -> void:
	_battle.camera.zoom_by(2.0)
	_battle.show_view()
	var before := _battle.camera.transform()
	_touch(0, SPOT, true)
	_battle.wheel.advance(0.25)
	_slide(0, SPOT + Vector2(60, 0))

	assert_true(_battle.wheel.opened)
	assert_eq(_battle.camera.transform(), before)


func test_holding_still_anywhere_on_a_close_tile_chooses_nothing() -> void:
	_battle.buy_at(TILE, "archer")
	_battle.game_state.structure_at(TILE).hp = 1
	_battle.camera.zoom_by(BoardCamera.CLOSEST, _battle.camera.center(TILE))
	_battle.show_view()
	var gold := _battle.game_state.gold
	for tile: Vector2i in [TILE, TILE + Vector2i.RIGHT]:
		for x in range(-4, 5):
			for y in range(-4, 5):
				var point := _battle.camera.center(tile) + Vector2(x, y) * 20
				if _battle.hud.covers(point):
					continue
				_touch(0, point, true)
				_battle.wheel.advance(0.25)
				assert_true(_battle.wheel.opened)
				_slide(0, point + Vector2(5, 5))
				_touch(0, point + Vector2(5, 5), false)
				assert_eq(_battle.game_state.gold, gold, "%s %s" % [tile, point])
				_battle.choose("")


func test_holding_then_sliding_to_an_option_still_builds_when_close() -> void:
	_battle.camera.zoom_by(BoardCamera.CLOSEST, _battle.camera.center(TILE))
	_battle.show_view()
	var point := _battle.camera.center(TILE) + Vector2(60, 60)
	_touch(0, point, true)
	_battle.wheel.advance(0.25)
	var option: Button = _battle.wheel.items.archer
	var goal: Vector2 = _battle.wheel.center + _battle.wheel.slots[option]
	_slide(0, goal)
	_touch(0, goal, false)

	assert_not_null(_battle.game_state.structure_at(TILE))


func test_small_trackpad_turns_zoom_a_little() -> void:
	for i in 10:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_WHEEL_UP
		event.position = SPOT
		event.pressed = true
		event.factor = 0.1
		_battle._gui_input(event)

	assert_almost_eq(_battle.camera.zoom, BoardCamera.NOTCH, 0.001)


func test_a_quick_slide_on_the_whole_board_still_opens_the_wheel() -> void:
	_touch(0, SPOT, true)
	_slide(0, SPOT + Vector2(40, 0))

	assert_true(_battle.wheel.opened)


func test_the_mouse_wheel_zooms_and_the_left_and_middle_buttons_drag() -> void:
	for i in 6:
		_mouse(MOUSE_BUTTON_WHEEL_UP, SPOT, true)
	assert_gt(_battle.camera.zoom, 1.5)
	for button: MouseButton in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE]:
		var before := _battle.camera.offset
		_mouse(button, SPOT, true)
		_move(SPOT + Vector2(30, 0))
		_move(SPOT + Vector2(60, 0))
		_mouse(button, SPOT + Vector2(60, 0), false)
		assert_almost_eq(_battle.camera.offset.x, before.x + 60, 0.01)
		assert_false(_battle.wheel.opened)
		_move(SPOT)
		assert_almost_eq(_battle.camera.offset.x, before.x + 60, 0.01, "Let go")
	for i in 12:
		_mouse(MOUSE_BUTTON_WHEEL_DOWN, SPOT, true)
	assert_eq(_battle.camera.transform(), Transform2D.IDENTITY)


func test_keys_and_buttons_move_the_view() -> void:
	_battle.hud.closer.pressed.emit()
	assert_almost_eq(_battle.camera.zoom, BoardCamera.STEP, 0.001)
	_key(KEY_EQUAL)
	var before := _battle.camera.offset
	_key(KEY_RIGHT)
	assert_lt(_battle.camera.offset.x, before.x)
	_key(KEY_0)
	assert_eq(_battle.camera.transform(), Transform2D.IDENTITY)
	_key(KEY_EQUAL)
	_battle.hud.further.pressed.emit()
	assert_almost_eq(_battle.camera.zoom, 1.0, 0.001)


func test_a_press_on_the_bar_never_reaches_ground_behind_it() -> void:
	_battle.camera.zoom_by(2.5)
	_battle.show_view()
	_mouse(MOUSE_BUTTON_LEFT, Vector2(300, 40), true)
	_mouse(MOUSE_BUTTON_LEFT, Vector2(300, 40), false)

	assert_false(_battle.wheel.opened)
	assert_eq(_battle.hover, BoardGeometry.NO_TILE)


func test_the_ground_follows_the_camera_and_the_result_shows_the_whole_board() -> void:
	_battle.camera.zoom_by(2.0, SPOT)
	_battle.show_view()
	var ground: Control = _battle.get_node("Ground")
	assert_eq(ground.position, _battle.camera.offset)
	assert_eq(ground.scale, Vector2.ONE * 2)

	_battle._finish()

	assert_eq(_battle.camera.transform(), Transform2D.IDENTITY)
	assert_eq(ground.scale, Vector2.ONE)


func test_a_standard_board_does_not_move() -> void:
	_battle.free()
	_battle = _open(null)
	_mouse(MOUSE_BUTTON_WHEEL_UP, SPOT, true)
	_key(KEY_EQUAL)

	assert_eq(_battle.camera.transform(), Transform2D.IDENTITY)


func test_speed_and_levels_live_in_settings_until_the_battle_ends() -> void:
	for wide: bool in [true, false]:
		_battle.free()
		_battle = _open(ProgressionManager.campaign_levels()[0] if wide else null)
		assert_true(_battle.pause_button.visible)
		assert_false(_battle.levels_button.visible)
		assert_false(_battle.retry_button.visible)
		_battle.pause_button.pressed.emit()
		var quit: Array = _battle.menu.find_children("*", "Button", true, false).filter(
			func(button: Button) -> bool: return button.text == "Quit game"
		)
		assert_eq(quit.size(), 1)
		if wide:
			assert_lt(_battle.hud.closer.get_index(), _battle.menu.get_index(), "Behind the menu")
		_battle.buy_at(TILE if wide else Vector2i(2, 2), "archer")
		_battle.press_launch()
		_battle.press_launch()
		_battle._finish()
		_battle._refresh()
		assert_true(_battle.levels_button.visible)
		assert_false(_battle.pause_button.visible)


func test_quit_game_asks_before_an_attempt_is_lost() -> void:
	_battle.press_launch()
	_battle.pause_button.pressed.emit()

	_battle.menu.levels_requested.emit()

	assert_true(_battle.leave_dialog.visible)
	_battle.leave_dialog.hide()
