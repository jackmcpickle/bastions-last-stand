extends GutTest

## Exact damage of one hit (buffs, marks, crits, instakills, armor penetration) and the
## defaults of on-hit effects. The basic archer hits for 15 (15000 x1000).

const BASE := 15000
const SEED := 4242
const ROLLS := 200

var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()


func _tower(special := {}) -> SimTower:
	var data := TestHelpers.create_basic_tower_data()
	data.special = special
	return TestHelpers.create_tower_at_position(Vector2i(5, 5), data)


func _enemy(hp := 100, armor := 0) -> SimEnemy:
	var data := TestHelpers.create_basic_enemy_data()
	data.hp = hp
	data.armor = armor
	return TestHelpers.create_enemy_at_position(Vector2(6, 5), data)


func _damage(tower: SimTower, enemy: SimEnemy, rng: RandomManager = null) -> int:
	return Combat._calculate_damage(tower, enemy, rng)


## How many of ROLLS seeded draws from 0 to 999 land below `chance`.
func _expected_hits(chance: int) -> int:
	var rng := RandomManager.new(SEED)
	var hits := 0
	for _roll in ROLLS:
		if rng.randi_range(0, 999) < chance:
			hits += 1
	return hits


func test_damage_smallest_aura_buff_still_raises_the_hit() -> void:
	var tower := _tower()
	tower.aura_damage_buff = 1

	assert_eq(_damage(tower, _enemy()), 15015)


func test_damage_mark_amp_needs_the_enemy_marked() -> void:
	var enemy := _enemy()
	enemy.mark_damage_amp = 500
	enemy.mark_crit_chance = 1000

	assert_eq(_damage(_tower(), enemy, RandomManager.new(SEED)), BASE)


func test_damage_smallest_mark_amp_still_raises_the_hit() -> void:
	var enemy := _enemy()
	enemy.is_marked = true
	enemy.mark_damage_amp = 1

	assert_eq(_damage(_tower(), enemy), 15015)


func test_damage_without_a_crit_chance_draws_no_random_number() -> void:
	var rng := RandomManager.new(SEED)

	_damage(_tower(), _enemy(), rng)

	assert_eq(rng.get_call_count(), 0)


func test_damage_smallest_crit_chance_rolls_once() -> void:
	var rng := RandomManager.new(SEED)

	_damage(_tower({"crit_chance": 1}), _enemy(), rng)

	assert_eq(rng.get_call_count(), 1)


func test_damage_crit_rolls_zero_to_999_and_doubles_below_the_chance() -> void:
	var rng := RandomManager.new(SEED)
	var tower := _tower({"crit_chance": 500})
	var crits := 0

	for _roll in ROLLS:
		if _damage(tower, _enemy(), rng) == BASE * 2:
			crits += 1

	assert_eq(crits, _expected_hits(500))


func test_damage_instakill_includes_health_equal_to_the_threshold() -> void:
	var damage := _damage(_tower({"instakill_threshold": 50}), _enemy(50))

	assert_eq(damage, 50 * 1000 + 1)


func test_damage_slow_amp_applies_to_the_slightest_slow() -> void:
	var enemy := _enemy()
	enemy.slow_amount = 1

	assert_eq(_damage(_tower({"slow_damage_amp": 500}), enemy), 22500)


func test_damage_armor_pen_against_full_armor_leaves_the_hit_unchanged() -> void:
	assert_eq(_damage(_tower({"armor_pen": 500}), _enemy(100, 1000)), BASE)


func test_damage_zero_armor_pen_undoes_nothing() -> void:
	assert_eq(_damage(_tower({"armor_pen": 0}), _enemy(100, 500)), BASE)


func test_damage_half_armor_pen_halves_the_armor() -> void:
	# 50% armor halved to 25%: 15 * 0.75 / 0.5 = 22.5 before armor.
	assert_eq(_damage(_tower({"armor_pen": 500}), _enemy(100, 500)), 22500)


func test_damage_armor_pen_keeps_precision_near_full_armor() -> void:
	# 99.9% armor with 0.1% ignored leaves 0.2% let through, twice the 0.1%.
	assert_eq(_damage(_tower({"armor_pen": 1}), _enemy(100, 999)), BASE * 2)


func test_tower_attack_reports_each_hit_with_its_damage() -> void:
	var tower := _tower()
	_state.towers.append(tower)
	var enemy := _enemy()
	_state.enemies.append(enemy)
	watch_signals(_state)

	Combat.process_tower_attacks(_state, 100)

	assert_signal_emitted_with_parameters(_state, "tower_attacked", [tower, enemy, BASE])


func test_effects_slow_without_duration_lasts_two_seconds() -> void:
	var enemy := _enemy()

	Combat._apply_tower_effects(_tower({"slow": 300}), enemy, _state)

	assert_eq([enemy.slow_amount, enemy.slow_duration_ms], [300, 2000])


func test_effects_burn_without_duration_lasts_three_seconds() -> void:
	var enemy := _enemy()

	Combat._apply_tower_effects(_tower({"burn_dps": 5000}), enemy, _state)

	assert_eq([enemy.burn_dps, enemy.burn_duration_ms], [5000, 3000])


func test_effects_certain_stun_without_duration_lasts_half_a_second() -> void:
	var enemy := _enemy()

	Combat._apply_tower_effects(_tower({"stun_chance": 1000}), enemy, _state)

	assert_eq(enemy.stun_duration_ms, 500)


func test_effects_stun_rolls_zero_to_999_and_stuns_below_the_chance() -> void:
	_state.rng = RandomManager.new(SEED)
	var tower := _tower({"stun_chance": 500})
	var stuns := 0

	for _roll in ROLLS:
		var enemy := _enemy()
		Combat._apply_tower_effects(tower, enemy, _state)
		if enemy.is_stunned:
			stuns += 1

	assert_eq(stuns, _expected_hits(500))


func test_effects_freeze_rolls_zero_to_999_and_freezes_below_the_chance() -> void:
	_state.rng = RandomManager.new(SEED)
	var tower := _tower({"freeze_chance": 500})
	var freezes := 0

	for _roll in ROLLS:
		var enemy := _enemy()
		Combat._apply_tower_effects(tower, enemy, _state)
		if enemy.stun_duration_ms == 2000:
			freezes += 1

	assert_eq(freezes, _expected_hits(500))


func test_shrine_damage_without_config_is_one() -> void:
	assert_eq(Combat.shrine_damage(_enemy(100), null), 1)


func test_shrine_damage_grows_from_101_max_health() -> void:
	var config := BalanceConfig.new()
	var big := _enemy(101)

	assert_eq(Combat.shrine_damage(big, config), config.enemy_shrine_damage + 2)
