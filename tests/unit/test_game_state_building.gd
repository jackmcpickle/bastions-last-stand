extends GutTest

## GameState building: walls, upgrades, spending, selling and repathing ground enemies.

const TILE := Vector2i(5, 5)
const ROAD := 10  # Row of the spawn and the shrine on the basic map
const FAR_TILE := Vector2i(2, 2)

var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()
	_state.register_tower_data(TestHelpers.create_tower_with_upgrades())
	_state.gold = 1000


func after_each() -> void:
	_state = null


func _ground_enemy_at(pos: Vector2) -> SimEnemy:
	return _state.spawn_enemy_at_position("grunt", pos)


func test_place_wall_without_wall_data_builds_a_plain_hundred_hp_wall() -> void:
	var state := GameState.new()
	state.initialize(TestHelpers.create_basic_map_data(), TestHelpers.create_basic_wave_data())

	var wall := state.place_wall(TILE)

	assert_eq(wall.position, TILE)
	assert_eq(wall.hp, 100)
	assert_eq(wall.max_hp, 100)
	assert_eq(state.structure_at(TILE), wall)


func test_place_wall_on_a_spawn_point_is_refused_and_costs_nothing() -> void:
	var spawn: Vector2i = _state.map_data.spawn_points[0]

	var wall := _state.place_wall(spawn)

	assert_false(_state.can_place_wall(spawn))
	assert_null(wall)
	assert_eq(_state.gold, 1000)


func test_place_wall_counts_its_cost_as_spent() -> void:
	_state.place_wall(TILE)

	assert_eq(_state.total_gold_spent, _state.balance_config.wall_cost)


func test_upgrade_tower_counts_its_cost_as_spent() -> void:
	var tower := _state.place_tower(TILE, "upgradeable")

	_state.upgrade_tower(tower, "test_upgrade_2_A")

	assert_eq(_state.total_gold_spent, 80 + 60)


func test_upgrade_wall_counts_its_cost_as_spent() -> void:
	var wall := _state.place_wall(TILE)

	_state.upgrade_wall(wall, "wall_reinforced")

	assert_eq(_state.total_gold_spent, _state.balance_config.wall_cost + 40)


func test_can_upgrade_tower_to_tier_three_before_tier_two_is_refused() -> void:
	var tower := _state.place_tower(TILE, "upgradeable")

	var allowed := _state.can_upgrade_tower(tower, "test_upgrade_3_A1")
	var upgraded := _state.upgrade_tower(tower, "test_upgrade_3_A1")

	assert_false(allowed)
	assert_false(upgraded)
	assert_eq(tower.tier, 1)


func test_can_upgrade_wall_short_of_gold_is_refused() -> void:
	var wall := _state.place_wall(TILE)
	_state.gold = 39

	var allowed := _state.can_upgrade_wall(wall, "wall_reinforced")

	assert_false(allowed)


func test_sell_after_a_wave_started_refunds_only_the_sell_rate() -> void:
	var tower := _state.place_tower(TILE, "archer")
	var wall := _state.place_wall(FAR_TILE)
	_state.start_wave(1)
	_state.complete_wave()

	var tower_refund := _state.sell(tower)
	var wall_refund := _state.sell(wall)

	assert_eq(tower_refund, tower.total_cost * 90 / 100)
	assert_eq(wall_refund, wall.total_cost * 90 / 100)
	assert_false(tower in _state.towers, "the tower was sold")
	assert_false(wall in _state.walls, "the wall was sold")


func test_destroy_tower_not_on_the_board_changes_nothing() -> void:
	var wall := _state.place_wall(TILE)
	var stray := TestHelpers.create_tower_at_position(TILE)
	watch_signals(_state)

	_state.destroy_tower(stray)

	assert_signal_not_emitted(_state, "tower_destroyed")
	assert_true(_state.pathfinding.is_blocked(TILE))
	assert_eq(_state.structure_at(TILE), wall)


func test_sell_wall_reopens_the_straight_road_for_ground_enemies() -> void:
	var enemy := _ground_enemy_at(Vector2(10, ROAD))
	var wall := _state.place_wall(Vector2i(11, ROAD))

	_state.sell(wall)

	assert_has(enemy.path, Vector2i(11, ROAD))


func test_repath_enemy_past_its_tile_center_skips_the_tile_behind_it() -> void:
	var enemy := _ground_enemy_at(Vector2(10.3, ROAD))

	_state.place_wall(FAR_TILE)

	assert_eq(enemy.path[0], Vector2i(10, ROAD))
	assert_eq(enemy.path_index, 1)


func test_repath_enemy_on_its_tile_center_starts_from_that_tile() -> void:
	var enemy := _ground_enemy_at(Vector2(10, ROAD))

	_state.place_wall(FAR_TILE)

	assert_eq(enemy.path_index, 0)


func test_repath_enemy_short_of_its_tile_center_walks_back_through_it() -> void:
	var enemy := _ground_enemy_at(Vector2(9.7, ROAD))

	_state.place_wall(FAR_TILE)

	assert_eq(enemy.path[0], Vector2i(10, ROAD))
	assert_eq(enemy.path_index, 0)


func test_repath_enemy_off_the_road_line_walks_back_through_its_tile() -> void:
	var enemy := _ground_enemy_at(Vector2(10.3, ROAD + 0.2))

	_state.place_wall(FAR_TILE)

	assert_eq(enemy.path_index, 0)


func test_repath_enemy_on_the_last_step_keeps_heading_for_the_shrine() -> void:
	var enemy := _ground_enemy_at(Vector2(17.3, ROAD))

	_state.place_wall(FAR_TILE)

	assert_eq(enemy.path, [Vector2i(17, ROAD), Vector2i(18, ROAD)])
	assert_eq(enemy.path_index, 1)


## The engine logs an error when a wall is looked for among the towers, and only when there
## are some. The test run fails on any logged error.
func test_selling_a_wall_beside_a_tower_logs_no_error() -> void:
	_state.gold = 1000
	assert_not_null(_state.place_tower(Vector2i(2, 2), "archer"))
	var wall := _state.place_wall(Vector2i(6, 6))
	assert_not_null(wall)

	assert_gt(_state.sell(wall), 0)

	assert_eq(_state.walls.size(), 0)
	assert_eq(_state.towers.size(), 1)
