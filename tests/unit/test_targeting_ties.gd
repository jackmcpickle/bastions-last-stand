extends GutTest

## Targeting edge cases: a lone enemy, equal candidates and exact distances.

const TOWER := Vector2i(0, 0)

var _pathfinding: SimPathfinding


func before_each() -> void:
	_pathfinding = TestHelpers.create_test_pathfinding()


func _enemy(pos: Vector2, hp := 100, progress := 0.0) -> SimEnemy:
	var data := TestHelpers.create_basic_enemy_data()
	data.hp = hp
	var enemy := SimEnemy.new()
	enemy.initialize(data, Vector2i(pos), _pathfinding)
	enemy.grid_pos = pos
	enemy.path_progress = progress
	return enemy


func _pick(enemies: Array[SimEnemy], priority: Targeting.Priority) -> SimEnemy:
	return Targeting.find_target(TOWER, enemies, 10, priority)


func test_find_target_lone_enemy_is_chosen_by_every_priority() -> void:
	var enemies: Array[SimEnemy] = [_enemy(Vector2(3, 0))]

	for priority: Targeting.Priority in Targeting.Priority.values():
		assert_eq(_pick(enemies, priority), enemies[0], "priority %d" % priority)


func test_find_target_last_tie_keeps_the_earlier_enemy() -> void:
	var enemies: Array[SimEnemy] = [
		_enemy(Vector2(3, 0), 100, 0.4), _enemy(Vector2(4, 0), 100, 0.4)
	]

	assert_eq(_pick(enemies, Targeting.Priority.LAST), enemies[0])


func test_find_target_strongest_tie_keeps_the_earlier_enemy() -> void:
	var enemies: Array[SimEnemy] = [_enemy(Vector2(3, 0), 80), _enemy(Vector2(4, 0), 80)]

	assert_eq(_pick(enemies, Targeting.Priority.STRONGEST), enemies[0])


func test_find_target_weakest_tie_keeps_the_earlier_enemy() -> void:
	var enemies: Array[SimEnemy] = [_enemy(Vector2(3, 0), 80), _enemy(Vector2(4, 0), 80)]

	assert_eq(_pick(enemies, Targeting.Priority.WEAKEST), enemies[0])


func test_find_target_closest_tie_keeps_the_earlier_enemy() -> void:
	var enemies: Array[SimEnemy] = [_enemy(Vector2(0, 3)), _enemy(Vector2(3, 0))]

	assert_eq(_pick(enemies, Targeting.Priority.CLOSEST), enemies[0])


func test_find_target_closest_compares_distance_along_one_axis() -> void:
	var enemies: Array[SimEnemy] = [_enemy(Vector2(4, 0)), _enemy(Vector2(2, 0))]

	assert_eq(_pick(enemies, Targeting.Priority.CLOSEST), enemies[1])


func test_get_enemies_in_aoe_includes_an_enemy_exactly_on_the_radius() -> void:
	var enemies: Array[SimEnemy] = [_enemy(Vector2(1.5, 0))]

	var hit := Targeting.get_enemies_in_aoe(Vector2.ZERO, enemies, 1.5)

	assert_eq(hit.size(), 1)
