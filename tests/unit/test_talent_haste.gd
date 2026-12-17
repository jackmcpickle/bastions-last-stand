extends GutTest

## TalentEffects maths on one tower: haste timers and cooldown rounding, talent damage
## bonuses and what a kill grants. Ticks are 100 ms.

const TICK_MS := 100


## Talents with hand-written modifiers for the archer, so each stat can be set exactly.
class FixedTalents:
	extends BattleTalents
	var fixed := {}

	func _init(archer_mods: Dictionary) -> void:
		side = "light"
		fixed = archer_mods

	func mods(target: String) -> Dictionary:
		return fixed if target == "archer" else {}


func _tower(mods: Dictionary) -> SimTower:
	var tower := SimTower.new()
	tower.initialize(
		TestHelpers.create_basic_tower_data(), Vector2i(2, 2), 1.0, FixedTalents.new(mods)
	)
	return tower


func _enemy(hp: int, max_hp := 100) -> SimEnemy:
	var data := TestHelpers.create_basic_enemy_data()
	data.hp = max_hp
	var enemy := TestHelpers.create_enemy_at_position(Vector2(2, 3), data)
	enemy.hp = hp
	return enemy


## A tower that just fired with this cooldown, then ends its volley.
func _after_shot(mods: Dictionary, cooldown: int, carry := 0, kill_haste := 0) -> SimTower:
	var tower := _tower(mods)
	tower.cooldown_ms = cooldown
	tower.haste_carry_ms = carry
	tower.kill_haste_ms = kill_haste
	TalentEffects.after_shot(tower, TICK_MS)
	return tower


func test_tick_runs_out_the_last_millisecond_of_kill_haste() -> void:
	var tower := _tower({"kill_haste_pct": 100})
	tower.kill_haste_ms = 1

	TalentEffects.tick(tower, TICK_MS)

	assert_eq(tower.kill_haste_ms, 0)


func test_tick_without_ramp_or_carry_counts_no_idle_time() -> void:
	var tower := _tower({"ramp_haste_pct": 100})

	TalentEffects.tick(tower, TICK_MS)

	assert_eq(tower.haste_idle_ms, 0)


func test_tick_with_a_ramp_counts_idle_time_while_ready() -> void:
	var tower := _tower({"ramp_haste_pct": 100})
	tower.ramp_steps = 2

	TalentEffects.tick(tower, TICK_MS)

	assert_eq(tower.haste_idle_ms, TICK_MS)


func test_tick_with_only_a_carry_counts_idle_time_while_ready() -> void:
	var tower := _tower({"ramp_haste_pct": 100})
	tower.haste_carry_ms = -30

	TalentEffects.tick(tower, TICK_MS)

	assert_eq(tower.haste_idle_ms, TICK_MS)


func test_tick_reaching_the_reset_time_exactly_loses_the_ramp() -> void:
	var tower := _tower({"ramp_haste_pct": 100})
	tower.ramp_steps = 3
	tower.haste_carry_ms = -30
	tower.haste_idle_ms = 1900  # The ramp resets after 2 s ready without firing

	TalentEffects.tick(tower, TICK_MS)

	assert_eq([tower.ramp_steps, tower.haste_carry_ms, tower.haste_idle_ms], [0, 0, 0])


func test_hit_damage_raises_even_the_smallest_hit() -> void:
	var raised := TalentEffects.hit_damage(
		_tower({"high_health_damage_pct": 1000}), _enemy(100), 1, true
	)

	assert_eq(raised, 2)


func test_hit_damage_applies_a_one_thousandth_bonus() -> void:
	var raised := TalentEffects.hit_damage(
		_tower({"high_health_damage_pct": 1}), _enemy(100), 1000, true
	)

	assert_eq(raised, 1001)


func test_hit_damage_high_health_starts_just_above_eighty_percent() -> void:
	var tower := _tower({"high_health_damage_pct": 500})

	assert_eq(TalentEffects.hit_damage(tower, _enemy(801, 1000), 1000, true), 1500, "80.1%")
	assert_eq(TalentEffects.hit_damage(tower, _enemy(800, 1000), 1000, true), 1000, "80%")


