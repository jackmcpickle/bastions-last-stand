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


func test_can_afford_wall_with_exactly_its_cost_is_true() -> void:
	_state.gold = Economy.WALL_COST

	assert_true(Economy.can_afford_wall(_state))


func test_can_afford_wall_one_gold_short_is_false() -> void:
	_state.gold = Economy.WALL_COST - 1

	assert_false(Economy.can_afford_wall(_state))


func test_can_afford_tower_with_exactly_its_cost_is_true() -> void:
	_state.gold = 80

	assert_true(Economy.can_afford_tower("archer", _state))


func test_can_afford_upgrade_with_exactly_its_price_is_true() -> void:
	var tower := TestHelpers.create_tower_at_position(Vector2i(2, 2))
	_state.gold = 60

	assert_true(Economy.can_afford_upgrade(tower, "A", _state))


func test_can_afford_upgrade_one_gold_short_is_false() -> void:
	var tower := TestHelpers.create_tower_at_position(Vector2i(2, 2))
	_state.gold = 59

	assert_false(Economy.can_afford_upgrade(tower, "A", _state))
