extends GutTest

## Special attacks: beams, capacitors, railgun lines, barrages, clusters, hellfire,
## shatter and splitters. Towers stand at (5, 5); one tick is 100 ms.

const TOWER_AT := Vector2i(5, 5)


## Talents with hand-written modifiers for the archer.
class FixedTalents:
	extends BattleTalents
	var fixed := {}

	func _init(archer_mods: Dictionary) -> void:
		side = "light"
		fixed = archer_mods

	func mods(target: String) -> Dictionary:
		return fixed if target == "archer" else {}


var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()


func _tower(special: Dictionary, mods := {}, aoe := 0, multiplier := 1.0) -> SimTower:
	var data := TestHelpers.create_basic_tower_data()
	data.special = special
	data.aoe_radius = aoe
	var tower := SimTower.new()
	tower.initialize(data, TOWER_AT, multiplier, FixedTalents.new(mods) if mods else null)
	_state.towers.append(tower)
	return tower


func _enemy(pos: Vector2, hp := 100) -> SimEnemy:
	var enemy := TestHelpers.create_enemy_at_position(pos)
	enemy.hp = hp
	_state.enemies.append(enemy)
	return enemy


func test_beam_tick_is_a_primary_hit_without_secondary_bonus() -> void:
	var beam := _tower({"beam": true}, {"secondary_hit_damage_pct": 500})
	_enemy(Vector2(6, 5))

	Combat.process_tower_attacks(_state, 100)

	assert_eq(beam.total_damage_dealt, 1500)


func test_beam_never_spends_a_kill_charge() -> void:
	var beam := _tower({"beam": true}, {"kill_charge_pct": 500})
	beam.kill_charge_armed = true
	_enemy(Vector2(6, 5))

	Combat.process_tower_attacks(_state, 100)

	assert_true(beam.kill_charge_armed)
	assert_eq(beam.total_damage_dealt, 1500)


func test_beam_kill_counts_and_triggers_kill_talents() -> void:
	var beam := _tower({"beam": true}, {"kill_haste_pct": 100})
	var enemy := _enemy(Vector2(6, 5), 1)
	watch_signals(_state)

	Combat.process_tower_attacks(_state, 100)

	assert_eq(beam.kills, 1)
	assert_eq(beam.kill_haste_ms, TalentEffects.KILL_HASTE_MS)
	assert_signal_emitted_with_parameters(_state, "volley_fired", [beam, enemy, [enemy]])


func test_capacitor_frozen_for_any_time_does_not_charge() -> void:
	var capacitor := _tower({"capacitor": true, "charge_ms": 100})
	capacitor.frozen_ms = 101  # 1 ms still frozen after this tick
	_enemy(Vector2(6, 5))

	Combat.process_tower_attacks(_state, 100)

	assert_eq([capacitor.capacitor_charge_ms, capacitor.shots_fired], [0, 0])


func test_capacitor_without_charge_time_charges_for_its_attack_speed() -> void:
	var capacitor := _tower({"capacitor": true, "charge_ms": 0})
	_enemy(Vector2(6, 5))

	Combat.process_tower_attacks(_state, 100)

	assert_eq(capacitor.shots_fired, 0)
	assert_eq(capacitor.capacitor_charge_ms, 100)


func test_capacitor_with_one_millisecond_charge_fires_at_once() -> void:
	var capacitor := _tower({"capacitor": true, "charge_ms": 1})
	_enemy(Vector2(6, 5))

	Combat.process_tower_attacks(_state, 100)

	assert_eq(capacitor.shots_fired, 1)


func test_capacitor_without_blast_radius_hits_its_whole_range() -> void:
	_tower({"capacitor": true, "charge_ms": 100})
	var enemy := _enemy(Vector2(7, 5))

	Combat.process_tower_attacks(_state, 100)

	assert_lt(enemy.hp, 100)


func test_capacitor_discharge_applies_effects_signals_and_kills() -> void:
	var capacitor := _tower(
		{"capacitor": true, "charge_ms": 100, "slow": 300, "shatter_damage": 20000}, {}, 500
	)
	var victim := _enemy(Vector2(5, 5), 1)
	var bystander := _enemy(Vector2(6, 5))
	watch_signals(_state)

	Combat.process_tower_attacks(_state, 100)

	assert_eq(victim.slow_amount, 300)
	assert_eq(capacitor.kills, 1)
	assert_eq(bystander.hp, 80, "the kill's shatter reaches a neighbour outside the blast")
	assert_signal_emitted_with_parameters(_state, "volley_fired", [capacitor, null, [victim]])
	assert_signal_emitted(_state, "tower_attacked")


