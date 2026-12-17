extends GutTest

## UiGlyphs arrows point their tip along the given direction.

const CENTER := Vector2(50, 50)


func _tip(direction: Vector2) -> Vector2:
	return UiGlyphs.arrow_points(CENTER, 20, direction)[2]


func test_arrow_down_keeps_the_original_shape() -> void:
	var points := UiGlyphs.arrow_points(CENTER, 20, Vector2.DOWN)

	assert_almost_eq(points[0], CENTER + Vector2(-10, -6), Vector2.ONE * 0.001)
	assert_almost_eq(points[1], CENTER + Vector2(10, -6), Vector2.ONE * 0.001)
	assert_almost_eq(points[2], CENTER + Vector2(0, 6), Vector2.ONE * 0.001)


func test_arrow_tip_points_along_its_direction() -> void:
	for direction in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2(1, 1).normalized()]:
		var tip := _tip(direction)

		assert_almost_eq((tip - CENTER).normalized(), direction, Vector2.ONE * 0.001)
