extends GutTest

## TalentEffects at an enemy's death: which neighbour inherits its slow and burns, how
## much it inherits, and the death burst.

const DEAD_AT := Vector2(5, 5)


## Talents with hand-written modifiers for the flame tower.
class FixedTalents:
	extends BattleTalents
	var fixed := {}

	func _init(flame_mods: Dictionary) -> void:
		side = "dark"
		fixed = flame_mods

	func mods(target: String) -> Dictionary:
		return fixed if target == "flame" else {}


var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()


func _flame(mods: Dictionary, burn_stacks := 0) -> SimTower:
	var data := TestHelpers.create_flame_tower_data()
	if burn_stacks > 0:
		data.special["burn_stacks"] = burn_stacks
	var tower := SimTower.new()
	tower.initialize(data, Vector2i(2, 2), 1.0, FixedTalents.new(mods))
	_state.towers.append(tower)
	return tower


func _enemy(offset: Vector2, hp := 100) -> SimEnemy:
	var enemy := TestHelpers.create_enemy_at_position(DEAD_AT + offset)
	enemy.hp = hp
	_state.enemies.append(enemy)
	return enemy


## A dead enemy that passes on `pct` of its remaining status time.
func _dead(pct: int) -> SimEnemy:
	var dead := _enemy(Vector2.ZERO, 0)
	dead.status_spread_pct = pct
	return dead


func test_spread_passes_at_most_the_whole_remaining_time() -> void:
	var dead := _dead(2000)
	dead.apply_slow(300, 1000)
	var heir := _enemy(Vector2(1, 0))

	TalentEffects.spread_status(dead, _state)

	assert_eq([heir.slow_amount, heir.slow_duration_ms], [300, 1000])


func test_spread_of_one_thousandth_still_passes_time_on() -> void:
	var dead := _dead(1)
	dead.apply_slow(300, 5000)
	var heir := _enemy(Vector2(1, 0))

	TalentEffects.spread_status(dead, _state)

	assert_eq(heir.slow_duration_ms, 5)


func test_spread_passes_even_the_weakest_slow_and_shortest_burn() -> void:
	var dead := _dead(1000)
	dead.slow_amount = 1
	dead.slow_duration_ms = 1000
	dead.burn_dps = 2000
	dead.burn_duration_ms = 1
	var heir := _enemy(Vector2(1, 0))

	TalentEffects.spread_status(dead, _state)

	assert_eq([heir.slow_amount, heir.slow_duration_ms], [1, 1000])
	assert_eq([heir.burn_dps, heir.burn_duration_ms], [2000, 1])


func test_spread_at_zero_passes_nothing_not_even_the_burn_source() -> void:
	var dead := _dead(0)
	dead.burn_source = _flame({"status_spread_pct": 100})
	var heir := _enemy(Vector2(1, 0))

	TalentEffects.spread_status(dead, _state)

	assert_null(heir.burn_source)


func test_spread_heir_keeps_spreading_and_takes_the_burn_source() -> void:
	var flame := _flame({"status_spread_pct": 500})
	var dead := _dead(500)
	dead.burn_source = flame
	var heir := _enemy(Vector2(1, 0))

	TalentEffects.spread_status(dead, _state)

	assert_eq(heir.status_spread_pct, 500)
	assert_eq(heir.burn_source, flame)


func test_spread_heir_keeps_its_own_burn_source() -> void:
	var dead := _dead(500)
	dead.burn_source = _flame({"status_spread_pct": 500})
	var heir := _enemy(Vector2(1, 0))
	var own := _flame({"status_spread_pct": 100})
	heir.burn_source = own

	TalentEffects.spread_status(dead, _state)

	assert_eq(heir.burn_source, own)


func test_spread_without_a_stack_limit_replaces_only_a_weaker_stack() -> void:
	var dead := _dead(1000)
	dead.burn_source = _flame({"status_spread_pct": 1000})
	dead.burn_stacks = [{"dps": 1000, "remaining_ms": 1000}]
	var heir := _enemy(Vector2(1, 0))
	heir.burn_stacks = [{"dps": 5000, "remaining_ms": 5000}]

	TalentEffects.spread_status(dead, _state)

	assert_eq(heir.burn_stacks, [{"dps": 5000, "remaining_ms": 5000}])


func test_spread_drops_a_stack_with_no_time_left_after_the_share() -> void:
	var dead := _dead(500)
	dead.burn_source = _flame({"status_spread_pct": 500}, 3)
	dead.burn_stacks = [{"dps": 1000, "remaining_ms": 1}, {"dps": 1000, "remaining_ms": 2}]
	var heir := _enemy(Vector2(1, 0))

	TalentEffects.spread_status(dead, _state)

	assert_eq(heir.burn_stacks, [{"dps": 1000, "remaining_ms": 1}])


