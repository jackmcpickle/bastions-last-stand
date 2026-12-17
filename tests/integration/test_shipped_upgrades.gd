extends GutTest

## What the shipped tower resources do in combat, for the upgrades whose
## numbers were tuned from the tower bench (tests/helpers/tower_bench.gd).

const TOWER_POS := Vector2i(5, 5)
const NEAR := Vector2(7, 5)
const TOUGH_HP := 100000

var _game_state: GameState


func before_each() -> void:
	_game_state = TestHelpers.create_test_game_state()
	for tower_id in TowerBench.TOWER_IDS:
		_game_state.register_tower_data(TowerBench.tower_data(tower_id))
	_game_state.gold = 100000


func after_each() -> void:
	_game_state = null


# ============================================
# Lightning: Arc Pylon, Disruptor, Overload
# ============================================


func test_arc_pylon_beam_deals_60_damage_per_second() -> void:
	_build("lightning", ["lightning_arc_pylon"])
	var enemy := _spawn(NEAR)

	_fight(1000)

	assert_eq(_damage_taken(enemy), 60)


func test_arc_pylon_out_damages_tesla_on_a_lone_target() -> void:
	var enemy := _spawn(NEAR)
	var arc_pylon := _build("lightning", ["lightning_arc_pylon"])
	_fight(6000)
	var beam_damage := _damage_taken(enemy)

	_game_state.destroy_tower(arc_pylon)
	_build("lightning", ["lightning_tesla"])
	_fight(6000)
	var chain_damage := _damage_taken(enemy) - beam_damage

	assert_eq(beam_damage, 360)
	assert_eq(chain_damage, 120)


func test_disruptor_beam_deals_80_damage_per_second_and_disables() -> void:
	_build("lightning", ["lightning_arc_pylon", "lightning_disruptor"])
	var enemy := _spawn(NEAR)

	_fight(1000)

	assert_eq(_damage_taken(enemy), 80)
	assert_true(enemy.is_disabled)


func test_disruptor_is_never_weaker_than_arc_pylon() -> void:
	var arc_pylon := _build("lightning", ["lightning_arc_pylon"])
	var disruptor := _build("lightning", ["lightning_arc_pylon", "lightning_disruptor"])

	assert_gt(disruptor.damage, arc_pylon.damage)
	assert_gte(disruptor.range_tiles, arc_pylon.range_tiles)


func test_overload_hits_two_enemies_for_200_each() -> void:
	_build("lightning", ["lightning_tesla", "lightning_overload"])
	var enemies: Array[SimEnemy] = [_spawn(NEAR), _spawn(Vector2(8, 5)), _spawn(Vector2(9, 5))]

	_fight(100)

	assert_eq(enemies.map(_damage_taken), [200, 200, 0])


func test_overload_volley_beats_a_full_tesla_chain() -> void:
	var tesla := _build("lightning", ["lightning_tesla"])
	var overload := _build("lightning", ["lightning_tesla", "lightning_overload"])

	assert_gt(overload.damage * overload.special.chain, tesla.damage * tesla.special.chain)


# ============================================
# Frost: Ice Shard, Shatter
# ============================================


func test_ice_shard_hits_for_40_and_slows_a_quarter() -> void:
	_build("frost", ["frost_ice_shard"])
	var enemy := _spawn(NEAR)

	_fight(100)

	assert_eq(_damage_taken(enemy), 40)
	assert_eq(enemy.slow_amount, 250)


func test_ice_shard_deals_twice_the_base_frost_damage_to_a_lone_target() -> void:
	var enemy := _spawn(NEAR)
	var base := _build("frost", [])
	_fight(6000)
	var base_damage := _damage_taken(enemy)

	_game_state.destroy_tower(base)
	_build("frost", ["frost_ice_shard"])
	_fight(6000)
	var shard_damage := _damage_taken(enemy) - base_damage

	assert_eq(base_damage, 80)
	assert_eq(shard_damage, 160)


