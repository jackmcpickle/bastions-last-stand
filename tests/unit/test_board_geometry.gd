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
	assert_false(BoardGeometry.BOARD.has_point(BoardGeometry.center(tile)))


func test_board_covers_ten_by_ten_tiles() -> void:
	assert_eq(BoardGeometry.BOARD.size, Vector2.ONE * BoardGeometry.TILE * 10)
