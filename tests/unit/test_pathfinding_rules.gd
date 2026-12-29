extends GutTest

## SimPathfinding moves in four directions and reuses a computed road until the grid
## changes. The shrine sits at (19, 10) on a 20x20 grid unless a test moves it.

var _pathfinding: SimPathfinding


func before_each() -> void:
	_pathfinding = TestHelpers.create_test_pathfinding()


func after_each() -> void:
	_pathfinding = null


func test_get_path_to_a_shrine_straight_above_walks_up_one_tile_a_step() -> void:
	var start := Vector2i(19, 15)

	var path := _pathfinding.get_path(start)

	assert_eq(path, _column(19, 15, 10))


func test_get_path_to_a_shrine_straight_below_walks_down_one_tile_a_step() -> void:
	var start := Vector2i(19, 5)

	var path := _pathfinding.get_path(start)

	assert_eq(path, _column(19, 5, 10))


func test_get_path_to_a_shrine_on_the_left_walks_left_one_tile_a_step() -> void:
	_pathfinding.set_shrine_position(Vector2i(0, 10))

	var path := _pathfinding.get_path(Vector2i(3, 10))

	assert_eq(path, [Vector2i(3, 10), Vector2i(2, 10), Vector2i(1, 10), Vector2i(0, 10)])


func test_get_path_on_open_ground_closes_the_vertical_gap_first() -> void:
	var start := Vector2i(16, 7)

	var path := _pathfinding.get_path(start)

	var expected := _column(16, 7, 10)
	expected.append_array([Vector2i(17, 10), Vector2i(18, 10), Vector2i(19, 10)])
	assert_eq(path, expected)


func test_get_path_from_below_the_shrine_row_climbs_before_turning() -> void:
	var start := Vector2i(17, 13)

	var path := _pathfinding.get_path(start)

	var expected := _column(17, 13, 10)
	expected.append_array([Vector2i(18, 10), Vector2i(19, 10)])
	assert_eq(path, expected)


func test_get_path_around_a_long_wall_takes_the_shortest_detour() -> void:
	for y in range(3, 18):
		_pathfinding.set_blocked(Vector2i(10, y), true)

	var path := _pathfinding.get_path(Vector2i(5, 10))

	assert_eq(path.size(), 31, "4 across, 8 up, 2 over, 8 down, 8 across, plus the start")
	assert_eq(path[13], Vector2i(10, 2), "the detour goes over the top")


func test_get_path_reuses_the_computed_road_until_the_grid_changes() -> void:
	var first := _pathfinding.get_path(Vector2i(0, 10))

	var again := _pathfinding.get_path(Vector2i(0, 10))

	assert_true(is_same(first, again), "the cached road is handed back")


func test_get_path_after_a_tile_is_blocked_plans_a_new_road() -> void:
	var first := _pathfinding.get_path(Vector2i(0, 10))
	_pathfinding.set_blocked(Vector2i(5, 3), true)

	var again := _pathfinding.get_path(Vector2i(0, 10))

	assert_false(is_same(first, again))


func test_get_siege_path_reuses_the_computed_road_until_the_grid_changes() -> void:
	var costs := {Vector2i(5, 10): 3}
	var first := _pathfinding.get_siege_path(Vector2i(0, 10), costs)

	var again := _pathfinding.get_siege_path(Vector2i(0, 10), {})

	assert_true(is_same(first, again))


func test_roads_are_as_short_as_the_engines_own_on_random_boards() -> void:
	for board in 40:
		_check_against_engine(board, false)


func test_siege_roads_are_as_cheap_as_the_engines_own_on_random_boards() -> void:
	for board in 40:
		_check_against_engine(board, true)


func test_get_siege_path_from_a_new_start_weighs_damage_done_since() -> void:
	var costs := {}
	for y in 20:
		_pathfinding.set_blocked(Vector2i(10, y), true)
		costs[Vector2i(10, y)] = 5
	var first := _pathfinding.get_siege_path(Vector2i(0, 10), costs)
	costs[Vector2i(10, 4)] = 0

	assert_true(_pathfinding.get_siege_path(Vector2i(0, 5), costs).has(Vector2i(10, 4)))
	assert_true(is_same(_pathfinding.get_siege_path(Vector2i(0, 10), costs), first))


func test_a_walker_part_way_along_a_road_keeps_to_it_after_replanning() -> void:
	for y in range(3, 18):
		_pathfinding.set_blocked(Vector2i(10, y), true)
	var road := _pathfinding.get_path(Vector2i(5, 10))

	for step in road.size():
		assert_eq(_pathfinding.get_path(road[step]), road.slice(step))


