extends GutTest


func test_scaling_round_trip_and_defaults() -> void:
	var config := BalanceConfig.new()
	var enemy := TestHelpers.create_basic_enemy_data()
	assert_eq(config.scaled_enemy_hp(enemy, 30), enemy.hp)
	assert_eq(config.tower_damage_multiplier, 1.0)
	config.enemy_hp_multiplier = 1.2
	config.tower_damage_multiplier = 1.5
	config.wave_hp_scaling = true
	var restored := BalanceConfig.new()
	restored.from_dict(config.to_dict())
	assert_eq(restored.tower_damage_multiplier, 1.5)
	for wave in [1, 10, 11, 20, 21, 30]:
		var expected := 120 if wave <= 10 else (180 if wave <= 20 else 300)
		assert_eq(restored.scaled_enemy_hp(enemy, wave), expected)
	enemy.is_boss = true
	assert_eq(restored.scaled_enemy_hp(enemy, 20), 240)
	assert_eq(restored.scaled_enemy_hp(enemy, 30), 360)


func test_wave_and_secondary_spawns_use_authored_wave_number() -> void:
	var state := TestHelpers.create_test_game_state()
	state.wave_data.get_wave(1).wave_number = 21
	state.balance_config.wave_hp_scaling = true
	state.balance_config.enemy_hp_multiplier = 1.2
	state.start_wave(1)
	state.process_spawns(1000)
	assert_gt(state.enemies.size(), 0)
	assert_eq(state.enemies[0].hp, 300)
	var child := state.spawn_enemy_at_position("grunt", Vector2(3.5, 4.0))
	assert_eq(child.hp, 300)
	assert_eq(child.max_hp, 300)
	assert_eq(child.grid_pos, Vector2(3.5, 4.0))
	assert_eq(state.get_enemy_data("grunt").hp, 100)


func test_upgrade_scales_only_replaced_stats_and_keeps_resources_intact() -> void:
	var state := TestHelpers.create_test_game_state()
	state.balance_config.tower_damage_multiplier = 1.5
	var data := state.get_tower_data("archer")
	data.damage = 10000
	data.special = {"burn_dps": 2000, "burn_duration_ms": 3000}
	var tower := state.place_tower(Vector2i(5, 5), "archer")
	assert_eq(tower.damage, 15000)
	assert_eq(tower.special.burn_dps, 3000)
	assert_eq(tower.special.burn_duration_ms, 3000)
	var second := TowerUpgradeData.new()
	second.tier = 2
	second.damage = 20000
	second.special = {"shatter_damage": 4000}
	tower.apply_upgrade(second)
	assert_eq(tower.damage, 30000)
	assert_eq(tower.special.shatter_damage, 6000)
	assert_eq(tower.special.burn_dps, 3000)
	var third := TowerUpgradeData.new()
	third.tier = 3
	third.special = {"burn_dps": 5000}
	tower.apply_upgrade(third)
	assert_eq(tower.damage, 30000)
	assert_eq(tower.special.shatter_damage, 6000)
	assert_eq(tower.special.burn_dps, 7500)
	assert_eq(data.damage, 10000)
	assert_eq(data.special.burn_dps, 2000)
	assert_eq(second.special.shatter_damage, 4000)
	assert_eq(third.special.burn_dps, 5000)
