extends GutTest

## Light and Dark affinity damage through SimEnemy.take_damage and tower direct hits

const HIT_DAMAGE := 20000  # 20 HP per hit before affinity

var _game_state: GameState
var _pathfinding: SimPathfinding


func before_each() -> void:
	_game_state = TestHelpers.create_test_game_state()
	_pathfinding = _game_state.pathfinding


func after_each() -> void:
	_game_state = null
	_pathfinding = null


# ============================================
# SimEnemy
# ============================================


func test_initialize_copies_affinity_taken_from_data() -> void:
	var enemy := _spawn_enemy(TestHelpers.create_affinity_enemy_data(500, 1500))

	assert_eq(enemy.light_taken, 500)
	assert_eq(enemy.dark_taken, 1500)


func test_affinity_taken_by_kind_returns_matching_multiplier() -> void:
	var enemy := _spawn_enemy(TestHelpers.create_affinity_enemy_data(500, 1500))

	assert_eq(enemy.affinity_taken("light"), 500)
	assert_eq(enemy.affinity_taken("dark"), 1500)
	assert_eq(enemy.affinity_taken(""), 0, "no kind means no affinity damage")
	assert_eq(enemy.affinity_taken("fire"), 0, "unknown kinds deal no affinity damage")


func test_take_damage_unmitigated_part_skips_armor() -> void:
	var enemy := _spawn_enemy(TestHelpers.create_armored_enemy_data(500))

	enemy.take_damage(10000, 5000)

	assert_eq(enemy.hp, 200 - 10, "5 through armor plus 5 unmitigated")
	assert_eq(enemy.total_damage_taken, 10000)


func test_take_damage_unmitigated_part_passes_full_armor() -> void:
	var enemy := _spawn_enemy(TestHelpers.create_armored_enemy_data(1000))

	enemy.take_damage(50000, 3000)

	assert_eq(enemy.hp, 200 - 3)


func test_take_damage_unmitigated_part_shares_one_truncation() -> void:
	var enemy := _spawn_enemy(TestHelpers.create_basic_enemy_data())

	enemy.take_damage(1500, 1500)

	assert_eq(enemy.hp, 100 - 3, "1.5 + 1.5 is 3 HP, not 1 + 1")


func test_take_damage_unmitigated_part_is_absorbed_by_shield() -> void:
	var enemy := _spawn_enemy(TestHelpers.create_shielded_enemy_data())
	var initial_hp := enemy.hp
	var initial_shield := enemy.shield_hp

	enemy.take_damage(0, 30000)

	assert_eq(enemy.shield_hp, initial_shield - 30)
	assert_eq(enemy.hp, initial_hp)


func test_take_damage_unmitigated_part_can_kill() -> void:
	var enemy := _spawn_enemy(TestHelpers.create_armored_enemy_data(1000))

	enemy.take_damage(0, 200000)

	assert_true(enemy.is_dead())


func test_take_damage_default_argument_applies_armor_as_before() -> void:
	var enemy := _spawn_enemy(TestHelpers.create_armored_enemy_data(300))

	enemy.take_damage(10000)

	assert_eq(enemy.hp, 200 - 7)
	assert_eq(enemy.total_damage_taken, 7000)


# ============================================
# Direct hits
# ============================================


func test_direct_hit_table_adds_affinity_by_enemy_multiplier() -> void:
	# [label, tower kind, light_taken, dark_taken, expected HP lost]
	var cases: Array[Array] = [
		["light vs neutral", "light", 1000, 1000, 25],
		["light vs weak", "light", 1500, 1000, 27],
		["light vs resistant", "light", 500, 1000, 22],
		["light vs immune", "light", 0, 1000, 20],
		["dark vs neutral", "dark", 1000, 1000, 25],
		["dark vs weak", "dark", 1000, 1500, 27],
		["dark vs resistant", "dark", 1000, 500, 22],
		["dark vs immune", "dark", 1000, 0, 20],
		["light ignores dark weakness", "light", 0, 1500, 20],
		["no kind deals no affinity", "", 1500, 1500, 20],
	]

	for row in cases:
		_game_state.towers.clear()
		_game_state.enemies.clear()
		_place_tower(250, row[1])
		var enemy := _spawn_enemy(TestHelpers.create_affinity_enemy_data(row[2], row[3]))

		Combat.process_tower_attacks(_game_state, 100)

		assert_eq(100 - enemy.hp, row[4], row[0])


func test_direct_hit_affinity_ignores_armor() -> void:
	_place_tower(250, "light")
	var enemy := _spawn_enemy(TestHelpers.create_armored_enemy_data(500))

	Combat.process_tower_attacks(_game_state, 100)

	assert_eq(enemy.hp, 200 - 15, "10 through armor plus 5 Light")


func test_direct_hit_affinity_is_absorbed_by_shield() -> void:
	_place_tower(250, "dark")
	var enemy := _spawn_enemy(TestHelpers.create_shielded_enemy_data())
	var initial_hp := enemy.hp
	var initial_shield := enemy.shield_hp

	Combat.process_tower_attacks(_game_state, 100)

	assert_eq(enemy.shield_hp, initial_shield - 25)
	assert_eq(enemy.hp, initial_hp)


