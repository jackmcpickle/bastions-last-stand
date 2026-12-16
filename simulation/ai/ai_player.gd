class_name AIPlayer
extends RefCounted

## Base AI player class for automated balance testing
## Subclasses implement different strategies

## Upgrade valuation. The simulation resolves attacks on 100 ms ticks.
const TICK_MS := 100
## Enemies assumed to stand in each tile of splash radius around the target
const SPLASH_TARGETS_PER_TILE := 1.0
## Share of a chain or pierce that finds another enemy
const EXTRA_TARGET_SHARE := 0.5
## Damage per second that keeping one enemy stopped is worth
const STOPPED_ENEMY_VALUE := 30.0
## Damage per second of the neighbours an aura is assumed to cover
const AURA_NEIGHBOUR_DPS := 100.0
const FREEZE_MS := 2000
const GROUND_BURN_RADIUS := 1.5
const BARRAGE_SHELLS := 4

var game_state: GameState


func _init(p_game_state: GameState) -> void:
	game_state = p_game_state


func make_decisions(_wave: int) -> void:
	## Override in subclasses to implement strategy
	pass


## Helper methods for subclasses


func find_valid_tower_positions(tower_id: String) -> Array[Vector2i]:
	## Returns all valid positions for a tower
	var result: Array[Vector2i] = []
	var map := game_state.map_data

	# Scan entire map for valid positions
	for x in range(map.width):
		for y in range(map.height):
			var pos := Vector2i(x, y)
			if game_state.can_place_tower(pos, tower_id):
				result.append(pos)

	return result


func find_valid_wall_positions() -> Array[Vector2i]:
	## Returns all valid positions for walls
	var result: Array[Vector2i] = []
	var map := game_state.map_data

	for x in range(map.width):
		for y in range(map.height):
			var pos := Vector2i(x, y)
			if game_state.can_place_wall(pos):
				result.append(pos)

	return result


func get_path_tiles() -> Array[Vector2i]:
	## Returns tiles on the enemy path
	var result: Array[Vector2i] = []
	var spawn_points := game_state.map_data.spawn_points

	if spawn_points.is_empty():
		return result

	# Get path from first spawn point
	var path := game_state.pathfinding.get_path(spawn_points[0])
	for tile in path:
		if tile not in result:
			result.append(tile)

	return result


func get_path_coverage(pos: Vector2i, tower_range: int) -> float:
	## Returns how many path tiles are in range of this position
	var tower_center := Vector2(pos)
	var path_tiles := get_path_tiles()
	var range_sq := tower_range * tower_range
	var covered := 0

	for tile in path_tiles:
		var tile_center := Vector2(tile)
		var dx := tower_center.x - tile_center.x
		var dy := tower_center.y - tile_center.y
		var dist_sq := dx * dx + dy * dy
		if dist_sq <= range_sq:
			covered += 1

	return float(covered)


func find_uncovered_path_tiles(_min_range: int = 3) -> Array[Vector2i]:
	## Returns path tiles not covered by any tower
	var path_tiles := get_path_tiles()
	var uncovered: Array[Vector2i] = []

	for tile in path_tiles:
		var covered := false
		for tower in game_state.towers:
			var tower_center := tower.get_center()
			var tile_center := Vector2(tile)
			var dist := (tower_center - tile_center).length()
			if dist <= tower.range_tiles:
				covered = true
				break

		if not covered:
			uncovered.append(tile)

	return uncovered


func get_best_tower_position(tower_id: String) -> Vector2i:
	## Returns position with best path coverage
	var valid := find_valid_tower_positions(tower_id)
	if valid.is_empty():
		return Vector2i(-1, -1)

	var tower_data := game_state.get_tower_data(tower_id)
	if not tower_data:
		return Vector2i(-1, -1)

	var best_pos := valid[0]
	var best_score := -1.0

	for pos in valid:
		var coverage := get_path_coverage(pos, tower_data.range_tiles)

		# Bonus for covering uncovered tiles
		var uncovered := find_uncovered_path_tiles()
		var uncovered_bonus := 0.0
		var tower_center := Vector2(pos)
		var range_sq := tower_data.range_tiles * tower_data.range_tiles

		for tile in uncovered:
			var tile_center := Vector2(tile)
			var dx := tower_center.x - tile_center.x
			var dy := tower_center.y - tile_center.y
			if dx * dx + dy * dy <= range_sq:
				uncovered_bonus += 2.0

		var score := coverage + uncovered_bonus

		if score > best_score:
			best_score = score
			best_pos = pos

	return best_pos


func get_upgradeable_towers() -> Array[SimTower]:
	## Returns towers that can be upgraded
	var result: Array[SimTower] = []
	for tower in game_state.towers:
		var upgrades := tower.get_available_upgrades()
		if not upgrades.is_empty():
			result.append(tower)
	return result


func get_best_upgrade_for_tower(tower: SimTower) -> TowerUpgradeData:
	## Prefer branch variety at T2, then the most valuable tower at T3
	var upgrades := tower.get_available_upgrades()
	if upgrades.is_empty():
		return null

	if tower.tier == 1:
		var prefer_b := (tower.kills + tower.position.x) % 2 == 1
		for upgrade in upgrades:
			if prefer_b and upgrade.branch == "B":
				return upgrade
			if not prefer_b and upgrade.branch == "A":
				return upgrade

	var best: TowerUpgradeData = upgrades[0]
	var best_value := estimate_upgrade_value(tower, best)
	for upgrade in upgrades:
		var value := estimate_upgrade_value(tower, upgrade)
		if value > best_value:
			best = upgrade
			best_value = value
	return best