func _check_against_engine(board: int, siege: bool) -> void:
	## Compares every tile's road on an 18x10 board with AStarGrid2D's
	var rng := RandomNumberGenerator.new()
	rng.seed = board
	var size := Vector2i(18, 10)
	var shrine := Vector2i(8, 4)
	var ours := SimPathfinding.new(size.x, size.y)
	ours.set_shrine_position(shrine)
	var engine := AStarGrid2D.new()
	engine.region = Rect2i(Vector2i.ZERO, size)
	engine.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	engine.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	engine.update()
	var costs := {}
	for i in size.x * size.y:
		var tile := Vector2i(i % size.x, i / size.x)
		if tile == shrine or rng.randf() > 0.4:
			continue
		ours.set_blocked(tile, true)
		if siege and rng.randf() < 0.7:
			costs[tile] = rng.randi_range(0, 20)
			engine.set_point_weight_scale(tile, 1 + costs[tile])
		else:
			engine.set_point_solid(tile)
	var wrong: Array[Vector2i] = []
	for i in size.x * size.y:
		var tile := Vector2i(i % size.x, i / size.x)
		if not ours.is_walkable(tile):
			continue
		var road := ours.get_siege_path(tile, costs) if siege else ours.get_path(tile)
		if _cost(road, costs) != _cost(engine.get_id_path(tile, shrine), costs):
			wrong.append(tile)
	assert_eq(wrong, [] as Array[Vector2i], "board %d" % board)


func _cost(road: Array[Vector2i], costs: Dictionary) -> int:
	## Steps along the road, or -1 if there is none
	var total := -1 if road.is_empty() else 0
	for i in range(1, road.size()):
		assert_eq((road[i] - road[i - 1]).length_squared(), 1, "one tile a step")
		total += 1 + costs.get(road[i], 0)
	return total


func _column(x: int, from_y: int, to_y: int) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	var step := 1 if to_y >= from_y else -1
	for y in range(from_y, to_y + step, step):
		tiles.append(Vector2i(x, y))
	return tiles


func _chasm() -> SimPathfinding:
	## A 7x5 grid, its shrine at (6, 2), with open air at (3, 1), (3, 2) and (3, 3)
	var pathfinding := SimPathfinding.new(7, 5)
	pathfinding.set_shrine_position(Vector2i(6, 2))
	for y in range(1, 4):
		pathfinding.set_air(Vector2i(3, y))
	return pathfinding


func test_open_air_is_closed_to_walkers() -> void:
	var pathfinding := _chasm()

	assert_true(pathfinding.is_blocked(Vector2i(3, 2)))
	assert_eq(pathfinding.get_path(Vector2i(0, 2)).size(), 11)


func test_a_breaker_heads_straight_through_structures() -> void:
	var pathfinding := SimPathfinding.new(7, 5)
	pathfinding.set_shrine_position(Vector2i(6, 2))
	for y in 5:
		pathfinding.set_blocked(Vector2i(3, y), true)

	assert_eq(pathfinding.get_breaker_path(Vector2i(0, 2)), [Vector2i(0, 2), Vector2i(6, 2)])


func test_a_breaker_goes_round_open_air_by_its_corners() -> void:
	var pathfinding := _chasm()
	var path := pathfinding.get_breaker_path(Vector2i(0, 2))

	assert_eq(path[0], Vector2i(0, 2))
	assert_eq(path[-1], Vector2i(6, 2))
	assert_between(path.size(), 3, 5)
	for i in range(1, path.size()):
		for step in 101:
			var at := Vector2(path[i - 1]).lerp(Vector2(path[i]), step / 100.0)
			assert_false(pathfinding.is_blocked(Vector2i(at.round())), str(at))


func test_structures_never_turn_a_breaker_from_its_way_round() -> void:
	var pathfinding := _chasm()
	var before := pathfinding.get_breaker_path(Vector2i(0, 2)).duplicate()
	var walled := _chasm()
	for y: int in [0, 4]:
		walled.set_blocked(Vector2i(3, y), true)

	assert_eq(walled.get_breaker_path(Vector2i(0, 2)), before)


func test_new_air_or_a_moved_shrine_changes_a_breakers_way() -> void:
	var pathfinding := SimPathfinding.new(7, 5)
	pathfinding.set_shrine_position(Vector2i(6, 2))
	assert_eq(pathfinding.get_breaker_path(Vector2i(0, 2)).size(), 2)

	pathfinding.set_air(Vector2i(3, 2))
	assert_gt(pathfinding.get_breaker_path(Vector2i(0, 2)).size(), 2)

	pathfinding.set_shrine_position(Vector2i(0, 4))
	assert_eq(pathfinding.get_breaker_path(Vector2i(0, 2)), [Vector2i(0, 2), Vector2i(0, 4)])


func test_a_breaker_cut_off_by_air_still_heads_for_the_shrine() -> void:
	var pathfinding := _chasm()
	for y: int in [0, 4]:
		pathfinding.set_air(Vector2i(3, y))

	assert_eq(pathfinding.get_breaker_path(Vector2i(0, 2)), [Vector2i(0, 2), Vector2i(6, 2)])
