# gdlint: disable=max-public-methods
# Every fixture builder counts as a public method.
class_name TestHelpers
extends RefCounted

## Common test fixtures and helper methods


static func create_basic_enemy_data(id: String = "grunt") -> EnemyData:
	var data := EnemyData.new()
	data.id = id
	data.display_name = id.capitalize()
	data.hp = 100
	data.speed = 1000  # 1 tile/sec
	data.armor = 0
	data.gold_value = 10
	return data


static func create_armored_enemy_data(armor: int = 300) -> EnemyData:
	var data := create_basic_enemy_data("tank")
	data.hp = 200
	data.armor = armor
	data.speed = 600
	data.gold_value = 25
	return data


static func create_affinity_enemy_data(light_taken: int, dark_taken: int) -> EnemyData:
	var data := create_basic_enemy_data("affinity")
	data.light_taken = light_taken
	data.dark_taken = dark_taken
	return data


static func create_fast_enemy_data() -> EnemyData:
	var data := create_basic_enemy_data("runner")
	data.hp = 40
	data.speed = 2000  # 2 tiles/sec
	data.gold_value = 8
	return data


static func create_stealth_enemy_data() -> EnemyData:
	var data := create_basic_enemy_data("stealth")
	data.hp = 50
	data.speed = 1400
	data.special = {"stealth": true}
	data.gold_value = 15
	return data


static func create_flying_enemy_data() -> EnemyData:
	var data := create_basic_enemy_data("flyer")
	data.hp = 45
	data.speed = 1200
	data.special = {"flying": true}
	data.gold_value = 12
	return data


static func create_wall_breaker_enemy_data() -> EnemyData:
	var data := create_basic_enemy_data("breaker")
	data.hp = 180
	data.speed = 700
	data.armor = 200
	data.special = {"wall_breaker": true, "structure_damage": 25}
	data.gold_value = 20
	return data


## A wall breaker that has come to the first structure on its road from `pos` and halted
## there, if it stands beside one. Build first: what is built later has to be walked up to.
static func halted_breaker(state: GameState, pos: Vector2, data: EnemyData = null) -> SimEnemy:
	if not data:
		data = create_wall_breaker_enemy_data()
	state.register_enemy_data(data)
	var breaker := state.spawn_enemy_at_position(data.id, pos)
	breaker.move(1)
	return breaker


static func create_regen_enemy_data() -> EnemyData:
	var data := create_basic_enemy_data("boss")
	data.hp = 500
	data.speed = 400
	data.armor = 400
	data.special = {"regen_per_sec": 5000}
	data.gold_value = 100
	return data


static func create_basic_tower_data(id: String = "archer") -> TowerData:
	var data := TowerData.new()
	data.id = id
	data.display_name = id.capitalize()
	data.base_cost = 80
	data.hp = 100
	data.damage = 15000  # 15 damage
	data.attack_speed_ms = 800
	data.range_tiles = 5
	data.aoe_radius = 0
	data.upgrade_cost_t2 = 60
	data.upgrade_cost_t3 = 100
	return data


static func create_aoe_tower_data() -> TowerData:
	var data := create_basic_tower_data("cannon")
	data.base_cost = 120
	data.damage = 25000
	data.attack_speed_ms = 1500
	data.range_tiles = 4
	data.aoe_radius = 1500  # 1.5 tiles
	return data


static func create_frost_tower_data() -> TowerData:
	var data := create_basic_tower_data("frost")
	data.base_cost = 100
	data.damage = 8000
	data.attack_speed_ms = 600
	data.range_tiles = 4
	data.special = {"slow": 400, "slow_duration_ms": 2500}
	return data


static func create_lightning_tower_data() -> TowerData:
	var data := create_basic_tower_data("lightning")
	data.base_cost = 140
	data.damage = 12000
	data.attack_speed_ms = 1200
	data.range_tiles = 5
	data.special = {"chain": 4, "chain_range": 2.5}
	return data


static func create_flame_tower_data() -> TowerData:
	var data := create_basic_tower_data("flame")
	data.base_cost = 90
	data.damage = 6000
	data.attack_speed_ms = 400
	data.range_tiles = 3
	data.special = {"burn_dps": 10000, "burn_duration_ms": 4000}
	return data


static func create_support_tower_data() -> TowerData:
	var data := create_basic_tower_data("support")
	data.base_cost = 160
	data.damage = 0
	data.attack_speed_ms = 1000
	data.range_tiles = 3
	data.special = {"support_aura": true, "aura_damage_buff": 150}
	data.upgrade_cost_t2 = 250
	data.upgrade_cost_t3 = 500
	return data


static func create_stun_tower_data() -> TowerData:
	var data := create_basic_tower_data("stun")
	data.damage = 5000
	data.attack_speed_ms = 1000
	data.range_tiles = 4
	data.special = {"stun_chance": 500, "stun_duration_ms": 500}
	return data


