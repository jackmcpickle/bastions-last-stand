extends GutTest

## Walls and the enemies that break them: self-repair, tar, thorns and stuns, siege hits
## and wall breaker targeting and charges. Breakers stand on tile (10, 10).

const HERE := Vector2(10, 10)

var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()
	_state.gold = 100000


func _wall(pos: Vector2i, special := {}) -> SimWall:
	var wall := _state.place_wall(pos)
	wall.special = special
	return wall


func _tower(pos: Vector2i) -> SimTower:
	return _state.place_tower(pos, "archer")


func _enemy(pos: Vector2, hp := 100) -> SimEnemy:
	var enemy := TestHelpers.create_enemy_at_position(pos, null, _state.pathfinding)
	enemy.hp = hp
	_state.enemies.append(enemy)
	return enemy


func _breaker(pos := HERE, special := {"wall_breaker": true, "wall_damage": 25}) -> SimEnemy:
	var data := TestHelpers.create_wall_breaker_enemy_data()
	data.id = "breaker_%d" % special.hash()
	data.special = special
	_state.register_enemy_data(data)
	return _state.spawn_enemy_at_position(data.id, pos)


## A grunt that walked up to its siege breach and stopped there.
func _halted_grunt() -> SimEnemy:
	var enemy := _state.spawn_enemy_at_position("grunt", Vector2(8, 10))
	for _tick in 100:
		if enemy.is_breaching:
			break
		enemy.move(100)
	assert_true(enemy.is_breaching, "Enemy reached its breach")
	return enemy


func _charger(charge_range: int) -> SimEnemy:
	var breaker := _breaker()
	breaker.charge_range = charge_range
	breaker.charge_impact_bonus = 500
	breaker.structure_attack_cooldown_ms = 500  # Charging, not yet swinging
	return breaker


func _damaged_wall(special: Dictionary) -> SimWall:
	var wall := _wall(Vector2i(3, 3), special)
	wall.hp = 50
	return wall


func test_wall_effects_tick_the_stun_cooldown() -> void:
	var wall := _wall(Vector2i(3, 3))
	wall.stun_cooldown_remaining_ms = 500

	SiegeCombat.process_wall_effects(_state, 100)

	assert_eq(wall.stun_cooldown_remaining_ms, 400)


func test_wall_without_self_repair_heals_nothing_and_drops_partial_health() -> void:
	var wall := _damaged_wall({})
	wall.repair_accum_ms = 500

	SiegeCombat.process_wall_effects(_state, 1000)

	assert_eq([wall.hp, wall.repair_accum_ms], [50, 0])


func test_wall_lowest_self_repair_heals_one_a_second() -> void:
	var wall := _damaged_wall({"self_repair": 1})

	SiegeCombat.process_wall_effects(_state, 1000)

	assert_eq(wall.hp, 51)


func test_wall_self_repair_without_the_flag_works_in_combat() -> void:
	var wall := _damaged_wall({"self_repair": 5})
	wall.take_damage(10)

	SiegeCombat.process_wall_effects(_state, 1000)

	assert_eq(wall.hp, 45)


func test_wall_self_repair_carries_partial_health_between_ticks() -> void:
	var wall := _damaged_wall({"self_repair": 3})

	SiegeCombat.process_wall_effects(_state, 500)
	SiegeCombat.process_wall_effects(_state, 500)

	assert_eq([wall.hp, wall.repair_accum_ms], [53, 0])


func test_wall_at_full_health_banks_no_repair() -> void:
	var wall := _wall(Vector2i(3, 3), {"self_repair": 3})
	wall.repair_accum_ms = 200

	SiegeCombat.process_wall_effects(_state, 500)

	assert_eq(wall.repair_accum_ms, 0)


func test_tar_slows_ground_enemies_within_two_tiles_by_default() -> void:
	_wall(Vector2i(3, 3), {"tar_slow": 400})
	var at_edge := _enemy(Vector2(5, 3))
	var above := _enemy(Vector2(3, 4.5))
	var outside := _enemy(Vector2(3, 5.5))
	var flyer := _enemy(Vector2(4, 3))
	flyer.is_flying = true

	SiegeCombat.process_wall_effects(_state, 100)

	var slows := [at_edge, above, outside, flyer].map(
		func(e: SimEnemy) -> int: return e.slow_amount
	)
	assert_eq(slows, [400, 400, 0, 0])


func test_tar_slow_lasts_two_ticks_and_at_least_200_ms() -> void:
	_wall(Vector2i(3, 3), {"tar_slow": 400})
	var enemy := _enemy(Vector2(4, 3))

	SiegeCombat.process_wall_effects(_state, 150)
	var long_tick := enemy.slow_duration_ms
	enemy.slow_amount = 0
	enemy.slow_duration_ms = 0
	SiegeCombat.process_wall_effects(_state, 50)

	assert_eq([long_tick, enemy.slow_duration_ms], [300, 200])


