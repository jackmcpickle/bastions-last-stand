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
	battle._build(Vector2i(2, 2))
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