static func create_basic_map_data(width: int = 20, height: int = 20) -> MapData:
	var data := MapData.new()
	data.id = "test_map"
	data.display_name = "Test Map"
	data.width = width
	data.height = height
	data.spawn_points = [Vector2i(0, 10)]
	data.shrine_zone_start = Vector2i(18, 9)
	data.shrine_zone_end = Vector2i(19, 11)
	return data


static func create_multi_spawn_map_data() -> MapData:
	var data := create_basic_map_data()
	data.spawn_points = [Vector2i(0, 5), Vector2i(0, 15)]
	return data


static func create_basic_wave_data() -> WaveData:
	var data := WaveData.new()
	var wave := SingleWaveData.new()
	wave.wave_number = 1
	wave.spawn_interval_ms = 800

	var spawn := WaveSpawnData.new()
	spawn.enemy_id = "grunt"
	spawn.count = 5
	spawn.spawn_point_index = 0
	wave.spawns = [spawn]

	data.waves = [wave]
	return data


static func create_multi_wave_data(wave_count: int = 3) -> WaveData:
	var data := WaveData.new()
	var waves: Array[SingleWaveData] = []

	for i in range(wave_count):
		var wave := SingleWaveData.new()
		wave.wave_number = i + 1
		wave.spawn_interval_ms = 800

		var spawn := WaveSpawnData.new()
		spawn.enemy_id = "grunt"
		spawn.count = 5 + i * 2
		spawn.spawn_point_index = 0
		wave.spawns = [spawn]

		waves.append(wave)

	data.waves = waves
	return data


static func create_upgrade_data(tier: int, branch: String) -> TowerUpgradeData:
	var data := TowerUpgradeData.new()
	data.id = "test_upgrade_%d_%s" % [tier, branch]
	data.display_name = "Test Upgrade T%d %s" % [tier, branch]
	data.tier = tier
	data.branch = branch
	data.parent_branch = "" if tier == 2 else branch[0]
	data.damage = 20000 if tier == 2 else 30000
	data.attack_speed_ms = 700 if tier == 2 else 600
	data.range_tiles = 6
	data.aoe_radius = 0
	return data


static func create_basic_wall_data() -> WallData:
	var data := WallData.new()
	data.id = "wall"
	data.display_name = "Wall"
	data.base_cost = 10
	data.hp = 100
	data.upgrade_cost_t2 = 40
	data.upgrade_cost_t3 = 80

	var reinforced := WallUpgradeData.new()
	reinforced.id = "wall_reinforced"
	reinforced.display_name = "Reinforced"
	reinforced.tier = 2
	reinforced.branch = "A"
	reinforced.hp = 250
	reinforced.special = {"self_repair": 5, "repair_out_of_combat": true}

	var reactive := WallUpgradeData.new()
	reactive.id = "wall_reactive"
	reactive.display_name = "Reactive"
	reactive.tier = 2
	reactive.branch = "B"
	reactive.hp = 100
	reactive.special = {"stun_on_hit_ms": 500, "stun_cooldown_ms": 8000}

	var fortress := WallUpgradeData.new()
	fortress.id = "wall_fortress"
	fortress.display_name = "Fortress Wall"
	fortress.tier = 3
	fortress.branch = "A1"
	fortress.parent_branch = "A"
	fortress.hp = 500
	fortress.special = {"self_repair": 10, "repair_out_of_combat": false}

	var thorned := WallUpgradeData.new()
	thorned.id = "wall_thorned"
	thorned.display_name = "Thorned Wall"
	thorned.tier = 3
	thorned.branch = "A2"
	thorned.parent_branch = "A"
	thorned.hp = 300
	thorned.special = {"self_repair": 5, "repair_out_of_combat": true, "reflect_pct": 200}

	var shock := WallUpgradeData.new()
	shock.id = "wall_shock"
	shock.display_name = "Shock Wall"
	shock.tier = 3
	shock.branch = "B1"
	shock.parent_branch = "B"
	shock.hp = 150
	shock.special = {"stun_on_hit_ms": 1000, "stun_cooldown_ms": 5000}

	var tar := WallUpgradeData.new()
	tar.id = "wall_tar"
	tar.display_name = "Tar Wall"
	tar.tier = 3
	tar.branch = "B2"
	tar.parent_branch = "B"
	tar.hp = 150
	tar.special = {
		"stun_on_hit_ms": 500,
		"stun_cooldown_ms": 8000,
		"tar_slow": 400,
		"tar_radius": 2,
	}

	data.upgrades = [reinforced, reactive, fortress, thorned, shock, tar]
	return data


static func seal_column(state: GameState, x: int, skip: Array = []) -> Array[SimWall]:
	## Wall across a full column of the 20x20 basic map, except rows in skip
	state.gold = 100000
	var walls: Array[SimWall] = []
	for y in state.map_data.height:
		if y not in skip:
			walls.append(state.place_wall(Vector2i(x, y)))
	return walls


