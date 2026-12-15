extends GutTest

## Scenarios from main.gd played wave by wave on the real roster, checking the
## siege rules every tick:
## - a structure only loses HP while an enemy stands beside it
## - ground enemies never stand inside a wall or tower
## - no ground enemy reaches the shrine while every road is sealed
## - every wave ends (no stuck enemies) and the same seed replays identically

const MAIN := preload("res://main.gd")
const WAVES := preload("res://resources/waves/waves_1_10.gd")
const SEED := 12345
const MAX_WAVE_TICKS := 10000
const TOWERS: Array[String] = [
	"archer_tower", "cannon_tower", "frost_tower", "flame_tower", "lightning_tower", "support_tower"
]

var _strategies: Dictionary
var _siege_ids: Array[String]
var _runner: SimulationRunner


func before_all() -> void:
	var main = MAIN.new()
	_strategies = main._get_all_strategies()
	_siege_ids = main._get_siege_strategy_ids()
	main.free()
	_runner = SimulationRunner.new()
	_runner.setup(TestMap.create(), WAVES.create_full(), BalanceConfig.new())
	for id in TOWERS:
		_runner.register_tower(load("res://resources/towers/%s.tres" % id))
	_runner.register_wall(load("res://resources/walls/basic_wall.tres"))
	for file in DirAccess.get_files_at("res://resources/enemies"):
		if file.ends_with(".tres"):
			_runner.register_enemy(load("res://resources/enemies/" + file))


func _play(id: String, seed := SEED) -> Dictionary:
	var strategy: Dictionary = _strategies[id]
	var towers: Array[Dictionary] = []
	towers.assign(strategy.towers)
	var walls: Array[Vector2i] = []
	walls.assign(strategy.walls)
	var game := _runner.create_game(
		seed, towers, walls, strategy.tower_upgrades, strategy.wall_upgrades
	)
	var processor := TickProcessor.new(game)
	var report := {
		"walls": game.walls.map(func(wall): return wall.position),
		"broken": [],
		"far_hits": [],
		"siege_hits": 0,
		"leaks": 0,
		"inside": [],
		"sealed_leaks": 0,
		"sealed_at_start": _sealed(game),
		"timed_out": false,
		"waves": 0,
		"shrine_hp": 0,
	}
	var sealed := [false]
	game.wall_destroyed.connect(func(wall): report.broken.append(wall.position))
	game.tower_destroyed.connect(func(tower): report.broken.append(tower.position))
	game.enemy_reached_shrine.connect(
		func(enemy, _damage):
			report.leaks += 1
			if sealed[0] and not enemy.is_flying and not enemy.is_wall_breaker:
				report.sealed_leaks += 1
	)

	for wave in range(1, game.wave_data.get_total_waves() + 1):
		if not game.start_wave(wave):
			break
		var result := TickProcessor.TickResult.ONGOING
		var ticks := 0
		while ticks < MAX_WAVE_TICKS:
			var hp_before := _structure_hp(game)
			sealed[0] = _sealed(game)
			result = processor.process_tick()
			ticks += 1
			_check_tick(game, hp_before, report, wave)
			if result != TickProcessor.TickResult.ONGOING:
				break
		report.waves = wave
		if ticks >= MAX_WAVE_TICKS:
			report.timed_out = true
			break
		if result == TickProcessor.TickResult.GAME_OVER_LOSS:
			break
	report.shrine_hp = game.shrine.hp
	return report


func _check_tick(game: GameState, hp_before: Dictionary, report: Dictionary, wave: int) -> void:
	for structure in hp_before:
		if structure.hp >= hp_before[structure]:
			continue
		if not _attacker_beside(game, structure):
			report.far_hits.append("wave %d: %s" % [wave, structure.position])
		if _breaching_beside(game, structure):
			report.siege_hits += 1
	for enemy in game.enemies:
		if enemy.is_flying or enemy.is_wall_breaker:
			continue
		if game.structure_at(enemy.get_current_tile()):
			report.inside.append("wave %d: %s at %s" % [wave, enemy.id, enemy.grid_pos])


func _structure_hp(game: GameState) -> Dictionary:
	var hp := {}
	for wall in game.walls:
		hp[wall] = wall.hp
	for tower in game.towers:
		hp[tower] = tower.hp
	return hp


func _attacker_beside(game: GameState, structure: RefCounted) -> bool:
	for enemy in game.enemies:
		if enemy.is_wall_breaker:
			var offset: Vector2i = (structure.position - enemy.get_current_tile()).abs()
			if maxi(offset.x, offset.y) <= 1:
				return true  # Breakers swing at any neighbouring tile
		elif enemy.grid_pos.distance_to(Vector2(structure.position)) <= Siege.REACH:
			return true
	return false


