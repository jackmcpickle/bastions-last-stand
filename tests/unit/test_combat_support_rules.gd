extends GutTest

## Support tower auras: which buffs and marks a support grants, EMP timing and tower
## regeneration. Supports stand at (5, 5) with a range of 3.

const SUPPORT_AT := Vector2i(5, 5)

var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()


func _support(special: Dictionary) -> SimTower:
	var data := TestHelpers.create_support_tower_data()
	special["support_aura"] = true
	data.special = special
	var tower := TestHelpers.create_tower_at_position(SUPPORT_AT, data)
	_state.towers.append(tower)
	return tower


func _archer(pos := Vector2i(6, 5)) -> SimTower:
	var tower := TestHelpers.create_tower_at_position(pos)
	_state.towers.append(tower)
	return tower


func _enemy(data: EnemyData = null) -> SimEnemy:
	var enemy := TestHelpers.create_enemy_at_position(Vector2(6, 5), data)
	_state.enemies.append(enemy)
	return enemy


## A damaged archer beside a support that heals `regen` health a second.
func _regen_archer(regen: int) -> SimTower:
	_support({"aura_tower_regen": regen})
	var archer := _archer()
	archer.hp = 50
	return archer


func test_auras_grant_only_the_buffs_the_support_has() -> void:
	_support({"aura_range_buff": 1})
	var archer := _archer()

	Combat.process_support_auras(_state, 100)

	assert_eq(archer.aura_bonus_range, 1)
	assert_eq(
		[archer.aura_damage_buff, archer.aura_speed_buff, archer.aura_regen_per_sec], [0, 0, 0]
	)


func test_auras_plain_support_neither_marks_nor_strips_shields() -> void:
	_support({})
	var enemy := _enemy(TestHelpers.create_shielded_enemy_data())

	Combat.process_support_auras(_state, 100)

	assert_false(enemy.is_marked)
	assert_eq(enemy.shield_hp, 50)


func test_auras_mark_without_amp_or_crit_adds_neither() -> void:
	_support({"mark_enemies": true})
	var enemy := _enemy()

	Combat.process_support_auras(_state, 100)

	assert_true(enemy.is_marked)
	assert_eq([enemy.mark_damage_amp, enemy.mark_crit_chance], [0, 0])


func test_auras_clear_last_ticks_marks_without_a_support() -> void:
	var enemy := _enemy()
	enemy.is_marked = true
	enemy.mark_damage_amp = 500

	Combat.process_support_auras(_state, 100)

	assert_false(enemy.is_marked)
	assert_eq(enemy.mark_damage_amp, 0)


func test_auras_emp_slow_lasts_two_ticks() -> void:
	_support({"emp_slow": 300})
	var enemy := _enemy()

	Combat.process_support_auras(_state, 150)

	assert_eq(enemy.slow_duration_ms, 300)


func test_auras_emp_slow_lasts_at_least_200_ms() -> void:
	_support({"emp_slow": 300})
	var enemy := _enemy()

	Combat.process_support_auras(_state, 50)

	assert_eq(enemy.slow_duration_ms, 200)


func test_regen_heals_one_health_a_second_at_the_lowest_rate() -> void:
	var archer := _regen_archer(1)

	Combat.process_support_auras(_state, 1000)

	assert_eq(archer.hp, 51)


func test_regen_carries_partial_health_between_ticks() -> void:
	var archer := _regen_archer(3)

	Combat.process_support_auras(_state, 500)
	Combat.process_support_auras(_state, 500)

	assert_eq(archer.hp, 53)
	assert_eq(archer.regen_accum_ms, 0)


func test_regen_without_an_aura_drops_the_partial_health() -> void:
	var archer := _archer()
	archer.hp = 50
	archer.regen_accum_ms = 200

	Combat.process_support_auras(_state, 100)

	assert_eq(archer.regen_accum_ms, 0)


func test_regen_at_full_health_banks_nothing() -> void:
	var archer := _regen_archer(3)
	archer.hp = archer.max_hp
	archer.regen_accum_ms = 200

	Combat.process_support_auras(_state, 500)

	assert_eq(archer.regen_accum_ms, 0)


func test_tower_attacks_let_a_frozen_support_thaw() -> void:
	var support := _support({})
	support.frozen_ms = 500

	Combat.process_tower_attacks(_state, 100)

	assert_eq(support.frozen_ms, 400)
