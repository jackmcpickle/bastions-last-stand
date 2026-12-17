extends GutTest

## SimEnemy rules: what it copies from its data, movement speed, status timers, burns
## and shields. The basic enemy moves 1 tile a second from (0, 10).

const ALL_SPECIALS := {
	"shield_regen_per_sec": 7000,
	"healer_range": 3.0,
	"heal_per_sec": 4000,
	"splits_into": "mini",
	"split_count": 2,
	"spawns_enemy": "swarm",
	"spawn_interval_ms": 3000,
	"spawn_count": 4,
	"teleport_interval_ms": 5000,
	"stealth_delay_ms": 2000,
	"charge_impact_bonus": 500,
	"charge_range": 3,
	"charge_speed_bonus": 600,
	"charge_cooldown_ms": 4000,
	"freeze_towers_range": 4.0,
	"freeze_duration_ms": 1500,
	"freeze_interval_ms": 6000,
	"resurrect_range": 5.0,
	"resurrect_hp_percent": 40,
	"resurrect_interval_ms": 7000,
}


func _enemy(special := {}) -> SimEnemy:
	var data := TestHelpers.create_basic_enemy_data()
	data.special = special
	return TestHelpers.create_enemy_at_position(Vector2(0, 10), data)


func _abilities(enemy: SimEnemy) -> Dictionary:
	var values := {}
	for key: String in ALL_SPECIALS:
		values[key] = enemy.get(key)
	values["spawn_timer_ms"] = enemy.spawn_timer_ms
	values["teleport_timer_ms"] = enemy.teleport_timer_ms
	values["freeze_timer_ms"] = enemy.freeze_timer_ms
	values["resurrect_timer_ms"] = enemy.resurrect_timer_ms
	return values


func test_initialize_copies_every_ability_and_starts_each_timer_full() -> void:
	var expected := ALL_SPECIALS.duplicate()
	(
		expected
		. merge(
			{
				"spawn_timer_ms": 0,
				"teleport_timer_ms": 5000,
				"freeze_timer_ms": 6000,
				"resurrect_timer_ms": 7000,
			}
		)
	)

	assert_eq(_abilities(_enemy(ALL_SPECIALS)), expected)


func test_initialize_without_specials_has_no_abilities() -> void:
	var values := _abilities(_enemy())

	for key: String in values:
		assert_true(values[key] == "" if values[key] is String else values[key] == 0, key)


func test_move_half_slowed_covers_half_the_distance() -> void:
	var enemy := _enemy()
	enemy.slow_amount = 500

	enemy.move(1000)

	assert_almost_eq(enemy.distance_traveled, 0.5, 0.0001)


func test_move_charging_adds_the_charge_speed() -> void:
	var enemy := _enemy()
	enemy.is_charging = true
	enemy.charge_speed_bonus = 500

	enemy.move(1000)

	assert_almost_eq(enemy.distance_traveled, 1.5, 0.0001)


func test_move_charge_speed_needs_a_charge() -> void:
	var enemy := _enemy()
	enemy.charge_speed_bonus = 500

	enemy.move(1000)

	assert_almost_eq(enemy.distance_traveled, 1.0, 0.0001)


func test_move_exactly_to_a_waypoint_counts_it_reached() -> void:
	var enemy := _enemy()

	enemy.move(1000)

	assert_eq(enemy.path_index, 2)
	assert_eq(enemy.grid_pos, Vector2(enemy.path[1]))


func test_status_burn_ending_exactly_on_a_tick_clears_it() -> void:
	var enemy := _enemy()
	enemy.apply_burn(5000, 300)

	for _tick in 3:
		enemy.process_status_effects(100)

	assert_eq([enemy.burn_dps, enemy.burn_duration_ms], [0, 0])


func test_status_burn_stack_ending_exactly_on_a_tick_is_removed() -> void:
	var enemy := _enemy()
	enemy.apply_burn(5000, 100, 3)

	enemy.process_status_effects(100)

	assert_eq(enemy.burn_stacks, [])


