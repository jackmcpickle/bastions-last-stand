extends GutTest

## Healers and boss abilities: heal amounts and reach, spawn, teleport, freeze and
## resurrect timers. Casters stand at (5, 5).

const CASTER_AT := Vector2(5, 5)

var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()


func _enemy(pos: Vector2, hp := 100) -> SimEnemy:
	var enemy := TestHelpers.create_enemy_at_position(pos, null, _state.pathfinding)
	enemy.hp = hp
	_state.enemies.append(enemy)
	return enemy


func _healer(range_tiles: float, heal_per_sec := 5000) -> SimEnemy:
	var healer := _enemy(CASTER_AT)
	healer.healer_range = range_tiles
	healer.heal_per_sec = heal_per_sec
	return healer


func _boss() -> SimEnemy:
	var boss := _enemy(CASTER_AT)
	boss.is_boss = true
	return boss


func _necromancer() -> SimEnemy:
	var boss := _boss()
	boss.resurrect_range = 3
	boss.resurrect_interval_ms = 1000
	boss.resurrect_timer_ms = 1000
	boss.resurrect_hp_percent = 50
	return boss


func _tower(pos: Vector2i) -> SimTower:
	var tower := TestHelpers.create_tower_at_position(pos)
	_state.towers.append(tower)
	return tower


## An enemy on its path at `index`, with siege breaches on the given path indices.
func _walker(index: int, breaches: Array[int] = []) -> SimEnemy:
	var enemy := _enemy(Vector2(0, 10))
	enemy.path_index = index
	enemy.grid_pos = Vector2(enemy.path[index])
	for breach in breaches:
		enemy.breach_tiles[enemy.path[breach]] = true
	return enemy


func test_healer_heals_its_rate_each_second_within_range() -> void:
	_healer(3)
	var ally := _enemy(Vector2(7, 5), 50)

	EnemyAbilities.process_healer_effects(_state, 1000)

	assert_eq(ally.hp, 55)


func test_healer_with_one_tile_range_heals_a_neighbour() -> void:
	_healer(1)
	var ally := _enemy(Vector2(6, 5), 50)

	EnemyAbilities.process_healer_effects(_state, 1000)

	assert_eq(ally.hp, 55)


func test_healer_reaches_exactly_its_range_but_not_past_it_on_either_axis() -> void:
	_healer(2)
	var at_range := _enemy(Vector2(7, 5), 50)
	var past_range := _enemy(Vector2(5, 8), 50)

	EnemyAbilities.process_healer_effects(_state, 1000)

	assert_eq([at_range.hp, past_range.hp], [55, 50])


func test_enemy_without_healer_range_heals_nobody() -> void:
	_healer(0)
	var ally := _enemy(CASTER_AT, 50)

	EnemyAbilities.process_healer_effects(_state, 1000)

	assert_eq(ally.hp, 50)


func test_queen_spawns_her_last_brood_when_the_timer_runs_out() -> void:
	_state.register_enemy_data(TestHelpers.create_swarm_enemy_data())
	var queen := _boss()
	queen.spawns_enemy = "swarm"
	queen.spawns_remaining = 1
	queen.spawn_interval_ms = 3000
	queen.spawn_timer_ms = 100

	EnemyAbilities.process_boss_abilities(_state, 100)

	assert_eq(_state.enemies.size(), 2)
	assert_eq([queen.spawns_remaining, queen.spawn_timer_ms], [0, 3000])


func test_phantom_teleports_on_time_and_hides_again() -> void:
	var phantom := _walker(0)
	phantom.is_boss = true
	phantom.teleport_interval_ms = 1000
	phantom.teleport_timer_ms = 1000
	phantom.stealth_delay_ms = 500
	phantom.is_revealed = true

	EnemyAbilities.process_boss_abilities(_state, 1000)

	assert_eq([phantom.path_index, phantom.teleport_timer_ms], [4, 1000])
	assert_eq(phantom.grid_pos, Vector2(phantom.path[4]))
	assert_eq([phantom.is_stealth, phantom.is_revealed], [true, false])


