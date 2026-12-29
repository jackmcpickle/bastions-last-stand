class_name GameState
extends RefCounted

## Main game state container for headless simulation

signal enemy_spawned(enemy: SimEnemy)
signal enemy_killed(enemy: SimEnemy, gold_earned: int)
signal enemy_reached_shrine(enemy: SimEnemy, damage: int)
signal tower_placed(tower: SimTower)
## One visual launch per volley, independent of the number of damage recipients.
signal volley_fired(tower: SimTower, primary: SimEnemy, targets: Array)
signal blast_triggered(position: Vector2, radius: float)
signal tower_attacked(tower: SimTower, target: SimEnemy, damage: int)
signal tower_destroyed(tower: SimTower)
signal wall_placed(wall: SimWall)
signal wall_destroyed(wall: SimWall)
signal wave_started(wave_number: int)
signal wave_completed(wave_number: int)
signal shrine_damaged(damage: int, current_hp: int)
signal game_over(won: bool)

## Constants
const MAX_DEAD_ENEMIES := 20  # Limit tracked dead enemies

## Configuration
var map_data: MapData
var wave_data: WaveData
var tower_registry: Dictionary = {}  # id -> TowerData
var enemy_registry: Dictionary = {}  # id -> EnemyData
var wall_data: WallData  # Shared wall config / upgrade tree
## What this battle may build. Survives initialize so a replay keeps its kit.
var kit := DefenseKit.new()
## The team talents this battle runs with; none by default. Set it before initialize, which
## sizes the shrine from it. Survives initialize so a replay keeps its talents.
var talents := BattleTalents.new()
## The omens this battle offers and has taken; none by default. Set it before initialize,
## which keeps the offers and forgets what was taken.
var omens := BattleOmens.new()

## Core systems
var pathfinding: SimPathfinding
var rng: RandomManager

## Game state
var current_wave: int = 0
var gold: int = 200
var shrine: SimShrine
var towers: Array[SimTower] = []
var walls: Array[SimWall] = []
var enemies: Array[SimEnemy] = []
var ground_effects: Array = []  # Array of SimGroundEffect
var delayed_damage_queue: Array[Dictionary] = []  # {time_ms, position, damage, aoe_radius}
var dead_enemies: Array[Dictionary] = []  # {id, position, unpaid} for necromancer resurrection

## Tracking
var total_gold_earned: int = 0
var total_gold_spent: int = 0
var total_damage_dealt: int = 0  # x1000
var enemies_killed: int = 0
var enemies_leaked: int = 0

## Wave state
var wave_in_progress: bool = false
var wave_enemies_remaining: int = 0
var spawn_queue: Array[Dictionary] = []  # {enemy_id, spawn_point, delay_remaining}
var wave_gold_earned: int = 0  # Kill gold this wave (bonus base)
var wave_shrine_damaged: bool = false
var wave_seconds_early: float = 0.0  # Build time remaining when wave started
var bounty_carry: int = 0  # x1000: talent bounty below one gold, paid with later kills

## Balance config (set via initialize_with_config)
var balance_config: BalanceConfig


func initialize(p_map_data: MapData, p_wave_data: WaveData, seed: int = 0) -> void:
	initialize_with_config(p_map_data, p_wave_data, null, seed)


