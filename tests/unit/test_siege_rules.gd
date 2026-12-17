extends GutTest

## Siege breach costs for towers and wrecked structures, and when a halted enemy has
## a structure to strike. Column 10 of the 20x20 basic map is walled off.

const BREACH := Vector2i(10, 10)

var _game_state: GameState
var _enemy: SimEnemy


func before_each() -> void:
	_game_state = TestHelpers.create_test_game_state()
	TestHelpers.seal_column(_game_state, 10)
	_enemy = _game_state.spawn_enemy_at_position("grunt", Vector2(9, 10))
	_enemy.path = [Vector2i(9, 10), BREACH, Vector2i(11, 10)]
	_enemy.path_index = 1


func after_each() -> void:
	_enemy = null
	_game_state = null


func test_breach_costs_charge_a_tower_one_step_per_twenty_health() -> void:
	var tower := _game_state.place_tower(Vector2i(5, 3), "archer")
	tower.hp = 100

	var costs := Siege.breach_costs(_game_state)

	assert_eq(costs[Vector2i(5, 3)], 5)


func test_breach_costs_charge_a_wrecked_tower_nothing_extra() -> void:
	var tower := _game_state.place_tower(Vector2i(5, 3), "archer")
	tower.hp = -60

	var costs := Siege.breach_costs(_game_state)

	assert_eq(costs[Vector2i(5, 3)], 0)


func test_breach_costs_charge_a_wrecked_wall_nothing_extra() -> void:
	_game_state.structure_at(Vector2i(10, 4)).hp = -60

	var costs := Siege.breach_costs(_game_state)

	assert_eq(costs[Vector2i(10, 4)], 0)


func test_breach_target_of_a_halted_enemy_beside_its_breach_is_the_wall() -> void:
	_enemy.is_breaching = true

	var target := Siege.breach_target(_game_state, _enemy)

	assert_eq(target, _game_state.structure_at(BREACH))


func test_breach_target_of_a_walking_enemy_beside_a_wall_is_null() -> void:
	_enemy.is_breaching = false

	var target := Siege.breach_target(_game_state, _enemy)

	assert_null(target)


func test_breach_target_past_the_end_of_the_route_is_null() -> void:
	_enemy.is_breaching = true
	_enemy.path_index = _enemy.path.size()

	var target := Siege.breach_target(_game_state, _enemy)

	assert_null(target)


func test_breach_target_out_of_melee_reach_is_null() -> void:
	_enemy.is_breaching = true
	_enemy.grid_pos = Vector2(8.9, 10)

	var target := Siege.breach_target(_game_state, _enemy)

	assert_null(target)