static func create_test_game_state() -> GameState:
	var map := create_basic_map_data()
	var waves := create_basic_wave_data()
	var state := GameState.new()
	state.initialize(map, waves, 12345)
	state.register_enemy_data(create_basic_enemy_data())
	state.register_tower_data(create_basic_tower_data())
	state.register_wall_data(create_basic_wall_data())
	return state


static func create_test_pathfinding(width: int = 20, height: int = 20) -> SimPathfinding:
	var pf := SimPathfinding.new(width, height)
	pf.set_shrine_position(Vector2i(19, 10))
	return pf


static func create_enemy_at_position(
	pos: Vector2, data: EnemyData = null, pathfinding: SimPathfinding = null
) -> SimEnemy:
	if not data:
		data = create_basic_enemy_data()
	if not pathfinding:
		pathfinding = create_test_pathfinding()

	var enemy := SimEnemy.new()
	enemy.initialize(data, Vector2i(pos), pathfinding)
	enemy.grid_pos = pos
	return enemy


static func create_tower_at_position(pos: Vector2i, data: TowerData = null) -> SimTower:
	if not data:
		data = create_basic_tower_data()

	var tower := SimTower.new()
	tower.initialize(data, pos)
	return tower


static func create_tier2_upgrade(branch: String, special: Dictionary = {}) -> TowerUpgradeData:
	var data := TowerUpgradeData.new()
	data.id = "test_t2_%s" % branch
	data.display_name = "Test T2 %s" % branch
	data.tier = 2
	data.branch = branch
	data.parent_branch = ""
	data.damage = 20000
	data.attack_speed_ms = 700
	data.range_tiles = 6
	data.aoe_radius = 0
	data.special = special
	return data


static func create_tower_with_upgrades() -> TowerData:
	var data := create_basic_tower_data("upgradeable")

	var t2a := create_upgrade_data(2, "A")
	var t2b := create_upgrade_data(2, "B")
	var t3a1 := create_upgrade_data(3, "A1")
	t3a1.parent_branch = "A"
	var t3a2 := create_upgrade_data(3, "A2")
	t3a2.parent_branch = "A"
	var t3b1 := create_upgrade_data(3, "B1")
	t3b1.parent_branch = "B"
	var t3b2 := create_upgrade_data(3, "B2")
	t3b2.parent_branch = "B"

	data.upgrades = [t2a, t2b, t3a1, t3a2, t3b1, t3b2]
	return data


static func create_test_ground_effect(
	pos: Vector2, dps: int, duration_ms: int, radius: float = 1.5
) -> SimGroundEffect:
	return SimGroundEffect.new(pos, radius, dps, duration_ms)


static func create_breaker_enemy_data() -> EnemyData:
	return create_wall_breaker_enemy_data()


static func create_healer_enemy_data() -> EnemyData:
	var data := create_basic_enemy_data("healer")
	data.hp = 60
	data.speed = 800
	data.special = {"healer_range": 3, "heal_per_sec": 5000}
	data.gold_value = 15
	return data


static func create_shielded_enemy_data() -> EnemyData:
	var data := create_basic_enemy_data("shielded")
	data.hp = 80
	data.speed = 900
	data.special = {"shield_hp": 50, "shield_regen_per_sec": 10000}
	data.gold_value = 18
	return data


static func create_splitter_enemy_data() -> EnemyData:
	var data := create_basic_enemy_data("splitter")
	data.hp = 80
	data.speed = 800
	data.special = {"splits_into": "mini", "split_count": 3}
	data.gold_value = 12
	return data


static func create_mini_enemy_data() -> EnemyData:
	var data := create_basic_enemy_data("mini")
	data.hp = 25
	data.speed = 1200
	data.gold_value = 2
	return data


static func create_swarm_queen_data() -> EnemyData:
	var data := create_basic_enemy_data("swarm_queen")
	data.hp = 1500
	data.speed = 500
	data.special = {"spawns_enemy": "swarm", "spawn_interval_ms": 3000, "spawn_count": 5}
	data.is_boss = true
	data.gold_value = 200
	return data


static func create_cc_immune_enemy_data() -> EnemyData:
	var data := create_basic_enemy_data("colossus")
	data.hp = 3000
	data.speed = 300
	data.armor = 600
	data.special = {"cc_immune": true}
	data.is_boss = true
	data.gold_value = 250
	return data


static func create_swarm_enemy_data() -> EnemyData:
	var data := create_basic_enemy_data("swarm")
	data.hp = 15
	data.speed = 1500
	data.gold_value = 2
	return data


## Makes a result that several tests share read-only, with everything inside it. A test that
## changed it could hide a failure in another, so the engine logs an error, which fails the
## run.
static func lock(value: Variant) -> void:
	if value is Dictionary:
		for key: Variant in value:
			lock(value[key])
		value.make_read_only()
	elif value is Array:
		for item: Variant in value:
			lock(item)
		value.make_read_only()