func initialize_with_config(
	p_map_data: MapData, p_wave_data: WaveData, config: BalanceConfig, seed: int = 0
) -> void:
	map_data = p_map_data
	wave_data = p_wave_data
	balance_config = config if config else BalanceConfig.new()
	rng = RandomManager.new(seed)

	# Initialize pathfinding
	pathfinding = SimPathfinding.new(map_data.width, map_data.height)
	for tile in map_data.blocked_tiles:
		pathfinding.set_blocked(tile, true)

	# Place shrine in center of shrine zone
	var shrine_x := (map_data.shrine_zone_start.x + map_data.shrine_zone_end.x) / 2
	var shrine_y := (map_data.shrine_zone_start.y + map_data.shrine_zone_end.y) / 2
	var shrine_pos := Vector2i(shrine_x, shrine_y)

	shrine = SimShrine.new()
	shrine.position = shrine_pos
	shrine.max_hp = maxi(1, talents.team_scaled(balance_config.shrine_hp, "shrine_hp_pct"))
	shrine.hp = shrine.max_hp

	pathfinding.set_shrine_position(shrine_pos)

	# Reset state
	gold = balance_config.starting_gold
	current_wave = 0
	spawn_queue.clear()
	wave_enemies_remaining = 0
	towers.clear()
	walls.clear()
	enemies.clear()
	ground_effects.clear()
	delayed_damage_queue.clear()
	dead_enemies.clear()
	total_gold_earned = 0
	total_gold_spent = 0
	total_damage_dealt = 0
	enemies_killed = 0
	enemies_leaked = 0
	wave_in_progress = false
	wave_gold_earned = 0
	wave_shrine_damaged = false
	wave_seconds_early = 0.0
	bounty_carry = 0
	omens.reset()


func register_tower_data(data: TowerData) -> void:
	tower_registry[data.id] = data


func register_enemy_data(data: EnemyData) -> void:
	enemy_registry[data.id] = data


func register_wall_data(data: WallData) -> void:
	wall_data = data


func get_tower_data(id: String) -> TowerData:
	return tower_registry.get(id)


func get_enemy_data(id: String) -> EnemyData:
	return enemy_registry.get(id)


## Tower placement
func can_place_tower(pos: Vector2i, tower_id: String) -> bool:
	var data := get_tower_data(tower_id)
	if not data or not kit.allows(tower_id):
		return false
	if data.base_cost > gold:
		return false
	if not map_data.can_build_tower(pos):
		return false

	return _tile_free(pos)


func place_tower(pos: Vector2i, tower_id: String) -> SimTower:
	if not can_place_tower(pos, tower_id):
		return null

	var data := get_tower_data(tower_id)
	var tower := SimTower.new()
	tower.initialize(data, pos, balance_config.tower_damage_multiplier, talents, omens)

	gold -= data.base_cost
	total_gold_spent += data.base_cost
	_track_build_phase_cost(tower, data.base_cost)
	towers.append(tower)

	pathfinding.set_blocked(pos, true)
	repath_ground_enemies()

	tower_placed.emit(tower)
	return tower


func destroy_tower(tower: SimTower) -> void:
	## Remove tower, unblock footprint, emit signal, and repath
	if tower == null or tower not in towers:
		return

	pathfinding.set_blocked(tower.position, false)
	towers.erase(tower)
	tower_destroyed.emit(tower)
	repath_ground_enemies()


func sell(structure: RefCounted) -> int:
	## Sell a tower or wall during the build phase. Returns refund or 0.
	if wave_in_progress or structure == null:
		return 0
	# Looking for a wall among the towers makes the engine log an error.
	var built: Array = towers if structure is SimTower else walls
	if structure not in built:
		return 0

	var sell_rate := balance_config.sell_rate_percent
	var refund := Economy.get_sell_value(structure, sell_rate)
	gold += refund
	if structure is SimTower:
		destroy_tower(structure)
	else:
		_destroy_wall(structure)
	return refund


func _destroy_wall(wall: SimWall) -> void:
	pathfinding.set_blocked(wall.position, false)
	walls.erase(wall)
	wall_destroyed.emit(wall)
	repath_ground_enemies()


func _track_build_phase_cost(structure: RefCounted, cost: int) -> void:
	if not wave_in_progress:
		structure.build_phase_cost += cost


## Wall placement
func can_place_wall(pos: Vector2i) -> bool:
	var wall_cost := balance_config.wall_cost
	if wall_cost > gold or not kit.allows("wall"):
		return false
	if not map_data.can_build_wall(pos):
		return false
	return _tile_free(pos)


