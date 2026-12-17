extends GutTest

## Siege routing: when every road is sealed, ground enemies plan a route
## through the cheapest structure (Siege.HP_PER_STEP), never through terrain.
## The basic map is 20x20 with the spawn at (0, 10) and the shrine at (18, 9).

var _game_state: GameState


func before_each() -> void:
	_game_state = TestHelpers.create_test_game_state()
	_game_state.gold = 100000


func _seal_column(x: int, skip: Array = []) -> Array[SimWall]:
	return TestHelpers.seal_column(_game_state, x, skip)


func _breaches(path: Array[Vector2i]) -> Array:
	return path.filter(func(tile): return _game_state.structure_at(tile) != null)


func test_route_follows_the_open_road_when_one_exists() -> void:
	_seal_column(10, [0])

	var path := Siege.route(_game_state, Vector2i(0, 10))

	assert_eq(path, _game_state.pathfinding.get_path(Vector2i(0, 10)))
	assert_eq(_breaches(path), [])
	assert_true(path.has(Vector2i(10, 0)), "Walks the long way round through the gap")


func test_sealed_route_breaks_through_exactly_one_wall() -> void:
	_seal_column(10)

	var path := Siege.route(_game_state, Vector2i(0, 10))

	assert_eq(path[0], Vector2i(0, 10))
	assert_eq(path[-1], _game_state.pathfinding.get_shrine_position())
	assert_eq(_breaches(path).size(), 1)


func test_sealed_route_aims_for_a_weak_wall_nearby() -> void:
	var walls := _seal_column(10)
	walls[12].hp = 10

	var path := Siege.route(_game_state, Vector2i(0, 10))

	assert_eq(_breaches(path), [Vector2i(10, 12)])


func test_sealed_route_prefers_a_close_wall_to_a_distant_weak_one() -> void:
	var walls := _seal_column(10)
	walls[0].hp = 10

	var path := Siege.route(_game_state, Vector2i(0, 10))

	assert_ne(_breaches(path), [Vector2i(10, 0)], "A ten-tile detour costs more")


func test_sealed_route_avoids_a_fortified_wall() -> void:
	var walls := _seal_column(10)
	var direct: Vector2i = _breaches(Siege.route(_game_state, Vector2i(0, 10)))[0]
	walls[direct.y].hp = 500
	walls[direct.y].max_hp = 500
	_game_state.pathfinding.invalidate_cache()

	var path := Siege.route(_game_state, Vector2i(0, 10))

	assert_ne(_breaches(path)[0], direct)


func test_sealed_route_can_go_through_a_tower() -> void:
	_seal_column(10, [9])
	var tower := _game_state.place_tower(Vector2i(10, 9), "archer")
	tower.hp = 10
	_game_state.pathfinding.invalidate_cache()

	var path := Siege.route(_game_state, Vector2i(0, 10))

	assert_eq(_breaches(path), [Vector2i(10, 9)])


func test_sealed_route_never_crosses_terrain() -> void:
	for y in 20:
		if y != 15:
			_game_state.pathfinding.set_blocked(Vector2i(10, y), true)  # Cliffs, not walls
	_game_state.place_wall(Vector2i(10, 15))

	var path := Siege.route(_game_state, Vector2i(0, 10))

	assert_eq(_breaches(path), [Vector2i(10, 15)])
	for tile in path:
		var crossable: bool = (
			_game_state.pathfinding.is_walkable(tile) or _game_state.structure_at(tile) != null
		)
		assert_true(crossable, "%s is terrain" % tile)


func test_no_route_when_terrain_seals_the_shrine() -> void:
	for y in 20:
		_game_state.pathfinding.set_blocked(Vector2i(10, y), true)

	assert_eq(Siege.route(_game_state, Vector2i(0, 10)), [] as Array[Vector2i])


func test_spawned_ground_enemy_marks_its_breach() -> void:
	_seal_column(10)

	var enemy := _game_state.spawn_enemy_at_position("grunt", Vector2(0, 10))

	assert_eq(enemy.breach_tiles.keys(), _breaches(enemy.path))
	assert_eq(enemy.breach_tiles.size(), 1)


func test_enemies_from_one_spawn_share_a_breach() -> void:
	_seal_column(10)

	var first := _game_state.spawn_enemy_at_position("grunt", Vector2(0, 10))
	var second := _game_state.spawn_enemy_at_position("grunt", Vector2(0, 10))

	assert_eq(first.breach_tiles, second.breach_tiles)


func test_enemy_stops_in_front_of_the_breach() -> void:
	_seal_column(10)
	var enemy := _game_state.spawn_enemy_at_position("grunt", Vector2(0, 10))
	var breach: Vector2i = enemy.breach_tiles.keys()[0]

	for tick in 200:
		enemy.move(100)

	assert_true(enemy.is_breaching)
	assert_almost_eq(enemy.grid_pos.distance_to(Vector2(breach)), 1.0, 0.001)
	assert_eq(Siege.breach_target(_game_state, enemy), _game_state.structure_at(breach))


func test_breach_target_is_null_until_the_enemy_arrives() -> void:
	_seal_column(10)

	var enemy := _game_state.spawn_enemy_at_position("grunt", Vector2(0, 10))

	assert_null(Siege.breach_target(_game_state, enemy))


func test_open_road_has_no_breaches_after_reroute() -> void:
	var walls := _seal_column(10)
	var enemy := _game_state.spawn_enemy_at_position("grunt", Vector2(0, 10))

	_game_state.sell(walls[3])
	_game_state.repath_ground_enemies()

	assert_true(enemy.breach_tiles.is_empty())
	assert_true(enemy.path.has(Vector2i(10, 3)))


func _phantom_at(pos: Vector2) -> SimEnemy:
	_game_state.register_enemy_data(load("res://resources/enemies/phase_phantom.tres"))
	var phantom := _game_state.spawn_enemy_at_position("phase_phantom", pos)
	phantom.teleport_timer_ms = 0
	return phantom


func test_phantom_blinks_up_to_its_breach_but_not_through_it() -> void:
	_seal_column(3)
	var phantom := _phantom_at(Vector2(0, 10))
	var breach: Vector2i = phantom.breach_tiles.keys()[0]

	EnemyAbilities.process_boss_abilities(_game_state, 100)

	assert_lt(phantom.grid_pos.x, 3.0, "Still on the spawn side of the wall")
	assert_null(_game_state.structure_at(phantom.get_current_tile()))
	assert_gt(phantom.path_index, 0, "It did blink forward")
	assert_lt(phantom.path_index, phantom.path.find(breach))


func test_phantom_at_its_breach_does_not_blink() -> void:
	_seal_column(1)
	var phantom := _phantom_at(Vector2(0, 10))
	var start := phantom.grid_pos

	EnemyAbilities.process_boss_abilities(_game_state, 100)

	assert_eq(phantom.grid_pos, start)


func test_breach_cost_is_one_step_plus_hp_over_twenty() -> void:
	var walls := _seal_column(10)
	walls[4].hp = 45

	assert_eq(Siege.breach_costs(_game_state)[Vector2i(10, 4)], 2, "Extra steps: 45 / 20")
	assert_eq(Siege.breach_costs(_game_state)[Vector2i(10, 5)], 5, "Extra steps: 100 / 20")