func test_shatter_kills_a_grunt_in_one_hit_and_blasts_its_neighbours() -> void:
	var tower := _build("frost", ["frost_ice_shard", "frost_shatter"])
	var grunt := _spawn(NEAR, 60)
	var neighbour := _spawn(Vector2(8, 5))
	var bystander := _spawn(Vector2(5, 8))

	_fight(100)

	assert_true(grunt.is_dead())
	assert_eq(tower.kills, 1)
	assert_eq(_damage_taken(neighbour), 80, "Within 1.5 tiles of the kill")
	assert_eq(_damage_taken(bystander), 0, "Outside the blast")


func test_shatter_is_never_weaker_than_ice_shard() -> void:
	var ice_shard := _build("frost", ["frost_ice_shard"])
	var shatter := _build("frost", ["frost_ice_shard", "frost_shatter"])

	assert_gt(shatter.damage, ice_shard.damage)
	assert_lte(shatter.attack_speed_ms, ice_shard.attack_speed_ms)
	assert_gte(shatter.special.slow, ice_shard.special.slow)
	assert_gte(shatter.range_tiles, ice_shard.range_tiles)


# ============================================
# Flame: Inferno, Dragon Breath
# ============================================


func test_inferno_burns_for_15_per_second_over_4_seconds() -> void:
	_build("flame", ["flame_inferno"])
	var enemy := _spawn(NEAR)

	_fight(100)

	assert_eq(_damage_taken(enemy), 15)
	assert_eq(enemy.burn_dps, 15000)
	assert_eq(enemy.burn_duration_ms, 4000)


func test_inferno_trades_hit_damage_for_a_longer_hotter_burn_than_focused() -> void:
	var inferno := _build("flame", ["flame_inferno"])
	var focused := _build("flame", ["flame_focused"])

	var inferno_burn: int = inferno.special.burn_dps * inferno.special.burn_duration_ms
	var focused_burn: int = focused.special.burn_dps * focused.special.burn_duration_ms
	assert_gt(inferno_burn, focused_burn)
	assert_gt(focused.damage, inferno.damage)


func test_inferno_keeps_the_base_flame_burn() -> void:
	var base := _build("flame", [])
	var inferno := _build("flame", ["flame_inferno"])

	assert_gte(inferno.special.burn_dps, base.special.burn_dps)
	assert_gte(inferno.special.burn_duration_ms, base.special.burn_duration_ms)


func test_dragon_breath_hits_for_45_and_burns_for_10_per_second() -> void:
	_build("flame", ["flame_focused", "flame_dragon"])
	var enemy := _spawn(NEAR)

	_fight(100)

	assert_eq(_damage_taken(enemy), 45)
	assert_eq(enemy.burn_dps, 10000)
	assert_eq(enemy.burn_duration_ms, 3000)


func test_dragon_breath_attacks_five_times_in_two_seconds() -> void:
	var tower := _build("flame", ["flame_focused", "flame_dragon"])
	var enemy := _spawn(NEAR)

	_fight(2000)

	assert_eq(tower.shots_fired, 5)
	assert_eq(_damage_taken(enemy), 225)


func test_dragon_breath_reaches_five_tiles_and_no_further() -> void:
	var dragon := _build("flame", ["flame_focused", "flame_dragon"])
	var at_five := _spawn(Vector2(TOWER_POS) + Vector2(5, 0))
	var at_six := _spawn(Vector2(TOWER_POS) + Vector2(0, 6))

	_fight(100)

	assert_eq(dragon.shots_fired, 1)
	assert_eq(_damage_taken(at_five), 45)
	assert_eq(_damage_taken(at_six), 0)


func test_focused_flame_cannot_reach_what_dragon_breath_reaches() -> void:
	var focused := _build("flame", ["flame_focused"])
	_spawn(Vector2(TOWER_POS) + Vector2(5, 0))

	_fight(100)

	assert_eq(focused.shots_fired, 0)


