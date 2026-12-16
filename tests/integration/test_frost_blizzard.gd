extends GutTest

## The shipped Frost tower's Blizzard branch slows an area, not one target.

const FROST: TowerData = preload("res://resources/towers/frost_tower.tres")
const TOWER_POS := Vector2i(5, 5)
## The closest enemy is the target. Two more stand within 1.5 tiles of it.
const IN_AREA: Array[Vector2] = [Vector2(7, 5), Vector2(8, 5), Vector2(7, 6.2)]
## In tower range, but 3.6 tiles from the target.
const OUTSIDE := Vector2(5, 8)

var _game_state: GameState


func before_each() -> void:
	_game_state = TestHelpers.create_test_game_state()
	_game_state.register_tower_data(FROST)
	_game_state.gold = 10000


func test_upgrade_tower_base_frost_slows_only_its_target() -> void:
	var tower := _build_frost([])
	var enemies := _spawn_enemies()

	Combat.process_tower_attacks(_game_state, 100)

	assert_eq(tower.shots_fired, 1)
	assert_eq(_slows(enemies), [400, 0, 0, 0])


func test_upgrade_tower_blizzard_slows_every_enemy_in_area() -> void:
	var tower := _build_frost(["frost_blizzard"])
	var enemies := _spawn_enemies()

	Combat.process_tower_attacks(_game_state, 100)

	assert_eq(tower.shots_fired, 1, "One attack slows the whole area")
	assert_eq(_slows(enemies), [400, 400, 400, 0])
	assert_eq(enemies[3].hp, enemies[3].max_hp, "Outside the area is untouched")


func test_upgrade_tower_permafrost_slows_area_harder_than_blizzard() -> void:
	var tower := _build_frost(["frost_blizzard", "frost_permafrost"])
	var enemies := _spawn_enemies()

	Combat.process_tower_attacks(_game_state, 100)

	assert_eq(_slows(enemies), [500, 500, 500, 0])
	assert_eq(tower.special.get("freeze_chance"), 100)


func test_upgrade_tower_frostbite_slows_area_and_amps_damage_to_slowed() -> void:
	var tower := _build_frost(["frost_blizzard", "frost_frostbite"])
	var enemies := _spawn_enemies()
	enemies[1].apply_slow(100, 5000)

	Combat.process_tower_attacks(_game_state, 100)

	assert_eq(_slows(enemies), [400, 400, 400, 0])
	# The target is slowed only after its hit lands; the pre-slowed one takes double.
	assert_eq(enemies[0].max_hp - enemies[0].hp, 10)
	assert_eq(tower.total_damage_dealt, 10000 + 20000 + 10000)


func test_upgrade_tower_blizzard_children_are_never_weaker_than_blizzard() -> void:
	var blizzard := _build_frost(["frost_blizzard"])

	for child_id: String in ["frost_permafrost", "frost_frostbite"]:
		var child := _build_frost(["frost_blizzard", child_id])

		assert_gte(child.aoe_radius, blizzard.aoe_radius, child_id + " area")
		assert_gte(child.special.slow, blizzard.special.slow, child_id + " slow")
		assert_gte(
			child.special.slow_duration_ms,
			blizzard.special.slow_duration_ms,
			child_id + " slow duration"
		)
		assert_gte(child.range_tiles, blizzard.range_tiles, child_id + " range")
		assert_gte(child.damage, blizzard.damage, child_id + " damage")
		assert_gte(child.max_hp, blizzard.max_hp, child_id + " health")
		assert_lte(child.attack_speed_ms, blizzard.attack_speed_ms, child_id + " speed")


func _build_frost(upgrade_ids: Array[String]) -> SimTower:
	var tower := _game_state.place_tower(
		TOWER_POS - Vector2i(_game_state.towers.size(), 0), "frost"
	)
	for id in upgrade_ids:
		assert_true(_game_state.upgrade_tower(tower, id), "Bought " + id)
	tower.target_priority = Targeting.Priority.CLOSEST
	return tower


func _spawn_enemies() -> Array[SimEnemy]:
	var enemies: Array[SimEnemy] = []
	for pos: Vector2 in IN_AREA + [OUTSIDE]:
		var enemy := TestHelpers.create_enemy_at_position(pos, null, _game_state.pathfinding)
		enemy.grid_pos = pos
		_game_state.enemies.append(enemy)
		enemies.append(enemy)
	return enemies


func _slows(enemies: Array[SimEnemy]) -> Array[int]:
	var slows: Array[int] = []
	for enemy in enemies:
		slows.append(enemy.slow_amount)
	return slows