func test_direct_hit_affinity_counts_toward_damage_dealt() -> void:
	var tower := _place_tower(250, "light")
	_spawn_enemy(TestHelpers.create_basic_enemy_data())

	Combat.process_tower_attacks(_game_state, 100)

	assert_eq(tower.total_damage_dealt, 25000)
	assert_eq(_game_state.total_damage_dealt, 25000)


func test_direct_hit_default_tower_deals_unchanged_damage() -> void:
	var tower := _place_tower(0, "")
	var enemy := _spawn_enemy(TestHelpers.create_affinity_enemy_data(1500, 1500))

	Combat.process_tower_attacks(_game_state, 100)

	assert_eq(enemy.hp, 100 - 20)
	assert_eq(enemy.total_damage_taken, HIT_DAMAGE)
	assert_eq(tower.total_damage_dealt, HIT_DAMAGE)
	assert_eq(_game_state.total_damage_dealt, HIT_DAMAGE)


func test_direct_hit_instakill_adds_no_affinity() -> void:
	var tower := _place_tower(1000, "light")
	tower.special["instakill_threshold"] = 50
	var enemy := _spawn_enemy(TestHelpers.create_affinity_enemy_data(1500, 1500))
	enemy.hp = 30

	Combat.process_tower_attacks(_game_state, 100)

	assert_true(enemy.is_dead())
	assert_eq(tower.total_damage_dealt, 30 * 1000 + 1, "only the instakill damage is dealt")
	assert_eq(enemy.total_damage_taken, 30 * 1000 + 1)


func test_direct_hit_above_instakill_threshold_keeps_affinity() -> void:
	var tower := _place_tower(250, "light")
	tower.special["instakill_threshold"] = 50
	var enemy := _spawn_enemy(TestHelpers.create_basic_enemy_data())

	Combat.process_tower_attacks(_game_state, 100)

	assert_eq(enemy.hp, 100 - 25)


func test_direct_hit_armor_pen_does_not_inflate_affinity() -> void:
	var tower := _place_tower(250, "light")
	tower.special["armor_pen"] = 500
	var enemy := _spawn_enemy(TestHelpers.create_armored_enemy_data(500))

	Combat.process_tower_attacks(_game_state, 100)

	assert_eq(enemy.hp, 200 - 20, "15 through half-pierced armor plus 5 Light")


func test_beam_hit_under_instakill_threshold_keeps_affinity() -> void:
	var tower := _place_tower(500, "light")
	tower.special["beam"] = true
	tower.special["instakill_threshold"] = 50
	tower.damage = 10000  # DPS
	var enemy := _spawn_enemy(TestHelpers.create_basic_enemy_data())
	enemy.hp = 30

	Combat.process_tower_attacks(_game_state, 1000)

	assert_eq(enemy.hp, 30 - 15, "beams never instakill, so 10 plus 5 Light")


func test_beam_hit_adds_affinity() -> void:
	var tower := _place_tower(500, "light")
	tower.special["beam"] = true
	tower.damage = 10000  # DPS
	var enemy := _spawn_enemy(TestHelpers.create_armored_enemy_data(500))

	Combat.process_tower_attacks(_game_state, 1000)

	assert_eq(enemy.hp, 200 - 10, "5 through armor plus 5 Light")
	assert_eq(tower.total_damage_dealt, 15000)


func test_beam_hit_with_armor_pen_pierces_armor() -> void:
	var tower := _place_tower(0, "")
	tower.special["beam"] = true
	tower.special["armor_pen"] = 500
	tower.damage = 20000  # DPS
	var enemy := _spawn_enemy(TestHelpers.create_armored_enemy_data(500))

	Combat.process_tower_attacks(_game_state, 1000)

	assert_eq(enemy.hp, 200 - 15, "half of 50% armor is ignored, as on a direct hit")


func test_capacitor_discharge_adds_affinity() -> void:
	var tower := _place_tower(100, "dark")
	tower.special["capacitor"] = true
	tower.damage = 40000
	tower.attack_speed_ms = 5000
	tower.aoe_radius = 3000
	var enemy := _spawn_enemy(TestHelpers.create_affinity_enemy_data(1000, 1500))

	Combat.process_tower_attacks(_game_state, 5000)

	assert_eq(enemy.hp, 100 - 46, "40 plus 10% of 40 at 1.5x Dark")


func _place_tower(affinity_pct: int, affinity_kind: String) -> SimTower:
	var tower := TestHelpers.create_tower_at_position(Vector2i(5, 5))
	tower.damage = HIT_DAMAGE
	tower.range_tiles = 5
	tower.affinity_pct = affinity_pct
	tower.affinity_kind = affinity_kind
	_game_state.towers.append(tower)
	return tower


func _spawn_enemy(data: EnemyData) -> SimEnemy:
	var enemy := TestHelpers.create_enemy_at_position(Vector2(6, 5), data, _pathfinding)
	_game_state.enemies.append(enemy)
	return enemy
