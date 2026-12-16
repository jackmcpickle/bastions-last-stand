extends GutTest

## The enemy panel shows live, readable stats for one enemy.

var _config: BalanceConfig


func before_each() -> void:
	_config = BalanceConfig.new()


func _enemy(data: EnemyData) -> SimEnemy:
	var enemy := SimEnemy.new()
	enemy.initialize(data, Vector2i.ZERO, TestHelpers.create_test_pathfinding())
	return enemy


func test_describe_shows_live_health_and_core_stats() -> void:
	var data := TestHelpers.create_armored_enemy_data(300)
	data.speed = 1500
	data.gold_value = 7
	var enemy := _enemy(data)
	enemy.hp = enemy.max_hp - 10

	var lines := EnemyInspection.describe(enemy, _config)

	assert_eq(lines[0], data.display_name)
	assert_eq(lines[1], "HP   %d / %d" % [enemy.max_hp - 10, enemy.max_hp])
	assert_eq(lines[2], "Armor 30%     Speed 1.5")
	assert_eq(lines[3], "Leak damage %d     Bounty 7 g" % Combat.shrine_damage(enemy, _config))


func test_describe_lists_traits() -> void:
	var data := TestHelpers.create_flying_enemy_data()
	data.is_boss = true

	var lines := EnemyInspection.describe(_enemy(data), _config)

	assert_has(lines, "Boss  •  Flying")


func test_describe_lists_active_status_effects() -> void:
	var enemy := _enemy(TestHelpers.create_basic_enemy_data())
	enemy.apply_slow(300, 1000)
	enemy.apply_stun(500)

	var lines := EnemyInspection.describe(enemy, _config)

	assert_has(lines, "Slowed  •  Stunned")


func test_describe_shows_shield_when_present() -> void:
	var enemy := _enemy(TestHelpers.create_basic_enemy_data())
	enemy.max_shield_hp = 40
	enemy.shield_hp = 25

	var lines := EnemyInspection.describe(enemy, _config)

	assert_has(lines, "Shield   25 / 40")


func test_shrine_damage_scales_with_enemy_health() -> void:
	var small := _enemy(TestHelpers.create_basic_enemy_data())
	small.max_hp = 100
	var big := _enemy(TestHelpers.create_basic_enemy_data())
	big.max_hp = 500

	assert_eq(Combat.shrine_damage(small, _config), 1)
	assert_eq(Combat.shrine_damage(big, _config), 11)


func test_describe_shows_when_the_enemy_is_breaking_through() -> void:
	var enemy := _enemy(TestHelpers.create_basic_enemy_data())
	enemy.is_breaching = true

	assert_has(EnemyInspection.describe(enemy, _config), "Breaking through")


func test_describe_words_affinities_of_a_leaning_enemy() -> void:
	var enemy := _enemy(TestHelpers.create_affinity_enemy_data(1300, 800))

	var lines := EnemyInspection.describe(enemy, _config)

	assert_has(lines, "Weak to Light (+30%)")
	assert_has(lines, "Resists Dark (-20%)")


func test_describe_adds_no_affinity_line_for_a_neutral_enemy() -> void:
	var enemy := _enemy(TestHelpers.create_basic_enemy_data())

	var lines := EnemyInspection.describe(enemy, _config)

	assert_eq(lines.size(), 4)


func test_describe_tells_how_to_reveal_a_hidden_enemy_until_it_is_revealed() -> void:
	var enemy := _enemy(TestHelpers.create_stealth_enemy_data())

	assert_has(EnemyInspection.describe(enemy, _config), EnemyInspection.HIDDEN_HINT)
	enemy.is_revealed = true
	assert_does_not_have(EnemyInspection.describe(enemy, _config), EnemyInspection.HIDDEN_HINT)
	assert_does_not_have(
		EnemyInspection.describe(_enemy(TestHelpers.create_basic_enemy_data()), _config),
		EnemyInspection.HIDDEN_HINT
	)
