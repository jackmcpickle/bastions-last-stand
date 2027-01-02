class_name SiegeCombat
extends RefCounted

## Structures under attack: wall timers, self-repair and tar auras, the blows of enemies
## halted at a structure on their road, and the damage walls take (with thorns and stun)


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
	## Enemies halted beside a structure on their road (see Siege) hit it in melee, once per
	## structure_attack_interval_ms. A wall and a tower take the same blow.
	var walls_to_remove: Array[SimWall] = []
	var towers_to_remove: Array[SimTower] = []

	for enemy in game_state.enemies:
		if enemy.is_flying or enemy.is_dead() or enemy.is_stunned:
			continue  # A stun also holds the swing timer, so it delays the next blow
		enemy.charge_cooldown_remaining_ms = maxi(enemy.charge_cooldown_remaining_ms - delta_ms, 0)
		enemy.structure_attack_cooldown_ms = maxi(enemy.structure_attack_cooldown_ms - delta_ms, 0)
		_update_charge(enemy)
		if enemy.structure_attack_cooldown_ms > 0:
			continue
		var target := Siege.breach_target(game_state, enemy)
		if not target:
			continue

		enemy.structure_attack_cooldown_ms = enemy.structure_attack_interval_ms
		var damage := _blow(enemy)
		if target is SimWall:
			damage_wall(target, damage, enemy, game_state)
			if target.is_destroyed() and target not in walls_to_remove:
				walls_to_remove.append(target)
		else:
			target.take_damage(damage)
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


static func _blow(enemy: SimEnemy) -> int:
	## Damage of one blow. A charge adds its bonus to the first and is spent by it.
	var damage: int = enemy.data.special.get("structure_damage", 10)
	if not enemy.is_charging or enemy.charge_impact_bonus <= 0:
		return damage
	enemy.is_charging = false
	enemy.charge_cooldown_remaining_ms = enemy.charge_cooldown_ms
	return damage * (1000 + enemy.charge_impact_bonus) / 1000


static func _update_charge(enemy: SimEnemy) -> void:
	## A charger speeds up once a structure on its road is at most charge_range tiles ahead.
	if enemy.charge_range <= 0 or enemy.charge_impact_bonus <= 0:
		return
	if enemy.charge_cooldown_remaining_ms > 0:
		enemy.is_charging = false
		return
	for i in range(enemy.path_index, enemy.path.size()):
		var tile := Vector2(enemy.path[i])
		if enemy.grid_pos.distance_to(tile) > enemy.charge_range:
			return
		if enemy.breach_tiles.has(enemy.path[i]):
			enemy.is_charging = true
			return
