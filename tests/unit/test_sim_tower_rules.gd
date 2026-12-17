extends GutTest

## SimTower rules: fresh state, pierce and chain targets, damage and cooldown modifiers,
## and upgrade validation. Towers stand at (5, 5).

const TOWER_AT := Vector2i(5, 5)


func _tower(special := {}) -> SimTower:
	var data := TestHelpers.create_basic_tower_data()
	data.special = special
	return TestHelpers.create_tower_at_position(TOWER_AT, data)


func _enemy(pos: Vector2, special := {}) -> SimEnemy:
	var data := TestHelpers.create_basic_enemy_data()
	data.special = special
	return TestHelpers.create_enemy_at_position(pos, data)


func test_new_tower_has_no_talent_aura_or_regen_state() -> void:
	var tower := _tower()

	var state := [
		tower.kill_haste_ms,
		tower.haste_idle_ms,
		tower.haste_carry_ms,
		tower.kill_charge_earned,
		tower.kill_charge_armed,
		tower.aura_bonus_range,
		tower.aura_regen_per_sec,
		tower.regen_accum_ms,
	]
	assert_eq(state, [0, 0, 0, false, false, 0, 0, 0])
	assert_false(tower.has_talents())


func test_tower_with_one_health_left_is_standing() -> void:
	var tower := _tower()
	tower.hp = 1

	assert_false(tower.is_destroyed())


func test_attack_pierce_hits_visible_enemies_behind_the_target_nearest_first() -> void:
	var tower := _tower({"pierce": 4})
	var target := _enemy(Vector2(3, 5))
	var farthest := _enemy(Vector2(1, 5))
	var hidden := _enemy(Vector2(1.5, 5), {"stealth": true})
	var behind := _enemy(Vector2(2, 5))
	var aside := _enemy(Vector2(5, 3))

	var hit := tower.attack(target, [farthest, hidden, target, aside, behind])

	assert_eq(hit, [target, behind, farthest])


func test_attack_chain_hops_from_the_last_enemy_hit() -> void:
	var tower := _tower({"chain": 3, "chain_range": 2.5})
	var target := _enemy(Vector2(6, 5))
	var second := _enemy(Vector2(8, 5))
	var third := _enemy(Vector2(10, 5))

	assert_eq(tower.attack(target, [third, second, target]), [target, second, third])


func test_attack_chain_reaches_along_either_axis_and_takes_the_first_of_a_tie() -> void:
	var tower := _tower({"chain": 2, "chain_range": 2.5})
	var target := _enemy(Vector2(6, 5))
	var above := _enemy(Vector2(6, 7))
	var beside := _enemy(Vector2(8, 5))

	assert_eq(tower.attack(target, [target, above, beside]), [target, above])


func test_damage_fast_bonus_starts_at_one_and_a_half_tiles_a_second() -> void:
	var enemy := _enemy(Vector2(6, 5))
	enemy.speed = 1500

	assert_eq(_tower({"fast_bonus": 500}).get_damage_for_target(enemy), 22500)


func test_cooldown_smallest_speed_buff_still_shortens_it() -> void:
	var tower := _tower()
	tower.aura_speed_buff = 1

	assert_eq(tower.get_attack_cooldown_ms(), 799)


func test_clear_aura_buffs_resets_every_buff() -> void:
	var tower := _tower()
	tower.aura_damage_buff = 100
	tower.aura_speed_buff = 200
	tower.aura_bonus_range = 1
	tower.aura_regen_per_sec = 3
	tower.aura_affinity_pct = 50

	tower.clear_aura_buffs()

	var buffs := [
		tower.aura_damage_buff,
		tower.aura_speed_buff,
		tower.aura_bonus_range,
		tower.aura_regen_per_sec,
		tower.aura_affinity_pct,
	]
	assert_eq(buffs, [0, 0, 0, 0, 0])


func test_can_upgrade_to_nothing_past_tier_three() -> void:
	var tower := _tower()
	tower.tier = 3
	var beyond := TestHelpers.create_upgrade_data(3, "A1")
	beyond.tier = 4

	assert_false(tower.can_upgrade_to(beyond))


func test_apply_upgrade_without_speed_or_range_keeps_them() -> void:
	var tower := _tower()
	var upgrade := TestHelpers.create_upgrade_data(2, "A")
	upgrade.attack_speed_ms = 0
	upgrade.range_tiles = 0

	tower.apply_upgrade(upgrade)

	assert_eq([tower.attack_speed_ms, tower.range_tiles], [800, 5])
