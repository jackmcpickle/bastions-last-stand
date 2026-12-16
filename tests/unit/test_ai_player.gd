extends GutTest

## Tests for AI player system

const AIPlayerClass = preload("res://simulation/ai/ai_player.gd")
const BalancedAIClass = preload("res://simulation/ai/strategies/balanced_ai.gd")

var _game_state: GameState


func before_each() -> void:
	_game_state = TestHelpers.create_test_game_state()
	_game_state.register_tower_data(TestHelpers.create_basic_tower_data())
	_game_state.register_tower_data(TestHelpers.create_aoe_tower_data())
	_game_state.register_tower_data(TestHelpers.create_frost_tower_data())


# ============================================
# AIPlayerClass helper tests
# ============================================


func test_find_valid_tower_positions() -> void:
	var ai := AIPlayerClass.new(_game_state)

	var positions := ai.find_valid_tower_positions("archer")

	assert_gt(positions.size(), 0)


func test_find_valid_tower_positions_respects_gold() -> void:
	_game_state.gold = 10  # Can't afford archer (80)

	var ai := AIPlayerClass.new(_game_state)
	var positions := ai.find_valid_tower_positions("archer")

	assert_eq(positions.size(), 0)


func test_get_path_tiles() -> void:
	var ai := AIPlayerClass.new(_game_state)

	var path_tiles := ai.get_path_tiles()

	assert_gt(path_tiles.size(), 0)


func test_get_path_coverage() -> void:
	var ai := AIPlayerClass.new(_game_state)

	# Position near spawn path
	var coverage := ai.get_path_coverage(Vector2i(2, 8), 5)

	assert_gt(coverage, 0.0)


func test_find_uncovered_path_tiles_no_towers() -> void:
	var ai := AIPlayerClass.new(_game_state)

	var uncovered := ai.find_uncovered_path_tiles()

	# With no towers, all path tiles should be uncovered
	assert_gt(uncovered.size(), 0)


func test_find_uncovered_path_tiles_with_tower() -> void:
	# Place a tower
	_game_state.place_tower(Vector2i(2, 8), "archer")

	var ai := AIPlayerClass.new(_game_state)
	var uncovered := ai.find_uncovered_path_tiles()

	# Some tiles should now be covered
	var path_tiles := ai.get_path_tiles()
	assert_lt(uncovered.size(), path_tiles.size())


func test_get_best_tower_position_covers_path() -> void:
	var ai := AIPlayerClass.new(_game_state)

	var pos := ai.get_best_tower_position("archer")

	assert_ne(pos, Vector2i(-1, -1))
	var coverage := ai.get_path_coverage(pos, 5)
	assert_gt(coverage, 0.0)


# ============================================
# BalancedAIClass tests
# ============================================


func test_balanced_ai_places_tower() -> void:
	_game_state.gold = 200

	var ai := BalancedAIClass.new(_game_state)
	ai.make_decisions(1)

	# Should have placed at least one tower
	assert_gt(_game_state.towers.size(), 0)


func test_balanced_ai_respects_gold() -> void:
	_game_state.gold = 50  # Not enough for any tower

	var ai := BalancedAIClass.new(_game_state)
	ai.make_decisions(1)

	assert_eq(_game_state.towers.size(), 0)


func test_balanced_ai_builds_walls_when_shrine_low() -> void:
	_game_state.gold = 200
	_game_state.shrine.hp = 20

	var ai := BalancedAIClass.new(_game_state)
	ai.make_decisions(1)

	assert_gt(_game_state.walls.size(), 0)


func test_balanced_ai_upgrades_towers() -> void:
	# Create tower with upgrades
	var tower_data := TestHelpers.create_tower_with_upgrades()
	_game_state.register_tower_data(tower_data)

	# Place many towers to cover path (so AI won't try to place more)
	_game_state.gold = 10000
	_game_state.place_tower(Vector2i(2, 8), "upgradeable")
	_game_state.place_tower(Vector2i(6, 8), "upgradeable")
	_game_state.place_tower(Vector2i(10, 8), "upgradeable")
	_game_state.place_tower(Vector2i(14, 8), "upgradeable")

	# Give first tower some kills
	var tower := _game_state.towers[0]
	tower.kills = 10
	_game_state.gold = 200

	var ai := BalancedAIClass.new(_game_state)
	ai.make_decisions(5)

	# Should have upgraded
	assert_gt(tower.tier, 1)


func test_balanced_ai_prefers_covering_uncovered_tiles() -> void:
	# Place first tower
	_game_state.gold = 400
	_game_state.place_tower(Vector2i(2, 8), "archer")

	var ai := BalancedAIClass.new(_game_state)
	ai.make_decisions(1)

	# Second tower should be placed, not overlapping first
	if _game_state.towers.size() > 1:
		var t1_center := _game_state.towers[0].get_center()
		var t2_center := _game_state.towers[1].get_center()
		var dist := (t1_center - t2_center).length()
		# Towers shouldn't be placed right next to each other
		assert_gt(dist, 2.0)