func _breaching_beside(game: GameState, structure: RefCounted) -> bool:
	## An ordinary ground enemy halted at this structure on a siege route
	for enemy in game.enemies:
		if enemy.is_breaching and Siege.breach_target(game, enemy) == structure:
			return true
	return false


func _affordable(id: String) -> bool:
	## Runner layouts spend starting gold; over-budget placements silently fail
	var strategy: Dictionary = _strategies[id]
	var cost: int = strategy.walls.size() * BalanceConfig.new().wall_cost
	for tower in strategy.towers:
		cost += load("res://resources/towers/%s_tower.tres" % tower.id).base_cost
	return cost <= BalanceConfig.new().starting_gold


func _sealed(game: GameState) -> bool:
	for spawn in game.map_data.spawn_points:
		if not game.pathfinding.get_path(spawn).is_empty():
			return false
	return true


func _assert_siege_rules(id: String, report: Dictionary) -> void:
	assert_eq(report.far_hits, [], "%s: structures hit from range" % id)
	assert_eq(report.inside, [], "%s: enemies inside structures" % id)
	assert_eq(report.sealed_leaks, 0, "%s: leaks while every road was sealed" % id)
	assert_false(report.timed_out, "%s: a wave never ended" % id)


func test_siege_scenarios_are_registered() -> void:
	assert_eq(
		_siege_ids, ["sealed_ring", "sealed_spawns", "sealed_line", "open_detour"] as Array[String]
	)
	for id in _siege_ids:
		assert_true(_strategies.has(id), id)
		assert_true(_affordable(id), "%s fits the starting gold" % id)


func test_sealed_scenarios_seal_every_road_before_wave_one() -> void:
	for id in ["sealed_ring", "sealed_spawns", "sealed_line"]:
		var report := _play(id)
		assert_true(report.sealed_at_start, id)
		assert_eq(report.walls.size(), _strategies[id].walls.size(), "%s placed in full" % id)


func test_sealed_ring_horde_breaks_in_through_the_ring() -> void:
	var report := _play("sealed_ring")

	_assert_siege_rules("sealed_ring", report)
	assert_gt(report.siege_hits, 0, "Ordinary enemies laid siege")
	assert_has(report.walls, report.broken[0], "First breach is in the ring")
	assert_gt(report.leaks, 0, "Then reached the shrine")


func test_sealed_spawns_horde_breaks_out_of_its_pocket() -> void:
	var report := _play("sealed_spawns")

	_assert_siege_rules("sealed_spawns", report)
	assert_gt(report.siege_hits, 0)
	assert_has(report.walls, report.broken[0])


func test_sealed_line_horde_breaks_through_the_row() -> void:
	var report := _play("sealed_line")

	_assert_siege_rules("sealed_line", report)
	assert_eq(report.broken[0].y, 2, "Breach is in the wall row")
	assert_between(report.broken[0].x, 2, 7, "Near the spawns, not a far corner")


func test_open_detour_horde_walks_around_instead_of_attacking() -> void:
	var report := _play("open_detour")

	_assert_siege_rules("open_detour", report)
	assert_false(report.sealed_at_start)
	assert_eq(report.siege_hits, 0, "No siege while a road is open")
	assert_gt(report.leaks, 0, "The horde took the long way round")


func test_every_affordable_scenario_obeys_the_siege_rules() -> void:
	for id in _strategies:
		if _affordable(id):
			_assert_siege_rules(id, _play(id))


func test_siege_scenarios_replay_identically() -> void:
	for id in _siege_ids:
		assert_eq(_play(id), _play(id), "%s is deterministic" % id)


func test_siege_scenarios_hold_on_another_seed() -> void:
	for id in _siege_ids:
		_assert_siege_rules(id, _play(id, SEED + 7))


func test_runner_completes_every_siege_scenario() -> void:
	for id in _siege_ids:
		var strategy: Dictionary = _strategies[id]
		var towers: Array[Dictionary] = []
		towers.assign(strategy.towers)
		var walls: Array[Vector2i] = []
		walls.assign(strategy.walls)

		var result := _runner.run_single(
			SEED, towers, walls, strategy.tower_upgrades, strategy.wall_upgrades
		)

		assert_gt(result.final_wave, 0, id)
		assert_eq(result.wave_results.size(), result.final_wave, id)
