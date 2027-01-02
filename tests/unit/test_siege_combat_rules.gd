extends GutTest

## SiegeCombat boundaries: the smallest thorns and stuns, swing and charge timers that
## run out on the exact tick, and charges that need a range and an impact bonus.
## Breakers stand on tile (10, 10).

const HERE := Vector2(10, 10)

var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()
	_state.gold = 100000


func _wall(pos: Vector2i, special := {}) -> SimWall:
	var wall := _state.place_wall(pos)
	wall.special = special
	return wall


func _attacker() -> SimEnemy:
	var enemy := TestHelpers.create_enemy_at_position(Vector2(4, 3), null, _state.pathfinding)
	_state.enemies.append(enemy)
	return enemy


func _breaker(special := {"wall_breaker": true, "structure_damage": 25}) -> SimEnemy:
	var data := TestHelpers.create_wall_breaker_enemy_data()
	data.id = "breaker_%d" % special.hash()
	data.special = special
	return TestHelpers.halted_breaker(_state, HERE, data)


## A breaker that sees a wall beside it but is still mid-swing, so only its charge acts.
func _charger(charge_range: int, impact_bonus := 500) -> SimEnemy:
	var breaker := _breaker()
	breaker.charge_range = charge_range
	breaker.charge_impact_bonus = impact_bonus
	breaker.structure_attack_cooldown_ms = 500
	return breaker


## A grunt that walked up to its siege breach in a sealed column and stopped there.
func _halted_grunt() -> SimEnemy:
	TestHelpers.seal_column(_state, 10)
	var enemy := _state.spawn_enemy_at_position("grunt", Vector2(8, 10))
	for _tick in 100:
		if enemy.is_breaching:
			break
		enemy.move(100)
	assert_true(enemy.is_breaching, "Enemy reached its breach")
	return enemy


func test_damage_wall_one_percent_thorns_reflect_a_one_point_blow() -> void:
	var wall := _wall(Vector2i(3, 3), {"reflect_pct": 1})
	var attacker := _attacker()

	SiegeCombat.damage_wall(wall, 1, attacker, _state)

	assert_eq([attacker.total_damage_taken, _state.total_damage_dealt], [1, 1])


func test_damage_wall_zero_damage_blow_on_thorns_leaves_a_stealthed_attacker_hidden() -> void:
	var wall := _wall(Vector2i(3, 3), {"reflect_pct": 200})
	var attacker := _attacker()
	attacker.is_stealth = true

	SiegeCombat.damage_wall(wall, 0, attacker, _state)

	assert_false(attacker.is_revealed)


func test_damage_wall_shortest_stun_still_stuns_the_attacker() -> void:
	var wall := _wall(Vector2i(3, 3), {"stun_on_hit_ms": 1})
	var attacker := _attacker()

	SiegeCombat.damage_wall(wall, 10, attacker, _state)

	assert_true(attacker.is_stunned)


func test_damage_wall_stun_waits_until_the_cooldown_fully_ends() -> void:
	var wall := _wall(Vector2i(3, 3), {"stun_on_hit_ms": 500})
	wall.stun_cooldown_remaining_ms = 1
	var attacker := _attacker()

	SiegeCombat.damage_wall(wall, 10, attacker, _state)

	assert_false(attacker.is_stunned)


func test_siege_swing_lands_on_the_tick_its_cooldown_runs_out() -> void:
	var enemy := _halted_grunt()
	var target: SimWall = Siege.breach_target(_state, enemy)
	enemy.structure_attack_cooldown_ms = 1

	SiegeCombat.process_siege_attacks(_state, 1)

	assert_eq(target.hp, target.max_hp - 10)


func test_siege_swing_waits_while_any_cooldown_remains() -> void:
	var enemy := _halted_grunt()
	var target: SimWall = Siege.breach_target(_state, enemy)
	enemy.structure_attack_cooldown_ms = 2

	SiegeCombat.process_siege_attacks(_state, 1)

	assert_eq([target.hp, enemy.structure_attack_cooldown_ms], [target.max_hp, 1])


