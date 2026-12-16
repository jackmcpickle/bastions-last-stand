extends GutTest

## GameState refuses defenses and tiers outside the battle's kit.

const TILE := Vector2i(5, 5)

var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()
	var archer := TestHelpers.create_basic_tower_data()
	archer.upgrades = [
		TestHelpers.create_upgrade_data(2, "A"), TestHelpers.create_upgrade_data(3, "A1")
	]
	_state.register_tower_data(archer)
	_state.register_tower_data(TestHelpers.create_basic_tower_data("cannon"))
	_state.gold = 1000


func _limit(defenses: Array[String], tier_three: bool) -> void:
	var kit := DefenseKit.new()
	kit.limited = true
	kit.defenses = defenses
	kit.tier_three = tier_three
	_state.kit = kit


func test_place_tower_default_kit_allows_any_registered_tower() -> void:
	assert_true(_state.can_place_tower(TILE, "cannon"))
	assert_not_null(_state.place_tower(TILE, "cannon"))
	assert_true(_state.can_place_wall(Vector2i(6, 5)))


func test_place_tower_locked_tower_is_refused_and_costs_nothing() -> void:
	_limit(["archer", "wall"], true)

	var tower := _state.place_tower(TILE, "cannon")

	assert_false(_state.can_place_tower(TILE, "cannon"))
	assert_null(tower)
	assert_eq(_state.gold, 1000)
	assert_eq(_state.total_gold_spent, 0)
	assert_eq(_state.towers.size(), 0)
	assert_false(_state.pathfinding.is_blocked(TILE))


func test_place_tower_allowed_tower_is_built_and_paid_for() -> void:
	_limit(["archer", "wall"], true)

	var tower := _state.place_tower(TILE, "archer")

	assert_not_null(tower)
	assert_eq(_state.gold, 920)


func test_place_wall_locked_wall_is_refused_and_costs_nothing() -> void:
	_limit(["archer"], true)

	var wall := _state.place_wall(TILE)

	assert_false(_state.can_place_wall(TILE))
	assert_null(wall)
	assert_eq(_state.gold, 1000)
	assert_eq(_state.walls.size(), 0)


func test_place_wall_allowed_wall_is_built() -> void:
	_limit(["archer", "wall"], true)

	assert_not_null(_state.place_wall(TILE))


func test_upgrade_tower_tier_three_locked_is_refused_and_costs_nothing() -> void:
	_limit(["archer"], false)
	var tower := _state.place_tower(TILE, "archer")
	assert_true(_state.upgrade_tower(tower, "test_upgrade_2_A"), "Tier 2 stays open")
	var gold := _state.gold

	var upgraded := _state.upgrade_tower(tower, "test_upgrade_3_A1")

	assert_false(_state.can_upgrade_tower(tower, "test_upgrade_3_A1"))
	assert_false(upgraded)
	assert_eq(tower.tier, 2)
	assert_eq(_state.gold, gold)


func test_upgrade_tower_tier_three_allowed_is_applied() -> void:
	_limit(["archer"], true)
	var tower := _state.place_tower(TILE, "archer")
	_state.upgrade_tower(tower, "test_upgrade_2_A")

	assert_true(_state.can_upgrade_tower(tower, "test_upgrade_3_A1"))
	assert_true(_state.upgrade_tower(tower, "test_upgrade_3_A1"))
	assert_eq(tower.tier, 3)


func test_upgrade_wall_tier_three_locked_is_refused_and_costs_nothing() -> void:
	_limit(["wall"], false)
	var wall := _state.place_wall(TILE)
	assert_true(_state.upgrade_wall(wall, "wall_reinforced"), "Tier 2 stays open")
	var gold := _state.gold

	var upgraded := _state.upgrade_wall(wall, "wall_fortress")

	assert_false(_state.can_upgrade_wall(wall, "wall_fortress"))
	assert_false(upgraded)
	assert_eq(wall.tier, 2)
	assert_eq(_state.gold, gold)


func test_upgrade_wall_tier_three_allowed_is_applied() -> void:
	_limit(["wall"], true)
	var wall := _state.place_wall(TILE)
	_state.upgrade_wall(wall, "wall_reinforced")

	assert_true(_state.upgrade_wall(wall, "wall_fortress"))
	assert_eq(wall.tier, 3)


func test_upgrade_default_kit_allows_tier_three_for_towers_and_walls() -> void:
	var tower := _state.place_tower(TILE, "archer")
	var wall := _state.place_wall(Vector2i(6, 5))
	_state.upgrade_tower(tower, "test_upgrade_2_A")
	_state.upgrade_wall(wall, "wall_reinforced")

	assert_true(_state.upgrade_tower(tower, "test_upgrade_3_A1"))
	assert_true(_state.upgrade_wall(wall, "wall_fortress"))


func test_initialize_keeps_the_kit_for_a_replayed_battle() -> void:
	_limit(["archer"], false)

	_state.initialize(_state.map_data, _state.wave_data, 7)

	assert_true(_state.kit.limited)
	assert_false(_state.can_place_tower(TILE, "cannon"))
