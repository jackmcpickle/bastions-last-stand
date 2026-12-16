extends GutTest

## Combat handlers of the seven talent stats in TalentEffects: small hand-built battles
## with one shipped tower and enemies that stand still. One tick is 100 ms.

const TOWER_TILE := Vector2i(2, 2)
const NEAR := Vector2(2, 3)
const TICK_MS := 100


## Talents with hand-written modifiers, for stats and sizes the table does not ship.
class FixedTalents:
	extends BattleTalents
	var fixed := {}

	func _init(target: String, target_mods: Dictionary) -> void:
		side = "light"
		fixed[target] = target_mods

	func mods(target: String) -> Dictionary:
		return fixed.get(target, {})


func _state(talents: BattleTalents = null) -> GameState:
	var state := GameState.new()
	if talents:
		state.talents = talents
	ContentRegistry.register(state)
	state.initialize_with_config(
		TestMap.create(), TestHelpers.create_basic_wave_data(), BalanceConfig.new(), 12345
	)
	state.gold = 100000
	return state


## An enemy that stands still. A hidden one is never targeted, so only talents reach it.
func _spawn(state: GameState, hp: int, pos: Vector2, hidden := false) -> SimEnemy:
	var data := TestHelpers.create_basic_enemy_data("dummy_%d_%s" % [hp, hidden])
	data.hp = hp
	if hidden:
		data.special = {"stealth": true}
	state.register_enemy_data(data)
	return state.spawn_enemy_at_position(data.id, pos)


func _tick(state: GameState) -> void:
	Combat.process_status_effects(state, TICK_MS)
	Combat.process_tower_attacks(state, TICK_MS)
	Combat.process_enemy_deaths(state)


## The ticks, counted from 1, on which the tower fired.
func _shot_ticks(state: GameState, tower: SimTower, ticks: int, from_tick := 1) -> Array[int]:
	var fired: Array[int] = []
	for tick in range(from_tick, from_tick + ticks):
		var before := tower.shots_fired
		_tick(state)
		if tower.shots_fired > before:
			fired.append(tick)
	return fired


func _run_until_shots(state: GameState, tower: SimTower, shots: int) -> void:
	for _tick_number in 1000:
		if tower.shots_fired >= shots:
			return
		_tick(state)


func _same_with_zero(target: String, stat: String, scenario: Callable) -> void:
	var plain: Variant = scenario.call(null)
	assert_eq(scenario.call(FixedTalents.new(target, {stat: 0})), plain, stat + " at 0")
	assert_ne(scenario.call(FixedTalents.new(target, {stat: 300})), plain, stat + " at 300")


# --- high_health_damage_pct (Judgment) ---


func _two_archer_shots(talents: BattleTalents) -> Array:
	var state := _state(talents)
	var archer := state.place_tower(TOWER_TILE, "archer")
	var enemy := _spawn(state, 100, NEAR)
	_run_until_shots(state, archer, 2)
	return [enemy.hp, enemy.total_damage_taken, state.total_damage_dealt]


func test_judgment_adds_damage_only_above_80_percent_health() -> void:
	var judgment := BattleTalents.of("light", {"righteousness_judgment": 4})

	# 15 plus 40% at full health leaves 79, which is under 80%, so the second shot is plain.
	assert_eq(_two_archer_shots(judgment), [64, 36000, 36000])
	assert_eq(_two_archer_shots(null), [70, 30000, 30000])


func test_judgment_exactly_80_percent_health_gets_no_bonus() -> void:
	var state := _state(BattleTalents.of("light", {"righteousness_judgment": 5}))
	state.place_tower(TOWER_TILE, "archer")
	var enemy := _spawn(state, 100, NEAR)
	enemy.hp = 80

	_tick(state)

	assert_eq(enemy.hp, 65)


func test_judgment_applies_to_each_beam_tick() -> void:
	var state := _state(FixedTalents.new("lightning", {"high_health_damage_pct": 500}))
	var pylon := state.place_tower(TOWER_TILE, "lightning")
	assert_true(state.upgrade_tower(pylon, "lightning_arc_pylon"))
	var enemy := _spawn(state, 100, NEAR)

	for _tick_number in 4:
		_tick(state)

	# 6 a tick: 9, 9, 9 while above 80, then 6 from 73.
	assert_eq(enemy.hp, 100 - 9 - 9 - 9 - 6)


