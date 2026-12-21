extends GutTest

## Regressions in the battle rules: enemies that could never move, attackers that ignored
## a freeze or a death, and damage lost to rounding, armor or shields.

const TOWER_AT := Vector2i(5, 5)
const TICK_MS := 100

var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()


func _tower(special := {}) -> SimTower:
	var data := TestHelpers.create_basic_tower_data()
	data.special = special
	var tower := TestHelpers.create_tower_at_position(TOWER_AT, data)
	_state.towers.append(tower)
	return tower


func _enemy(pos: Vector2, hp := 100, armor := 0) -> SimEnemy:
	var data := TestHelpers.create_basic_enemy_data()
	data.hp = hp
	data.armor = armor
	var enemy := TestHelpers.create_enemy_at_position(pos, data)
	_state.enemies.append(enemy)
	return enemy


func _boss(special: Dictionary) -> SimEnemy:
	var data := TestHelpers.create_basic_enemy_data("boss")
	data.is_boss = true
	data.special = special
	var boss := SimEnemy.new()
	boss.initialize(data, Vector2i(5, 10), _state.pathfinding)
	_state.enemies.append(boss)
	return boss


# Ground enemies always get a road


func test_enemy_raised_under_a_tower_steps_onto_a_free_tile_and_walks() -> void:
	_state.gold = 1000
	_state.register_tower_data(TestHelpers.create_basic_tower_data())
	assert_not_null(_state.place_tower(TOWER_AT, "archer"))

	var raised := _state.spawn_enemy_at_position("grunt", Vector2(TOWER_AT))

	assert_true(_state.pathfinding.is_walkable(raised.get_current_tile()))
	assert_false(raised.path.is_empty(), "without a road the wave would never end")
	var start := raised.grid_pos
	raised.move(TICK_MS)
	assert_ne(raised.grid_pos, start)


func test_enemy_spawned_past_the_edge_of_a_wall_stays_on_its_side() -> void:
	_state.gold = 1000
	assert_not_null(_state.place_wall(TOWER_AT))

	var child := _state.spawn_enemy_at_position("grunt", Vector2(4.7, 5))

	assert_eq(child.get_current_tile(), Vector2i(4, 5))


func test_flyer_spawned_over_a_tower_keeps_its_position() -> void:
	_state.gold = 1000
	_state.register_enemy_data(TestHelpers.create_flying_enemy_data())
	assert_not_null(_state.place_wall(TOWER_AT))

	var flyer := _state.spawn_enemy_at_position("flyer", Vector2(TOWER_AT))

	assert_eq(flyer.grid_pos, Vector2(TOWER_AT))


# "First" targets the enemy furthest along its way to the shrine


func test_walker_near_the_shrine_still_leads_a_flyer_after_a_build() -> void:
	_state.gold = 1000
	_state.register_enemy_data(TestHelpers.create_flying_enemy_data())
	var walker := _state.spawn_enemy_at_position("grunt", Vector2(0, 10))
	for _step in 140:
		walker.move(TICK_MS)
	var flyer := _state.spawn_enemy_at_position("flyer", Vector2(0, 10))
	for _step in 80:
		flyer.move(TICK_MS)

	assert_not_null(_state.place_wall(Vector2i(1, 1)), "building gives walkers a new path")
	walker.move(TICK_MS)

	assert_gt(walker.path_progress, flyer.path_progress, "14 tiles walked against 9.6 flown")
	var both: Array[SimEnemy] = [flyer, walker]
	assert_eq(Targeting.find_target(Vector2i(10, 10), both, 20), walker)


func test_first_ranks_a_flyer_by_how_close_it_is() -> void:
	_state.register_enemy_data(TestHelpers.create_flying_enemy_data())
	var walker := _state.spawn_enemy_at_position("grunt", Vector2(0, 10))
	for _step in 80:
		walker.move(TICK_MS)
	var flyer := _state.spawn_enemy_at_position("flyer", Vector2(0, 10))
	flyer.move(TICK_MS)

	assert_lt(flyer.path_progress, walker.path_progress, "a fresh flyer trails")

	for _step in 120:
		flyer.move(TICK_MS)
	assert_gt(flyer.path_progress, walker.path_progress, "a flyer near the shrine leads")


# Freeze


func test_frozen_beam_tower_does_not_fire() -> void:
	var beam := _tower({"beam": true})
	beam.frozen_ms = 1000
	var enemy := _enemy(Vector2(6, 5))

	Combat.process_tower_attacks(_state, TICK_MS)

	assert_eq([enemy.hp, beam.total_damage_dealt], [100, 0])


# Support auras and marks


func test_beam_gains_the_support_damage_aura_and_mark() -> void:
	var beam := _tower({"beam": true})
	beam.damage = 100000  # 10 a tick
	beam.aura_damage_buff = 200
	var enemy := _enemy(Vector2(6, 5))
	enemy.is_marked = true
	enemy.mark_damage_amp = 500

	Combat.process_tower_attacks(_state, TICK_MS)

	assert_eq(enemy.hp, 100 - 18, "10 x 1.2 x 1.5")