func test_damage_wall_dead_attacker_gets_no_thorns_or_stun() -> void:
	var wall := _wall(Vector2i(3, 3), {"reflect_pct": 200, "stun_on_hit_ms": 500})
	var attacker := _enemy(Vector2(4, 3), 0)

	SiegeCombat.damage_wall(wall, 10, attacker, _state)

	assert_eq([attacker.hp, attacker.stun_duration_ms, _state.total_damage_dealt], [0, 0, 0])


func test_damage_wall_plain_wall_reflects_nothing_and_starts_no_cooldown() -> void:
	var wall := _wall(Vector2i(3, 3))
	var attacker := _enemy(Vector2(4, 3))

	SiegeCombat.damage_wall(wall, 10, attacker, _state)

	assert_eq([_state.total_damage_dealt, wall.stun_cooldown_remaining_ms], [0, 0])


func test_damage_wall_thorns_reflect_a_share_and_count_it() -> void:
	var wall := _wall(Vector2i(3, 3), {"reflect_pct": 200})
	var attacker := _enemy(Vector2(4, 3))

	SiegeCombat.damage_wall(wall, 10, attacker, _state)

	assert_eq([attacker.hp, _state.total_damage_dealt], [98, 2000])


func test_damage_wall_stun_cooldown_defaults_to_five_seconds() -> void:
	var wall := _wall(Vector2i(3, 3), {"stun_on_hit_ms": 500})
	var attacker := _enemy(Vector2(4, 3))

	SiegeCombat.damage_wall(wall, 10, attacker, _state)

	assert_true(attacker.is_stunned)
	assert_eq(wall.stun_cooldown_remaining_ms, 5000)


func test_siege_dead_enemy_beside_its_breach_does_not_hit() -> void:
	var walls := TestHelpers.seal_column(_state, 10)
	var enemy := _halted_grunt()
	enemy.hp = 0

	SiegeCombat.process_siege_attacks(_state, 100)

	for wall in walls:
		assert_eq(wall.hp, wall.max_hp)


func test_siege_hit_tower_that_survives_stays_standing() -> void:
	for y in 20:
		if y != 10:
			_state.place_wall(Vector2i(10, y))
	var tower := _tower(Vector2i(10, 10))
	_state.repath_ground_enemies()
	var enemy := _halted_grunt()
	assert_eq(Siege.breach_target(_state, enemy), tower)

	SiegeCombat.process_siege_attacks(_state, 100)

	assert_eq(tower.hp, 90)
	assert_true(_state.towers.has(tower))


func test_breaker_hits_the_nearer_of_a_wall_and_a_tower() -> void:
	# [enemy position, wall tile, tower tile, tower expected hit]
	var rows: Array = [
		[HERE, Vector2i(11, 11), Vector2i(10, 11), true],
		[HERE, Vector2i(11, 10), Vector2i(11, 11), false],
		[HERE, Vector2i(11, 10), Vector2i(9, 10), false],
		[Vector2(10.4, 10.4), Vector2i(9, 10), Vector2i(9, 9), false],
		[Vector2(10.4, 10.4), Vector2i(9, 11), Vector2i(9, 10), true],
		[Vector2(10.4, 10.4), Vector2i(9, 10), Vector2i(9, 11), false],
	]
	for row: Array in rows:
		before_each()
		var wall := _wall(row[1])
		var tower := _tower(row[2])
		_breaker(row[0])

		SiegeCombat.process_wall_breaker_attacks(_state, 100)

		assert_eq(tower.hp < tower.max_hp, row[3], "tower hit in %s" % [row])
		assert_eq(wall.hp < wall.max_hp, not row[3], "wall hit in %s" % [row])


func test_breaker_without_wall_damage_hits_for_ten() -> void:
	var wall := _wall(Vector2i(11, 10))
	var breaker := _breaker(HERE, {"wall_breaker": true})

	SiegeCombat.process_wall_breaker_attacks(_state, 100)

	assert_eq(wall.hp, wall.max_hp - 10)
	assert_eq(breaker.structure_attack_cooldown_ms, breaker.structure_attack_interval_ms)


func test_breaker_charged_impact_adds_its_bonus() -> void:
	var wall := _wall(Vector2i(11, 10))
	wall.max_hp = 5000
	wall.hp = 5000
	var breaker := _breaker(HERE, {"wall_breaker": true, "wall_damage": 1000})
	breaker.is_charging = true
	breaker.charge_impact_bonus = 500

	SiegeCombat.process_wall_breaker_attacks(_state, 100)

	assert_eq(wall.hp, 3500)


