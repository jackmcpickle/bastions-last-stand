extends GutTest

## Towers that work together beat the same gold, or the same towers, used apart. Each test
## runs one fixed wave on the campaign board (roads down columns 2 and 7 into the shrine at
## (4, 4)) through the real tick processor and compares damage dealt and kills.

const SEED := 12345


## One wave of `count` enemies `interval_ms` apart, with plenty of gold and shrine.
func _board(enemy_id: String, count: int, hp_multiplier: float, interval_ms: int) -> GameState:
	var spawn := WaveSpawnData.new()
	spawn.enemy_id = enemy_id
	spawn.count = count
	var wave := SingleWaveData.new()
	wave.wave_number = 1
	wave.spawn_interval_ms = interval_ms
	wave.hp_multiplier = hp_multiplier
	wave.spawns = [spawn]
	var waves := WaveData.new()
	waves.waves = [wave]
	var config := BalanceConfig.new()
	config.starting_gold = 10000
	config.shrine_hp = 100000
	var state := GameState.new()
	ContentRegistry.register(state)
	state.initialize_with_config(TestMap.create(), waves, config, SEED)
	return state


## Packed close enough that slowed runners bunch up under a cannon's splash.
func _runners() -> GameState:
	return _board("runner", 30, 1.0, 300)


func _grunts() -> GameState:
	return _board("grunt", 30, 1.5, 500)


func _stealth() -> GameState:
	return _board("stealth", 20, 1.0, 600)


## Builds [defense id, x, y] entries (and [upgrade id, x, y] for a tower already there).
func _build(state: GameState, entries: Array) -> int:
	var before := state.gold
	for entry: Array in entries:
		var pos := Vector2i(entry[1], entry[2])
		if entry[0] == "wall":
			state.place_wall(pos)
		elif state.tower_registry.has(entry[0]):
			state.place_tower(pos, entry[0])
		else:
			state.upgrade_tower(state.structure_at(pos), entry[0])
	return before - state.gold


func _fight(state: GameState) -> Dictionary:
	TickProcessor.new(state).run_wave(1)
	return {"damage": state.total_damage_dealt, "kills": state.enemies_killed}


func _maze() -> Array:
	var walls := []
	for pos in CampaignStrategies.MAZE_WALLS:
		walls.append(["wall", pos.x, pos.y])
	return walls


func test_support_and_archer_beat_three_archers_at_equal_gold_against_stealth() -> void:
	var pair := _stealth()
	var trio := _stealth()
	var pair_cost := _build(pair, [["support", 4, 3], ["archer", 3, 3]])
	var trio_cost := _build(trio, [["archer", 4, 3], ["archer", 3, 3], ["archer", 5, 3]])

	var with_support := _fight(pair)
	var archers_only := _fight(trio)

	assert_eq(pair_cost, trio_cost)
	assert_eq(archers_only.damage, 0, "hidden enemies cannot be targeted")
	assert_gt(with_support.damage, 0)


func test_blizzard_and_cannon_together_outdamage_the_two_apart_against_runners() -> void:
	var frost := [["frost", 4, 3], ["frost_blizzard", 4, 3]]
	var cannon := [["cannon", 3, 3]]
	var both := _runners()
	var frost_alone := _runners()
	var cannon_alone := _runners()
	_build(both, frost + cannon)
	_build(frost_alone, frost)
	_build(cannon_alone, cannon)

	var together := _fight(both)
	var apart: int = _fight(frost_alone).damage + _fight(cannon_alone).damage

	assert_gt(together.damage, apart)


func test_maze_walls_raise_a_cannons_damage_by_a_third_against_grunts() -> void:
	var mazed := _grunts()
	var open := _grunts()
	_build(mazed, _maze() + [["cannon", 5, 5]])
	_build(open, [["cannon", 5, 5]])

	var with_maze := _fight(mazed)
	var without := _fight(open)

	assert_gt(with_maze.damage * 3, without.damage * 4)
	assert_gt(with_maze.kills, without.kills)
