extends GutTest

## GameState waves: the spawn queue, spawned enemy health, the dead list and range lookups.

const ORIGIN := Vector2i(5, 5)

var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()


func after_each() -> void:
	_state = null


func _wave_data(count: int, spawn_point_index: int, delay_ms := 0) -> WaveData:
	var spawn := WaveSpawnData.new()
	spawn.enemy_id = "grunt"
	spawn.count = count
	spawn.spawn_point_index = spawn_point_index
	spawn.delay_ms = delay_ms
	var wave := SingleWaveData.new()
	wave.wave_number = 1
	wave.spawns = [spawn]
	var data := WaveData.new()
	data.waves = [wave]
	return data


func _unnumbered_waves(count: int) -> WaveData:
	var data := WaveData.new()
	var waves: Array[SingleWaveData] = []
	for i in range(count):
		waves.append(SingleWaveData.new())
	data.waves = waves
	return data


func _enemy_at(pos: Vector2) -> SimEnemy:
	var enemy := TestHelpers.create_enemy_at_position(pos)
	_state.enemies.append(enemy)
	return enemy


func test_start_wave_queues_every_enemy_and_announces_the_wave() -> void:
	watch_signals(_state)

	var started := _state.start_wave(1)

	assert_true(started)
	assert_eq(_state.wave_enemies_remaining, 5)
	assert_eq(_state.spawn_queue.size(), 5)
	assert_signal_emitted_with_parameters(_state, "wave_started", [1])


func test_start_wave_after_an_unfinished_queue_drops_the_leftover_spawns() -> void:
	_state.start_wave(1)
	_state.complete_wave()

	_state.start_wave(1)

	assert_eq(_state.spawn_queue.size(), 5)
	assert_eq(_state.wave_enemies_remaining, 5)


func test_process_spawns_waits_for_the_group_delay_before_the_first_enemy() -> void:
	_state.wave_data = _wave_data(1, 0, 500)
	_state.start_wave(1)

	_state.process_spawns(400)
	var early := _state.enemies.size()
	_state.process_spawns(100)

	assert_eq(early, 0)
	assert_eq(_state.enemies.size(), 1)


func test_process_spawns_waits_the_full_interval_between_enemies() -> void:
	_state.start_wave(1)
	_state.process_spawns(0)

	_state.process_spawns(799)

	assert_eq(_state.enemies.size(), 1)


func test_spawn_group_on_spawn_point_zero_spawns_every_enemy_there() -> void:
	var state := GameState.new()
	state.initialize(TestHelpers.create_multi_spawn_map_data(), _wave_data(2, 0), 1)
	state.register_enemy_data(TestHelpers.create_basic_enemy_data())
	state.start_wave(1)

	state.process_spawns(10000)

	assert_eq(state.enemies.size(), 2)
	assert_eq(state.enemies[0].grid_pos, Vector2(0, 5))
	assert_eq(state.enemies[1].grid_pos, Vector2(0, 5))


func test_spawn_enemy_in_an_unnumbered_wave_scales_by_its_position() -> void:
	_state.balance_config.wave_hp_scaling = true
	_state.wave_data = _unnumbered_waves(11)
	_state.current_wave = 11

	var enemy := _state.spawn_enemy_at_position("grunt", Vector2(0, 10))

	assert_eq(enemy.max_hp, 150)


func test_spawn_enemy_in_a_numbered_wave_scales_by_its_own_number() -> void:
	_state.balance_config.wave_hp_scaling = true
	_state.wave_data = _unnumbered_waves(11)
	_state.wave_data.waves[10].wave_number = 1
	_state.current_wave = 11

	var enemy := _state.spawn_enemy_at_position("grunt", Vector2(0, 10))

	assert_eq(enemy.max_hp, 100)


func test_track_dead_enemy_keeps_only_the_twenty_most_recent() -> void:
	for i in range(21):
		_state.track_dead_enemy(TestHelpers.create_enemy_at_position(Vector2(i, 0)))

	assert_eq(_state.dead_enemies.size(), 20)
	assert_eq(_state.dead_enemies[0].position, Vector2(1, 0))
	assert_eq(_state.dead_enemies[19].position, Vector2(20, 0))


func test_get_enemies_in_range_includes_enemies_on_the_range_edge() -> void:
	var right := _enemy_at(Vector2(7, 5))
	var below := _enemy_at(Vector2(5, 7))
	var here := _enemy_at(Vector2(5, 5))

	var found := _state.get_enemies_in_range(ORIGIN, 2)

	assert_eq(found, [right, below, here])


func test_get_enemies_in_range_excludes_enemies_past_the_edge() -> void:
	_enemy_at(Vector2(5, 8))
	_enemy_at(Vector2(2, 5))
	var near := _enemy_at(Vector2(4, 4))

	var found := _state.get_enemies_in_range(ORIGIN, 2)

	assert_eq(found, [near])


func test_get_enemies_in_range_zero_finds_only_an_enemy_on_the_tile() -> void:
	var here := _enemy_at(Vector2(5, 5))
	_enemy_at(Vector2(6, 5))

	var found := _state.get_enemies_in_range(ORIGIN, 0)

	assert_eq(found, [here])