func test_breaker_destroys_a_tower_and_waits_its_interval() -> void:
	var tower := _tower(Vector2i(11, 10))
	var breaker := _breaker(HERE, {"wall_breaker": true, "wall_damage": 1000})

	SiegeCombat.process_wall_breaker_attacks(_state, 100)

	assert_false(_state.towers.has(tower))
	assert_eq(breaker.structure_attack_cooldown_ms, breaker.structure_attack_interval_ms)


func test_breaker_destroying_a_wall_announces_it_and_reroutes_the_horde() -> void:
	TestHelpers.seal_column(_state, 11)
	var follower := _state.spawn_enemy_at_position("grunt", Vector2(3, 10))
	assert_false(follower.breach_tiles.is_empty(), "sealed map forces a breach")
	_breaker(HERE, {"wall_breaker": true, "wall_damage": 1000})
	watch_signals(_state)

	SiegeCombat.process_wall_breaker_attacks(_state, 100)

	assert_signal_emitted(_state, "wall_destroyed")
	assert_true(follower.breach_tiles.is_empty())


func test_breaker_charge_cooldown_counts_down() -> void:
	var breaker := _breaker()
	breaker.charge_cooldown_remaining_ms = 100

	SiegeCombat.process_wall_breaker_attacks(_state, 100)

	assert_eq(breaker.charge_cooldown_remaining_ms, 0)


func test_breaker_charges_at_a_structure_one_tile_away() -> void:
	_wall(Vector2i(11, 10))
	var breaker := _charger(1)

	SiegeCombat.process_wall_breaker_attacks(_state, 100)

	assert_true(breaker.is_charging)


func test_breaker_without_impact_bonus_never_charges() -> void:
	_wall(Vector2i(11, 10))
	var breaker := _charger(1)
	breaker.charge_impact_bonus = 0

	SiegeCombat.process_wall_breaker_attacks(_state, 100)

	assert_false(breaker.is_charging)


func test_breaker_stops_charging_while_its_charge_cools_down() -> void:
	_wall(Vector2i(11, 10))
	var breaker := _charger(1)
	breaker.is_charging = true
	breaker.charge_cooldown_remaining_ms = 1000

	SiegeCombat.process_wall_breaker_attacks(_state, 100)

	assert_false(breaker.is_charging)


func test_breaker_charge_range_is_a_square_around_it() -> void:
	# [structure, tile, charges]
	var rows: Array = [
		["wall", Vector2i(13, 13), true],
		["wall", Vector2i(15, 10), false],
		["tower", Vector2i(13, 10), true],
		["tower", Vector2i(10, 15), false],
	]
	for row: Array in rows:
		before_each()
		if row[0] == "wall":
			_wall(row[1])
		else:
			_tower(row[1])
		var breaker := _charger(3)

		SiegeCombat.process_wall_breaker_attacks(_state, 100)

		assert_eq(breaker.is_charging, row[2], str(row))


func test_breaker_reaches_only_structures_touching_its_tile() -> void:
	# [wall tile, hit]
	var rows: Array = [
		[Vector2i(12, 10), false],
		[Vector2i(10, 12), false],
		[Vector2i(12, 11), false],
		[Vector2i(11, 11), true],
	]
	for row: Array in rows:
		before_each()
		var wall := _wall(row[0])
		_breaker()

		SiegeCombat.process_wall_breaker_attacks(_state, 100)

		assert_eq(wall.hp < wall.max_hp, row[1], str(row[0]))


func test_breaker_picks_the_nearest_wall_and_the_first_of_a_tie() -> void:
	var beside := _wall(Vector2i(11, 10))
	var diagonal := _wall(Vector2i(11, 11))
	var other_side := _wall(Vector2i(9, 10))
	_breaker()

	SiegeCombat.process_wall_breaker_attacks(_state, 100)

	assert_eq([beside.hp, diagonal.hp, other_side.hp], [75, 100, 100])


func test_breaker_picks_the_nearest_tower_and_the_first_of_a_tie() -> void:
	var beside := _tower(Vector2i(11, 10))
	var diagonal := _tower(Vector2i(11, 11))
	var other_side := _tower(Vector2i(9, 10))
	_breaker()

	SiegeCombat.process_wall_breaker_attacks(_state, 100)

	assert_eq([beside.hp, diagonal.hp, other_side.hp], [75, 100, 100])


func test_breaker_hits_a_tower_for_its_tower_damage() -> void:
	_state.gold = 1000
	var tower := _state.place_tower(Vector2i(HERE) + Vector2i(1, 0), "archer")
	assert_not_null(tower)
	var before := tower.hp
	_breaker(HERE, {"wall_breaker": true, "wall_damage": 100, "tower_damage": 10})

	SiegeCombat.process_wall_breaker_attacks(_state, 0)

	assert_eq(tower.hp, before - 10)