func test_line_targets_start_at_the_tower_and_include_the_line_edge() -> void:
	var railgun := _tower({"pierce_line": true})
	var target := _enemy(Vector2(10, 5))
	var at_tower := _enemy(Vector2(5, 5))
	var just_ahead := _enemy(Vector2(5.5, 5))
	var on_edge := _enemy(Vector2(8, 5.5))

	var hit := Combat._get_line_targets(railgun, target, _state.enemies)

	assert_eq(hit, [at_tower, just_ahead, on_edge, target])


func test_barrage_schedules_four_shells_every_750_ms() -> void:
	var howitzer := _tower({"barrage": true}, {}, 1500)

	Combat._schedule_barrage(howitzer, Vector2(8, 5), _state)

	var times: Array = _state.delayed_damage_queue.map(
		func(hit: Dictionary) -> int: return hit.time_ms
	)
	assert_eq(times, [750, 1500, 2250, 3000])
	assert_eq(_state.delayed_damage_queue[0].aoe_radius, 1.5)


func test_cluster_spreads_blasts_one_tile_around_the_impact() -> void:
	var cluster := _tower({"cluster": 3}, {}, 1000)
	watch_signals(_state)

	Combat._spawn_cluster(cluster, Vector2(8, 5), _state)

	var first: Vector2 = get_signal_parameters(_state, "blast_triggered", 0)[0]
	var second: Vector2 = get_signal_parameters(_state, "blast_triggered", 1)[0]
	assert_almost_eq(first, Vector2(9, 5), Vector2(0.0001, 0.0001))
	assert_almost_eq(second, Vector2(7.5, 5 + sqrt(3) / 2), Vector2(0.0001, 0.0001))


func test_cluster_blast_hits_up_to_its_radius_and_counts_damage() -> void:
	var cluster := _tower({"cluster": 1}, {}, 1500)
	var inside := _enemy(Vector2(9, 6.2))
	var on_edge := _enemy(Vector2(10.5, 5))

	Combat._spawn_cluster(cluster, Vector2(8, 5), _state)

	assert_eq([inside.hp, on_edge.hp], [85, 85])
	assert_eq(_state.total_damage_dealt, 30000)


func test_hellfire_without_burn_stats_burns_ten_scaled_for_three_seconds() -> void:
	var hellfire := _tower({"ground_burn": true}, {}, 0, 1.5)

	Combat._spawn_ground_burn(hellfire, Vector2(8, 5), _state)

	var effect: SimGroundEffect = _state.ground_effects[0]
	assert_eq(effect.damage_per_tick, 7500, "15 a second, every half second")
	assert_eq(effect.remaining_ms, 3000)
	assert_eq(effect.source_tower_id, hellfire.id)


func test_shatter_hits_neighbours_up_to_its_radius_and_counts_damage() -> void:
	var frost := _tower({"shatter_damage": 20000})
	var dead := _enemy(Vector2(5, 5), 0)
	var on_edge := _enemy(Vector2(6.5, 5))
	var above := _enemy(Vector2(5, 6.2))

	Combat._handle_kill_effects(frost, dead, _state)

	assert_eq([on_edge.hp, above.hp], [80, 80])
	assert_eq(_state.total_damage_dealt, 40000)


func test_splitter_with_one_split_spawns_one() -> void:
	_state.register_enemy_data(TestHelpers.create_mini_enemy_data())
	var splitter := _enemy(Vector2(6, 5), 0)
	splitter.splits_into = "mini"
	splitter.split_count = 1

	Combat.process_enemy_deaths(_state)

	assert_eq(_state.enemies.map(func(e: SimEnemy) -> String: return e.id), ["mini"])


func test_enemy_with_split_count_but_no_kind_spawns_nothing() -> void:
	var enemy := _enemy(Vector2(6, 5), 0)
	enemy.split_count = 2

	Combat.process_enemy_deaths(_state)

	assert_eq(_state.enemies.size(), 0)


func test_status_effects_on_an_already_dead_enemy_credit_no_kill() -> void:
	var flame := _tower({}, {"kill_haste_pct": 100})
	var corpse := _enemy(Vector2(6, 5), 0)
	corpse.burn_source = flame

	Combat.process_status_effects(_state, 100)

	assert_eq(flame.kill_haste_ms, 0)
