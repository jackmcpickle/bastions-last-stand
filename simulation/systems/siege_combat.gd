class_name SiegeCombat
extends RefCounted

## Structures under attack: wall timers, self-repair and tar auras, siege melee against
## blocking structures, wall breakers, and the damage walls take (with thorns and stun)


static func process_wall_effects(game_state: GameState, delta_ms: int) -> void:
	## Tick wall timers, self-repair, and tar auras
	for wall in game_state.walls:
		wall.process_timers(delta_ms)
		_apply_wall_repair(wall, delta_ms)
		_apply_tar_aura(wall, game_state, delta_ms)


static func _apply_wall_repair(wall: SimWall, delta_ms: int) -> void:
	var repair_rate: int = wall.special.get("self_repair", 0)
	if repair_rate <= 0:
		wall.repair_accum_ms = 0
		return
	if wall.special.get("repair_out_of_combat", false) and not wall.is_out_of_combat():
		return
	if wall.hp >= wall.max_hp:
		wall.repair_accum_ms = 0
		return
	wall.repair_accum_ms += repair_rate * delta_ms
	var heal := wall.repair_accum_ms / 1000
	if heal <= 0:
		return
	wall.repair_accum_ms -= heal * 1000
	wall.hp = mini(wall.hp + heal, wall.max_hp)


static func _apply_tar_aura(wall: SimWall, game_state: GameState, delta_ms: int) -> void:
	if not wall.special.has("tar_slow"):
		return
	var slow_amount: int = wall.special.tar_slow
	var radius: float = float(wall.special.get("tar_radius", 2))
	var radius_sq := radius * radius
	var wall_pos := Vector2(wall.position)
	for enemy in game_state.enemies:
		if enemy.is_dead() or enemy.is_flying:
			continue
		var dx := enemy.grid_pos.x - wall_pos.x
		var dy := enemy.grid_pos.y - wall_pos.y
		if dx * dx + dy * dy <= radius_sq:
			enemy.apply_slow(slow_amount, maxi(delta_ms * 2, 200))


static func damage_wall(
	wall: SimWall, amount: int, attacker: SimEnemy, game_state: GameState
) -> void:
	## Apply structure damage and on-hit wall specials (thorns / stun)
	wall.take_damage(amount)
	if attacker == null or attacker.is_dead():
		return

	# Reflect (thorns) — amount is raw HP, enemy damage is x1000
	var reflect_pct: int = wall.special.get("reflect_pct", 0)
	if reflect_pct > 0:
		var reflected := amount * reflect_pct  # raw * x1000 => damage x1000
		if reflected > 0:
			attacker.take_damage(reflected)
			game_state.total_damage_dealt += reflected

	# Stun on hit (Reactive / Shock)
	var stun_ms: int = wall.special.get("stun_on_hit_ms", 0)
	if stun_ms > 0 and wall.stun_cooldown_remaining_ms <= 0:
		attacker.apply_stun(stun_ms)
		wall.stun_cooldown_remaining_ms = wall.special.get("stun_cooldown_ms", 5000)


static func process_siege_attacks(game_state: GameState, delta_ms: int) -> void:
	## Enemies halted beside a breach on their siege route hit it in melee,
	## once per structure_attack_interval_ms (see Siege)
	var walls_to_remove: Array[SimWall] = []
	var towers_to_remove: Array[SimTower] = []

	for enemy in game_state.enemies:
		if enemy.breach_tiles.is_empty() or enemy.is_dead() or enemy.is_stunned:
			continue  # A stun also holds the swing timer, so it delays the next blow
		if enemy.structure_attack_cooldown_ms > 0:
			enemy.structure_attack_cooldown_ms = maxi(
				enemy.structure_attack_cooldown_ms - delta_ms, 0
			)
		if enemy.structure_attack_cooldown_ms > 0:
			continue
		var target := Siege.breach_target(game_state, enemy)
		if not target:
			continue

		var damage: int = enemy.data.special.get("wall_damage", 10)
		enemy.structure_attack_cooldown_ms = enemy.structure_attack_interval_ms
		if target is SimWall:
			damage_wall(target, damage, enemy, game_state)
			if target.is_destroyed() and target not in walls_to_remove:
				walls_to_remove.append(target)
		else:
			target.take_damage(enemy.data.special.get("tower_damage", damage))
			if target.is_destroyed() and target not in towers_to_remove:
				towers_to_remove.append(target)

	for wall in walls_to_remove:
		game_state.pathfinding.set_blocked(wall.position, false)
		game_state.walls.erase(wall)
		game_state.wall_destroyed.emit(wall)

	for tower in towers_to_remove:
		game_state.destroy_tower(tower)

	if not walls_to_remove.is_empty() and towers_to_remove.is_empty():
		game_state.repath_ground_enemies()


static func _siege_wall_dist_sq(enemy: SimEnemy, wall: SimWall) -> float:
	var pos := enemy.grid_pos
	var dx := float(wall.position.x) - pos.x
	var dy := float(wall.position.y) - pos.y
	return dx * dx + dy * dy


