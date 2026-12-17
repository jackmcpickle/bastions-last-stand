class_name SimulationRunner
extends RefCounted

## Batch simulation runner for balance testing

signal simulation_started(index: int, total: int)
signal simulation_completed(index: int, result: GameResult)
signal batch_completed(results: Array)

## Towers the balance config tunes, with each special key and the config field it reads
const TOWER_CONFIG := {
	"archer": {},
	"cannon": {},
	"frost": {"slow": "frost_slow", "slow_duration_ms": "frost_slow_duration_ms"},
	"lightning": {"chain": "lightning_chain_count", "chain_range": "lightning_chain_range"},
	"flame": {"burn_dps": "flame_burn_dps", "burn_duration_ms": "flame_burn_duration_ms"},
}

var _map_data: MapData
var _wave_data: WaveData
var _tower_registry: Dictionary = {}
var _enemy_registry: Dictionary = {}
var _wall_data: WallData
var _balance_config: BalanceConfig


func setup(map: MapData, waves: WaveData, config: BalanceConfig = null) -> void:
	_map_data = map
	_wave_data = waves
	_balance_config = config if config else BalanceConfig.new()


func register_tower(data: TowerData) -> void:
	_tower_registry[data.id] = data


func register_enemy(data: EnemyData) -> void:
	_enemy_registry[data.id] = data


func register_wall(data: WallData) -> void:
	_wall_data = data


func get_balance_config() -> BalanceConfig:
	return _balance_config


func _apply_config_to_tower(data: TowerData) -> TowerData:
	## Apply the balance config to a base tower: cost, damage, attack speed, range, blast,
	## upgrade costs and its tower-specific specials. The config's defaults match the
	## shipped towers, so a default config changes nothing.
	if not data.id in TOWER_CONFIG:
		return data
	var config := _balance_config
	var prefix: String = data.id + "_"
	data.base_cost = config.get(prefix + "cost")
	data.damage = config.get(prefix + "damage")
	data.attack_speed_ms = config.get(prefix + "attack_speed_ms")
	data.range_tiles = config.get(prefix + "range")
	data.upgrade_cost_t2 = config.get(prefix + "upgrade_t2")
	data.upgrade_cost_t3 = config.get(prefix + "upgrade_t3")
	if prefix + "aoe_radius" in config:
		data.aoe_radius = config.get(prefix + "aoe_radius")
	var special := data.special.duplicate()
	var keys: Dictionary = TOWER_CONFIG[data.id]
	for key: String in keys:
		special[key] = config.get(keys[key])
	data.special = special
	return data


func _apply_config_to_enemy(data: EnemyData) -> EnemyData:
	## Apply balance config overrides to enemy data
	if data.id == "grunt":
		data.hp = _balance_config.grunt_hp
		data.speed = _balance_config.grunt_speed
		data.gold_value = _balance_config.grunt_gold
	elif data.id == "runner":
		data.hp = _balance_config.runner_hp
		data.speed = _balance_config.runner_speed
		data.gold_value = _balance_config.runner_gold
	return data


func run_single(
	seed: int,
	tower_placements: Array[Dictionary],
	wall_placements: Array[Vector2i] = [],
	tower_upgrades: Array = [],
	wall_upgrades: Array = []
) -> GameResult:
	## Run a single simulation with placements and optional upgrade schedules
	var game := create_game(seed, tower_placements, wall_placements, tower_upgrades, wall_upgrades)
	var processor := TickProcessor.new(game)
	return processor.run_all_waves()


func create_game(
	seed: int,
	tower_placements: Array[Dictionary],
	wall_placements: Array[Vector2i] = [],
	tower_upgrades: Array = [],
	wall_upgrades: Array = []
) -> GameState:
	## Build the game a run would play, before its first wave
	## tower_placements: [{pos: Vector2i, id: String}, ...]
	## wall_placements: [Vector2i, ...]
	## tower_upgrades: [{pos: Vector2i, upgrade_id: String}, ...] applied in order
	## wall_upgrades: [{pos: Vector2i, upgrade_id: String}, ...]

	var game := GameState.new()

	# Register data with config overrides
	for id in _tower_registry:
		var data: TowerData = _tower_registry[id].duplicate(true)
		data = _apply_config_to_tower(data)
		game.register_tower_data(data)
	for id in _enemy_registry:
		var data: EnemyData = _enemy_registry[id].duplicate()
		data = _apply_config_to_enemy(data)
		game.register_enemy_data(data)
	if _wall_data:
		game.register_wall_data(_wall_data.duplicate(true))

	# Initialize with config
	game.initialize_with_config(_map_data, _wave_data, _balance_config, seed)

	# Place walls first (affects pathfinding)
	for pos in wall_placements:
		game.place_wall(pos)

	# Then place towers
	for placement in tower_placements:
		game.place_tower(placement.pos, placement.id)

	# Apply scheduled upgrades (grant gold so schedules are deterministic)
	_apply_scheduled_upgrades(game, tower_upgrades, wall_upgrades)
	return game