func test_hellfire_burn_is_not_below_inferno() -> void:
	var inferno := _build("flame", ["flame_inferno"])
	var hellfire := _build("flame", ["flame_inferno", "flame_hellfire"])

	assert_eq(hellfire.special.burn_dps, 15000)
	assert_eq(hellfire.special.burn_duration_ms, 4000)
	assert_gte(hellfire.special.burn_dps, inferno.special.burn_dps)
	assert_gte(hellfire.special.burn_duration_ms, inferno.special.burn_duration_ms)


func test_hellfire_overlapping_pools_burn_a_standing_enemy_as_one() -> void:
	_build("flame", ["flame_inferno", "flame_hellfire"])
	var enemy := _spawn(NEAR)

	# Five shots leave five pools under the enemy in two seconds.
	for _tick in 2000 / TickProcessor.TICK_MS:
		Combat.process_status_effects(_game_state, TickProcessor.TICK_MS)
		for pool: SimGroundEffect in _game_state.ground_effects:
			pool.process(TickProcessor.TICK_MS, _game_state.enemies)
		Combat.process_tower_attacks(_game_state, TickProcessor.TICK_MS)

	assert_eq(_game_state.ground_effects.size(), 5)
	# 5 hits of 15, 1.9 s of the 15 per second burn and 3 pool ticks of 7.5.
	# Stacked, the pools would tick 9 times.
	assert_eq(enemy.total_damage_taken, 75000 + 28500 + 22500)


# ============================================
# Archer: Rapid Fire, Machine Bow
# ============================================


func test_rapid_fire_hits_for_16_five_times_in_two_seconds() -> void:
	var tower := _build("archer", ["archer_rapid_fire"])
	var enemy := _spawn(NEAR)

	_fight(2000)

	assert_eq(tower.shots_fired, 5)
	assert_eq(_damage_taken(enemy), 80)


func test_machine_bow_fires_ten_shots_in_one_second() -> void:
	var tower := _build("archer", ["archer_rapid_fire", "archer_machine_bow"])
	var enemy := _spawn(NEAR)

	_fight(1000)

	assert_eq(tower.shots_fired, 10)
	assert_eq(_damage_taken(enemy), 80)


# ============================================
# Frost: Frostbite
# ============================================


func test_frostbite_doubles_its_10_damage_on_a_slowed_target() -> void:
	_build("frost", ["frost_blizzard", "frost_frostbite"])
	var enemy := _spawn(NEAR)

	_fight(100)
	assert_eq(_damage_taken(enemy), 10, "Not yet slowed by the first hit")
	_fight(600)

	assert_eq(_damage_taken(enemy), 30)


func test_frostbite_out_damages_permafrost_on_a_slowed_target() -> void:
	var enemy := _spawn(NEAR)
	enemy.apply_slow(400, 60000)
	var frostbite := _build("frost", ["frost_blizzard", "frost_frostbite"])
	_fight(6000)
	var frostbite_damage := _damage_taken(enemy)

	_game_state.destroy_tower(frostbite)
	_build("frost", ["frost_blizzard", "frost_permafrost"])
	_fight(6000)
	var permafrost_damage := _damage_taken(enemy) - frostbite_damage

	assert_eq(frostbite_damage, 200)
	assert_eq(permafrost_damage, 80)


# ============================================
# All towers: range caps
# ============================================


func test_no_upgrade_grows_range_past_its_cap() -> void:
	# Tier 2 adds at most one tile and tier 3 two. The range specialists may add one more:
	# Artillery and the Railgun it leads to, and the Sniper.
	var specialists := {"cannon_artillery": 2, "cannon_railgun": 3, "archer_sniper": 3}
	for path in DirAccess.get_files_at("res://resources/towers"):
		if not path.ends_with(".tres"):
			continue
		var data: TowerData = load("res://resources/towers/" + path)
		for upgrade: TowerUpgradeData in data.upgrades:
			var allowed: int = specialists.get(upgrade.id, upgrade.tier - 1)
			var growth := upgrade.range_tiles - data.range_tiles

			assert_lte(growth, allowed, upgrade.id)