# ============================================
# Upgrade valuation
# ============================================


func test_get_best_upgrade_for_tower_counts_damage_the_upgrade_inherits() -> void:
	# The splash mastery leaves damage at 0 and keeps the 20 it already deals.
	var splash := TestHelpers.create_upgrade_data(3, "A1")
	splash.damage = 0
	splash.aoe_radius = 1500
	var weak := TestHelpers.create_upgrade_data(3, "A2")
	weak.damage = 5000
	var tower := _place_tier2_tower([splash, weak])

	var best := BalancedAIClass.new(_game_state).get_best_upgrade_for_tower(tower)

	assert_eq(best.id, splash.id)


func test_get_best_upgrade_for_tower_counts_attack_speed() -> void:
	var slow_heavy := TestHelpers.create_upgrade_data(3, "A1")
	slow_heavy.damage = 40000
	slow_heavy.attack_speed_ms = 2000
	var fast_light := TestHelpers.create_upgrade_data(3, "A2")
	fast_light.damage = 30000
	fast_light.attack_speed_ms = 500
	var tower := _place_tier2_tower([slow_heavy, fast_light])

	var best := BalancedAIClass.new(_game_state).get_best_upgrade_for_tower(tower)

	assert_eq(best.id, fast_light.id)


func test_estimate_upgrade_value_rounds_attack_speed_up_to_the_tick() -> void:
	# Combat fires on 100 ms ticks, so 150 ms between attacks is really 200 ms.
	var between_ticks := TestHelpers.create_upgrade_data(3, "A1")
	between_ticks.attack_speed_ms = 150
	var on_tick := TestHelpers.create_upgrade_data(3, "A2")
	on_tick.attack_speed_ms = 200
	var tower := _place_tier2_tower([between_ticks, on_tick])
	var ai := AIPlayerClass.new(_game_state)

	assert_eq(
		ai.estimate_upgrade_value(tower, between_ticks), ai.estimate_upgrade_value(tower, on_tick)
	)


func test_preview_upgrade_shipped_permafrost_keeps_frost_damage_and_area() -> void:
	var frost: TowerData = load("res://resources/towers/frost_tower.tres")
	_game_state.register_tower_data(frost)
	_game_state.gold = 10000
	var tower := _game_state.place_tower(Vector2i(2, 8), "frost")
	_game_state.upgrade_tower(tower, "frost_blizzard")
	var ai := AIPlayerClass.new(_game_state)
	var permafrost: TowerUpgradeData = tower.get_available_upgrades()[0]

	var preview := ai.preview_upgrade(tower, permafrost)

	assert_eq(permafrost.id, "frost_permafrost")
	assert_eq(permafrost.damage, 0, "The raw field says nothing about its damage")
	assert_eq(preview.damage, 8000)
	assert_eq(preview.aoe_radius, 1500)
	assert_eq(preview.special.freeze_chance, 100)
	assert_eq(tower.tier, 2, "Previewing leaves the tower as it was")


func test_estimate_upgrade_value_is_positive_for_every_shipped_tower_upgrade() -> void:
	# Nine shipped upgrades leave the raw damage field at 0, support ones included.
	var ai := AIPlayerClass.new(_game_state)
	_game_state.gold = 1000000
	var valued := 0
	for tower_id in TowerBench.TOWER_IDS:
		var data := TowerBench.tower_data(tower_id)
		_game_state.register_tower_data(data)
		for tier2: TowerUpgradeData in data.upgrades.filter(_is_tier2):
			var tile := Vector2i(_game_state.towers.size(), 0)
			var tower := _game_state.place_tower(tile, tower_id)
			assert_gt(ai.estimate_upgrade_value(tower, tier2), 0.0, tier2.id)
			_game_state.upgrade_tower(tower, tier2.id)
			for tier3 in tower.get_available_upgrades():
				assert_gt(ai.estimate_upgrade_value(tower, tier3), 0.0, tier3.id)
				valued += 1
			valued += 1

	assert_eq(valued, 36)


func _is_tier2(upgrade: TowerUpgradeData) -> bool:
	return upgrade.tier == 2


func _place_tier2_tower(masteries: Array[TowerUpgradeData]) -> SimTower:
	var data := TestHelpers.create_basic_tower_data("valued")
	var tier2 := TestHelpers.create_upgrade_data(2, "A")
	var upgrades: Array[TowerUpgradeData] = [tier2]
	data.upgrades = upgrades + masteries
	_game_state.register_tower_data(data)
	_game_state.gold = 10000
	var tower := _game_state.place_tower(Vector2i(2, 8), "valued")
	_game_state.upgrade_tower(tower, tier2.id)
	return tower
