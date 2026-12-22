extends GutTest

## Repairing towers: the price follows the damage and the resale value stays the same.

const CELL := Vector2i(1, 1)

var _state: GameState
var _tower: SimTower


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()
	_state.gold = 5000
	_tower = _state.place_tower(CELL, "archer")


func after_each() -> void:
	_tower = null
	_state = null


func test_repair_price_is_the_missing_share_of_the_tower_price_rounded_up() -> void:
	_tower.max_hp = 100
	_tower.total_cost = 90
	for row: Array in [[100, 0], [99, 1], [50, 45], [49, 46], [1, 90]]:
		_tower.hp = row[0]
		assert_eq(Economy.repair_price(_tower), row[1], "at %d health" % row[0])


func test_repair_charges_the_price_and_keeps_the_resale_value() -> void:
	_tower.hp = _tower.max_hp / 2
	var price := Economy.repair_price(_tower)
	var resale := Economy.get_sell_value(_tower)
	var spent := _state.total_gold_spent
	_state.gold = price

	assert_true(Economy.repair(_tower, _state))

	assert_eq(_tower.hp, _tower.max_hp)
	assert_eq(_state.gold, 0)
	assert_eq(_state.total_gold_spent, spent + price)
	assert_eq(Economy.get_sell_value(_tower), resale)


func test_repair_one_gold_short_is_refused_with_the_shortfall() -> void:
	_tower.hp = 1
	_state.gold = Economy.repair_price(_tower) - 1

	assert_false(Economy.repair(_tower, _state))

	var refusal := Purchases.repair_refusal(_state, _tower)
	assert_eq([refusal.reason, refusal.shortfall], [Purchases.Reason.GOLD, 1])
	assert_eq(_tower.hp, 1)


func test_repair_at_full_health_is_refused_even_without_gold() -> void:
	_state.gold = 0

	assert_false(Economy.repair(_tower, _state))
	assert_eq(Purchases.repair_refusal(_state, _tower).reason, Purchases.Reason.FULL_HP)


func test_a_destroyed_or_sold_tower_cannot_be_repaired() -> void:
	_tower.hp = 0
	assert_false(Economy.repair(_tower, _state), "destroyed")
	_tower.hp = 1
	_state.sell(_tower)
	var gold := _state.gold
	assert_false(Economy.repair(_tower, _state), "sold")
	assert_eq(_state.gold, gold)
