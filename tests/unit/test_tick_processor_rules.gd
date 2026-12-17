extends GutTest

## The order and bookkeeping of one simulation tick, and of whole-wave runs, seen
## through TickProcessor. Enemies here stand still unless a test says otherwise.

var _state: GameState
var _ticks: TickProcessor


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()
	var post := TestHelpers.create_basic_enemy_data("post")
	post.speed = 0
	_state.register_enemy_data(post)
	_ticks = TickProcessor.new(_state)


func after_each() -> void:
	_ticks = null
	_state = null


func test_process_tick_with_a_dead_shrine_and_a_finished_wave_reports_a_loss() -> void:
	_start_quiet_wave()
	_state.shrine.hp = 0

	var result := _ticks.process_tick()

	assert_eq(result, TickProcessor.TickResult.GAME_OVER_LOSS)


func test_process_tick_on_the_last_wave_with_nothing_left_reports_a_win() -> void:
	_start_quiet_wave()

	var result := _ticks.process_tick()

	assert_eq(result, TickProcessor.TickResult.GAME_OVER_WIN)


func test_process_tick_repairs_a_self_repairing_wall_during_a_wave() -> void:
	var wall := _state.place_wall(Vector2i(10, 2))
	wall.special = {"self_repair": 10}
	wall.hp = 50
	_start_quiet_wave()
	_post_at(Vector2(2, 15))

	_run(10)

	assert_eq(wall.hp, 60, "10 hp per second for one second")


func test_process_tick_lets_a_healer_mend_a_wounded_ally() -> void:
	var healer_data := TestHelpers.create_healer_enemy_data()
	healer_data.speed = 0
	healer_data.special = {"healer_range": 3, "heal_per_sec": 50000}
	_state.register_enemy_data(healer_data)
	_start_quiet_wave()
	_state.spawn_enemy_at_position("healer", Vector2(4, 4))
	var ally := _post_at(Vector2(5, 4))
	ally.hp = 50

	_ticks.process_tick()

	assert_eq(ally.hp, 55, "50 hp per second heals 5 in one tick")


func test_process_tick_lets_a_boss_spawn_its_brood() -> void:
	_start_quiet_wave()
	var queen := _post_at(Vector2(4, 4))
	queen.is_boss = true
	queen.spawns_enemy = "post"
	queen.spawns_remaining = 1
	queen.spawn_interval_ms = 5000
	queen.spawn_timer_ms = 100

	_ticks.process_tick()

	assert_eq(_state.enemies.size(), 2)


func test_process_tick_burns_an_enemy_in_a_ground_pool_and_counts_the_damage() -> void:
	_start_quiet_wave()
	var enemy := _post_at(Vector2(6, 6))
	_state.ground_effects.append(SimGroundEffect.new(Vector2(6, 6), 1.0, 20000, 2000))

	_run(5)

	assert_eq(enemy.hp, 90, "20 dps over a half-second pulse")
	assert_eq(_state.total_damage_dealt, 10000)


func test_process_tick_removes_every_expired_ground_pool_and_keeps_the_rest() -> void:
	_start_quiet_wave()
	_post_at(Vector2(15, 15))
	var lasting := SimGroundEffect.new(Vector2(2, 2), 1.0, 0, 5000)
	_state.ground_effects.append(SimGroundEffect.new(Vector2(2, 2), 1.0, 0, 100))
	_state.ground_effects.append(lasting)
	_state.ground_effects.append(SimGroundEffect.new(Vector2(2, 2), 1.0, 0, 100))

	_ticks.process_tick()

	assert_eq(_state.ground_effects, [lasting])


func test_process_tick_holds_delayed_damage_until_its_time_runs_out() -> void:
	_start_quiet_wave()
	var enemy := _post_at(Vector2(6, 6))
	_queue_blast(Vector2(6, 6), 30000, 2.0, 101)

	_ticks.process_tick()

	assert_eq(enemy.hp, 100, "one millisecond still to go")
	assert_eq(_state.delayed_damage_queue.size(), 1)


func test_process_tick_lands_delayed_damage_on_the_tick_it_falls_due() -> void:
	_start_quiet_wave()
	var enemy := _post_at(Vector2(6, 6))
	_queue_blast(Vector2(6, 6), 30000, 2.0, 200)
	watch_signals(_state)

	_run(2)

	assert_eq(enemy.hp, 70)
	assert_eq(_state.total_damage_dealt, 30000)
	assert_true(_state.delayed_damage_queue.is_empty())
	assert_signal_emitted_with_parameters(_state, "blast_triggered", [Vector2(6, 6), 2.0])


func test_process_tick_delayed_blast_reaches_exactly_its_radius_and_no_further() -> void:
	_start_quiet_wave()
	var edge := _post_at(Vector2(8, 6))
	var beyond := _post_at(Vector2(6, 8.5))
	var diagonal := _post_at(Vector2(4.6, 4.6))
	_queue_blast(Vector2(6, 6), 30000, 2.0, 100)

	_ticks.process_tick()

	assert_eq(edge.hp, 70, "a target on the rim is hit")
	assert_eq(beyond.hp, 100, "a target past the rim is spared")
	assert_eq(diagonal.hp, 70, "distance counts both axes")