func test_status_returns_the_burn_damage_dealt() -> void:
	var enemy := _enemy()
	enemy.apply_burn(10000, 1000)

	assert_eq(enemy.process_status_effects(100), 1000)


func test_status_regen_heals_its_rate_each_second() -> void:
	var enemy := _enemy({"regen_per_sec": 5000})
	enemy.hp = 50

	enemy.process_status_effects(1000)

	assert_eq(enemy.hp, 55)


func test_status_without_damage_keeps_a_stealthed_enemy_hidden() -> void:
	var enemy := _enemy({"stealth": true})

	enemy.process_status_effects(100)

	assert_false(enemy.is_revealed)


func test_take_damage_a_one_point_shield_absorbs_one_point() -> void:
	var enemy := _enemy()
	enemy.shield_hp = 1

	enemy.take_damage(5000)

	assert_eq([enemy.shield_hp, enemy.hp], [0, 96])


func test_apply_burn_equal_strength_keeps_the_longer_time() -> void:
	var enemy := _enemy()
	enemy.apply_burn(5000, 3000)

	enemy.apply_burn(5000, 1000)
	var after_shorter := enemy.burn_duration_ms
	enemy.apply_burn(5000, 4000)

	assert_eq([after_shorter, enemy.burn_duration_ms], [3000, 4000])


func test_apply_burn_weaker_burn_does_not_extend_a_stronger_one() -> void:
	var enemy := _enemy()
	enemy.apply_burn(5000, 1000)

	enemy.apply_burn(2000, 3000)

	assert_eq([enemy.burn_dps, enemy.burn_duration_ms], [5000, 1000])


func test_apply_burn_full_stacks_replace_the_one_with_least_damage_left() -> void:
	var enemy := _enemy()
	enemy.apply_burn(1000, 4000, 2)  # 4 damage left
	enemy.apply_burn(3000, 1000, 2)  # 3 damage left

	enemy.apply_burn(9000, 9000, 2)

	assert_eq(enemy.burn_stacks[0], {"dps": 1000, "remaining_ms": 4000})
	assert_eq(enemy.burn_stacks[1], {"dps": 9000, "remaining_ms": 9000})


func test_apply_burn_full_stacks_compare_damage_left_not_strength() -> void:
	var enemy := _enemy()
	enemy.apply_burn(4000, 1000, 2)  # 4 damage left
	enemy.apply_burn(1000, 3000, 2)  # 3 damage left

	enemy.apply_burn(9000, 9000, 2)

	assert_eq(enemy.burn_stacks[0], {"dps": 4000, "remaining_ms": 1000})


func test_apply_burn_full_stacks_find_the_weakest_of_many() -> void:
	var enemy := _enemy()
	enemy.apply_burn(5000, 1000, 3)  # 5 damage left
	enemy.apply_burn(2000, 1000, 3)  # 2 damage left
	enemy.apply_burn(3000, 1000, 3)  # 3 damage left

	enemy.apply_burn(9000, 9000, 3)

	assert_eq(enemy.burn_stacks[1], {"dps": 9000, "remaining_ms": 9000})


func test_apply_burn_full_stacks_tie_replaces_the_first() -> void:
	var enemy := _enemy()
	enemy.apply_burn(1000, 1000, 2)
	enemy.apply_burn(1000, 1000, 2)

	enemy.apply_burn(9000, 9000, 2)

	assert_eq(enemy.burn_stacks[0], {"dps": 9000, "remaining_ms": 9000})


func test_clear_mark_state_removes_mark_amp_and_crit() -> void:
	var enemy := _enemy()
	enemy.is_marked = true
	enemy.mark_damage_amp = 300
	enemy.mark_crit_chance = 200

	enemy.clear_mark_state()

	assert_eq([enemy.is_marked, enemy.mark_damage_amp, enemy.mark_crit_chance], [false, 0, 0])