func test_after_shot_without_haste_keeps_the_cooldown_and_ramp() -> void:
	var tower := _after_shot({"high_health_damage_pct": 100}, 800)

	assert_eq([tower.cooldown_ms, tower.ramp_steps, tower.haste_carry_ms], [800, 0, 0])


func test_after_shot_without_haste_clears_an_old_carry() -> void:
	var tower := _after_shot({"kill_haste_pct": 1000}, 750, -30)

	assert_eq([tower.cooldown_ms, tower.haste_carry_ms], [750, 0])


func test_after_shot_kill_haste_lasts_to_its_final_millisecond() -> void:
	var tower := _after_shot({"kill_haste_pct": 1000}, 800, 0, 1)

	assert_eq(tower.cooldown_ms, 400)


func test_after_shot_kill_haste_divides_the_cooldown_exactly() -> void:
	var tower := _after_shot({"kill_haste_pct": 1000}, 2000, 0, 1)

	assert_eq(tower.cooldown_ms, 1000)


func test_after_shot_tiny_haste_uses_the_carry() -> void:
	var tower := _after_shot({"kill_haste_pct": 1}, 800, -30, 500)

	assert_eq([tower.cooldown_ms, tower.haste_carry_ms], [769, -31])


func test_after_shot_rounds_the_wait_up_to_a_whole_tick() -> void:
	var tower := _after_shot({"kill_haste_pct": 1000}, 802, 0, 500)

	assert_eq([tower.cooldown_ms, tower.haste_carry_ms], [401, -99])


func test_after_shot_waits_at_least_one_tick() -> void:
	var tower := _after_shot({"kill_haste_pct": 1000}, 100, 0, 500)

	assert_eq([tower.cooldown_ms, tower.haste_carry_ms], [50, -50])


func test_after_shot_cooldown_never_goes_below_zero() -> void:
	var tower := _after_shot({"kill_haste_pct": 1000}, 100, -50, 500)

	assert_eq(tower.cooldown_ms, 0)


func test_after_shot_ramp_counts_shots_only_for_a_ramp_tower() -> void:
	assert_eq(_after_shot({"kill_haste_pct": 100}, 800).ramp_steps, 0, "no ramp stat")
	assert_eq(_after_shot({"ramp_haste_pct": 1}, 800).ramp_steps, 1, "smallest ramp")


func test_on_kill_grants_haste_and_charge_from_the_smallest_stat() -> void:
	var state := TestHelpers.create_test_game_state()
	var tower := _tower({"kill_haste_pct": 1, "kill_charge_pct": 1})

	TalentEffects.on_kill(tower, _enemy(0), state)

	assert_eq(tower.kill_haste_ms, TalentEffects.KILL_HASTE_MS)
	assert_eq(TalentEffects.KILL_HASTE_MS, 3000)
	assert_true(tower.kill_charge_earned)


func test_on_kill_grants_only_the_stats_the_tower_has() -> void:
	var state := TestHelpers.create_test_game_state()
	var tower := _tower({"high_health_damage_pct": 100})

	TalentEffects.on_kill(tower, _enemy(0), state)

	assert_eq(tower.kill_haste_ms, 0)
	assert_false(tower.kill_charge_earned)


func test_on_kill_counts_each_enemy_once() -> void:
	var state := TestHelpers.create_test_game_state()
	var tower := _tower({"kill_haste_pct": 100})
	var enemy := _enemy(0)
	TalentEffects.on_kill(tower, enemy, state)
	tower.kill_haste_ms = 0

	TalentEffects.on_kill(tower, enemy, state)

	assert_true(enemy.talent_kill_seen)
	assert_eq(tower.kill_haste_ms, 0)


func test_on_burn_death_from_a_tower_no_longer_standing_grants_nothing() -> void:
	var state := TestHelpers.create_test_game_state()
	var sold := _tower({"kill_haste_pct": 100})
	var enemy := _enemy(0)
	enemy.burn_source = sold

	TalentEffects.on_burn_death(enemy, state)

	assert_eq(sold.kill_haste_ms, 0)