func test_phantom_without_stealth_delay_stays_visible() -> void:
	var phantom := _walker(0)
	phantom.is_boss = true
	phantom.teleport_interval_ms = 1000
	phantom.teleport_timer_ms = 1000

	EnemyAbilities.process_boss_abilities(_state, 1000)

	assert_eq(phantom.path_index, 4)
	assert_false(phantom.is_stealth)


func test_teleport_near_the_end_stops_on_the_last_tile() -> void:
	var enemy := _walker(0)
	var last := enemy.path.size() - 1
	enemy.path_index = last - 2

	EnemyAbilities._teleport_enemy_forward(enemy, _state)

	assert_eq(enemy.path_index, last)


func test_teleport_stops_in_front_of_a_breach() -> void:
	var enemy := _walker(0, [2])

	EnemyAbilities._teleport_enemy_forward(enemy, _state)

	assert_eq(enemy.path_index, 1)


func test_teleport_ignores_a_breach_beyond_its_jump() -> void:
	var enemy := _walker(0, [5])

	EnemyAbilities._teleport_enemy_forward(enemy, _state)

	assert_eq(enemy.path_index, 4)


func test_teleport_blocked_by_the_next_tile_stays_put() -> void:
	var enemy := _walker(0, [1])
	enemy.grid_pos += Vector2(0.25, 0)
	var before := enemy.grid_pos

	EnemyAbilities._teleport_enemy_forward(enemy, _state)

	assert_eq([enemy.path_index, enemy.grid_pos], [0, before])


func test_wyrm_freezes_towers_at_range_on_time() -> void:
	var wyrm := _boss()
	wyrm.freeze_towers_range = 2
	wyrm.freeze_interval_ms = 1000
	wyrm.freeze_timer_ms = 1000
	wyrm.freeze_duration_ms = 1500
	var at_range := _tower(Vector2i(7, 5))
	var past_range := _tower(Vector2i(5, 8))

	EnemyAbilities.process_boss_abilities(_state, 1000)

	assert_eq([at_range.frozen_ms, past_range.frozen_ms], [1500, 0])
	assert_eq(wyrm.freeze_timer_ms, 1000)


func test_necromancer_raises_a_corpse_at_its_range_with_part_health() -> void:
	var necromancer := _necromancer()
	_state.dead_enemies.append({"id": "grunt", "position": Vector2(5, 8)})

	EnemyAbilities.process_boss_abilities(_state, 1000)

	assert_eq(_state.enemies.size(), 2)
	assert_eq(_state.enemies[1].hp, 50)
	assert_eq(_state.dead_enemies, [])
	assert_eq(necromancer.resurrect_timer_ms, 1000)


func test_necromancer_skips_corpses_out_of_range() -> void:
	_necromancer()
	var far := {"id": "grunt", "position": Vector2(5, 9)}
	_state.dead_enemies.append(far)
	_state.dead_enemies.append({"id": "grunt", "position": Vector2(7, 5)})

	EnemyAbilities.process_boss_abilities(_state, 1000)

	assert_eq(_state.enemies[1].grid_pos, Vector2(7, 5))
	assert_eq(_state.dead_enemies, [far])


func test_necromancer_waits_for_its_timer() -> void:
	var necromancer := _necromancer()
	_state.dead_enemies.append({"id": "grunt", "position": Vector2(5, 7)})

	EnemyAbilities.process_boss_abilities(_state, 400)

	assert_eq(necromancer.resurrect_timer_ms, 600)
	assert_eq(_state.dead_enemies.size(), 1)


func test_boss_without_resurrect_range_raises_nothing() -> void:
	_boss()
	_state.dead_enemies.append({"id": "grunt", "position": CASTER_AT})

	EnemyAbilities.process_boss_abilities(_state, 100)

	assert_eq(_state.dead_enemies.size(), 1)
