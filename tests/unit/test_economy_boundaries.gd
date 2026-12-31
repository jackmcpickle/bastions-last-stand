extends GutTest

## Exact prices, thresholds and fixed-point rounding of the Economy rules.

var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()


func _enemy_worth(gold: int) -> SimEnemy:
	var data := TestHelpers.create_basic_enemy_data()
	data.gold_value = gold
	var enemy := SimEnemy.new()
	enemy.initialize(data, Vector2i.ZERO, _state.pathfinding)
	return enemy


func _with_tithe(rank: int) -> void:
	_state.talents = BattleTalents.of("light", {"righteousness_tithe": rank})


func test_kill_reward_without_talents_pays_the_exact_value() -> void:
	var reward := Economy.calculate_kill_reward(_enemy_worth(1000), _state)

	assert_eq(reward, 1000)
	assert_eq(_state.bounty_carry, 0)


func test_kill_reward_tithe_adds_ten_percent_per_rank() -> void:
	_with_tithe(1)

	var reward := Economy.calculate_kill_reward(_enemy_worth(1000), _state)

	assert_eq(reward, 1100)
	assert_eq(_state.bounty_carry, 0)


func test_kill_reward_tithe_keeps_the_fraction_for_later() -> void:
	_with_tithe(1)

	var reward := Economy.calculate_kill_reward(_enemy_worth(7), _state)

	assert_eq(reward, 7, "7.7 gold pays 7")
	assert_eq(_state.bounty_carry, 700, "and carries 0.7 gold (x1000)")


func test_kill_reward_worthless_enemy_carries_nothing() -> void:
	_with_tithe(1)

	var reward := Economy.calculate_kill_reward(_enemy_worth(0), _state)

	assert_eq(reward, 0)
	assert_eq(_state.bounty_carry, 0)


func test_wave_bonus_early_start_adds_ten_percent_per_five_seconds() -> void:
	var bonus := Economy.calculate_wave_bonus(1000, true, 10.0)

	assert_eq(bonus, 200)


func test_wave_bonus_early_start_caps_at_half_the_wave_gold() -> void:
	var bonus := Economy.calculate_wave_bonus(1000, true, 60.0)

	assert_eq(bonus, 500)


func test_kill_reward_tiny_bounty_carries_until_a_whole_gold() -> void:
	_state.talents = StubTalents.new("team", {"bounty_pct": 1})
	var rewards: Array[int] = []

	for i in 10:
		rewards.append(Economy.calculate_kill_reward(_enemy_worth(100), _state))

	assert_eq(rewards.slice(0, 9), [100, 100, 100, 100, 100, 100, 100, 100, 100])
	assert_eq(rewards[9], 101)


func test_upgrade_price_outside_tiers_two_and_three_is_zero() -> void:
	var data := TestHelpers.create_basic_tower_data()

	assert_eq(Economy.upgrade_price(data, 4, null), 0)
	assert_eq(Economy.upgrade_price(data, 1, null), 0)


func test_a_wave_that_pays_a_share_carries_the_rest_to_later_kills() -> void:
	var wave := SingleWaveData.new()
	wave.bounty_share = 800
	_state.wave_data = WaveData.new()
	_state.wave_data.waves.append(wave)
	_state.current_wave = 1

	var rewards: Array[int] = []
	for i in 5:
		rewards.append(Economy.calculate_kill_reward(_enemy_worth(2), _state))

	assert_eq(rewards, [1, 2, 1, 2, 2] as Array[int], "1.6 gold each")
	assert_eq(_state.bounty_carry, 0)
