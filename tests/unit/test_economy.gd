# gdlint: disable=max-public-methods
# GUT discovers each test as a public method.
extends GutTest

## Unit tests for Economy system

var _game_state: GameState


func before_each() -> void:
	_game_state = TestHelpers.create_test_game_state()


# ============================================
# calculate_kill_reward() tests
# ============================================


func test_calculate_kill_reward_basic() -> void:
	var data := TestHelpers.create_basic_enemy_data()
	data.gold_value = 15
	var enemy := SimEnemy.new()
	enemy.initialize(data, Vector2i.ZERO, _game_state.pathfinding)

	var reward := Economy.calculate_kill_reward(enemy, _game_state)

	assert_eq(reward, 15)


func test_calculate_kill_reward_high_value() -> void:
	var data := TestHelpers.create_basic_enemy_data()
	data.gold_value = 100  # Boss value
	var enemy := SimEnemy.new()
	enemy.initialize(data, Vector2i.ZERO, _game_state.pathfinding)

	var reward := Economy.calculate_kill_reward(enemy, _game_state)

	assert_eq(reward, 100)


# ============================================
# calculate_wave_bonus() tests
# ============================================


func test_calculate_wave_bonus_perfect_wave() -> void:
	var bonus := Economy.calculate_wave_bonus(100, false)

	# 25% perfect wave bonus
	assert_eq(bonus, 25)


func test_calculate_wave_bonus_took_damage() -> void:
	var bonus := Economy.calculate_wave_bonus(100, true)

	assert_eq(bonus, 0)


func test_calculate_wave_bonus_early_start() -> void:
	var bonus := Economy.calculate_wave_bonus(100, true, 5.0)

	# 10% early start bonus per 5 seconds
	assert_eq(bonus, 10)


func test_calculate_wave_bonus_early_start_max() -> void:
	var bonus := Economy.calculate_wave_bonus(100, true, 100.0)

	# Capped at 50%
	assert_eq(bonus, 50)


func test_calculate_wave_bonus_perfect_plus_early() -> void:
	var bonus := Economy.calculate_wave_bonus(100, false, 10.0)

	# 25% perfect + 20% early = 45%
	assert_eq(bonus, 45)


func test_calculate_wave_bonus_rush_doubles_early_only() -> void:
	var bonus := Economy.calculate_wave_bonus(100, true, 10.0, true)

	# 20% early * 2 = 40% (perfect skipped — took damage)
	assert_eq(bonus, 40)


func test_calculate_wave_bonus_rush_does_not_double_perfect() -> void:
	var bonus := Economy.calculate_wave_bonus(100, false, 0.0, true)

	# Perfect only — Rush must not double it
	assert_eq(bonus, 25)


func test_calculate_wave_bonus_rush_early_max() -> void:
	var bonus := Economy.calculate_wave_bonus(100, true, 100.0, true)

	# Cap 50% then ×2 => 100
	assert_eq(bonus, 100)


func test_calculate_wave_bonus_zero_gold() -> void:
	var bonus := Economy.calculate_wave_bonus(0, false)

	assert_eq(bonus, 0)


# ============================================
# calculate_interest() tests
# ============================================


func test_calculate_interest_basic() -> void:
	var interest := Economy.calculate_interest(100, true)

	# 5% interest
	assert_eq(interest, 5)


func test_calculate_interest_no_unlock() -> void:
	var interest := Economy.calculate_interest(100, false)

	assert_eq(interest, 0)


func test_calculate_interest_capped() -> void:
	var interest := Economy.calculate_interest(2000, true)

	# Capped at 50
	assert_eq(interest, 50)


func test_calculate_interest_zero_gold() -> void:
	var interest := Economy.calculate_interest(0, true)

	assert_eq(interest, 0)


func test_calculate_interest_rounds_down() -> void:
	var interest := Economy.calculate_interest(99, true)

	# 99 * 5% = 4.95 -> 4
	assert_eq(interest, 4)


# ============================================
# get_sell_value() tests
# ============================================


func test_get_sell_value_basic() -> void:
	var data := TestHelpers.create_basic_tower_data()
	var tower := SimTower.new()
	tower.initialize(data, Vector2i.ZERO)
	tower.total_cost = 100

	var value := Economy.get_sell_value(tower)

	# 90% return
	assert_eq(value, 90)


func test_get_sell_value_upgraded() -> void:
	var data := TestHelpers.create_basic_tower_data()
	var tower := SimTower.new()
	tower.initialize(data, Vector2i.ZERO)
	tower.total_cost = 200  # Base + upgrades

	var value := Economy.get_sell_value(tower)

	assert_eq(value, 180)


func test_get_sell_value_custom_rate() -> void:
	var data := TestHelpers.create_basic_tower_data()
	var tower := SimTower.new()
	tower.initialize(data, Vector2i.ZERO)
	tower.total_cost = 100

	var value := Economy.get_sell_value(tower, 50)

	assert_eq(value, 50)


func test_get_sell_value_refunds_build_phase_spend_in_full() -> void:
	var tower := SimTower.new()
	tower.total_cost = 200
	tower.build_phase_cost = 60

	var value := Economy.get_sell_value(tower, 50)

	assert_eq(value, 60 + 70)  # Fresh 60 in full, older 140 at 50%


func test_get_sell_value_accepts_walls() -> void:
	var wall := SimWall.new()
	wall.total_cost = 50

	assert_eq(Economy.get_sell_value(wall, 90), 45)


# ============================================
# Constants tests
# ============================================


func test_sell_rate_constant() -> void:
	assert_eq(Economy.SELL_RATE, 90)


func test_interest_rate_constant() -> void:
	assert_eq(Economy.INTEREST_RATE, 50)  # 5%


func test_interest_cap_constant() -> void:
	assert_eq(Economy.INTEREST_CAP, 50)


func test_perfect_wave_bonus_constant() -> void:
	assert_eq(Economy.PERFECT_WAVE_BONUS, 250)  # 25%