func test_process_tick_delayed_blast_without_a_radius_hits_nothing_and_is_dropped() -> void:
	_start_quiet_wave()
	var enemy := _post_at(Vector2(6, 6))
	_queue_blast(Vector2(6, 6), 30000, 0.0, 100)
	watch_signals(_state)

	_ticks.process_tick()

	assert_eq(enemy.hp, 100)
	assert_true(_state.delayed_damage_queue.is_empty())
	assert_signal_not_emitted(_state, "blast_triggered")


func test_process_tick_delayed_blast_under_one_tile_still_hits_the_enemy_beneath() -> void:
	_start_quiet_wave()
	var enemy := _post_at(Vector2(6, 6))
	_queue_blast(Vector2(6, 6), 30000, 0.5, 100)

	_ticks.process_tick()

	assert_eq(enemy.hp, 70)


func test_process_tick_removes_every_landed_blast_and_keeps_the_pending_one() -> void:
	_start_quiet_wave()
	_post_at(Vector2(15, 15))
	_queue_blast(Vector2(2, 2), 1000, 1.0, 100)
	_queue_blast(Vector2(2, 2), 1000, 1.0, 900)
	_queue_blast(Vector2(2, 2), 1000, 1.0, 100)

	_ticks.process_tick()

	assert_eq(_state.delayed_damage_queue.size(), 1)
	assert_eq(_state.delayed_damage_queue[0].time_ms, 800)


func test_run_wave_reports_a_cleared_wave_with_its_tick_count_and_totals() -> void:
	_use_empty_waves(3)

	var result := _ticks.run_wave(1)

	assert_true(result.success)
	assert_eq(result.ticks, 1)
	assert_eq(result.shrine_hp, _state.shrine.hp)
	assert_eq(result.gold, _state.gold)


func test_run_wave_reports_a_won_final_wave_as_a_success() -> void:
	_use_empty_waves(1)

	var result := _ticks.run_wave(1)

	assert_true(result.success)
	assert_eq(result.ticks, 1)


func test_run_wave_reports_a_fallen_shrine_as_a_failure() -> void:
	_use_empty_waves(3)
	_state.shrine.hp = 0

	var result := _ticks.run_wave(1)

	assert_false(result.success)
	assert_eq(result.ticks, 1)
	assert_eq(result.shrine_hp, 0)
	assert_eq(result.gold, _state.gold)


func test_run_wave_that_cannot_start_reports_no_ticks() -> void:
	_use_empty_waves(1)
	_state.start_wave(1)

	var result := _ticks.run_wave(1)

	assert_false(result.success)
	assert_eq(result.ticks, 0)
	assert_eq(result.shrine_hp, 0)
	assert_eq(result.gold, 0)


func test_run_all_waves_calls_the_builder_before_every_wave_and_wins() -> void:
	_use_empty_waves(3)
	var seen: Array[int] = []
	var record := func(_s: GameState, wave: int) -> void: seen.append(wave)

	var result := _ticks.run_all_waves(record)

	assert_eq(seen, [1, 2, 3])
	assert_true(result.won)
	assert_eq(result.final_wave, 3)
	assert_eq(result.wave_results.size(), 3)


func test_run_all_waves_stops_at_the_first_lost_wave() -> void:
	_use_empty_waves(3)
	_state.shrine.hp = 0

	var result := _ticks.run_all_waves()

	assert_false(result.won)
	assert_eq(result.final_wave, 1)
	assert_eq(result.wave_results.size(), 1)


func test_run_all_waves_with_a_fallen_shrine_on_the_last_wave_is_not_a_win() -> void:
	_use_empty_waves(1)
	_state.shrine.hp = 0

	var result := _ticks.run_all_waves()

	assert_false(result.won)
	assert_eq(result.final_wave, 1)


func test_run_all_waves_stamps_the_run_with_its_start_and_end_time() -> void:
	_use_empty_waves(2)
	var before := Time.get_ticks_msec()

	var result := _ticks.run_all_waves()

	var after := Time.get_ticks_msec()
	assert_between(result.start_time, before, after)
	assert_between(result.end_time, result.start_time, after)


func test_run_all_waves_wins_with_a_single_point_of_shrine_health_left() -> void:
	_use_empty_waves(2)
	_state.shrine.hp = 1

	var result := _ticks.run_all_waves()

	assert_true(result.won)


func test_run_all_waves_with_no_waves_reaches_wave_zero() -> void:
	_use_empty_waves(0)

	var result := _ticks.run_all_waves()

	assert_eq(result.final_wave, 0)
	assert_true(result.wave_results.is_empty())


func _start_quiet_wave() -> void:
	## Wave 1 of the one-wave test data, in progress with nothing left to spawn
	_state.start_wave(1)
	_state.spawn_queue.clear()


func _post_at(pos: Vector2) -> SimEnemy:
	return _state.spawn_enemy_at_position("post", pos)


func _queue_blast(pos: Vector2, damage: int, radius: float, time_ms: int) -> void:
	_state.delayed_damage_queue.append(
		{"time_ms": time_ms, "position": pos, "damage": damage, "aoe_radius": radius}
	)


func _run(count: int) -> void:
	for i in count:
		_ticks.process_tick()


func _use_empty_waves(count: int) -> void:
	## Replace the wave list with `count` waves that spawn nothing
	var waves: Array[SingleWaveData] = []
	for i in count:
		var wave := SingleWaveData.new()
		wave.wave_number = i + 1
		waves.append(wave)
	_state.wave_data.waves = waves