func _tile_free(pos: Vector2i) -> bool:
	if pos == shrine.position or structure_at(pos):
		return false
	for enemy in enemies:
		if not enemy.is_flying and enemy.get_current_tile() == pos:
			return false
	return true


func place_wall(pos: Vector2i) -> SimWall:
	if not can_place_wall(pos):
		return null

	var wall_cost := balance_config.wall_cost

	var wall := SimWall.new()
	if wall_data:
		wall.initialize(wall_data, pos, talents)
	else:
		wall.position = pos
		wall.hp = 100
		wall.max_hp = 100

	gold -= wall_cost
	total_gold_spent += wall_cost
	wall.total_cost = wall_cost
	_track_build_phase_cost(wall, wall_cost)
	walls.append(wall)

	pathfinding.set_blocked(pos, true)
	repath_ground_enemies()

	wall_placed.emit(wall)
	return wall


func repath_ground_enemies() -> void:
	## Recalculate A* paths for ground enemies after the block map changes
	for enemy in enemies:
		if enemy.is_flying or enemy.is_wall_breaker:
			continue
		Siege.assign_route(self, enemy)
		enemy.path_index = 0
		# A* includes the rounded start tile. Skip it only when already on the
		# first segment, so a real detour still goes through the tile center.
		if enemy.path.size() > 1:
			var start := Vector2(enemy.path[0])
			var direction := Vector2(enemy.path[1]) - start
			var offset := enemy.grid_pos - start
			if offset.dot(direction) > 0 and is_zero_approx(offset.cross(direction)):
				enemy.path_index = 1


func structure_at(pos: Vector2i) -> RefCounted:
	for tower in towers:
		if tower.position == pos:
			return tower
	for wall in walls:
		if wall.position == pos:
			return wall
	return null


## Tower upgrades
func can_upgrade_tower(tower: SimTower, upgrade_id: String) -> bool:
	if tower not in towers:
		return false
	var upgrade := _find_upgrade(tower.data, upgrade_id)
	if not upgrade or not kit.allows_tier(upgrade.tier):
		return false
	var cost := _get_upgrade_cost(tower, upgrade)
	if cost > gold:
		return false
	return tower.can_upgrade_to(upgrade)


func upgrade_tower(tower: SimTower, upgrade_id: String) -> bool:
	if not can_upgrade_tower(tower, upgrade_id):
		return false

	var upgrade := _find_upgrade(tower.data, upgrade_id)
	var cost := _get_upgrade_cost(tower, upgrade)

	gold -= cost
	total_gold_spent += cost
	tower.total_cost += cost
	_track_build_phase_cost(tower, cost)
	tower.apply_upgrade(upgrade)
	return true


func _find_upgrade(data: TowerData, upgrade_id: String) -> TowerUpgradeData:
	for upgrade in data.upgrades:
		if upgrade.id == upgrade_id:
			return upgrade
	return null


func _get_upgrade_cost(tower: SimTower, upgrade: TowerUpgradeData) -> int:
	return Economy.upgrade_price(tower.data, upgrade.tier, talents)


## Wall upgrades
func can_upgrade_wall(wall: SimWall, upgrade_id: String) -> bool:
	if wall not in walls or wall.is_destroyed() or not wall.data:
		return false
	var upgrade := _find_wall_upgrade(wall.data, upgrade_id)
	if not upgrade or not kit.allows_tier(upgrade.tier):
		return false
	var cost := _get_wall_upgrade_cost(wall, upgrade)
	if cost > gold:
		return false
	return wall.can_upgrade_to(upgrade)


func upgrade_wall(wall: SimWall, upgrade_id: String) -> bool:
	if not can_upgrade_wall(wall, upgrade_id):
		return false

	var upgrade := _find_wall_upgrade(wall.data, upgrade_id)
	var cost := _get_wall_upgrade_cost(wall, upgrade)

	gold -= cost
	total_gold_spent += cost
	wall.total_cost += cost
	_track_build_phase_cost(wall, cost)
	wall.apply_upgrade(upgrade)
	return true