func test_high_health_damage_zero_changes_nothing() -> void:
	_same_with_zero("archer", "high_health_damage_pct", _two_archer_shots)


# --- kill_haste_pct (Zeal) ---


## One kill on the first tick, then a tough enemy for the rest. Returns the firing ticks.
func _archer_after_one_kill(talents: BattleTalents, ticks := 50) -> Array[int]:
	var state := _state(talents)
	var archer := state.place_tower(TOWER_TILE, "archer")
	_spawn(state, 10, NEAR)
	var fired := _shot_ticks(state, archer, 1)
	_spawn(state, 100000, NEAR)
	fired.append_array(_shot_ticks(state, archer, ticks - 1, 2))
	return fired


func test_zeal_speeds_attacks_for_three_seconds_after_a_kill() -> void:
	var zeal := BattleTalents.of("light", {"righteousness_zeal": 5})

	# 800 ms becomes 533 ms: 6, 5, 5, 6, 5, 5 ticks. The haste ends 3 s after the kill.
	assert_eq(_archer_after_one_kill(zeal), [1, 7, 12, 17, 23, 28, 33, 41, 49])
	assert_eq(_archer_after_one_kill(null), [1, 9, 17, 25, 33, 41, 49])


func test_zeal_small_rank_adds_up_over_whole_ticks() -> void:
	var zeal := BattleTalents.of("light", {"righteousness_zeal": 1})

	# 800 ms becomes 727 ms. Each shot waits whole ticks and carries the rest: 8, 7, 7 ticks.
	assert_eq(_archer_after_one_kill(zeal, 30), [1, 9, 16, 23])


func test_zeal_refreshes_but_does_not_stack() -> void:
	var state := _state(BattleTalents.of("light", {"righteousness_zeal": 5}))
	var archer := state.place_tower(TOWER_TILE, "archer")
	var fired: Array[int] = []

	# A new weak enemy for every shot: a kill on every shot for 6 seconds.
	for tick in range(1, 61):
		if state.enemies.is_empty():
			_spawn(state, 10, NEAR)
		fired.append_array(_shot_ticks(state, archer, 1, tick))

	# Still 533 ms a shot, never faster, and it lasts past the first 3 seconds.
	assert_eq(fired, [1, 7, 12, 17, 23, 28, 33, 39, 44, 49, 55, 60])


func test_kill_haste_zero_changes_nothing() -> void:
	_same_with_zero("archer", "kill_haste_pct", _archer_after_one_kill)


# --- ramp_haste_pct (Furnace) ---


func _archer_sustained_fire(talents: BattleTalents) -> Array[int]:
	var state := _state(talents)
	var archer := state.place_tower(TOWER_TILE, "archer")
	_spawn(state, 100000, NEAR)
	return _shot_ticks(state, archer, 51)


func test_furnace_grows_attack_speed_over_five_shots_then_holds() -> void:
	var furnace := BattleTalents.of("dark", {"infernal_furnace": 5})

	# A fifth of 50% per shot fired: 800, 727, 666, 615, 571, then 533 ms from the sixth on.
	assert_eq(_archer_sustained_fire(furnace), [1, 9, 17, 23, 30, 35, 41, 46, 51])
	assert_eq(_archer_sustained_fire(null), [1, 9, 17, 25, 33, 41, 49])


func _furnace_after_pause(pause_ticks: int) -> Array[int]:
	var state := _state(BattleTalents.of("dark", {"infernal_furnace": 5}))
	var archer := state.place_tower(TOWER_TILE, "archer")
	var enemy := _spawn(state, 100000, NEAR)
	_shot_ticks(state, archer, 51)
	state.remove_enemy(enemy, false)
	_shot_ticks(state, archer, pause_ticks)
	_spawn(state, 100000, NEAR)
	return _shot_ticks(state, archer, 20)


