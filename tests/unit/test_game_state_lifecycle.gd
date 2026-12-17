extends GutTest

## GameState setup, replay, shrine damage and the end-of-wave payout.

const TILE := Vector2i(5, 5)
const NEXT_TILE := Vector2i(6, 5)

var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()


func after_each() -> void:
	_state = null


func _completed_wave_gold(wave_gold: int) -> int:
	_state.start_wave(1)
	_state.wave_gold_earned = wave_gold
	var before := _state.gold
	_state.complete_wave()
	return _state.gold - before


func test_new_state_before_initialize_has_no_wave_and_empty_tallies() -> void:
	var state := GameState.new()

	assert_eq(state.current_wave, 0)
	assert_false(state.wave_in_progress)
	assert_eq(state.wave_enemies_remaining, 0)
	assert_eq(state.wave_gold_earned, 0)
	assert_false(state.wave_shrine_damaged)
	assert_eq(state.bounty_carry, 0)
	assert_eq(state.total_gold_earned, 0)
	assert_eq(state.total_gold_spent, 0)
	assert_eq(state.total_damage_dealt, 0)
	assert_eq(state.enemies_killed, 0)
	assert_eq(state.enemies_leaked, 0)


func test_initialize_without_a_seed_uses_seed_zero() -> void:
	var state := GameState.new()
	var other := GameState.new()

	state.initialize(TestHelpers.create_basic_map_data(), TestHelpers.create_basic_wave_data())
	other.initialize_with_config(
		TestHelpers.create_basic_map_data(), TestHelpers.create_basic_wave_data(), null
	)

	assert_eq(state.rng.get_seed(), 0)
	assert_eq(other.rng.get_seed(), 0)


func test_initialize_with_a_zero_hp_shrine_config_keeps_one_hp() -> void:
	var config := BalanceConfig.new()
	config.shrine_hp = 0
	var state := GameState.new()

	state.initialize_with_config(
		TestHelpers.create_basic_map_data(), TestHelpers.create_basic_wave_data(), config
	)

	assert_eq(state.shrine.max_hp, 1)
	assert_eq(state.shrine.hp, 1)


func test_initialize_again_after_a_battle_resets_the_battle_but_keeps_the_kit() -> void:
	var kit := DefenseKit.new()
	_state.kit = kit
	_state.gold = 1000
	_state.place_tower(TILE, "archer")
	_state.place_wall(NEXT_TILE)
	_state.start_wave(1, 12.0)
	_state.process_spawns(0)
	_state.remove_enemy(_state.enemies[0], true)
	_state.process_spawns(800)
	_state.remove_enemy(_state.enemies[0], false)
	_state.process_spawns(800)
	_state.track_dead_enemy(_state.enemies[0])
	_state.add_ground_effect(TestHelpers.create_test_ground_effect(Vector2(3, 3), 1000, 1000))
	_state.add_delayed_damage(500, Vector2(3, 3), 1000, 1.0)
	_state.damage_shrine(5)
	_state.total_damage_dealt = 9000
	_state.bounty_carry = 400

	_state.initialize(_state.map_data, _state.wave_data, 12345)

	assert_eq(_state.kit, kit)
	assert_eq(_state.gold, _state.balance_config.starting_gold)
	assert_eq(_state.current_wave, 0)
	assert_eq(_state.towers.size(), 0)
	assert_eq(_state.walls.size(), 0)
	assert_eq(_state.enemies.size(), 0)
	assert_eq(_state.ground_effects.size(), 0)
	assert_eq(_state.delayed_damage_queue.size(), 0)
	assert_eq(_state.dead_enemies.size(), 0)
	assert_eq(_state.total_gold_earned, 0)
	assert_eq(_state.total_gold_spent, 0)
	assert_eq(_state.total_damage_dealt, 0)
	assert_eq(_state.enemies_killed, 0)
	assert_eq(_state.enemies_leaked, 0)
	assert_false(_state.wave_in_progress)
	assert_eq(_state.wave_gold_earned, 0)
	assert_false(_state.wave_shrine_damaged)
	assert_eq(_state.wave_seconds_early, 0.0)
	assert_eq(_state.bounty_carry, 0)


func test_damage_shrine_reports_the_hit_and_remaining_hp() -> void:
	watch_signals(_state)

	_state.damage_shrine(30)

	assert_signal_emitted_with_parameters(_state, "shrine_damaged", [30, 70])
	assert_signal_not_emitted(_state, "game_over")


func test_damage_shrine_lethal_hit_ends_the_wave_as_a_loss() -> void:
	_state.start_wave(1)
	watch_signals(_state)

	_state.damage_shrine(500)

	assert_eq(_state.shrine.hp, 0)
	assert_false(_state.wave_in_progress)
	assert_signal_emitted_with_parameters(_state, "game_over", [false])


func test_damage_shrine_of_zero_keeps_the_perfect_wave_bonus() -> void:
	_state.start_wave(1)
	_state.damage_shrine(0)
	_state.wave_gold_earned = 40
	var before := _state.gold

	_state.complete_wave()

	assert_eq(_state.gold - before, 10)


func test_complete_wave_pays_a_one_gold_perfect_bonus() -> void:
	var gained := _completed_wave_gold(4)

	assert_eq(gained, 1)
	assert_eq(_state.total_gold_earned, 1)


func test_complete_wave_pays_one_gold_of_interest_and_counts_it_as_earned() -> void:
	_state.balance_config.interest_unlocked = true
	_state.gold = 20

	var gained := _completed_wave_gold(0)

	assert_eq(gained, 1)
	assert_eq(_state.total_gold_earned, 1)


func test_complete_wave_final_wave_ends_the_game_as_a_win() -> void:
	_state.start_wave(1)
	watch_signals(_state)

	_state.complete_wave()

	assert_signal_emitted_with_parameters(_state, "wave_completed", [1])
	assert_signal_emitted_with_parameters(_state, "game_over", [true])


func test_complete_wave_before_the_final_wave_does_not_end_the_game() -> void:
	_state.wave_data = TestHelpers.create_multi_wave_data(2)
	_state.start_wave(1)
	watch_signals(_state)

	_state.complete_wave()

	assert_signal_emitted(_state, "wave_completed")
	assert_signal_not_emitted(_state, "game_over")
