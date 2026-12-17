extends GutTest

## SimulationRunner applies the balance config to every tower it plays.

const WAVES := preload("res://resources/waves/waves_1_10.gd")
const TOWERS := ["archer", "cannon", "frost", "lightning", "flame"]
const FIELDS := ["base_cost", "damage", "attack_speed_ms", "range_tiles", "aoe_radius"]


func _runner(config: BalanceConfig) -> SimulationRunner:
	var runner := SimulationRunner.new()
	runner.setup(TestMap.create(), WAVES.create_full(), config)
	for id in TOWERS:
		runner.register_tower(load("res://resources/towers/%s_tower.tres" % id))
	return runner


func _played(config: BalanceConfig) -> GameState:
	var no_towers: Array[Dictionary] = []
	return _runner(config).create_game(1, no_towers)


func test_default_config_plays_the_shipped_towers_unchanged() -> void:
	var game := _played(BalanceConfig.new())

	for id in TOWERS:
		var shipped: TowerData = load("res://resources/towers/%s_tower.tres" % id)
		var played := game.get_tower_data(id)
		for field in FIELDS:
			assert_eq(played.get(field), shipped.get(field), "%s %s" % [id, field])
		assert_eq(played.special, shipped.special, id + " special")
		assert_eq(played.upgrade_cost_t2, shipped.upgrade_cost_t2, id)
		assert_eq(played.upgrade_cost_t3, shipped.upgrade_cost_t3, id)


func test_config_costs_and_stats_reach_every_tower() -> void:
	var config := BalanceConfig.new()
	config.cannon_cost = 77
	config.frost_range = 6
	config.lightning_damage = 9000
	config.flame_attack_speed_ms = 999
	config.cannon_aoe_radius = 2200

	var game := _played(config)

	assert_eq(game.get_tower_data("cannon").base_cost, 77)
	assert_eq(game.get_tower_data("frost").range_tiles, 6)
	assert_eq(game.get_tower_data("lightning").damage, 9000)
	assert_eq(game.get_tower_data("flame").attack_speed_ms, 999)
	assert_eq(game.get_tower_data("cannon").aoe_radius, 2200)


func test_config_specials_reach_their_towers() -> void:
	var config := BalanceConfig.new()
	config.frost_slow = 600
	config.lightning_chain_count = 6
	config.flame_burn_duration_ms = 5000

	var game := _played(config)

	assert_eq(game.get_tower_data("frost").special.slow, 600)
	assert_eq(game.get_tower_data("lightning").special.chain, 6)
	assert_eq(game.get_tower_data("flame").special.burn_duration_ms, 5000)


func test_config_never_changes_the_shipped_resource() -> void:
	var config := BalanceConfig.new()
	config.frost_slow = 650

	_played(config)

	var shipped: TowerData = load("res://resources/towers/frost_tower.tres")
	assert_eq(shipped.special.slow, 400)