func test_railgun_line_stops_at_the_railgun_range() -> void:
	var railgun := _build("cannon", ["cannon_artillery", "cannon_railgun"])
	var target := _spawn(Vector2(TOWER_POS) + Vector2(2, 0))
	var behind := _spawn(Vector2(TOWER_POS) + Vector2(6, 0))
	var past_range := _spawn(Vector2(TOWER_POS) + Vector2(8, 0))

	var hit := Combat._get_line_targets(railgun, target, _game_state.enemies)

	assert_eq(hit, [target, behind] as Array[SimEnemy])
	assert_false(past_range in hit)


# ============================================
# Cannon: Cluster Bomb
# ============================================


func test_cluster_bomblets_land_two_tiles_out_and_miss_the_primary_target() -> void:
	_build("cannon", ["cannon_mortar", "cannon_cluster"])
	var enemies: Array[SimEnemy] = [_spawn(NEAR), _spawn(Vector2(8, 5)), _spawn(Vector2(7, 7))]

	_fight(100)

	# The target takes the shell alone, its neighbour the shell and a bomblet,
	# and the enemy two tiles away a bomblet alone.
	assert_eq(enemies.map(_damage_taken), [60, 120, 60])


func test_cluster_beats_mortar_against_a_column_of_seven() -> void:
	assert_eq(_volley_damage("cannon_mortar", []), 5 * 60)
	assert_eq(_volley_damage("cannon_mortar", ["cannon_cluster"]), 9 * 60)


func test_mortar_beats_cluster_on_a_lone_tough_target() -> void:
	var enemy := _spawn(Vector2(8, 5))
	var cluster := _build("cannon", ["cannon_mortar", "cannon_cluster"])
	_fight(21000)
	var cluster_damage := _damage_taken(enemy)

	_game_state.destroy_tower(cluster)
	_build("cannon", ["cannon_mortar"])
	_fight(21000)
	var mortar_damage := _damage_taken(enemy) - cluster_damage

	assert_eq(cluster_damage, 6 * 60)
	assert_eq(mortar_damage, 7 * 60)


func _volley_damage(tier2: String, tier3: Array[String]) -> int:
	## Damage of one shot at the middle of seven enemies standing a tile apart
	before_each()
	var upgrades: Array[String] = [tier2]
	_build("cannon", upgrades + tier3)
	var total := 0
	var column: Array[SimEnemy] = []
	for y in range(2, 9):
		column.append(_spawn(Vector2(8, y)))
	_fight(100)
	for enemy in column:
		total += _damage_taken(enemy)
	return total


func _build(tower_id: String, upgrade_ids: Array[String]) -> SimTower:
	## The first tower stands at TOWER_POS. Later ones go one row further up.
	var tower := _game_state.place_tower(
		TOWER_POS - Vector2i(0, _game_state.towers.size()), tower_id
	)
	for upgrade_id in upgrade_ids:
		assert_true(_game_state.upgrade_tower(tower, upgrade_id), "Bought " + upgrade_id)
	tower.target_priority = Targeting.Priority.CLOSEST
	return tower


func _spawn(pos: Vector2, hp: int = TOUGH_HP) -> SimEnemy:
	var data := TestHelpers.create_basic_enemy_data()
	data.hp = hp
	var enemy := TestHelpers.create_enemy_at_position(pos, data, _game_state.pathfinding)
	_game_state.enemies.append(enemy)
	return enemy


func _fight(duration_ms: int) -> void:
	for _tick in duration_ms / TickProcessor.TICK_MS:
		Combat.process_tower_attacks(_game_state, TickProcessor.TICK_MS)


func _damage_taken(enemy: SimEnemy) -> int:
	return enemy.total_damage_taken / 1000
