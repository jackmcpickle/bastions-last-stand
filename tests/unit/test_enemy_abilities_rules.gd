extends GutTest

## EnemyAbilities boundaries: the smallest heal rate, ranges of one tile, and boss
## timers that fire on the exact tick they run out but not a tick early.
## Casters stand at (5, 5).

const CASTER_AT := Vector2(5, 5)

var _state: GameState


func before_each() -> void:
	_state = TestHelpers.create_test_game_state()


func _enemy(pos: Vector2, hp := 100) -> SimEnemy:
	var enemy := TestHelpers.create_enemy_at_position(pos, null, _state.pathfinding)
	enemy.hp = hp
	_state.enemies.append(enemy)
	return enemy


func _boss(pos := CASTER_AT) -> SimEnemy:
	var boss := _enemy(pos)
	boss.is_boss = true
	return boss


func _queen(timer_ms: int) -> SimEnemy:
	_state.register_enemy_data(TestHelpers.create_swarm_enemy_data())
	var queen := _boss()
	queen.spawns_enemy = "swarm"
	queen.spawns_remaining = 3
	queen.spawn_interval_ms = 3000
	queen.spawn_timer_ms = timer_ms
	return queen


## A boss on the first tile of its path that blinks every `interval_ms`.
func _phantom(interval_ms: int, timer_ms: int) -> SimEnemy:
	var phantom := _boss(Vector2(0, 10))
	phantom.path_index = 0
	phantom.grid_pos = Vector2(phantom.path[0])
	phantom.teleport_interval_ms = interval_ms
	phantom.teleport_timer_ms = timer_ms
	return phantom


func _wyrm(range_tiles: float, timer_ms: int) -> SimEnemy:
	var wyrm := _boss()
	wyrm.freeze_towers_range = range_tiles
	wyrm.freeze_interval_ms = 1000
	wyrm.freeze_timer_ms = timer_ms
	wyrm.freeze_duration_ms = 1500
	return wyrm


func _necromancer(range_tiles: float, timer_ms: int) -> SimEnemy:
	var boss := _boss()
	boss.resurrect_range = range_tiles
	boss.resurrect_interval_ms = 1000
	boss.resurrect_timer_ms = timer_ms
	boss.resurrect_hp_percent = 50
	return boss


func _tower(pos: Vector2i) -> SimTower:
	var tower := TestHelpers.create_tower_at_position(pos)
	_state.towers.append(tower)
	return tower


func test_healer_with_the_smallest_heal_rate_still_mends_over_a_long_tick() -> void:
	var healer := _enemy(CASTER_AT)
	healer.healer_range = 3
	healer.heal_per_sec = 1
	var ally := _enemy(Vector2(6, 5), 50)

	EnemyAbilities.process_healer_effects(_state, 1000000)

	assert_eq(ally.hp, 51)


func test_queen_spawns_on_the_tick_her_timer_runs_out() -> void:
	var queen := _queen(1)

	EnemyAbilities.process_boss_abilities(_state, 1)

	assert_eq([_state.enemies.size(), queen.spawns_remaining], [2, 2])


func test_queen_does_not_spawn_while_any_time_remains() -> void:
	var queen := _queen(2)

	EnemyAbilities.process_boss_abilities(_state, 1)

	assert_eq([_state.enemies.size(), queen.spawn_timer_ms], [1, 1])


func test_phantom_with_the_shortest_interval_teleports() -> void:
	var phantom := _phantom(1, 1)

	EnemyAbilities.process_boss_abilities(_state, 1)

	assert_eq(phantom.path_index, 4)


func test_phantom_does_not_teleport_while_any_time_remains() -> void:
	var phantom := _phantom(1000, 2)

	EnemyAbilities.process_boss_abilities(_state, 1)

	assert_eq([phantom.path_index, phantom.teleport_timer_ms], [0, 1])


func test_phantom_with_the_shortest_stealth_delay_hides_after_teleporting() -> void:
	var phantom := _phantom(1000, 1000)
	phantom.stealth_delay_ms = 1

	EnemyAbilities.process_boss_abilities(_state, 1000)

	assert_true(phantom.is_stealth)


func test_boss_without_freeze_range_never_freezes_a_tower_under_it() -> void:
	var wyrm := _wyrm(0, 1000)
	var tower := _tower(Vector2i(CASTER_AT))

	EnemyAbilities.process_boss_abilities(_state, 1000)

	assert_eq([tower.frozen_ms, wyrm.freeze_timer_ms], [0, 1000])


func test_wyrm_with_one_tile_range_freezes_a_neighbouring_tower() -> void:
	_wyrm(1, 1000)
	var tower := _tower(Vector2i(6, 5))

	EnemyAbilities.process_boss_abilities(_state, 1000)

	assert_eq(tower.frozen_ms, 1500)


func test_wyrm_does_not_freeze_while_any_time_remains() -> void:
	var wyrm := _wyrm(2, 2)
	var tower := _tower(Vector2i(6, 5))

	EnemyAbilities.process_boss_abilities(_state, 1)

	assert_eq([tower.frozen_ms, wyrm.freeze_timer_ms], [0, 1])


func test_necromancer_with_one_tile_range_raises_a_neighbouring_corpse() -> void:
	_necromancer(1, 1000)
	_state.dead_enemies.append({"id": "grunt", "position": Vector2(6, 5)})

	EnemyAbilities.process_boss_abilities(_state, 1000)

	assert_eq([_state.enemies.size(), _state.dead_enemies.size()], [2, 0])


func test_necromancer_does_not_raise_while_any_time_remains() -> void:
	var necromancer := _necromancer(3, 2)
	_state.dead_enemies.append({"id": "grunt", "position": Vector2(6, 5)})

	EnemyAbilities.process_boss_abilities(_state, 1)

	assert_eq([_state.dead_enemies.size(), necromancer.resurrect_timer_ms], [1, 1])
