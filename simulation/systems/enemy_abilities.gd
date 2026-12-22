class_name EnemyAbilities
extends RefCounted

## Enemy abilities that act on other units each tick: healers mending allies and boss
## powers (spawning, teleporting, freezing towers, raising the dead)


static func process_healer_effects(game_state: GameState, delta_ms: int) -> void:
	## Healers heal nearby allies each tick
	for enemy in game_state.enemies:
		if enemy.healer_range <= 0 or enemy.heal_per_sec <= 0:
			continue
		if enemy.is_disabled or enemy.is_stunned or enemy.is_dead():
			continue

		# Healing builds up in x1000 HP across ticks, so a slow healer still heals at 100 ms
		enemy.heal_carry += enemy.heal_per_sec * delta_ms / 1000
		var heal_amount := enemy.heal_carry / 1000
		enemy.heal_carry %= 1000
		if heal_amount == 0:
			continue
		var range_sq := enemy.healer_range * enemy.healer_range

		for ally in game_state.enemies:
			if ally == enemy or ally.is_dead():
				continue
			if ally.hp >= ally.max_hp:
				continue

			var dx := ally.grid_pos.x - enemy.grid_pos.x
			var dy := ally.grid_pos.y - enemy.grid_pos.y
			var dist_sq := dx * dx + dy * dy

			if dist_sq <= range_sq:
				ally.hp = mini(ally.hp + heal_amount, ally.max_hp)


static func process_boss_abilities(game_state: GameState, delta_ms: int) -> void:
	## Process boss-specific abilities
	for enemy in game_state.enemies:
		if not enemy.is_boss:
			continue
		if enemy.is_disabled or enemy.is_stunned or enemy.is_dead():
			continue

		# Swarm Queen spawning
		if enemy.spawns_enemy != "" and enemy.spawns_remaining > 0:
			enemy.spawn_timer_ms -= delta_ms
			if enemy.spawn_timer_ms <= 0:
				enemy.spawn_timer_ms = enemy.spawn_interval_ms
				enemy.spawns_remaining -= 1
				game_state.spawn_enemy_at_position(enemy.spawns_enemy, enemy.grid_pos)

		# Phase Phantom teleport
		if enemy.teleport_interval_ms > 0:
			enemy.teleport_timer_ms -= delta_ms
			if enemy.teleport_timer_ms <= 0:
				enemy.teleport_timer_ms = enemy.teleport_interval_ms
				_teleport_enemy_forward(enemy, game_state)
				# Enter stealth after teleport
				if enemy.stealth_delay_ms > 0:
					enemy.is_stealth = true
					enemy.is_revealed = false

		# Frost Wyrm tower freeze
		if enemy.freeze_towers_range > 0:
			enemy.freeze_timer_ms -= delta_ms
			if enemy.freeze_timer_ms <= 0:
				enemy.freeze_timer_ms = enemy.freeze_interval_ms
				_freeze_nearby_towers(enemy, game_state)

		# Necromancer resurrect
		if enemy.resurrect_range > 0:
			enemy.resurrect_timer_ms -= delta_ms
			if enemy.resurrect_timer_ms <= 0:
				enemy.resurrect_timer_ms = enemy.resurrect_interval_ms
				_resurrect_nearby_dead(enemy, game_state)


static func _teleport_enemy_forward(enemy: SimEnemy, _game_state: GameState) -> void:
	## Teleport enemy forward along its path
	if enemy.path.is_empty():
		return

	# Jump forward 3-5 tiles along path
	var jump_distance := 4
	var new_index := mini(enemy.path_index + jump_distance, enemy.path.size() - 1)
	# Never blink into or past a structure on a siege route; stop in front of it
	for i in range(enemy.path_index, new_index + 1):
		if enemy.breach_tiles.has(enemy.path[i]):
			new_index = i - 1
			break

	if new_index > enemy.path_index:
		enemy.path_index = new_index
		enemy.grid_pos = Vector2(enemy.path[new_index])


static func _freeze_nearby_towers(enemy: SimEnemy, game_state: GameState) -> void:
	## Frost Wyrm freezes nearby towers
	var range_sq := enemy.freeze_towers_range * enemy.freeze_towers_range

	for tower in game_state.towers:
		var tower_center := tower.get_center()
		var dx := tower_center.x - enemy.grid_pos.x
		var dy := tower_center.y - enemy.grid_pos.y
		var dist_sq := dx * dx + dy * dy

		if dist_sq <= range_sq:
			tower.frozen_ms = enemy.freeze_duration_ms


static func _resurrect_nearby_dead(enemy: SimEnemy, game_state: GameState) -> void:
	## Necromancer resurrects dead enemies
	if game_state.dead_enemies.is_empty():
		return

	var range_sq := enemy.resurrect_range * enemy.resurrect_range
	var resurrected_idx := -1

	for i in range(game_state.dead_enemies.size()):
		var dead_info: Dictionary = game_state.dead_enemies[i]
		var dead_pos: Vector2 = dead_info.position
		var dx: float = dead_pos.x - enemy.grid_pos.x
		var dy: float = dead_pos.y - enemy.grid_pos.y
		var dist_sq: float = dx * dx + dy * dy

		if dist_sq <= range_sq:
			# Resurrect this enemy
			var new_enemy := game_state.spawn_enemy_at_position(dead_info.id, dead_pos)
			if new_enemy:
				new_enemy.hp = new_enemy.max_hp * enemy.resurrect_hp_percent / 100
				if dead_info.get("unpaid", false):
					new_enemy.gold_value = 0
			resurrected_idx = i
			break

	if resurrected_idx >= 0:
		game_state.dead_enemies.remove_at(resurrected_idx)
