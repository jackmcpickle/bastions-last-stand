extends GutTest

## BoardGeometry: screen points to tiles and back.


func test_center_of_the_first_tile_is_half_a_tile_from_the_origin() -> void:
	var point := BoardGeometry.center(Vector2.ZERO)

	assert_eq(point, BoardGeometry.ORIGIN + Vector2.ONE * BoardGeometry.TILE / 2.0)


func test_tile_at_the_center_of_a_tile_is_that_tile() -> void:
	for cell in [Vector2i(0, 0), Vector2i(4, 7), Vector2i(9, 9)]:
		var tile := BoardGeometry.tile_at(BoardGeometry.center(cell))

		assert_eq(tile, cell)


func test_tile_at_a_tile_edge_belongs_to_the_tile_on_its_right() -> void:
	var edge := BoardGeometry.ORIGIN + Vector2(BoardGeometry.TILE, 0)

	assert_eq(BoardGeometry.tile_at(edge), Vector2i(1, 0))


func test_tile_at_a_point_left_of_the_board_is_off_the_board() -> void:
	var tile := BoardGeometry.tile_at(BoardGeometry.ORIGIN - Vector2(1, 0))

	assert_eq(tile, Vector2i(-1, 0))
	BoardGeometry.fit(TestMap.create())
	assert_false(BoardGeometry.board.has_point(BoardGeometry.center(tile)))


func test_the_board_covers_every_tile_of_its_map() -> void:
	BoardGeometry.fit(CampaignMaps.quick_play())

	assert_eq(BoardGeometry.board.position, BoardGeometry.ORIGIN)
	assert_eq(BoardGeometry.board.size, Vector2(32, 18) * BoardGeometry.TILE)


func test_inward_points_each_edge_gate_into_the_board() -> void:
	var map := TestMap.create()

	assert_eq(BoardGeometry.inward(Vector2i(2, 0), map), Vector2.DOWN)
	assert_eq(BoardGeometry.inward(Vector2i(7, 9), map), Vector2.UP)
	assert_eq(BoardGeometry.inward(Vector2i(0, 7), map), Vector2.RIGHT)
	assert_eq(BoardGeometry.inward(Vector2i(9, 2), map), Vector2.LEFT)


func test_inward_from_a_corner_points_diagonally_into_the_board() -> void:
	var map := TestMap.create()

	var direction := BoardGeometry.inward(Vector2i(9, 9), map)

	assert_almost_eq(direction, Vector2(-1, -1).normalized(), Vector2.ONE * 0.001)


func test_inward_off_the_edge_points_down() -> void:
	assert_eq(BoardGeometry.inward(Vector2i(4, 4), TestMap.create()), Vector2.DOWN)
