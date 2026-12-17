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


func test_quick_play_keeps_its_gold_shrine_leak_and_waves() -> void:
	var config := CAMPAIGN.for_level(null)
	var waves := CAMPAIGN.waves_for_level(null)

	assert_eq(config.starting_gold, 200)
	assert_eq(config.shrine_hp, 100)
	assert_eq(config.enemy_shrine_damage, 1)
	assert_eq(waves.get_wave(10).boss_hp_multiplier, 0.0)
	assert_eq(waves.get_wave(10).hp_multiplier, 1.0)


func test_map_for_gives_one_gate_on_early_levels_and_up_to_three_later() -> void:
	var counts: Array[int] = []

	for number in range(1, 11):
		counts.append(CAMPAIGN.map_for(_level(number)).spawn_points.size())

	assert_eq(counts, [1, 1, 2, 2, 2, 2, 3, 3, 3, 3] as Array[int])


func test_map_for_quick_play_keeps_the_board_gates() -> void:
	var map := CAMPAIGN.map_for(null)

	assert_eq(map.spawn_points, TestMap.create().spawn_points)


func test_every_gate_is_on_the_board_edge_six_to_eight_tiles_from_the_shrine_zone() -> void:
	for number in range(1, 11):
		var map := CAMPAIGN.map_for(_level(number))
		for gate: Vector2i in map.spawn_points:
			var dx := maxi(
				maxi(map.shrine_zone_start.x - gate.x, gate.x - map.shrine_zone_end.x), 0
			)
			var dy := maxi(
				maxi(map.shrine_zone_start.y - gate.y, gate.y - map.shrine_zone_end.y), 0
			)
			var edge := gate.x in [0, map.width - 1] or gate.y in [0, map.height - 1]

			assert_true(edge, "level %d gate %s" % [number, gate])
			assert_between(dx + dy, 6, 8, "level %d gate %s" % [number, gate])


func test_each_level_has_a_different_set_of_gates_from_the_one_before() -> void:
	for number in range(2, 11):
		var before := CAMPAIGN.map_for(_level(number - 1)).spawn_points
		var now := CAMPAIGN.map_for(_level(number)).spawn_points

		assert_ne(now, before, "level %d" % number)
