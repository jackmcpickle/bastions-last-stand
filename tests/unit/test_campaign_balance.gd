extends GutTest

## The campaign rules this balance relies on: the late-heavy ramp, boss health, the per-stage
## leak damage, and quick play staying on its own numbers.

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")
const LATE_LEVELS: Array[int] = [8, 9, 10]


func _level(number: int) -> LevelData:
	var level := LevelData.new()
	level.wave_start = (number - 1) * CAMPAIGN.ROUNDS + 1
	return level


func _enemy(id: String, max_hp: int) -> SimEnemy:
	var enemy := SimEnemy.new()
	enemy.id = id
	enemy.max_hp = max_hp
	return enemy


func _final_round_health(number: int, enemy_id: String) -> int:
	var wave := CAMPAIGN.waves_for_level(_level(number)).get_wave(CAMPAIGN.ROUNDS)
	var data: EnemyData = load("res://resources/enemies/%s.tres" % enemy_id)
	var config := CAMPAIGN.for_level(_level(number))
	return config.scaled_enemy_hp(data, wave.wave_number, wave.health_multiplier_for(data))


func test_ramp_starts_at_zero_ends_at_one_and_climbs_fastest_at_the_end() -> void:
	var first_step := CAMPAIGN.ramp(1.0 / 9.0) - CAMPAIGN.ramp(0.0)
	var last_step := CAMPAIGN.ramp(1.0) - CAMPAIGN.ramp(8.0 / 9.0)

	assert_eq(CAMPAIGN.ramp(0.0), 0.0)
	assert_eq(CAMPAIGN.ramp(1.0), 1.0)
	assert_gt(last_step, first_step * 2.0)


func test_health_multiplier_for_gives_only_the_waves_own_boss_the_boss_multiplier() -> void:
	var wave := SingleWaveData.new()
	wave.hp_multiplier = 2.0
	wave.boss_id = "iron_colossus"
	var own_boss := EnemyData.new()
	own_boss.id = "iron_colossus"
	own_boss.is_boss = true
	var other_boss := EnemyData.new()
	other_boss.id = "boss_golem"
	other_boss.is_boss = true

	var unset := wave.health_multiplier_for(own_boss)
	wave.boss_hp_multiplier = 3.5

	assert_eq(unset, 2.0, "no boss multiplier set")
	assert_eq(wave.health_multiplier_for(own_boss), 3.5)
	assert_eq(wave.health_multiplier_for(other_boss), 2.0)


func test_every_named_boss_is_an_enemy_its_level_spawns() -> void:
	var named := 0
	for stage: Dictionary in CAMPAIGN.STAGES:
		if stage.has("boss_health"):
			assert_true(stage.has("boss"), "boss_health needs a boss")
		if stage.has("boss"):
			named += 1
			assert_has(stage.enemies, stage.boss)
			assert_true(stage.has("boss_health"), "%s needs boss_health" % stage.boss)

	assert_eq(named, 5, "levels 4, 5, 7, 9 and 10 name their boss")


func test_final_level_stone_golems_follow_the_round_curve() -> void:
	var golem: EnemyData = load("res://resources/enemies/boss_golem.tres")
	var finale := CAMPAIGN.waves_for_level(_level(10)).get_wave(CAMPAIGN.ROUNDS)

	var health := _final_round_health(10, "boss_golem")

	assert_eq(health, roundi(golem.hp * finale.hp_multiplier))


func test_final_level_boss_health_ignores_the_round_ramp() -> void:
	var colossus: EnemyData = load("res://resources/enemies/iron_colossus.tres")
	var stage: Dictionary = CAMPAIGN.STAGES[9]

	var health := _final_round_health(10, "iron_colossus")

	assert_eq(health, roundi(colossus.hp * stage.boss_health))


func test_one_leaked_grunt_costs_three_to_eight_percent_of_a_late_shrine() -> void:
	for number in LATE_LEVELS:
		var config := CAMPAIGN.for_level(_level(number))
		var grunt := _enemy("grunt", _final_round_health(number, "grunt"))

		var share := 100.0 * Combat.shrine_damage(grunt, config) / config.shrine_hp

		assert_between(share, 3.0, 8.0, "level %d" % number)


func test_a_leaked_final_boss_costs_over_half_the_shrine() -> void:
	var config := CAMPAIGN.for_level(_level(10))
	var colossus := _enemy("iron_colossus", _final_round_health(10, "iron_colossus"))

	var share := 100.0 * Combat.shrine_damage(colossus, config) / config.shrine_hp

	assert_gt(share, 50.0)


func test_stage_leak_sets_base_shrine_damage_and_defaults_to_one() -> void:
	var first := CAMPAIGN.for_level(_level(1))
	var last := CAMPAIGN.for_level(_level(10))

	assert_eq(first.enemy_shrine_damage, 1)
	assert_eq(last.enemy_shrine_damage, CAMPAIGN.STAGES[9].leak)


func test_quick_play_runs_on_its_own_numbers() -> void:
	var config := CAMPAIGN.for_level(null)
	var waves := CAMPAIGN.waves_for_level(null)

	assert_eq(config.starting_gold, CAMPAIGN.QUICK.gold)
	assert_eq(config.shrine_hp, CAMPAIGN.QUICK.shrine)
	assert_eq(config.enemy_shrine_damage, CAMPAIGN.QUICK.leak)
	assert_eq(config.tower_damage_multiplier, CAMPAIGN.QUICK.damage)
	assert_eq(waves.get_total_waves(), CAMPAIGN.ROUNDS)
	assert_almost_eq(waves.get_wave(10).hp_multiplier, CAMPAIGN.QUICK.health.y, 0.001)


func test_quick_play_mixes_in_every_kind_by_the_finale() -> void:
	var waves := CAMPAIGN.waves_for_level(null)
	var kinds: Array = CAMPAIGN.QUICK.enemies.keys()
	kinds.sort()
	var last := waves.get_wave(10).get_enemy_types()
	last.sort()

	assert_eq(last, kinds)
	assert_false("swarm_queen" in waves.get_wave(9).get_enemy_types())


func test_map_for_gives_one_gate_on_early_levels_and_up_to_three_later() -> void:
	var counts: Array[int] = []

	for number in range(1, 11):
		counts.append(CAMPAIGN.map_for(_level(number)).spawn_points.size())

	assert_eq(counts, [1, 1, 2, 2, 2, 2, 3, 3, 3, 3] as Array[int])


func test_quick_play_has_a_gate_on_three_sides_of_the_largest_map() -> void:
	var map := CAMPAIGN.map_for(null)
	var largest := 0
	for number in range(1, 11):
		var level_map := CAMPAIGN.map_for(_level(number))
		largest = maxi(largest, level_map.width * level_map.height)

	assert_gt(map.width * map.height, largest)
	var gates := map.spawn_points.duplicate()
	gates.sort()
	assert_eq(gates.size(), 3)
	assert_eq(gates[0].x, 0, "west")
	assert_eq(gates[1].y, map.height - 1, "south")
	assert_eq(gates[2].x, map.width - 1, "east")


func test_each_level_has_a_different_set_of_gates_from_the_one_before() -> void:
	for number in range(2, 11):
		var before := CAMPAIGN.map_for(_level(number - 1)).spawn_points
		var now := CAMPAIGN.map_for(_level(number)).spawn_points

		assert_ne(now, before, "level %d" % number)