func test_furnace_resets_after_two_seconds_without_a_target() -> void:
	# The last shot was on tick 51 and the tower is ready again on tick 57.
	var kept := _furnace_after_pause(5 + 15)
	var lost := _furnace_after_pause(5 + 25)

	assert_eq(kept[1] - kept[0], 6, "1.5 s idle keeps the full 533 ms rate")
	assert_eq(lost.slice(0, 3), [1, 9, 17], "2.5 s idle starts again from 800 ms")


func test_ramp_haste_zero_changes_nothing() -> void:
	_same_with_zero("archer", "ramp_haste_pct", _archer_sustained_fire)


# --- secondary_hit_damage_pct (Verdict) ---


## Damage taken by the primary target and the enemy beside it from one volley.
func _one_volley(talents: BattleTalents, tower_id: String) -> Array[int]:
	var state := _state(talents)
	var tower := state.place_tower(TOWER_TILE, tower_id)
	var primary := _spawn(state, 1000, NEAR)
	var beside := _spawn(state, 1000, Vector2(3, 3))
	_run_until_shots(state, tower, 1)
	return [primary.total_damage_taken, beside.total_damage_taken]


func test_verdict_adds_damage_to_splash_and_chain_hits_but_not_the_primary() -> void:
	var verdict := BattleTalents.of("light", {"righteousness_verdict": 4})

	assert_eq(_one_volley(null, "cannon"), [25000, 25000])
	assert_eq(_one_volley(verdict, "cannon"), [25000, 30000], "splash: 5% a rank")
	assert_eq(_one_volley(null, "lightning"), [12000, 12000])
	assert_eq(_one_volley(verdict, "lightning"), [12000, 14400], "chain")


func test_verdict_capacitor_discharge_treats_its_first_hit_as_primary() -> void:
	var state := _state(BattleTalents.of("light", {"righteousness_verdict": 4}))
	var tower := state.place_tower(TOWER_TILE, "lightning")
	assert_true(state.upgrade_tower(tower, "lightning_arc_pylon"))
	assert_true(state.upgrade_tower(tower, "lightning_capacitor"))
	var first := _spawn(state, 100000, NEAR)
	var second := _spawn(state, 100000, Vector2(3, 3))

	_run_until_shots(state, tower, 1)

	assert_eq(first.total_damage_taken, 200000)
	assert_eq(second.total_damage_taken, 240000)


func test_secondary_hit_damage_zero_changes_nothing() -> void:
	_same_with_zero("cannon", "secondary_hit_damage_pct", _one_volley.bind("cannon"))


# --- kill_charge_pct (Soul Siphon) ---


## A kill with the first shot, then two more shots at a tough enemy. Returns its damage.
func _archer_kill_then_two_shots(talents: BattleTalents) -> Array[int]:
	var state := _state(talents)
	var archer := state.place_tower(TOWER_TILE, "archer")
	_spawn(state, 10, NEAR)
	_run_until_shots(state, archer, 1)
	var tough := _spawn(state, 1000, NEAR)
	_run_until_shots(state, archer, 2)
	var second_shot := tough.total_damage_taken
	_run_until_shots(state, archer, 3)
	return [second_shot, tough.total_damage_taken - second_shot]


func test_soul_siphon_charges_the_next_hit_after_a_kill_once() -> void:
	var siphon := BattleTalents.of("dark", {"nightmare_soul_siphon": 4})

	assert_eq(_archer_kill_then_two_shots(siphon), [21000, 15000])
	assert_eq(_archer_kill_then_two_shots(null), [15000, 15000])


func test_soul_siphon_charge_is_not_spent_in_the_volley_that_earned_it() -> void:
	var state := _state(BattleTalents.of("dark", {"nightmare_soul_siphon": 4}))
	var cannon := state.place_tower(TOWER_TILE, "cannon")
	_spawn(state, 10, NEAR)
	var tough := _spawn(state, 1000, Vector2(3, 3))

	_run_until_shots(state, cannon, 1)
	assert_eq(tough.total_damage_taken, 25000, "the splash that killed its neighbour is plain")
	_run_until_shots(state, cannon, 2)

	assert_eq(tough.total_damage_taken, 25000 + 35000, "the next shell carries the charge")


