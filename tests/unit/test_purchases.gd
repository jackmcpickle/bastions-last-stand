extends GutTest

## Purchases: what defenses cost, whether they can be bought, and why not.

const CELL := Vector2i(1, 1)
const NEXT_CELL := Vector2i(2, 1)

var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()
	_state.gold = 1000


func after_each() -> void:
	_state = null


func _reason(refusal: Purchases.Refusal) -> Purchases.Reason:
	return refusal.reason


func test_price_of_a_tower_is_its_base_cost_and_of_a_wall_the_configured_cost() -> void:
	_state.balance_config.wall_cost = 13

	assert_eq(Purchases.price(_state, "archer"), 80)
	assert_eq(Purchases.price(_state, "wall"), 13)


func test_build_places_a_tower_or_wall_and_charges_for_it() -> void:
	var tower := Purchases.build(_state, CELL, "archer")
	var wall := Purchases.build(_state, NEXT_CELL, "wall")

	assert_true(tower is SimTower)
	assert_true(wall is SimWall)
	assert_eq(_state.gold, 1000 - 80 - _state.balance_config.wall_cost)


func test_build_refused_returns_null_and_charges_nothing() -> void:
	_state.gold = 5

	var built := Purchases.build(_state, CELL, "archer")

	assert_null(built)
	assert_eq(_state.gold, 5)


func test_build_refusal_on_an_open_tile_with_gold_is_none() -> void:
	var refusal := Purchases.build_refusal(_state, CELL, "archer")

	assert_false(refusal.refused())
	assert_eq(_reason(refusal), Purchases.Reason.NONE)


func test_build_refusal_short_of_gold_names_the_shortfall() -> void:
	_state.gold = 30

	var refusal := Purchases.build_refusal(_state, CELL, "archer")

	assert_eq(_reason(refusal), Purchases.Reason.GOLD)
	assert_eq(refusal.shortfall, 50)


func test_build_refusal_checks_gold_before_an_occupied_tile() -> void:
	Purchases.build(_state, CELL, "archer")
	_state.gold = 10

	var refusal := Purchases.build_refusal(_state, CELL, "archer")

	assert_eq(_reason(refusal), Purchases.Reason.GOLD)
	assert_eq(refusal.shortfall, 70)


func test_build_refusal_on_an_occupied_tile_with_gold_is_occupied() -> void:
	Purchases.build(_state, CELL, "wall")

	var refusal := Purchases.build_refusal(_state, CELL, "archer")

	assert_eq(_reason(refusal), Purchases.Reason.OCCUPIED)


func test_build_refusal_on_the_shrine_is_blocked() -> void:
	var refusal := Purchases.build_refusal(_state, _state.shrine.position, "archer")

	assert_eq(_reason(refusal), Purchases.Reason.BLOCKED)


func test_upgrade_refusal_with_gold_and_an_open_tier_is_none() -> void:
	var tower: SimTower = Purchases.build(_state, CELL, "archer")

	assert_false(Purchases.upgrade_refusal(_state, tower).refused())


func test_upgrade_refusal_short_of_gold_names_the_shortfall() -> void:
	var tower: SimTower = Purchases.build(_state, CELL, "archer")
	_state.gold = 20

	var refusal := Purchases.upgrade_refusal(_state, tower)

	assert_eq(_reason(refusal), Purchases.Reason.GOLD)
	assert_eq(refusal.shortfall, 40)


func test_upgrade_refusal_for_a_tier_the_level_locks_wins_over_gold() -> void:
	var tower: SimTower = Purchases.build(_state, CELL, "archer")
	tower.tier = 2
	_state.kit.tier_three = false
	_state.gold = 0

	var refusal := Purchases.upgrade_refusal(_state, tower)

	assert_eq(_reason(refusal), Purchases.Reason.TIER_LOCKED)


func test_repair_refusal_for_a_damaged_wall_with_gold_is_none() -> void:
	var wall: SimWall = Purchases.build(_state, CELL, "wall")
	wall.hp = 1

	assert_false(Purchases.repair_refusal(_state, wall).refused())


func test_repair_refusal_short_of_gold_names_the_shortfall() -> void:
	var wall: SimWall = Purchases.build(_state, CELL, "wall")
	wall.hp = 1
	_state.gold = wall.total_cost - 3

	var refusal := Purchases.repair_refusal(_state, wall)

	assert_eq(_reason(refusal), Purchases.Reason.GOLD)
	assert_eq(refusal.shortfall, 3)


func test_repair_refusal_for_a_wall_at_full_health_is_full_hp() -> void:
	var wall: SimWall = Purchases.build(_state, CELL, "wall")

	var refusal := Purchases.repair_refusal(_state, wall)

	assert_eq(_reason(refusal), Purchases.Reason.FULL_HP)


func test_can_sell_at_any_time_until_the_battle_is_lost() -> void:
	assert_true(Purchases.can_sell(_state))

	_state.wave_in_progress = true
	assert_true(Purchases.can_sell(_state))

	_state.shrine.hp = 0
	assert_false(Purchases.can_sell(_state))
