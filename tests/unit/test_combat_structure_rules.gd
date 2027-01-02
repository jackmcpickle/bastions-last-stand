extends GutTest

## Walls and the enemies that break them: self-repair, tar, thorns and stuns, siege hits
## and what wall breakers hit and charge at. They stand on tile (10, 10), and the shrine lies
## to the right of it.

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


func _breaker(pos := HERE, special := {"wall_breaker": true, "structure_damage": 25}) -> SimEnemy:
	var data := TestHelpers.create_wall_breaker_enemy_data()
	data.id = "breaker_%d" % special.hash()
	data.special = special
	return TestHelpers.halted_breaker(_state, pos, data)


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


func test_breaker_hits_only_what_stands_in_its_way() -> void:
	for key: String in ["wall", "archer"]:
		for x in range(8, 14):
			for y in range(8, 13):
				var tile := Vector2i(x, y)
				if tile == Vector2i(HERE):
					continue
				before_each()
				var structure := Purchases.build(_state, tile, key)
				_breaker()

				SiegeCombat.process_siege_attacks(_state, 100)

				var hurt: bool = structure.hp < structure.max_hp
				assert_eq(hurt, tile == Vector2i(11, 10), "%s at %s" % [key, tile])


func test_breaker_deals_a_wall_and_a_tower_the_same_damage() -> void:
	var lost: Array[int] = []
	for key: String in ["wall", "archer"]:
		before_each()
		var structure := Purchases.build(_state, Vector2i(11, 10), key)
		structure.max_hp = 500
		structure.hp = 500
		_breaker()
		for tick in 25:
			SiegeCombat.process_siege_attacks(_state, 100)
		lost.append(500 - structure.hp)

	assert_eq(lost, [75, 75] as Array[int], "three blows of 25 in 2.5 s")


func test_breaker_without_structure_damage_hits_for_ten() -> void:
	var wall := _wall(Vector2i(11, 10))
	var breaker := _breaker(HERE, {"wall_breaker": true})

	SiegeCombat.process_siege_attacks(_state, 100)

	assert_eq(wall.hp, wall.max_hp - 10)
	assert_eq(breaker.structure_attack_cooldown_ms, breaker.structure_attack_interval_ms)


func test_breaker_charged_impact_adds_its_bonus() -> void:
	var wall := _wall(Vector2i(11, 10))
	wall.max_hp = 5000
	wall.hp = 5000
	var breaker := _breaker(HERE, {"wall_breaker": true, "structure_damage": 1000})
	breaker.is_charging = true
	breaker.charge_impact_bonus = 500

	SiegeCombat.process_siege_attacks(_state, 100)

	assert_eq(wall.hp, 3500)


func test_breaker_destroys_a_tower_and_waits_its_interval() -> void:
	var tower := _tower(Vector2i(11, 10))
	var breaker := _breaker(HERE, {"wall_breaker": true, "structure_damage": 1000})

	SiegeCombat.process_siege_attacks(_state, 100)

	assert_false(_state.towers.has(tower))
	assert_eq(breaker.structure_attack_cooldown_ms, breaker.structure_attack_interval_ms)


func test_breaker_destroying_a_wall_announces_it_and_reroutes_the_horde() -> void:
	TestHelpers.seal_column(_state, 11)
	var follower := _state.spawn_enemy_at_position("grunt", Vector2(3, 10))
	assert_false(follower.breach_tiles.is_empty(), "sealed map forces a breach")
	_breaker(HERE, {"wall_breaker": true, "structure_damage": 1000})
	watch_signals(_state)

	SiegeCombat.process_siege_attacks(_state, 100)

	assert_signal_emitted(_state, "wall_destroyed")
	assert_true(follower.breach_tiles.is_empty())


func test_breaker_charge_cooldown_counts_down() -> void:
	var breaker := _breaker()
	breaker.charge_cooldown_remaining_ms = 100

	SiegeCombat.process_siege_attacks(_state, 100)

	assert_eq(breaker.charge_cooldown_remaining_ms, 0)


func test_breaker_charges_at_a_structure_one_tile_away() -> void:
	_wall(Vector2i(11, 10))
	var breaker := _charger(1)

	SiegeCombat.process_siege_attacks(_state, 100)

	assert_true(breaker.is_charging)


func test_breaker_without_impact_bonus_never_charges() -> void:
	_wall(Vector2i(11, 10))
	var breaker := _charger(1)
	breaker.charge_impact_bonus = 0

	SiegeCombat.process_siege_attacks(_state, 100)

	assert_false(breaker.is_charging)


func test_breaker_stops_charging_while_its_charge_cools_down() -> void:
	_wall(Vector2i(11, 10))
	var breaker := _charger(1)
	breaker.is_charging = true
	breaker.charge_cooldown_remaining_ms = 1000

	SiegeCombat.process_siege_attacks(_state, 100)

	assert_false(breaker.is_charging)


func test_breaker_charges_at_what_stands_on_its_road_within_range() -> void:
	# [structure, tile, charges]
	var rows: Array = [
		["wall", Vector2i(13, 10), true],
		["archer", Vector2i(13, 10), true],
		["wall", Vector2i(14, 10), false],
		["wall", Vector2i(13, 11), false],
		["archer", Vector2i(10, 11), false],
		["wall", Vector2i(9, 10), false],
	]
	for row: Array in rows:
		before_each()
		Purchases.build(_state, row[1], row[0])
		var breaker := _charger(3)

		SiegeCombat.process_siege_attacks(_state, 100)

		assert_eq(breaker.is_charging, row[2], str(row))
