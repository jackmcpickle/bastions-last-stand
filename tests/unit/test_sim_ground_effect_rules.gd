extends GutTest

## SimGroundEffect pulses: when a pool burns, whom it reaches, and when it ends.
## A 20 dps pool pulses every 500 ms for 10000 (x1000), so 10 hp a pulse.

const DPS := 20000
const PULSE := 10000

var _pool: SimGroundEffect


func before_each() -> void:
	_pool = SimGroundEffect.new(Vector2(5, 5), 2.0, DPS, 3000)


func after_each() -> void:
	_pool = null


func test_new_pool_converts_damage_per_second_to_damage_per_pulse() -> void:
	var pool := SimGroundEffect.new(Vector2.ZERO, 1.0, 30000, 1000)

	var per_pulse := pool.damage_per_tick

	assert_eq(per_pulse, 15000)


func test_new_pool_keeps_its_position_radius_and_duration() -> void:
	var pool := SimGroundEffect.new(Vector2(3, 4), 1.5, DPS, 1200)

	var shape := [pool.position, pool.radius, pool.remaining_ms, pool.next_tick_ms]

	assert_eq(shape, [Vector2(3, 4), 1.5, 1200, 500])


func test_new_pool_without_arguments_is_a_harmless_one_tile_pool_at_the_origin() -> void:
	var pool := SimGroundEffect.new()

	var shape := [pool.position, pool.radius, pool.damage_per_tick, pool.remaining_ms]

	assert_eq(shape, [Vector2.ZERO, 1.0, 0, 0])


func test_process_before_the_first_pulse_deals_nothing() -> void:
	var enemy := _enemy_at(Vector2(5, 5))

	var dealt := _pool.process(499, [enemy])

	assert_eq(dealt, 0)
	assert_eq(enemy.hp, 100)


func test_process_pulses_exactly_when_the_interval_elapses() -> void:
	var enemy := _enemy_at(Vector2(5, 5))
	_pool.process(400, [enemy])

	var dealt := _pool.process(100, [enemy])

	assert_eq(dealt, PULSE)
	assert_eq(enemy.hp, 90)


func test_process_waits_a_full_interval_before_the_next_pulse() -> void:
	var enemy := _enemy_at(Vector2(5, 5))
	_pool.process(500, [enemy])
	enemy.pool_burn_ms = 0

	var early := _pool.process(400, [enemy])
	var on_time := _pool.process(100, [enemy])

	assert_eq([early, on_time], [0, PULSE])


func test_process_marks_a_burned_enemy_for_one_interval() -> void:
	var enemy := _enemy_at(Vector2(5, 5))

	_pool.process(500, [enemy])

	assert_eq(enemy.pool_burn_ms, 500)


func test_process_spares_an_enemy_still_burning_from_another_pool() -> void:
	var enemy := _enemy_at(Vector2(5, 5))
	enemy.pool_burn_ms = 1

	var dealt := _pool.process(500, [enemy])

	assert_eq(dealt, 0)
	assert_eq(enemy.hp, 100)


func test_process_reaches_an_enemy_exactly_on_the_rim() -> void:
	var enemy := _enemy_at(Vector2(5, 7))

	var dealt := _pool.process(500, [enemy])

	assert_eq(dealt, PULSE)


func test_process_misses_an_enemy_just_past_the_rim() -> void:
	var enemy := _enemy_at(Vector2(7.1, 5))

	var dealt := _pool.process(500, [enemy])

	assert_eq(dealt, 0)
	assert_eq(enemy.hp, 100)


func test_process_measures_distance_on_both_axes() -> void:
	var near := _enemy_at(Vector2(6.4, 6.4))
	var far := _enemy_at(Vector2(6.5, 6.5))

	var dealt := _pool.process(500, [near, far])

	assert_eq(dealt, PULSE)
	assert_eq([near.hp, far.hp], [90, 100])


func test_process_returns_the_damage_dealt_to_every_enemy_in_reach() -> void:
	var enemies := [_enemy_at(Vector2(5, 5)), _enemy_at(Vector2(4, 5)), _enemy_at(Vector2(5, 6))]

	var dealt := _pool.process(500, enemies)

	assert_eq(dealt, 3 * PULSE)


func test_is_expired_is_false_while_time_remains() -> void:
	_pool.process(2999, [])

	var expired := _pool.is_expired()

	assert_false(expired)


func test_is_expired_is_true_when_time_runs_out_exactly() -> void:
	_pool.process(3000, [])

	var expired := _pool.is_expired()

	assert_true(expired)


func _enemy_at(pos: Vector2) -> SimEnemy:
	return TestHelpers.create_enemy_at_position(pos)