func test_spread_replaces_the_first_of_equally_weak_stacks() -> void:
	var dead := _dead(1000)
	dead.burn_source = _flame({"status_spread_pct": 1000}, 2)
	dead.burn_stacks = [{"dps": 2000, "remaining_ms": 1000}]
	var heir := _enemy(Vector2(1, 0))
	heir.burn_stacks = [{"dps": 1000, "remaining_ms": 1000}, {"dps": 1000, "remaining_ms": 1000}]

	TalentEffects.spread_status(dead, _state)

	assert_eq(heir.burn_stacks[0], {"dps": 2000, "remaining_ms": 1000})


func test_spread_keeps_a_stack_that_deals_as_much_as_the_inherited_one() -> void:
	var dead := _dead(1000)
	dead.burn_source = _flame({"status_spread_pct": 1000}, 1)
	dead.burn_stacks = [{"dps": 2000, "remaining_ms": 1000}]
	var heir := _enemy(Vector2(1, 0))
	heir.burn_stacks = [{"dps": 1000, "remaining_ms": 2000}]

	TalentEffects.spread_status(dead, _state)

	assert_eq(heir.burn_stacks, [{"dps": 1000, "remaining_ms": 2000}])


func test_spread_reaches_a_neighbour_exactly_at_the_radius() -> void:
	var dead := _dead(1000)
	dead.apply_slow(300, 1000)
	var heir := _enemy(Vector2(TalentEffects.SPREAD_RADIUS, 0))

	TalentEffects.spread_status(dead, _state)

	assert_eq(heir.slow_amount, 300)


func test_spread_goes_to_the_nearest_living_neighbour() -> void:
	var dead := _dead(1000)
	dead.apply_slow(300, 1000)
	var corpse := _enemy(Vector2(0.2, 0), 0)
	var near := _enemy(Vector2(0.5, 0))
	var far := _enemy(Vector2(1.2, 0))

	TalentEffects.spread_status(dead, _state)

	assert_eq([corpse.slow_amount, near.slow_amount, far.slow_amount], [0, 300, 0])


func test_spread_tie_goes_to_the_first_neighbour() -> void:
	var dead := _dead(1000)
	dead.apply_slow(300, 1000)
	var first := _enemy(Vector2(0, 1))
	var second := _enemy(Vector2(1, 0))

	TalentEffects.spread_status(dead, _state)

	assert_eq([first.slow_amount, second.slow_amount], [300, 0])


func test_death_burst_hits_neighbours_up_to_the_radius_and_credits_the_tower() -> void:
	var tower := _flame({"death_burst_pct": 100})
	var dead := _enemy(Vector2.ZERO, 0)
	var edge := _enemy(Vector2(TalentEffects.BURST_RADIUS, 0))
	watch_signals(_state)

	TalentEffects.on_kill(tower, dead, _state)

	assert_eq(edge.hp, 90, "10% of a 100 health enemy")
	assert_eq(tower.total_damage_dealt, 10000)
	assert_signal_emitted_with_parameters(
		_state, "blast_triggered", [dead.grid_pos, TalentEffects.BURST_RADIUS]
	)


func test_death_burst_skips_the_dead_and_marks_its_own_kills() -> void:
	var tower := _flame({"death_burst_pct": 100})
	var dead := _enemy(Vector2.ZERO, 0)
	var corpse := _enemy(Vector2(1, 0), 0)
	var weak := _enemy(Vector2(0, 1), 5)

	TalentEffects.on_kill(tower, dead, _state)

	assert_eq([dead.hp, corpse.hp], [0, 0])
	assert_true(weak.is_dead())
	assert_true(weak.talent_kill_seen, "a burst kill cannot set off another burst")


func test_death_burst_of_one_thousandth_still_deals_damage() -> void:
	var tower := _flame({"death_burst_pct": 1})
	var dead := _enemy(Vector2.ZERO, 0)
	_enemy(Vector2(1, 0))

	TalentEffects.on_kill(tower, dead, _state)

	assert_eq(tower.total_damage_dealt, 100)


func test_death_burst_needs_the_stat() -> void:
	var tower := _flame({"status_spread_pct": 100})
	var dead := _enemy(Vector2.ZERO, 0)
	watch_signals(_state)

	TalentEffects.on_kill(tower, dead, _state)

	assert_signal_not_emitted(_state, "blast_triggered")