func test_soul_siphon_charge_is_spent_by_an_instakill_shot() -> void:
	var state := _state(BattleTalents.of("dark", {"nightmare_soul_siphon": 4}))
	var archer := state.place_tower(TOWER_TILE, "archer")
	archer.kill_charge_armed = true
	var victim := _spawn(state, 100, NEAR)

	var raw := TalentEffects.hit_damage(archer, victim, Combat.INSTAKILL, true)

	assert_eq(raw, Combat.INSTAKILL)
	assert_false(archer.kill_charge_armed)


func test_kill_charge_zero_changes_nothing() -> void:
	_same_with_zero("archer", "kill_charge_pct", _archer_kill_then_two_shots)


# --- status_spread_pct (Haunting) ---


## The tower's first hit kills an enemy between a close and a far hidden neighbour.
## Returns [slow, slow ms, burn, burn ms] of the close one, then of the far one.
func _kill_between_neighbours(talents: BattleTalents, tower_id: String) -> Array[int]:
	var state := _state(talents)
	state.place_tower(TOWER_TILE, tower_id)
	_spawn(state, 5, NEAR)
	var far := _spawn(state, 50, Vector2(3, 3), true)
	var close := _spawn(state, 50, Vector2(2.5, 3), true)
	_tick(state)
	var result: Array[int] = []
	for enemy: SimEnemy in [close, far]:
		result.append_array(
			[enemy.slow_amount, enemy.slow_duration_ms, enemy.burn_dps, enemy.burn_duration_ms]
		)
	return result


func test_haunting_passes_a_share_of_slow_and_burn_time_to_the_nearest_enemy() -> void:
	var haunting := BattleTalents.of("dark", {"nightmare_haunting": 4})

	# 40% of the 2.5 s slow and of the 4 s burn, at full strength, to the nearest only.
	assert_eq(_kill_between_neighbours(haunting, "frost"), [400, 1000, 0, 0, 0, 0, 0, 0])
	assert_eq(_kill_between_neighbours(haunting, "flame"), [0, 0, 10000, 1600, 0, 0, 0, 0])
	assert_eq(_kill_between_neighbours(null, "frost"), [0, 0, 0, 0, 0, 0, 0, 0])


func test_haunting_spreads_what_is_left_on_any_death_within_reach() -> void:
	var state := _state(BattleTalents.of("dark", {"nightmare_haunting": 5}))
	state.place_tower(TOWER_TILE, "frost")
	var victim := _spawn(state, 1000, NEAR)
	var out_of_reach := _spawn(state, 50, Vector2(2, 5), true)
	_tick(state)
	for _tick_number in 5:
		Combat.process_status_effects(state, TICK_MS)
	assert_eq(victim.slow_duration_ms, 2000)

	victim.hp = 0
	Combat.process_enemy_deaths(state)
	assert_eq(out_of_reach.slow_amount, 0, "2 tiles away is past the 1.5 tile reach")

	var second := _spawn(state, 1000, NEAR)
	var heir := _spawn(state, 50, Vector2(2, 4), true)
	second.apply_slow(400, 2000)
	second.status_spread_pct = 500
	second.hp = 0
	Combat.process_enemy_deaths(state)

	assert_eq([heir.slow_amount, heir.slow_duration_ms], [400, 1000], "half of what was left")


func test_haunting_adds_burn_stacks_to_an_heir_that_already_burns() -> void:
	var state := _state(BattleTalents.of("dark", {"nightmare_haunting": 5}))
	var flame := state.place_tower(TOWER_TILE, "flame")
	flame.special["burn_stacks"] = 3
	var dying := _spawn(state, 100, NEAR)
	var heir := _spawn(state, 100, Vector2(2.5, 3), true)
	dying.apply_burn(15000, 4000, 3)
	heir.apply_burn(15000, 4000, 3)
	dying.burn_source = flame
	dying.status_spread_pct = 500

	dying.hp = 0
	Combat.process_enemy_deaths(state)

	assert_eq(heir.burn_stacks.size(), 2, "one of its own and one inherited")
	assert_eq(heir.burn_stacks[1], {"dps": 15000, "remaining_ms": 2000})