func estimate_upgrade_value(tower: SimTower, upgrade: TowerUpgradeData) -> float:
	## Worth of the tower once it has this upgrade: the damage per second it
	## deals across the enemies it reaches plus the enemies it holds, times its
	## range. Reads the upgraded tower, so inherited damage and merged specials
	## count. Bonuses that depend on the enemy (execute, armor penetration,
	## bonus against fast enemies or breakers, shatter) are not valued.
	return _tower_value(preview_upgrade(tower, upgrade))


func preview_upgrade(tower: SimTower, upgrade: TowerUpgradeData) -> SimTower:
	## A copy of the tower as it will be after the upgrade
	var preview := SimTower.new()
	preview.initialize(
		tower.data,
		tower.position,
		game_state.balance_config.tower_damage_multiplier,
		game_state.talents
	)
	if upgrade.tier == 3:
		for parent in tower.data.upgrades:
			if parent.tier == 2 and parent.branch == upgrade.parent_branch:
				preview.apply_upgrade(parent)
	preview.apply_upgrade(upgrade)
	return preview


func _tower_value(tower: SimTower) -> float:
	var special := tower.special
	if tower.is_support_tower():
		return _aura_value(special) * tower.range_tiles
	var cycle_ms := _attack_cycle_ms(tower)
	var targets := _expected_targets(tower)
	var dps := _hit_damage(tower) * 1000.0 / cycle_ms * targets
	dps += _burn_dps(special, cycle_ms, targets)
	var held := _control_share(special, cycle_ms) * targets * STOPPED_ENEMY_VALUE
	return (dps + held) * tower.range_tiles


func _attack_cycle_ms(tower: SimTower) -> float:
	## Milliseconds per attack as combat resolves it
	if tower.special.get("capacitor", false):
		return maxf(tower.special.get("charge_ms", tower.attack_speed_ms), TICK_MS)
	if tower.special.has("beam"):
		return 1000.0  # Beam damage is per second
	return maxf(ceilf(float(tower.attack_speed_ms) / TICK_MS), 1.0) * TICK_MS


func _hit_damage(tower: SimTower) -> float:
	var special := tower.special
	var damage := tower.damage / 1000.0
	damage *= 1.0 + special.get("crit_chance", 0) / 1000.0
	if special.has("slow"):
		damage *= 1.0 + special.get("slow_damage_amp", 0) / 1000.0
	if special.get("barrage", false):
		damage *= 1 + BARRAGE_SHELLS
	damage *= 1.0 + special.get("cluster", 0) * EXTRA_TARGET_SHARE
	return damage


func _expected_targets(tower: SimTower) -> float:
	var special := tower.special
	if special.get("capacitor", false):
		var radius := float(tower.range_tiles)
		if tower.aoe_radius > 0:
			radius = tower.aoe_radius / 1000.0
		return 1.0 + radius * SPLASH_TARGETS_PER_TILE
	if special.has("beam"):
		return 1.0
	if special.get("pierce_line", false):
		return 1.0 + EXTRA_TARGET_SHARE * 2.0
	if tower.aoe_radius > 0:
		return 1.0 + tower.aoe_radius / 1000.0 * SPLASH_TARGETS_PER_TILE
	var extra: int = maxi(special.get("chain", 1), special.get("pierce", 1)) - 1
	return 1.0 + extra * EXTRA_TARGET_SHARE


func _burn_dps(special: Dictionary, cycle_ms: float, targets: float) -> float:
	var burn: float = special.get("burn_dps", 0) / 1000.0
	var total: float = burn * special.get("burn_stacks", 1) * targets
	if special.get("ground_burn", false):
		# Every attack leaves a pool, and pools overlap until they expire.
		var pools := maxf(special.get("burn_duration_ms", 3000) / cycle_ms, 1.0)
		total += burn * pools * (1.0 + GROUND_BURN_RADIUS * SPLASH_TARGETS_PER_TILE)
	return total


func _control_share(special: Dictionary, cycle_ms: float) -> float:
	## Share of an enemy's movement the tower takes away while attacking it
	var slow: float = special.get("slow", 0) / 1000.0
	slow *= minf(special.get("slow_duration_ms", 2000) / cycle_ms, 1.0)
	var stun_ms: float = special.get("stun_ms", 0)
	stun_ms += special.get("freeze_chance", 0) / 1000.0 * FREEZE_MS
	stun_ms += special.get("stun_chance", 0) / 1000.0 * special.get("stun_duration_ms", 500)
	return minf(slow + minf(stun_ms / cycle_ms, 1.0), 1.0)


func _aura_value(special: Dictionary) -> float:
	var buff: int = special.get("aura_damage_buff", 0) + special.get("aura_speed_buff", 0)
	buff += special.get("mark_damage_amp", 0) + special.get("mark_crit_chance", 0)
	var value := buff / 1000.0 * AURA_NEIGHBOUR_DPS
	value += special.get("emp_slow", 0) / 1000.0 * STOPPED_ENEMY_VALUE
	value += special.get("aura_range_buff", 0) * AURA_NEIGHBOUR_DPS / 10.0
	value += special.get("aura_tower_regen", 0)
	return value


func get_upgradeable_walls() -> Array[SimWall]:
	var result: Array[SimWall] = []
	for wall in game_state.walls:
		if not wall.get_available_upgrades().is_empty():
			result.append(wall)
	return result


func get_best_upgrade_for_wall(wall: SimWall) -> WallUpgradeData:
	## Prefer reinforcing damaged walls (branch A), else utility (B)
	var upgrades := wall.get_available_upgrades()
	if upgrades.is_empty():
		return null
	if wall.tier == 1:
		var damaged := wall.hp < wall.max_hp
		for upgrade in upgrades:
			if damaged and upgrade.branch == "A":
				return upgrade
			if not damaged and upgrade.branch == "B":
				return upgrade
	return upgrades[0]
