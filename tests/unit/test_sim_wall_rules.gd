extends GutTest

## SimWall rules: talents on its specials, damage bookkeeping, health share, timers,
## upgrades and when it counts as out of combat.


func _wall(talents: BattleTalents = null, special := {}) -> SimWall:
	var data := TestHelpers.create_basic_wall_data()
	data.special = special
	var wall := SimWall.new()
	wall.initialize(data, Vector2i(3, 3), talents)
	return wall


func _upgrade(id: String) -> WallUpgradeData:
	for upgrade: WallUpgradeData in TestHelpers.create_basic_wall_data().upgrades:
		if upgrade.id == id:
			return upgrade
	return null


func _benediction() -> BattleTalents:
	# Two ranks add 2 health a second to every wall's self repair.
	return BattleTalents.of("light", {"purity_benediction": 2})


func test_initialize_with_talents_keeps_the_wall_specials() -> void:
	var wall := _wall(_benediction(), {"self_repair": 5})

	assert_eq(wall.special.self_repair, 7)
	assert_eq(wall.total_cost, 10)


func test_apply_upgrade_with_talents_applies_them_to_the_new_specials() -> void:
	var wall := _wall(_benediction())

	wall.apply_upgrade(_upgrade("wall_reinforced"))

	assert_eq(wall.special.self_repair, 7)


func test_take_damage_counts_damage_from_zero() -> void:
	var wall := _wall()

	wall.take_damage(10)
	wall.take_damage(5)

	assert_eq(wall.total_damage_taken, 15)


func test_take_damage_past_zero_leaves_zero_health() -> void:
	var wall := _wall()

	wall.take_damage(150)

	assert_eq(wall.hp, 0)
	assert_true(wall.is_destroyed())


func test_wall_with_one_health_left_is_standing() -> void:
	var wall := _wall()
	wall.hp = 1

	assert_false(wall.is_destroyed())


func test_get_hp_percent_is_health_over_max() -> void:
	var wall := _wall()
	wall.hp = 50
	assert_eq(wall.get_hp_percent(), 0.5)

	wall.max_hp = 1
	wall.hp = 1
	assert_eq(wall.get_hp_percent(), 1.0)

	wall.max_hp = 0
	assert_eq(wall.get_hp_percent(), 0.0)


func test_process_timers_counts_idle_time_and_runs_down_the_stun_cooldown() -> void:
	var wall := _wall()
	wall.take_damage(1)
	wall.stun_cooldown_remaining_ms = 150

	wall.process_timers(100)
	var halfway := wall.stun_cooldown_remaining_ms
	wall.process_timers(100)

	assert_eq([halfway, wall.stun_cooldown_remaining_ms, wall.combat_idle_ms], [50, 0, 200])


func test_is_out_of_combat_from_exactly_two_seconds_after_a_hit() -> void:
	var wall := _wall()
	wall.take_damage(1)

	wall.process_timers(1999)
	var early := wall.is_out_of_combat()
	wall.process_timers(1)

	assert_false(early)
	assert_true(wall.is_out_of_combat())


func test_can_upgrade_to_rejects_nothing_and_tiers_past_three() -> void:
	var wall := _wall()
	wall.tier = 3
	var beyond := _upgrade("wall_fortress")
	beyond.tier = 4

	assert_false(wall.can_upgrade_to(null))
	assert_false(wall.can_upgrade_to(beyond))


func test_restore_health_drops_partial_repair() -> void:
	var wall := _wall()
	wall.repair_accum_ms = 700

	wall.restore_health()

	assert_eq(wall.repair_accum_ms, 0)


func test_apply_upgrade_without_health_keeps_max_health() -> void:
	var wall := _wall()
	var upgrade := _upgrade("wall_reactive")
	upgrade.hp = 0

	wall.apply_upgrade(upgrade)

	assert_eq(wall.max_hp, 100)
