extends GutTest

## The battle screen between waves: the break counts down on the launch button at the
## battle speed, and the wave it starts does not interrupt what the player is doing.

var _battle: BattleScreen


func before_each() -> void:
	_battle = add_child_autofree(FieldBattle.create())
	_battle.set_process(false)
	_battle.input_grace.duration_ms = 0
	_battle._set_speed(1)


func after_each() -> void:
	SceneManager.game_speed = 1


## Plays wave 1 with nothing to fight, earning `kill_gold`.
func _clear_wave(kill_gold := 0) -> void:
	_battle.press_launch()
	_battle.game_state.spawn_queue.clear()
	_battle.game_state.wave_gold_earned = kill_gold
	_battle._tick()


func _run(seconds: float) -> void:
	for step in roundi(seconds / 0.1):
		_battle._process(0.1)


func test_wave_one_waits_for_the_player() -> void:
	_run(30)

	assert_false(_battle.game_state.wave_in_progress)
	assert_eq(_battle.launch.text, "Start wave 1")


func test_the_button_counts_down_and_shows_the_gold() -> void:
	_clear_wave(200)
	assert_eq(_battle.launch.text, "Next in 20 s  +20 g")

	_run(10)
	assert_eq(_battle.launch.text, "Next in 10 s  +10 g")


func test_the_countdown_fits_its_button_with_the_gold_of_a_late_wave() -> void:
	_clear_wave(99990)

	assert_eq(_battle.launch.text, "Next in 20 s  +9999 g")
	assert_lte(_battle.launch.get_combined_minimum_size().x, 230.0)


func test_four_times_speed_makes_the_break_four_times_shorter() -> void:
	_clear_wave()
	_battle._set_speed(4)
	_run(4.8)
	var before := _battle.game_state.wave_in_progress
	_run(0.4)

	assert_false(before)
	assert_true(_battle.game_state.wave_in_progress)
	assert_eq(_battle.game_state.current_wave, 2)
	assert_eq(_battle.launch.text, "Pause")


func test_settings_stop_the_break() -> void:
	_clear_wave()
	_battle._toggle_pause()
	_run(30)

	assert_false(_battle.game_state.wave_in_progress)
	assert_eq(_battle.game_state.break_ms, RoundBreak.LENGTH_MS)


func test_n_and_the_button_start_the_wave_for_the_gold() -> void:
	for press: Callable in [_battle.call_button.press, _battle.press_launch]:
		_battle.game_state.wave_in_progress = false
		_battle.game_state.current_wave = 0
		_clear_wave(200)
		var gold := _battle.game_state.gold
		press.call()

		assert_eq(_battle.game_state.current_wave, 2)
		assert_eq(_battle.game_state.gold, gold + 20)


func test_a_wave_that_starts_by_itself_keeps_the_tool_in_hand() -> void:
	_clear_wave()
	_battle.choose("archer")
	_run(20.2)

	assert_true(_battle.game_state.wave_in_progress)
	assert_eq(_battle.choice, "archer")


func test_a_press_just_after_the_wave_starts_itself_does_not_pause() -> void:
	_battle.input_grace.duration_ms = InputGrace.DURATION_MS
	_battle.input_grace.clock = func() -> int: return 0
	_clear_wave()
	_run(20.2)
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	_battle._input(space)

	assert_true(_battle.game_state.wave_in_progress)
	assert_false(_battle.paused)


func test_a_press_held_while_the_wave_changes_does_nothing_on_release() -> void:
	# Its own viewport: the test runner's panel would take the clicks.
	var view: SubViewport = add_child_autofree(SubViewport.new())
	view.size = Vector2i(1280, 720)
	_battle = FieldBattle.create()
	view.add_child(_battle)
	_battle.set_process(false)
	_battle.input_grace.duration_ms = 0
	_battle.press_launch()

	_mouse(view, true)
	_battle.game_state.spawn_queue.clear()
	_battle._tick()
	_mouse(view, false)
	assert_false(_battle.game_state.wave_in_progress, "the break was skipped")

	_mouse(view, true)
	_run(20.2)
	_mouse(view, false)
	assert_true(_battle.game_state.wave_in_progress)
	assert_false(_battle.paused, "the new wave was paused")

	_mouse(view, true)
	_mouse(view, false)
	assert_true(_battle.paused, "a whole press still works")


func _mouse(view: SubViewport, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = _battle.launch.get_global_rect().get_center()
	event.global_position = event.position
	view.push_input(event, true)
