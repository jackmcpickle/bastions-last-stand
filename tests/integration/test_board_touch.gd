extends GutTest

## Board touch as browsers send it. A tap on an empty tile opens the build wheel and a
## tap on an option builds it; holding and sliding still works. Godot's web export
## numbers each touch with the browser's `Touch.identifier`, which Chrome counts up per
## touch and Safari picks freely, so a single finger rarely has index 0. The project
## also emulates mouse from touch and touch from mouse, so each press can arrive twice.

const SCREEN := preload("res://ui/screens/battle_screen.tscn")
const HOLD := 0.25
const MIDDLE := Vector2i(2, 6)
const WIDE := Vector2i(1280, 720)
const TALL := Vector2i(760, 1360)
## A browser touch identifier, as Chrome reports for a later touch
const FINGER := 7

var _view: SubViewport
var _battle: Control
## Screen pixels per canvas pixel, as on a high-DPI or stretched window
var _scale := 1.0
## Where the battle screen sits in the canvas, as in the portrait layout
var _shift := Vector2.ZERO
var _reduced := false
var _level: LevelData


func before_each() -> void:
	_reduced = SceneManager.reduced_motion
	SceneManager.reduced_motion = false
	_level = ProgressionManager.current_level
	ProgressionManager.current_level = null
	_scale = 1.0
	_shift = Vector2.ZERO


func after_each() -> void:
	SceneManager.reduced_motion = _reduced
	ProgressionManager.current_level = _level


func _open(canvas := WIDE, scale := 1.0) -> Control:
	## A battle in a window of `canvas` size stretched by `scale`
	_scale = scale
	_view = add_child_autofree(SubViewport.new())
	_view.size = Vector2i(Vector2(canvas) * scale)
	if scale != 1.0:
		_view.size_2d_override = canvas
		_view.size_2d_override_stretch = true
	_battle = SCREEN.instantiate()
	_view.add_child(_battle)
	return _battle


func _portrait() -> void:
	_battle._layout(true)
	_shift = _battle.position


func _screen(local: Vector2) -> Vector2:
	## The window pixel over a point on the battle screen
	return (local + _shift) * _scale


func _send(event: InputEventFromWindow, local: Vector2) -> void:
	var point := _screen(local)
	event.position = point
	if event is InputEventMouse:
		event.global_position = point
	_view.push_input(event)