static func _siege_tower_dist_sq(enemy: SimEnemy, tower: SimTower) -> float:
	var pos := enemy.grid_pos
	var center := tower.get_center()
	var dx := center.x - pos.x
	var dy := center.y - pos.y
	return dx * dx + dy * dy


static func process_wall_breaker_attacks(game_state: GameState, delta_ms: int) -> void:
	## Wall breakers attack adjacent walls/towers on an interval (charge-aware)
	var walls_to_remove: Array[SimWall] = []
	var towers_to_remove: Array[SimTower] = []
	var need_repath := false

	for enemy in game_state.enemies:
		if not enemy.is_wall_breaker or enemy.is_dead() or enemy.is_stunned:
			continue  # A stun also holds the swing timer, so it delays the next blow

		if enemy.charge_cooldown_remaining_ms > 0:
			enemy.charge_cooldown_remaining_ms = maxi(
				enemy.charge_cooldown_remaining_ms - delta_ms, 0
			)

		var wall := _find_adjacent_wall(enemy, game_state.walls)
		var tower := _find_adjacent_tower(enemy, game_state.towers)
		_update_wall_breaker_charge(enemy, game_state)

		if enemy.structure_attack_cooldown_ms > 0:
			enemy.structure_attack_cooldown_ms = maxi(
				enemy.structure_attack_cooldown_ms - delta_ms, 0
			)

		if not wall and not tower:
			continue
		if enemy.structure_attack_cooldown_ms > 0:
			continue

		var prefer_tower := false
		if wall and tower:
			prefer_tower = (_siege_tower_dist_sq(enemy, tower) < _siege_wall_dist_sq(enemy, wall))
		elif tower:
			prefer_tower = true

		# "tower_damage" is for breakers that hit towers less hard than walls
		var base_damage: int = enemy.data.special.get("wall_damage", 10)
		if prefer_tower:
			base_damage = enemy.data.special.get("tower_damage", base_damage)
		var damage := base_damage
		if enemy.is_charging and enemy.charge_impact_bonus > 0:
			damage = base_damage * (1000 + enemy.charge_impact_bonus) / 1000
			enemy.is_charging = false
			enemy.charge_cooldown_remaining_ms = enemy.charge_cooldown_ms

		if prefer_tower:
			tower.take_damage(damage)
			enemy.structure_attack_cooldown_ms = enemy.structure_attack_interval_ms
			if tower.is_destroyed() and tower not in towers_to_remove:
				towers_to_remove.append(tower)
		else:
			damage_wall(wall, damage, enemy, game_state)
			enemy.structure_attack_cooldown_ms = enemy.structure_attack_interval_ms
			if wall.is_destroyed() and wall not in walls_to_remove:
				walls_to_remove.append(wall)

	for wall in walls_to_remove:
		game_state.pathfinding.set_blocked(wall.position, false)
		game_state.walls.erase(wall)
		game_state.wall_destroyed.emit(wall)
		need_repath = true

	for tower in towers_to_remove:
		game_state.destroy_tower(tower)
		need_repath = true

	if need_repath and towers_to_remove.is_empty():
		# destroy_tower already repaths; wall-only needs explicit repath
		game_state.repath_ground_enemies()


static func _update_wall_breaker_charge(enemy: SimEnemy, game_state: GameState) -> void:
	if enemy.charge_range <= 0 or enemy.charge_impact_bonus <= 0:
		return
	if enemy.charge_cooldown_remaining_ms > 0:
		enemy.is_charging = false
		return
	if enemy.is_charging:
		return
	if _structure_within_chebyshev(enemy, game_state, enemy.charge_range):
		enemy.is_charging = true


static func _structure_within_chebyshev(
	enemy: SimEnemy, game_state: GameState, range_tiles: int
) -> bool:
	var pos := enemy.get_current_tile()
	for wall in game_state.walls:
		var dx := absi(wall.position.x - pos.x)
		var dy := absi(wall.position.y - pos.y)
		if dx <= range_tiles and dy <= range_tiles:
			return true
	for tower in game_state.towers:
		var offset := (tower.position - pos).abs()
		if maxi(offset.x, offset.y) <= range_tiles:
			return true
	return false


static func _find_adjacent_wall(enemy: SimEnemy, walls: Array[SimWall]) -> SimWall:
	## Returns wall adjacent to enemy position (within 1 tile)
	var pos := enemy.get_current_tile()
	var best: SimWall = null
	var best_dist_sq := 999999.0

	for wall in walls:
		var dx := absi(wall.position.x - pos.x)
		var dy := absi(wall.position.y - pos.y)
		if dx <= 1 and dy <= 1:
			var dist_sq := _siege_wall_dist_sq(enemy, wall)
			if dist_sq < best_dist_sq:
				best_dist_sq = dist_sq
				best = wall

	return best


static func _find_adjacent_tower(enemy: SimEnemy, towers: Array[SimTower]) -> SimTower:
	## Returns tower adjacent to enemy
	var pos := enemy.get_current_tile()
	var best: SimTower = null
	var best_dist_sq := 999999.0

	for tower in towers:
		var offset := (tower.position - pos).abs()
		if maxi(offset.x, offset.y) > 1:
			continue
		var dist_sq := _siege_tower_dist_sq(enemy, tower)
		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best = tower

	return best
