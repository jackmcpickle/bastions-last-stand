extends GutTest

## Enemy regeneration and healing at the game's real 100 ms tick, and never on a corpse.

const TICK := TickProcessor.TICK_MS

var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()


func after_each() -> void:
	_state = null


func _enemy(at: Vector2i, hp: int) -> SimEnemy:
	var enemy := SimEnemy.new()
	enemy.initialize(TestHelpers.create_basic_enemy_data(), at, _state.pathfinding)
	enemy.hp = hp
	_state.enemies.append(enemy)
	return enemy


func _healer(at: Vector2i) -> SimEnemy:
	var healer := _enemy(at, 50)
	healer.healer_range = 3
	healer.heal_per_sec = 5000
	return healer


func test_regen_below_ten_hp_a_second_regenerates_at_its_rate_over_game_ticks() -> void:
	var enemy := _enemy(Vector2i(5, 10), 10)
	enemy.regen_per_sec = 5000

	for tick in 10:
		enemy.process_status_effects(TICK)

	assert_eq(enemy.hp, 15)


func test_shield_regen_below_ten_a_second_regenerates_over_game_ticks() -> void:
	var enemy := _enemy(Vector2i(5, 10), 10)
	enemy.max_shield_hp = 20
	enemy.shield_regen_per_sec = 8000

	for tick in 10:
		enemy.process_status_effects(TICK)

	assert_eq(enemy.shield_hp, 8)


func test_a_dead_enemy_does_not_regenerate_back_to_life() -> void:
	var enemy := _enemy(Vector2i(5, 10), 0)
	enemy.regen_per_sec = 50000

	enemy.process_status_effects(TICK)

	assert_eq(enemy.hp, 0)


func test_healer_does_not_heal_an_ally_that_already_died() -> void:
	_healer(Vector2i(5, 10))
	var corpse := _enemy(Vector2i(6, 10), 0)

	for tick in 10:
		EnemyAbilities.process_healer_effects(_state, TICK)

	assert_eq(corpse.hp, 0)


func test_a_dead_healer_heals_nobody() -> void:
	var healer := _healer(Vector2i(5, 10))
	healer.hp = 0
	var ally := _enemy(Vector2i(6, 10), 10)

	for tick in 10:
		EnemyAbilities.process_healer_effects(_state, TICK)

	assert_eq(ally.hp, 10)