func _touch(local: Vector2, down: bool, index := FINGER, device := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = down
	event.device = device
	_send(event, local)


func _slide(local: Vector2, index := FINGER) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	_send(event, local)


func _mouse(local: Vector2, down: bool, device := 0) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.device = device
	_send(event, local)


func _option(key: String) -> Vector2:
	var wheel = _battle.wheel
	return wheel.center + wheel.slots[wheel.items[key]]


func _touch_build(tile: Vector2i, key: String, index := FINGER) -> void:
	## Hold a tile with one finger, slide to `key` and lift
	var point: Vector2 = BoardGeometry.center(tile)
	_touch(point, true, index)
	_battle.wheel.advance(HOLD)
	var spot := _option(key)
	_slide(spot, index)
	_touch(spot, false, index)


func _tap_build(tile: Vector2i, key: String) -> void:
	## Tap a tile to open the wheel, then tap `key` with the next finger
	var point: Vector2 = BoardGeometry.center(tile)
	_touch(point, true)
	_touch(point, false)
	var spot := _option(key)
	_touch(spot, true, FINGER + 1)
	_touch(spot, false, FINGER + 1)


func _assert_archer_at(tile: Vector2i) -> void:
	var tower = _battle.game_state.structure_at(tile)
	assert_true(tower is SimTower, "A tower stands on %s" % tile)
	if tower is SimTower:
		assert_eq(tower.data.id, "archer")
	assert_eq(_battle.game_state.gold, 120, "The archer cost 80 gold")


func test_touch_hold_with_a_browser_identifier_opens_the_build_wheel() -> void:
	_open()
	_touch(BoardGeometry.center(MIDDLE), true)
	_battle.wheel.advance(HOLD)

	assert_true(_battle.wheel.opened)
	assert_true(_battle.wheel.building)
	assert_eq(_battle.build_tile, MIDDLE)


func test_choosing_a_tower_with_a_browser_touch_builds_it_and_takes_gold() -> void:
	_open()
	_touch_build(MIDDLE, "archer")

	_assert_archer_at(MIDDLE)
	assert_false(_battle.wheel.opened)


func test_every_new_touch_works_although_browsers_count_identifiers_up() -> void:
	_open()
	_touch_build(MIDDLE, "archer", 3)
	var point: Vector2 = BoardGeometry.center(MIDDLE)
	_touch(point, true, 4)
	_touch(point, false, 4)

	assert_eq(_battle.selected, _battle.game_state.structure_at(MIDDLE), "A tap selects it")


func test_tap_on_an_empty_tile_opens_the_build_wheel_and_on_a_tower_selects_it() -> void:
	_open()
	var point: Vector2 = BoardGeometry.center(MIDDLE)
	_touch(point, true)
	_touch(point, false)
	assert_true(_battle.wheel.opened, "The tap opened the build wheel")
	assert_true(_battle.wheel.building)
	assert_false(_battle.wheel.holding, "The wheel waits for the next tap")
	assert_eq(_battle.build_tile, MIDDLE)
	_touch(point, true, FINGER + 1)
	_touch(point, false, FINGER + 1)
	assert_false(_battle.wheel.opened, "A tap off the options closes it")

	var tower: SimTower = _battle.game_state.place_tower(MIDDLE, "archer")
	_touch(point, true, FINGER + 2)
	_touch(point, false, FINGER + 2)
	assert_eq(_battle.selected, tower)
	assert_false(_battle.wheel.opened)


func test_tap_a_tile_then_tap_the_archer_builds_it_and_takes_gold() -> void:
	_open()
	_tap_build(MIDDLE, "archer")
	_assert_archer_at(MIDDLE)
	assert_false(_battle.wheel.opened)
	assert_eq(_battle.build_tile, BoardGeometry.NO_TILE)


func test_tap_wheel_option_survives_slight_drift_and_lifts_off_it_to_cancel() -> void:
	_open()
	var point: Vector2 = BoardGeometry.center(MIDDLE)
	_touch(point, true)
	_touch(point, false)
	var spot := _option("archer")
	_touch(spot, true, FINGER + 1)
	_slide(spot + Vector2(5, -4), FINGER + 1)
	_touch(spot + Vector2(5, -4), false, FINGER + 1)
	_assert_archer_at(MIDDLE)

	var tile := MIDDLE + Vector2i(0, 2)
	point = BoardGeometry.center(tile)
	_touch(point, true)
	_touch(point, false)
	spot = _option("wall")
	_touch(spot, true, FINGER + 1)
	_slide(point, FINGER + 1)
	_touch(point, false, FINGER + 1)
	assert_null(_battle.game_state.structure_at(tile), "Sliding off the option cancels")
	assert_false(_battle.wheel.opened)


func test_tapping_an_option_the_player_cannot_afford_says_why() -> void:
	_open()
	_battle.game_state.gold = 20
	_tap_build(MIDDLE, "archer")

	assert_null(_battle.game_state.structure_at(MIDDLE))
	assert_eq(_battle.game_state.gold, 20)
	assert_string_contains(_battle.wheel.notice, "gold")


func test_desktop_click_then_click_on_the_archer_builds_it() -> void:
	_open()
	var point: Vector2 = BoardGeometry.center(MIDDLE)
	_mouse(point, true)
	_mouse(point, false)
	var spot := _option("archer")
	_mouse(spot, true)
	_mouse(spot, false)
	_assert_archer_at(MIDDLE)


func test_escape_closes_a_tapped_wheel_before_opening_the_menu() -> void:
	_open()
	var point: Vector2 = BoardGeometry.center(MIDDLE)
	_touch(point, true)
	_touch(point, false)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	_battle._input(escape)

	assert_false(_battle.wheel.opened)
	assert_false(_battle.paused)


func test_portrait_tap_then_tap_builds_on_the_touched_cell() -> void:
	_open(TALL, 3.0)
	_portrait()
	_tap_build(MIDDLE, "archer")
	_assert_archer_at(MIDDLE)


func test_slight_finger_drift_under_the_slide_distance_still_counts_as_a_tap() -> void:
	_open()
	var tower: SimTower = _battle.game_state.place_tower(MIDDLE, "archer")
	var point: Vector2 = BoardGeometry.center(MIDDLE)
	var drift := point + Vector2(_battle.wheel.SLIDE - 4, 3)

	_touch(point, true)
	_slide(drift)
	_touch(drift, false)

	assert_false(_battle.wheel.opened)
	assert_eq(_battle.selected, tower)


func test_emulated_mouse_copies_of_a_touch_neither_double_nor_cancel_it() -> void:
	_open()
	var point: Vector2 = BoardGeometry.center(MIDDLE)
	var emulated := InputEvent.DEVICE_ID_EMULATION
	_touch(point, true)
	_mouse(point, true, emulated)
	_battle.wheel.advance(HOLD)
	var spot := _option("archer")
	_slide(spot)
	_touch(spot, false)
	_mouse(spot, false, emulated)

	_assert_archer_at(MIDDLE)


func test_mouse_and_touch_on_one_device_each_build_once() -> void:
	## A touch laptop or a tablet with a trackpad: a click with its emulated touch copy,
	## then a finger
	_open()
	var point: Vector2 = BoardGeometry.center(MIDDLE)
	var emulated := InputEvent.DEVICE_ID_EMULATION
	_mouse(point, true)
	_touch(point, true, 0, emulated)
	_battle.wheel.advance(HOLD)
	var spot := _option("archer")
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	_send(motion, spot)
	_mouse(spot, false)
	_touch(spot, false, 0, emulated)
	_assert_archer_at(MIDDLE)

	var tile := MIDDLE + Vector2i(0, 2)
	_touch_build(tile, "wall")
	assert_true(_battle.game_state.structure_at(tile) is SimWall, "The finger built a wall")


func test_a_second_finger_neither_steers_nor_ends_the_first() -> void:
	_open()
	var point: Vector2 = BoardGeometry.center(MIDDLE)
	_touch(point, true)
	_touch(point + Vector2(200, 0), true, FINGER + 1)
	_slide(point + Vector2(200, 0), FINGER + 1)
	assert_false(_battle.wheel.opened, "The second finger's slide is ignored")
	_touch(point + Vector2(200, 0), false, FINGER + 1)
	assert_true(_battle.wheel.holding, "The second finger's lift is ignored")

	_battle.wheel.advance(HOLD)
	var spot := _option("archer")
	_slide(spot)
	_touch(spot, false)
	_assert_archer_at(MIDDLE)


func test_a_new_finger_works_after_a_lift_lost_while_paused() -> void:
	_open()
	var point: Vector2 = BoardGeometry.center(MIDDLE)
	_touch(point, true, 2)
	_battle._toggle_pause()
	_touch(point, false, 2)  # The pause menu keeps the lift from the board
	_battle._toggle_pause()

	_touch_build(MIDDLE, "archer", 9)

	_assert_archer_at(MIDDLE)


func test_a_new_finger_works_after_the_leave_dialog_swallowed_a_lift() -> void:
	_open()
	# With a defense built, leaving asks first
	_battle.game_state.place_wall(Vector2i(0, 0))
	_battle.game_state.gold = 200
	_touch(BoardGeometry.center(MIDDLE), true, 2)
	_battle._levels()
	assert_true(_battle.leave_dialog.visible)
	_battle.leave_dialog.hide()

	_touch_build(MIDDLE, "archer", 9)

	_assert_archer_at(MIDDLE)


func test_a_second_finger_cannot_steal_a_placement_with_a_defense_in_hand() -> void:
	_open()
	_battle.choose("archer")
	var first: Vector2 = BoardGeometry.center(MIDDLE)
	var second: Vector2 = BoardGeometry.center(MIDDLE + Vector2i(3, 0))
	_touch(first, true)
	_touch(second, true, FINGER + 1)
	_touch(second, false, FINGER + 1)
	assert_null(_battle.game_state.structure_at(MIDDLE + Vector2i(3, 0)), "Not under finger 2")

	_touch(first, false)

	_assert_archer_at(MIDDLE)


func test_high_dpi_stretched_window_maps_touches_to_the_right_cell() -> void:
	_open(WIDE, 2.0)
	_touch_build(Vector2i(7, 8), "archer")
	_assert_archer_at(Vector2i(7, 8))


func test_triple_density_window_maps_touches_to_the_right_cell() -> void:
	_open(WIDE, 3.0)
	_touch_build(Vector2i(1, 2), "archer")
	_assert_archer_at(Vector2i(1, 2))


func test_portrait_layout_builds_on_the_touched_cell() -> void:
	_open(TALL, 2.0)
	_portrait()
	_touch_build(MIDDLE, "archer")
	_assert_archer_at(MIDDLE)


func test_landscape_layout_builds_on_the_touched_cell_after_rotating_back() -> void:
	_open(TALL)
	_portrait()
	_battle._layout(false)
	_shift = _battle.position
	assert_eq(_shift, Vector2.ZERO)
	_touch_build(MIDDLE, "archer")
	_assert_archer_at(MIDDLE)


func test_tap_across_a_slow_frame_still_opens_the_build_wheel() -> void:
	var battle := _open()
	var point: Vector2 = BoardGeometry.center(MIDDLE)
	_touch(point, true)

	battle.wheel._process(0.5)
	_touch(point, false)

	assert_true(battle.wheel.opened, "one slow frame does not turn a tap into a hold")


func test_hold_still_opens_the_build_wheel_when_every_frame_is_slow() -> void:
	var battle := _open()
	_touch(BoardGeometry.center(MIDDLE), true)

	for _frame in 4:
		battle.wheel._process(0.3)

	assert_true(battle.wheel.opened)
