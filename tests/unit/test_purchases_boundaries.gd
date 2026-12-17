extends GutTest

## Purchases refusals at their gold boundaries.

const CELL := Vector2i(1, 1)

var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()
	_state.gold = 1000


func after_each() -> void:
	_state = null


func test_build_refusal_occupied_tile_carries_no_shortfall() -> void:
	Purchases.build(_state, CELL, "wall")

	var refusal := Purchases.build_refusal(_state, CELL, "archer")

	assert_eq(refusal.reason, Purchases.Reason.OCCUPIED)
	assert_eq(refusal.shortfall, 0)


func test_build_refusal_with_exactly_the_price_on_an_occupied_tile_is_occupied() -> void:
	Purchases.build(_state, CELL, "wall")
	_state.gold = 80

	var refusal := Purchases.build_refusal(_state, CELL, "archer")

	assert_eq(refusal.reason, Purchases.Reason.OCCUPIED)


func test_repair_refusal_full_health_wall_with_exactly_its_price_is_full_hp() -> void:
	var wall := Purchases.build(_state, CELL, "wall") as SimWall
	_state.gold = wall.total_cost

	var refusal := Purchases.repair_refusal(_state, wall)

	assert_eq(refusal.reason, Purchases.Reason.FULL_HP)
	assert_eq(refusal.shortfall, 0)


func test_repair_refusal_one_gold_short_names_a_shortfall_of_one() -> void:
	var wall := Purchases.build(_state, CELL, "wall") as SimWall
	wall.hp = 1
	_state.gold = wall.total_cost - 1

	var refusal := Purchases.repair_refusal(_state, wall)

	assert_eq(refusal.reason, Purchases.Reason.GOLD)
	assert_eq(refusal.shortfall, 1)