func test_breaker_swing_lands_on_the_tick_its_cooldown_runs_out() -> void:
	var wall := _wall(Vector2i(11, 10))
	var breaker := _breaker()
	breaker.structure_attack_cooldown_ms = 1

	SiegeCombat.process_siege_attacks(_state, 1)

	assert_eq(wall.hp, wall.max_hp - 25)


func test_breaker_swing_waits_while_any_cooldown_remains() -> void:
	var wall := _wall(Vector2i(11, 10))
	var breaker := _breaker()
	breaker.structure_attack_cooldown_ms = 2

	SiegeCombat.process_siege_attacks(_state, 1)

	assert_eq([wall.hp, breaker.structure_attack_cooldown_ms], [wall.max_hp, 1])


func test_breaker_charges_on_the_tick_its_charge_cooldown_runs_out() -> void:
	_wall(Vector2i(11, 10))
	var breaker := _charger(1)
	breaker.charge_cooldown_remaining_ms = 1

	SiegeCombat.process_siege_attacks(_state, 1)

	assert_true(breaker.is_charging)


func test_breaker_does_not_charge_while_any_charge_cooldown_remains() -> void:
	_wall(Vector2i(11, 10))
	var breaker := _charger(1)
	breaker.charge_cooldown_remaining_ms = 2

	SiegeCombat.process_siege_attacks(_state, 1)

	assert_eq([breaker.is_charging, breaker.charge_cooldown_remaining_ms], [false, 1])


func test_breaker_smallest_impact_bonus_starts_a_charge() -> void:
	_wall(Vector2i(11, 10))
	var breaker := _charger(1, 1)

	SiegeCombat.process_siege_attacks(_state, 100)

	assert_true(breaker.is_charging)


func test_breaker_with_zero_charge_range_never_charges() -> void:
	_wall(Vector2i(11, 10))
	var breaker := _charger(0)

	SiegeCombat.process_siege_attacks(_state, 100)

	assert_false(breaker.is_charging)


func test_breaker_smallest_impact_bonus_adds_to_the_blow_and_spends_the_charge() -> void:
	var wall := _wall(Vector2i(11, 10))
	wall.max_hp = 5000
	wall.hp = 5000
	var breaker := _breaker({"wall_breaker": true, "structure_damage": 1000})
	breaker.is_charging = true
	breaker.charge_impact_bonus = 1
	breaker.charge_cooldown_ms = 3000

	SiegeCombat.process_siege_attacks(_state, 100)

	assert_eq(wall.hp, 3999)
	assert_eq([breaker.is_charging, breaker.charge_cooldown_remaining_ms], [false, 3000])


func test_breaker_charging_without_impact_bonus_keeps_its_charge_ready() -> void:
	var wall := _wall(Vector2i(11, 10))
	var breaker := _breaker()
	breaker.is_charging = true
	breaker.charge_cooldown_ms = 3000

	SiegeCombat.process_siege_attacks(_state, 100)

	assert_eq(wall.hp, wall.max_hp - 25)
	assert_eq(breaker.charge_cooldown_remaining_ms, 0)


func test_every_shipped_wrecker_hits_walls_and_towers_alike() -> void:
	var wall: WallData = load("res://resources/walls/basic_wall.tres")
	var archer: TowerData = load("res://resources/towers/archer_tower.tres")
	assert_eq(wall.hp, archer.hp)
	for id: String in ["breaker", "siege_golem", "battering_ram"]:
		var special: Dictionary = load("res://resources/enemies/%s.tres" % id).special
		assert_true(special.wall_breaker, id)
		assert_lte(special.structure_damage, wall.hp, id)
		for key: String in special:
			assert_false(key in ["wall_damage", "tower_damage"], "%s has one damage" % id)
