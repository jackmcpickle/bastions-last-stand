extends GutTest

## A touchscreen has no keys and zooms with two fingers, so a battle there leaves out the key
## hints and the zoom buttons, and says once how to zoom.

var _sandbox := ProgressionSandbox.new("user://test_touch_mode.save")
var _battle: BattleScreen


func before_each() -> void:
	_sandbox.enter()
	TouchMode.on = false
	CameraGestures.pinched = false
	_battle = add_child_autofree(FieldBattle.create())


func after_each() -> void:
	TouchMode.on = false
	CameraGestures.pinched = false
	_sandbox.leave()


func _press(event: InputEvent, device := 0) -> void:
	event.device = device
	event.position = Vector2(-50, -50)
	for down: bool in [true, false]:
		event.pressed = down
		_battle._input(event)
	await wait_process_frames(1)


func _pinch(apart: float) -> void:
	for finger in 2:
		var down := InputEventScreenTouch.new()
		down.index = finger
		down.pressed = true
		down.position = Vector2(500 + 100 * finger, 400)
		_battle._gui_input(down)
	var slide := InputEventScreenDrag.new()
	slide.index = 1
	slide.position = Vector2(600 + apart, 400)
	_battle._gui_input(slide)


func test_a_finger_hides_the_zoom_buttons_and_a_mouse_brings_them_back() -> void:
	for tall: bool in [false, true]:
		_battle._layout(tall)
		for button: Button in [_battle.hud.closer, _battle.hud.further]:
			assert_true(button.visible, "tall %s" % tall)
		await _press(InputEventScreenTouch.new())
		assert_true(TouchMode.on)
		for button: Button in [_battle.hud.closer, _battle.hud.further]:
			assert_false(button.visible, "tall %s" % tall)
		await _press(InputEventMouseButton.new())
		assert_false(TouchMode.on)
		assert_true(_battle.hud.closer.visible)


func test_a_press_in_a_menu_sets_the_controls_of_the_next_battle() -> void:
	for touch: bool in [true, false]:
		var press: InputEvent = (
			InputEventScreenTouch.new() if touch else InputEventMouseButton.new()
		)
		press.pressed = false
		SceneManager._input(press)
		var battle: BattleScreen = add_child_autofree(FieldBattle.create())
		assert_eq(battle.hud.closer.visible, not touch)
		assert_eq(battle.buttons.archer.tooltip_text.contains("Key"), not touch)


func test_an_open_battle_refits_its_controls_though_the_menus_listen_too() -> void:
	var finger := InputEventScreenTouch.new()
	finger.position = Vector2(2, 2)
	for down: bool in [true, false]:
		finger.pressed = down
		get_tree().root.push_input(finger)
	await wait_process_frames(1)

	assert_true(TouchMode.on)
	assert_false(_battle.hud.closer.visible)
	assert_false(_battle.buttons.archer.tooltip_text.contains("Key"))


func test_the_controls_stay_put_until_the_finger_has_lifted() -> void:
	var launch := _battle.launch.get_rect()
	var finger := InputEventScreenTouch.new()
	for down: bool in [true, false]:
		finger.pressed = down
		_battle._input(finger)
		assert_eq(_battle.launch.get_rect(), launch, "nothing slides under the finger")
		assert_true(_battle.hud.closer.visible)
	await wait_process_frames(1)
	assert_false(_battle.hud.closer.visible)


func test_the_copies_godot_makes_of_a_press_change_nothing() -> void:
	await _press(InputEventScreenTouch.new(), InputEvent.DEVICE_ID_EMULATION)
	assert_false(TouchMode.on, "a mouse press also arrives as a touch")
	TouchMode.on = true
	await _press(InputEventMouseButton.new(), InputEvent.DEVICE_ID_EMULATION)
	assert_true(TouchMode.on, "a touch also arrives as a mouse press")


func test_key_hints_show_with_a_mouse_and_go_on_a_touchscreen() -> void:
	var archer: Button = _battle.wheel.items.archer
	_battle.wheel.highlighted = archer
	assert_string_contains(_battle.wheel._tip_lines()[0], "Key")
	assert_string_contains(_battle.buttons.archer.tooltip_text, "Key")
	assert_string_contains(_battle.menu.resume.text, "Esc")
	assert_string_contains(_battle.menu.help.text, "Space")
	assert_string_contains(_battle.call_button.button.tooltip_text, "Key")

	await _press(InputEventScreenTouch.new())

	_battle.wheel.highlighted = archer
	assert_false(_battle.wheel._tip_lines()[0].contains("Key"))
	assert_false(_battle.buttons.archer.tooltip_text.contains("Key"))
	assert_eq(_battle.menu.resume.text, "Resume")
	assert_false(_battle.call_button.button.tooltip_text.contains("Key"))
	assert_false(_battle.menu.help.text.contains("Space"))
	assert_string_contains(_battle.menu.help.text, "Pinch")


func test_keys_still_work_after_a_touch() -> void:
	await _press(InputEventScreenTouch.new())
	_battle.hover = Vector2i(2, 2)
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_1
	key.physical_keycode = KEY_1
	_battle.board.hotkey(key)
	assert_eq(_battle.game_state.towers.size(), 1)


func test_the_launch_button_fills_the_room_the_zoom_buttons_leave() -> void:
	await _press(InputEventScreenTouch.new())
	assert_eq(_battle.launch.get_rect(), WideHud.TOUCH_LAUNCH)
	assert_false(_battle.launch.get_rect().intersects(_battle.pause_button.get_rect()))


func test_the_first_round_teaches_the_pinch_until_the_player_has_done_it() -> void:
	assert_false(_battle.hud.teaches_pinch(), "a mouse has the zoom buttons")
	TouchMode.on = true
	assert_true(_battle.hud.teaches_pinch())

	_pinch(80)

	assert_true(CameraGestures.pinched)
	assert_false(_battle.hud.teaches_pinch())


func test_the_pinch_hint_goes_after_the_first_round() -> void:
	TouchMode.on = true
	_battle.press_launch()
	assert_true(_battle.hud.teaches_pinch(), "round 1 is being fought")
	_battle.game_state.wave_in_progress = false
	assert_false(_battle.hud.teaches_pinch())


func test_the_pinch_hint_makes_way_for_details_and_the_build_list() -> void:
	TouchMode.on = true
	_battle._layout(true)
	_battle._toggle_add()
	assert_false(_battle.hud.teaches_pinch())
	_battle._toggle_add()
	_battle.game_state.place_tower(Vector2i(2, 2), "archer")
	_battle.build(Vector2i(2, 2))
	assert_false(_battle.hud.teaches_pinch())