func test_haunting_full_heir_swaps_its_weakest_stack_for_a_stronger_one_only() -> void:
	var state := _state(BattleTalents.of("dark", {"nightmare_haunting": 5}))
	var flame := state.place_tower(TOWER_TILE, "flame")
	flame.special["burn_stacks"] = 2
	var dying := _spawn(state, 100, NEAR)
	var heir := _spawn(state, 100, Vector2(2.5, 3), true)
	dying.apply_burn(15000, 4000, 2)
	dying.apply_burn(15000, 200, 2)
	heir.apply_burn(15000, 3000, 2)
	heir.apply_burn(15000, 500, 2)
	dying.burn_source = flame
	dying.status_spread_pct = 500

	dying.hp = 0
	Combat.process_enemy_deaths(state)

	# The 2 s share replaces the 0.5 s stack; the 0.1 s share is weaker than both.
	assert_eq(heir.burn_stacks[0], {"dps": 15000, "remaining_ms": 3000})
	assert_eq(heir.burn_stacks[1], {"dps": 15000, "remaining_ms": 2000})


func test_status_spread_zero_changes_nothing() -> void:
	_same_with_zero("frost", "status_spread_pct", _kill_between_neighbours.bind("frost"))


# --- death_burst_pct (Cinders) ---


## A flame tower kills a wounded enemy of 100 max health. Hidden enemies stand 1 tile from
## it, 1 tile further on, and 2 tiles from it. Returns their health and the damage dealt.
func _flame_kill_beside_neighbours(talents: BattleTalents, wounded_hp := 5) -> Array[int]:
	var state := _state(talents)
	state.place_tower(TOWER_TILE, "flame")
	var victim := _spawn(state, 100, NEAR)
	victim.hp = wounded_hp
	var beside := _spawn(state, 20, Vector2(3, 3), true)
	var behind := _spawn(state, 50, Vector2(4, 3), true)
	var apart := _spawn(state, 50, Vector2(2, 5), true)
	for _tick_number in 3:
		_tick(state)
	return [beside.hp, behind.hp, apart.hp, state.enemies.size(), state.total_damage_dealt]


func test_cinders_bursts_a_share_of_max_health_and_a_burst_kill_does_not_burst() -> void:
	var cinders := BattleTalents.of("dark", {"infernal_cinders": 5})

	# 20% of 100 max health kills the 20 health neighbour. Its own death bursts nothing,
	# so the enemy behind it, 2 tiles from the first kill, keeps its health.
	assert_eq(_flame_kill_beside_neighbours(cinders), [0, 50, 50, 2, 6000 + 20000])
	assert_eq(_flame_kill_beside_neighbours(null), [20, 50, 50, 3, 6000])


func test_cinders_bursts_when_the_towers_burn_finishes_the_enemy() -> void:
	var cinders := BattleTalents.of("dark", {"infernal_cinders": 5})

	# 8 health: the hit leaves 2 and the 10 a second burn takes 1 a tick.
	assert_eq(_flame_kill_beside_neighbours(cinders, 8).slice(0, 4), [0, 50, 50, 2])
	assert_eq(_flame_kill_beside_neighbours(null, 8).slice(0, 4), [20, 50, 50, 3])


func test_hit_on_an_enemy_that_is_already_dead_is_not_the_towers_kill() -> void:
	var talents := BattleTalents.of("dark", {"infernal_cinders": 5, "nightmare_soul_siphon": 5})
	var state := _state(talents)
	var flame := state.place_tower(TOWER_TILE, "flame")
	var body := _spawn(state, 100, NEAR)
	var beside := _spawn(state, 20, Vector2(3, 3), true)
	body.hp = 0  # Killed by something that earns no kill, and not yet cleared away

	Combat.process_tower_attacks(state, TICK_MS)

	assert_eq(flame.shots_fired, 1, "the tower still fires at the body")
	assert_eq(beside.hp, 20)
	assert_false(flame.kill_charge_earned)
	assert_eq(flame.kill_haste_ms, 0)


func test_death_burst_zero_changes_nothing() -> void:
	_same_with_zero("flame", "death_burst_pct", _flame_kill_beside_neighbours)