func _apply_scheduled_upgrades(
	game: GameState, tower_upgrades: Array, wall_upgrades: Array
) -> void:
	## Apply pre-wave loadout upgrades without distorting run economy
	if tower_upgrades.is_empty() and wall_upgrades.is_empty():
		return

	var saved_gold := game.gold
	var saved_spent := game.total_gold_spent
	game.gold = 10000

	for entry in tower_upgrades:
		var pos: Vector2i = entry.pos
		var upgrade_id: String = entry.upgrade_id
		var tower := _find_tower_at(game, pos)
		if not tower:
			push_warning("Upgrade schedule: no tower at %s" % str(pos))
			continue
		if not game.upgrade_tower(tower, upgrade_id):
			push_warning("Upgrade schedule failed: %s at %s" % [upgrade_id, str(pos)])

	for entry in wall_upgrades:
		var pos: Vector2i = entry.pos
		var upgrade_id: String = entry.upgrade_id
		var wall := _find_wall_at(game, pos)
		if not wall:
			push_warning("Upgrade schedule: no wall at %s" % str(pos))
			continue
		if not game.upgrade_wall(wall, upgrade_id):
			push_warning("Wall upgrade schedule failed: %s at %s" % [upgrade_id, str(pos)])

	# Restore starting gold / spend so metrics reflect the run, not the schedule
	game.gold = saved_gold
	game.total_gold_spent = saved_spent


func _find_tower_at(game: GameState, pos: Vector2i) -> SimTower:
	for tower in game.towers:
		if tower.position == pos:
			return tower
	return null


func _find_wall_at(game: GameState, pos: Vector2i) -> SimWall:
	for wall in game.walls:
		if wall.position == pos:
			return wall
	return null


func run_batch(
	count: int,
	base_seed: int,
	tower_placements: Array[Dictionary],
	wall_placements: Array[Vector2i] = [],
	tower_upgrades: Array = [],
	wall_upgrades: Array = []
) -> Array[GameResult]:
	## Run multiple simulations

	var results: Array[GameResult] = []

	for i in range(count):
		simulation_started.emit(i, count)

		var seed := base_seed + i
		var result := run_single(
			seed, tower_placements, wall_placements, tower_upgrades, wall_upgrades
		)
		results.append(result)

		simulation_completed.emit(i, result)

	batch_completed.emit(results)
	return results


func run_batch_with_ai(count: int, base_seed: int, ai_strategy: Callable) -> Array[GameResult]:
	## Run simulations where AI places towers between waves.
	## ai_strategy: func(game: GameState, wave: int) -> void

	var results: Array[GameResult] = []

	for i in range(count):
		simulation_started.emit(i, count)

		var seed := base_seed + i
		var result := _run_with_ai(seed, ai_strategy)
		results.append(result)

		simulation_completed.emit(i, result)

	batch_completed.emit(results)
	return results


func _run_with_ai(seed: int, ai_strategy: Callable) -> GameResult:
	var game := GameState.new()

	# Register data with same config overrides as run_single
	for id in _tower_registry:
		var data: TowerData = _tower_registry[id].duplicate(true)
		data = _apply_config_to_tower(data)
		game.register_tower_data(data)
	for id in _enemy_registry:
		var data: EnemyData = _enemy_registry[id].duplicate()
		data = _apply_config_to_enemy(data)
		game.register_enemy_data(data)
	if _wall_data:
		game.register_wall_data(_wall_data.duplicate(true))

	game.initialize_with_config(_map_data, _wave_data, _balance_config, seed)

	return TickProcessor.new(game).run_all_waves(ai_strategy)


## Analysis helpers


static func analyze_results(results: Array[GameResult]) -> Dictionary:
	if results.is_empty():
		return {}

	var wins := 0
	var total_waves := 0
	var total_shrine_hp := 0
	var total_gold := 0
	var total_duration := 0
	var total_killed := 0
	var total_leaked := 0
	var tower_damage: Dictionary = {}
	var tower_kills: Dictionary = {}
	var upgrade_path_counts: Dictionary = {}

	for result in results:
		if result.won:
			wins += 1
		total_waves += result.final_wave
		total_shrine_hp += result.final_shrine_hp
		total_gold += result.final_gold
		total_duration += result.get_duration_ms()
		total_killed += result.enemies_killed
		total_leaked += result.enemies_leaked

		for tower_key in result.tower_stats:
			var stats: Dictionary = result.tower_stats[tower_key]
			var tower_id: String = str(stats.get("id", tower_key))
			tower_damage[tower_id] = tower_damage.get(tower_id, 0) + stats.damage
			tower_kills[tower_id] = tower_kills.get(tower_id, 0) + stats.kills

		for entry in result.upgrade_loadout:
			var path_key := "%s:T%d%s" % [entry.id, entry.tier, entry.branch]
			upgrade_path_counts[path_key] = upgrade_path_counts.get(path_key, 0) + 1

	var count := results.size()

	return {
		"total_simulations": count,
		"wins": wins,
		"losses": count - wins,
		"win_rate": float(wins) / count,
		"avg_final_wave": float(total_waves) / count,
		"avg_shrine_hp": float(total_shrine_hp) / count,
		"avg_gold": float(total_gold) / count,
		"avg_duration_ms": float(total_duration) / count,
		"avg_killed": float(total_killed) / count,
		"avg_leaked": float(total_leaked) / count,
		"tower_total_damage": tower_damage,
		"tower_total_kills": tower_kills,
		"upgrade_path_counts": upgrade_path_counts,
	}


static func print_analysis(analysis: Dictionary) -> void:
	print("=== SIMULATION ANALYSIS ===")
	print(
		(
			"Total: %d | Wins: %d | Losses: %d"
			% [analysis.total_simulations, analysis.wins, analysis.losses]
		)
	)
	print("Win Rate: %.1f%%" % [analysis.win_rate * 100])
	print(
		(
			"Avg Wave: %.1f | Avg HP: %.1f | Avg Gold: %.1f"
			% [analysis.avg_final_wave, analysis.avg_shrine_hp, analysis.avg_gold]
		)
	)
	print("Avg Duration: %.0fms" % analysis.avg_duration_ms)
	print("Tower Damage: %s" % str(analysis.tower_total_damage))
	print("Tower Kills: %s" % str(analysis.tower_total_kills))
	print("===========================")