func test_capacitor_charges_in_its_buffed_range() -> void:
	var capacitor := _tower({"capacitor": true, "charge_ms": 1000})
	_enemy(Vector2(11, 5))  # 6 tiles away, one past the tower's own range

	Combat.process_tower_attacks(_state, TICK_MS)
	assert_eq(capacitor.capacitor_charge_ms, 0)
	capacitor.aura_bonus_range = 1
	Combat.process_tower_attacks(_state, TICK_MS)

	assert_eq(capacitor.capacitor_charge_ms, TICK_MS)


func test_cluster_blasts_gain_the_support_damage_aura_and_mark() -> void:
	var howitzer := _tower({"cluster": 1, "cluster_spread": 1000})
	howitzer.damage = 10000
	howitzer.aoe_radius = 500
	howitzer.aura_damage_buff = 200
	_enemy(Vector2(6, 5))
	var beside := _enemy(Vector2(7, 5))  # Under the one sub-blast only
	beside.is_marked = true
	beside.mark_damage_amp = 500

	Combat.process_tower_attacks(_state, TICK_MS)

	assert_eq(beside.hp, 100 - 18, "10 x 1.2 x 1.5")


func test_barrage_shells_gain_the_support_damage_aura_and_mark() -> void:
	var howitzer := _tower({"barrage": true})
	howitzer.damage = 10000
	howitzer.aoe_radius = 2000
	howitzer.aura_damage_buff = 200
	var enemy := _enemy(Vector2(6, 5))
	Combat.process_tower_attacks(_state, TICK_MS)
	enemy.hp = 100
	enemy.is_marked = true
	enemy.mark_damage_amp = 500

	TickProcessor.new(_state)._process_delayed_damage(750)

	assert_eq(enemy.hp, 100 - 18, "10 x 1.2 when fired, x 1.5 on impact")


# Instakill


func test_instakill_kills_through_armor() -> void:
	_tower({"instakill_threshold": 100})
	var enemy := _enemy(Vector2(6, 5), 100, 600)

	Combat.process_tower_attacks(_state, TICK_MS)

	assert_true(enemy.is_dead())


func test_instakill_kills_through_a_shield() -> void:
	_tower({"instakill_threshold": 100})
	var enemy := _enemy(Vector2(6, 5), 80)
	enemy.shield_hp = 50

	Combat.process_tower_attacks(_state, TICK_MS)

	assert_true(enemy.is_dead())


# Burn


func test_burn_hurts_an_armored_enemy_at_the_game_tick() -> void:
	var enemy := _enemy(Vector2(6, 5), 200, 300)
	enemy.apply_burn(10000, 4000)

	for _tick in 40:
		enemy.process_status_effects(TICK_MS)

	assert_eq(enemy.hp, 200 - 28, "10 a second for 4 seconds, less 30% armor")


func test_burn_below_one_health_a_tick_adds_up() -> void:
	var enemy := _enemy(Vector2(6, 5))
	enemy.apply_burn(5000, 2000)

	for _tick in 20:
		enemy.process_status_effects(TICK_MS)

	assert_eq(enemy.hp, 100 - 10)


# Bosses


func test_dead_or_disabled_boss_uses_no_ability() -> void:
	_state.register_enemy_data(TestHelpers.create_swarm_enemy_data())
	var special := {"spawns_enemy": "swarm", "spawn_interval_ms": 100, "spawn_count": 5}
	var dead := _boss(special)
	dead.hp = 0
	var disabled := _boss(special)
	disabled.is_disabled = true

	EnemyAbilities.process_boss_abilities(_state, TICK_MS)

	assert_eq(_state.enemies, [dead, disabled] as Array[SimEnemy])


# Kills and the end of the battle


func test_enemy_killed_by_one_tower_is_not_a_second_towers_kill() -> void:
	var first := _tower()
	var second := _tower({"shatter_damage": 20000})
	_enemy(Vector2(6, 5), 10)
	var beside := _enemy(Vector2(6, 6), 50)

	Combat.process_tower_attacks(_state, TICK_MS)

	assert_eq([first.kills, second.kills], [1, 0])
	assert_eq(beside.hp, 50, "the second tower shattered nobody")


func test_instakill_on_a_body_never_lowers_the_damage_totals() -> void:
	var sniper := _tower({"instakill_threshold": 100})
	_enemy(Vector2(6, 5), -40)

	Combat.process_tower_attacks(_state, TICK_MS)

	assert_gte(sniper.total_damage_dealt, 0)
	assert_gte(_state.total_damage_dealt, 0)


func test_two_leaks_in_one_tick_end_the_battle_once() -> void:
	_state.shrine.hp = 1
	for _i in 2:
		var enemy := _enemy(Vector2(6, 5))
		enemy.path = [Vector2i(6, 5)]
		enemy.path_index = 1
	watch_signals(_state)

	Combat.process_enemy_leaks(_state)

	assert_signal_emit_count(_state, "game_over", 1)


func test_upgrade_tower_refuses_a_tower_that_is_gone() -> void:
	_state.gold = 1000
	var data := TestHelpers.create_basic_tower_data()
	data.upgrades = [TestHelpers.create_upgrade_data(2, "A")]
	_state.register_tower_data(data)
	var tower := _state.place_tower(TOWER_AT, "archer")
	_state.destroy_tower(tower)
	var gold := _state.gold

	assert_false(_state.upgrade_tower(tower, data.upgrades[0].id))
	assert_eq(_state.gold, gold)