func _find_wall_upgrade(data: WallData, upgrade_id: String) -> WallUpgradeData:
	for upgrade in data.upgrades:
		if upgrade.id == upgrade_id:
			return upgrade
	return null


func _get_wall_upgrade_cost(wall: SimWall, upgrade: WallUpgradeData) -> int:
	return Economy.upgrade_price(wall.data, upgrade.tier, talents)


## Wave management
func start_wave(wave_number: int, seconds_early: float = 0.0) -> bool:
	if wave_in_progress or not omens.offer(self).is_empty():
		return false

	var wave := OmenEffects.wave(self, wave_number)
	if not wave:
		return false

	current_wave = wave_number
	wave_in_progress = true
	for tower in towers:
		tower.build_phase_cost = 0
	for wall in walls:
		wall.build_phase_cost = 0
	spawn_queue.clear()
	wave_gold_earned = 0
	wave_shrine_damaged = false
	wave_seconds_early = maxf(seconds_early, 0.0)

	# Build spawn queue (Rush uses BalanceConfig interval)
	var spawn_interval_ms := wave.spawn_interval_ms
	if wave.is_rush:
		spawn_interval_ms = balance_config.wave_spawn_interval_rush_ms

	var spawn_delay := 0
	for spawn_group in wave.spawns:
		spawn_delay += spawn_group.delay_ms
		for i in range(spawn_group.count):
			var spawn_point_idx := spawn_group.spawn_point_index
			if spawn_point_idx < 0:
				# Alternate between spawn points
				spawn_point_idx = i % map_data.spawn_points.size()

			spawn_queue.append(
				{
					"enemy_id": spawn_group.enemy_id,
					"spawn_point": map_data.spawn_points[spawn_point_idx],
					"delay_remaining": spawn_delay,
					"unpaid": i >= spawn_group.count - spawn_group.unpaid
				}
			)
			spawn_delay += spawn_interval_ms

	wave_enemies_remaining = spawn_queue.size()
	wave_started.emit(wave_number)
	return true


func is_wave_complete() -> bool:
	return wave_in_progress and spawn_queue.is_empty() and enemies.is_empty()


func is_game_over() -> bool:
	return shrine.hp <= 0


func is_victory() -> bool:
	return current_wave >= wave_data.get_total_waves() and is_wave_complete()


## Enemy spawning (called by tick processor)
func process_spawns(delta_ms: int) -> void:
	var to_remove: Array[int] = []

	for i in range(spawn_queue.size()):
		spawn_queue[i].delay_remaining -= delta_ms
		if spawn_queue[i].delay_remaining <= 0:
			var enemy := spawn_enemy_at_position(
				spawn_queue[i].enemy_id, Vector2(spawn_queue[i].spawn_point)
			)
			if enemy and spawn_queue[i].get("unpaid", false):
				enemy.gold_value = 0
			to_remove.push_front(i)  # Remove from back to front

	for idx in to_remove:
		spawn_queue.remove_at(idx)


## Get enemies for targeting
func get_enemies_in_range(pos: Vector2i, range_tiles: int) -> Array[SimEnemy]:
	var result: Array[SimEnemy] = []
	var range_sq := range_tiles * range_tiles

	for enemy in enemies:
		var dist_sq := _distance_squared(pos, enemy.grid_pos)
		if dist_sq <= range_sq:
			result.append(enemy)

	return result


func _distance_squared(a: Vector2i, b: Vector2) -> float:
	var dx := float(a.x) - b.x
	var dy := float(a.y) - b.y
	return dx * dx + dy * dy


## Remove dead enemies
func remove_enemy(enemy: SimEnemy, killed: bool) -> void:
	var idx := enemies.find(enemy)
	if idx >= 0:
		enemies.remove_at(idx)

	if killed:
		var reward := Economy.calculate_kill_reward(enemy, self)
		gold += reward
		total_gold_earned += reward
		wave_gold_earned += reward
		enemies_killed += 1
		enemy_killed.emit(enemy, reward)
	else:
		enemies_leaked += 1


