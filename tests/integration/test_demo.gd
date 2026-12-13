extends GutTest

const SCREEN = preload("res://ui/screens/battle_screen.tscn")


func _run_wave(battle) -> void:
	battle._launch()
	for tick in 3000:
		battle._tick()
		if battle.ended or not battle.game_state.wave_in_progress:
			return
	fail_test("Wave timed out")


func test_undefended_loss() -> void:
	var battle = add_child_autofree(SCREEN.instantiate())
	for wave in 10:
		_run_wave(battle)
		if battle.ended:
			break
	assert_true(battle.ended)
	assert_true(battle.game_state.is_game_over())


func test_build_and_survive() -> void:
	var battle = add_child_autofree(SCREEN.instantiate())
	var state: GameState = battle.game_state
	battle._choose("archer")
	battle._build(Vector2i(2, 2))
	battle._choose("archer")
	battle._build(Vector2i(6, 2))
	assert_eq(state.gold, 40)
	battle._launch()
	battle._launch()
	battle._process(1.0)
	assert_eq(state.enemies.size(), 0)
	assert_true(battle.paused)
	for wave in 10:
		_run_wave(battle)
		if battle.ended:
			break
		for tower in state.towers:
			battle._build(tower.position)
			if battle._options().size() and not battle.actions[0].disabled:
				battle._action(0)
		if state.gold >= 120 and state.towers.size() == 2:
			battle._choose("cannon")
			battle._build(Vector2i(4, 1))
	assert_true(battle.ended)
	assert_eq(state.current_wave, 10)
	assert_gt(state.shrine.hp, 0)


func test_build_limits_and_sale() -> void:
	var battle = add_child_autofree(SCREEN.instantiate())
	var state: GameState = battle.game_state
	battle._choose("archer")
	battle._build(state.shrine.position)
	battle._build(state.map_data.spawn_points[0])
	assert_eq(state.gold, 200)
	battle._build(Vector2i(2, 2))
	battle._build(Vector2i(3, 3))
	assert_eq(battle.selected, state.towers[0])
	battle._action(2)
	assert_eq(state.towers.size(), 0)
	assert_gt(state.gold, 120)
	battle._choose("wall")
	battle._build(Vector2i(2, 2))
	assert_eq(state.walls.size(), 1)
	battle._launch()
	battle._build(Vector2i(3, 2))
	assert_eq(state.walls.size(), 1)


func test_build_choice_clears_after_one_valid_placement() -> void:
	var battle = add_child_autofree(SCREEN.instantiate())
	battle._build(Vector2i(2, 2))
	assert_true(battle.game_state.towers.is_empty())
	battle._choose("archer")
	battle._build(battle.game_state.shrine.position)
	assert_eq(battle.choice, "archer")
	battle._build(Vector2i(2, 2))
	assert_eq(battle.choice, "")
	battle._build(Vector2i(6, 2))
	assert_eq(battle.game_state.towers.size(), 1)
	battle._choose("wall")
	battle._build(Vector2i(6, 2))
	battle._build(Vector2i(6, 3))
	assert_eq(battle.game_state.walls.size(), 1)
	assert_true(battle.launch.visible)
	assert_string_contains(battle.launch.text, "Start wave")


func test_settings_pause_blocks_build_and_speed_and_resumes_same_wave() -> void:
	var battle = add_child_autofree(SCREEN.instantiate())
	battle._choose("archer")
	battle.pause_button.pressed.emit()
	assert_true(battle.menu.visible)
	battle._speed()
	battle._build(Vector2i(2, 2))
	assert_eq(battle.speed, 1)
	assert_eq(battle.game_state.gold, 200)
	battle.menu.resume_requested.emit()
	assert_false(battle.menu.visible)
	assert_eq(battle.game_state.current_wave, 0)
	battle.launch.pressed.emit()
	assert_eq(battle.choice, "")
	assert_string_contains(battle.launch.text, "Pause")
	battle._process(0.15)
	battle.launch.pressed.emit()
	var clock: float = battle.effects.time
	battle._process(0.2)
	assert_eq(battle.effects.time, clock)
	battle.menu.resume_requested.emit()
	battle._process(0.1)
	assert_gt(battle.effects.time, clock)
	assert_eq(battle.game_state.current_wave, 1)
