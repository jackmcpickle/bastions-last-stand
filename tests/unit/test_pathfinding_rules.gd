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


func _column(x: int, from_y: int, to_y: int) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	var step := 1 if to_y >= from_y else -1
	for y in range(from_y, to_y + step, step):
		tiles.append(Vector2i(x, y))
	return tiles