## Damage shrine
func damage_shrine(amount: int) -> void:
	var was_standing := shrine.hp > 0
	shrine.take_damage(amount)
	if amount > 0:
		wave_shrine_damaged = true
	shrine_damaged.emit(amount, shrine.hp)

	if shrine.hp <= 0 and was_standing:
		wave_in_progress = false
		game_over.emit(false)


## Complete wave
func complete_wave() -> void:
	wave_in_progress = false

	var is_rush := false
	if wave_data:
		var wave := wave_data.get_wave(current_wave)
		if wave:
			is_rush = wave.is_rush

	var bonus := Economy.calculate_wave_bonus(
		wave_gold_earned, wave_shrine_damaged, wave_seconds_early, is_rush
	)
	if bonus > 0:
		gold += bonus
		total_gold_earned += bonus

	var interest_unlocked := balance_config.interest_unlocked
	var interest := Economy.calculate_interest(gold, interest_unlocked)
	if interest > 0:
		gold += interest
		total_gold_earned += interest

	wave_completed.emit(current_wave)

	if current_wave >= wave_data.get_total_waves():
		game_over.emit(true)


## Ground effects
func add_ground_effect(effect) -> void:
	ground_effects.append(effect)


func add_delayed_damage(time_ms: int, position: Vector2, damage: int, aoe_radius: float) -> void:
	delayed_damage_queue.append(
		{"time_ms": time_ms, "position": position, "damage": damage, "aoe_radius": aoe_radius}
	)


func spawn_enemy_at_position(enemy_id: String, pos: Vector2) -> SimEnemy:
	## Spawn enemy at specific grid position (for splitters, boss spawns)
	var data := get_enemy_data(enemy_id)
	if not data:
		push_error("Unknown enemy type: " + enemy_id)
		return null

	var enemy := SimEnemy.new()
	if not data.special.get("flying", false) and not data.special.get("wall_breaker", false):
		pos = _free_ground(pos)
	var spawn_tile := Vector2i(roundi(pos.x), roundi(pos.y))
	enemy.initialize(data, spawn_tile, pathfinding)
	enemy.grid_pos = pos  # Override to exact position
	if not enemy.is_flying and not enemy.is_wall_breaker:
		Siege.assign_route(self, enemy)
	var wave := wave_data.get_wave(current_wave) if wave_data else null
	enemy.max_hp = OmenEffects.enemy_hp(self, data, wave)
	enemy.hp = enemy.max_hp
	OmenEffects.on_spawn(self, enemy)

	enemies.append(enemy)
	enemy_spawned.emit(enemy)
	return enemy


func _free_ground(pos: Vector2) -> Vector2:
	## `pos`, or the center of the nearest open tile when a structure covers it. A walker
	## inside a structure has no road, so it would stand there and the wave never end.
	if not pathfinding.is_blocked(Vector2i(pos.round())):
		return pos
	var best := pos
	var best_dist := INF
	for x in map_data.width:
		for y in map_data.height:
			var tile := Vector2i(x, y)
			var dist := pos.distance_squared_to(Vector2(tile))
			if tile != shrine.position and dist < best_dist and pathfinding.is_walkable(tile):
				best = Vector2(tile)
				best_dist = dist
	return best


func track_dead_enemy(enemy: SimEnemy) -> void:
	## Track dead enemy for necromancer resurrection
	# Don't track mini/spawned enemies or bosses
	if enemy.id == "mini" or enemy.is_boss:
		return

	dead_enemies.append(
		{"id": enemy.id, "position": enemy.grid_pos, "unpaid": enemy.gold_value == 0}
	)

	# Limit tracked enemies
	while dead_enemies.size() > MAX_DEAD_ENEMIES:
		dead_enemies.pop_front()
