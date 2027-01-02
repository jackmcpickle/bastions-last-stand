class_name Combat
extends RefCounted

## Combat system - handles damage calculation and application

const SimGroundEffectClass = preload("res://simulation/entities/sim_ground_effect.gd")
## Raw damage marker for a hit that kills outright; never a real amount
const INSTAKILL := -1


static func process_support_auras(game_state: GameState, delta_ms: int) -> void:
	## Apply support tower auras, marks, and EMP effects for this tick

	for tower in game_state.towers:
		tower.clear_aura_buffs()
	for enemy in game_state.enemies:
		enemy.clear_mark_state()

	for support in game_state.towers:
		if not support.is_support_tower():
			continue
		_apply_support_aura(support, game_state, delta_ms)

	_apply_tower_regen(game_state, delta_ms)


static func _apply_support_aura(support: SimTower, game_state: GameState, delta_ms: int) -> void:
	var special := support.special
	var support_center := support.get_center()
	var range_sq := float(support.range_tiles * support.range_tiles)

	# Buff nearby ally towers (not self)
	for tower in game_state.towers:
		if tower == support:
			continue
		if not _is_in_aura_range(support_center, tower.get_center(), range_sq):
			continue
		support.mark_used()

		var dmg_buff: int = special.get("aura_damage_buff", 0)
		if dmg_buff > tower.aura_damage_buff:
			tower.aura_damage_buff = dmg_buff

		var spd_buff: int = special.get("aura_speed_buff", 0)
		if spd_buff > tower.aura_speed_buff:
			tower.aura_speed_buff = spd_buff

		var rng_buff: int = special.get("aura_range_buff", 0)
		if rng_buff > tower.aura_bonus_range:
			tower.aura_bonus_range = rng_buff

		var regen: int = special.get("aura_tower_regen", 0)
		if regen > tower.aura_regen_per_sec:
			tower.aura_regen_per_sec = regen

		# A support tower never attacks, so its talent affinity share goes to its neighbours
		if support.affinity_pct > tower.aura_affinity_pct:
			tower.aura_affinity_pct = support.affinity_pct

	# Enemy mark / EMP / reveal
	for enemy in game_state.enemies:
		if enemy.is_dead():
			continue
		if not _is_in_aura_range(support_center, enemy.grid_pos, range_sq):
			continue
		support.mark_used()

		if special.get("mark_enemies", false):
			enemy.is_marked = true
			var amp: int = special.get("mark_damage_amp", 0)
			if amp > enemy.mark_damage_amp:
				enemy.mark_damage_amp = amp
			var crit: int = special.get("mark_crit_chance", 0)
			if crit > enemy.mark_crit_chance:
				enemy.mark_crit_chance = crit

		# Every Support tower reveals hidden enemies in its aura, whatever its upgrade
		if enemy.is_stealth:
			enemy.is_revealed = true

		if special.has("emp_slow"):
			enemy.apply_slow(special.emp_slow, maxi(delta_ms * 2, 200))

		if special.get("emp_disable_shields", false):
			enemy.shield_hp = 0


static func _apply_tower_regen(game_state: GameState, delta_ms: int) -> void:
	## Heal towers that have aura regen (accumulates fractional HP/s)
	for tower in game_state.towers:
		if tower.aura_regen_per_sec <= 0:
			tower.regen_accum_ms = 0
			continue
		if tower.hp >= tower.max_hp:
			tower.regen_accum_ms = 0
			continue
		# Accumulate rate*ms; every 1000 units = 1 HP
		tower.regen_accum_ms += tower.aura_regen_per_sec * delta_ms
		var heal := tower.regen_accum_ms / 1000
		if heal <= 0:
			continue
		tower.regen_accum_ms -= heal * 1000
		tower.hp = mini(tower.hp + heal, tower.max_hp)


static func _is_in_aura_range(center: Vector2, target: Vector2, range_sq: float) -> bool:
	var dx := center.x - target.x
	var dy := center.y - target.y
	return dx * dx + dy * dy <= range_sq


static func process_tower_attacks(game_state: GameState, delta_ms: int) -> void:
	## Process all tower attacks for this tick

	for tower in game_state.towers:
		# Support towers are aura-only
		if tower.is_support_tower():
			tower.process_cooldown(delta_ms)
			continue

		# Update cooldown
		tower.process_cooldown(delta_ms)
		TalentEffects.tick(tower, delta_ms)

		# Capacitor before beam — Arc Pylon→Capacitor may still have beam:true
		if tower.special.get("capacitor", false):
			_process_capacitor_tower(tower, game_state, delta_ms)
			continue

		# Handle beam mode towers
		if tower.special.has("beam"):
			_process_beam_tower(tower, game_state, delta_ms)
			continue

		if not tower.can_attack():
			continue

		# Find target
		var target := Targeting.find_target(
			tower.position, game_state.enemies, tower.get_effective_range(), tower.target_priority
		)

		if not target:
			continue

		# Perform attack
		var hit_enemies := tower.attack(target, game_state.enemies)

		# Handle pierce_line special (railgun)
		if tower.special.has("pierce_line") and tower.special.pierce_line:
			hit_enemies = _get_line_targets(tower, target, game_state.enemies)

		if game_state.volley_fired.has_connections():
			game_state.volley_fired.emit(tower, target, hit_enemies)

		# Apply damage to each hit enemy
		TalentEffects.begin_volley(tower)
		for enemy in hit_enemies:
			var was_dead := enemy.is_dead()  # Killed earlier this tick, not yet cleared away
			var raw := _raw_damage(tower, enemy, game_state.rng)
			raw = TalentEffects.hit_damage(tower, enemy, raw, enemy == target)
			var damage := _deal_hit(tower, enemy, raw, game_state)

			# Apply special effects
			_apply_tower_effects(tower, enemy, game_state)

			# Emit signal
			game_state.tower_attacked.emit(tower, enemy, damage)

			# Check for kill (handle shatter)
			if enemy.is_dead() and not was_dead:
				tower.record_kill()
				_handle_kill_effects(tower, enemy, game_state)
		TalentEffects.after_shot(tower, delta_ms)

		# Handle barrage (schedule delayed damage)
		if tower.special.has("barrage") and tower.special.barrage:
			_schedule_barrage(tower, target.grid_pos, game_state)

		# Handle cluster (spawn sub-explosions)
		if tower.special.has("cluster"):
			_spawn_cluster(tower, target.grid_pos, game_state)

		# Handle ground_burn (hellfire)
		if tower.special.has("ground_burn") and tower.special.ground_burn:
			_spawn_ground_burn(tower, target.grid_pos, game_state)


static func _apply_tower_effects(tower: SimTower, enemy: SimEnemy, game_state: GameState) -> void:
	## Apply special effects from tower to enemy
	var special := tower.special
	var rng := game_state.rng

	# Slow effect
	if special.has("slow"):
		var slow_amount: int = special.slow
		var slow_duration: int = special.get("slow_duration_ms", 2000)
		enemy.apply_slow(slow_amount, slow_duration)

	# Burn effect (with optional stacking)
	if special.has("burn_dps"):
		var burn_dps: int = special.burn_dps
		var burn_duration: int = special.get("burn_duration_ms", 3000)
		var max_stacks: int = special.get("burn_stacks", 1)
		enemy.apply_burn(burn_dps, burn_duration, max_stacks)

	# Stun on hit (stun_ms)
	if special.has("stun_ms"):
		enemy.apply_stun(special.stun_ms)

	# Random stun effect (stun_chance)
	if special.has("stun_chance") and rng:
		var stun_chance: int = special.stun_chance  # x1000 (500 = 50%)
		var stun_duration: int = special.get("stun_duration_ms", 500)
		if rng.randi_range(0, 999) < stun_chance:
			enemy.apply_stun(stun_duration)

	# Freeze chance (2 second stun)
	if special.has("freeze_chance") and rng:
		var freeze_chance: int = special.freeze_chance  # x1000 (100 = 10%)
		if rng.randi_range(0, 999) < freeze_chance:
			enemy.apply_stun(2000)

	# Disable effect (prevents regen, abilities)
	if special.has("disable") and special.disable:
		enemy.is_disabled = true

	TalentEffects.on_status(tower, enemy)


static func _calculate_damage(tower: SimTower, enemy: SimEnemy, rng: RandomManager) -> int:
	## Calculate damage with all modifiers
	return _pierce_armor(tower, enemy, _raw_damage(tower, enemy, rng))


static func _raw_damage(tower: SimTower, enemy: SimEnemy, rng: RandomManager) -> int:
	## Damage before armor penetration, or INSTAKILL when the hit kills outright
	var special := tower.special
	var damage := _with_support(tower, enemy, tower.get_damage_for_target(enemy))

	# Crit chance (tower crit or mark-provided crit)
	var crit_chance := 0
	if special.has("crit_chance"):
		crit_chance = special.crit_chance
	if enemy.is_marked and enemy.mark_crit_chance > crit_chance:
		crit_chance = enemy.mark_crit_chance
	if crit_chance > 0 and rng:
		if rng.randi_range(0, 999) < crit_chance:
			damage *= 2

	# Instakill threshold (a body has nothing left to finish off)
	if special.has("instakill_threshold") and not enemy.is_dead():
		if enemy.hp <= special.instakill_threshold:
			return INSTAKILL

	# Slow damage amp (frostbite)
	if special.has("slow_damage_amp") and enemy.slow_amount > 0:
		damage = damage * (1000 + special.slow_damage_amp) / 1000

	# Breaker bonus (siege cannon)
	if special.has("breaker_bonus") and enemy.is_wall_breaker:
		damage = damage * (1000 + special.breaker_bonus) / 1000

	return damage


static func _with_support(tower: SimTower, enemy: SimEnemy, damage: int) -> int:
	## Raise a hit or beam tick by the support aura on the tower and the mark on the enemy
	return _with_mark(enemy, _with_aura(tower, damage))


static func _with_aura(tower: SimTower, damage: int) -> int:
	return damage * (1000 + maxi(tower.aura_damage_buff, 0)) / 1000


static func _with_mark(enemy: SimEnemy, damage: int) -> int:
	if not enemy.is_marked:
		return damage
	return damage * (1000 + maxi(enemy.mark_damage_amp, 0)) / 1000


static func blast(pos: Vector2, radius: float, damage: int, game_state: GameState) -> void:
	## Hit every enemy around a cluster or barrage impact, harder when marked
	game_state.blast_triggered.emit(pos, radius)
	for enemy in Targeting.get_enemies_in_aoe(pos, game_state.enemies, radius):
		var dealt := _with_mark(enemy, damage)
		enemy.take_damage(dealt)
		game_state.total_damage_dealt += dealt


static func _pierce_armor(tower: SimTower, enemy: SimEnemy, raw: int) -> int:
	## Inflate a raw hit so armor penetration survives the armor applied on impact
	if raw == INSTAKILL:
		# Enough to kill through any shield (hp is not x1000); _deal_hit skips armor
		return (enemy.hp + enemy.shield_hp) * 1000 + 1
	if not tower.special.has("armor_pen"):
		return raw
	if enemy.armor >= 1000:
		return raw  # Full armor blocks the hit on impact, so there is nothing to undo
	# armor_pen 500 = 50% armor ignored
	var armor_pen := clampi(tower.special.armor_pen, 0, 1000)
	var armor_mult: int = 1000 - enemy.armor * (1000 - armor_pen) / 1000
	# Undo normal armor calculation and apply reduced armor
	return raw * 1000 / (1000 - enemy.armor) * armor_mult / 1000


static func _deal_hit(
	tower: SimTower, enemy: SimEnemy, raw: int, game_state: GameState, is_beam := false
) -> int:
	## Apply a direct hit plus the tower's Light or Dark share, which ignores armor.
	## The share comes from the raw hit, so armor penetration and instakills add none.
	## A beam banks its share and deals it in whole health, so small ticks lose nothing.
	var damage := _pierce_armor(tower, enemy, raw)
	var share := tower.affinity_pct + tower.aura_affinity_pct
	var bonus := Affinity.bonus(raw, share, enemy.affinity_taken(tower.affinity_kind))
	if is_beam:
		bonus = tower.whole_affinity(bonus)
	if raw == INSTAKILL:
		enemy.take_damage(0, damage)
	else:
		enemy.take_damage(damage, bonus)
	tower.record_damage(damage + bonus)
	game_state.total_damage_dealt += damage + bonus
	return damage


static func _process_beam_tower(tower: SimTower, game_state: GameState, delta_ms: int) -> void:
	## Handle continuous beam damage
	# Beam towers attack every tick (no cooldown), except while frozen
	if tower.frozen_ms > 0:
		return
	var target := Targeting.find_target(
		tower.position, game_state.enemies, tower.get_effective_range(), tower.target_priority
	)

	if not target:
		return

	# Calculate damage per tick (attack_speed_ms is treated as DPS multiplier for beams)
	# damage is DPS, delta_ms is tick time
	var was_dead := target.is_dead()
	var tick_damage: int = _with_support(tower, target, tower.damage * delta_ms / 1000)
	tick_damage = BattleTalents.scaled(tick_damage, tower.omen_stat("haste_pct"))
	tick_damage = TalentEffects.hit_damage(tower, target, tick_damage, true, true)

	game_state.volley_fired.emit(tower, target, [target])
	_deal_hit(tower, target, tick_damage, game_state, true)

	# Apply effects
	_apply_tower_effects(tower, target, game_state)

	if target.is_dead() and not was_dead:
		tower.record_kill()
		TalentEffects.on_kill(tower, target, game_state)


static func _process_capacitor_tower(tower: SimTower, game_state: GameState, delta_ms: int) -> void:
	## Charge while enemies are in range, then discharge AOE from tower center
	if tower.frozen_ms > 0:
		return

	var in_range := Targeting.get_enemies_in_range(
		tower.position, game_state.enemies, tower.get_effective_range()
	)
	in_range = in_range.filter(func(e): return e.is_targetable())
	if in_range.is_empty():
		return

	tower.capacitor_charge_ms += BattleTalents.scaled(delta_ms, tower.omen_stat("haste_pct"))
	var charge_needed: int = tower.special.get("charge_ms", tower.attack_speed_ms)
	if charge_needed <= 0:
		charge_needed = tower.attack_speed_ms
	if tower.capacitor_charge_ms < charge_needed:
		return

	# Fully charged — discharge, and keep the rest so a hasted tower loses no time
	tower.capacitor_charge_ms -= charge_needed
	tower.shots_fired += 1

	var radius := float(tower.aoe_radius) / 1000.0
	if radius <= 0.0:
		radius = float(tower.range_tiles)
	var hit_enemies := Targeting.get_enemies_in_aoe(tower.get_center(), game_state.enemies, radius)

	game_state.volley_fired.emit(tower, null, hit_enemies)
	# A discharge has no target: its first visible hit stands in. Hidden enemies in the
	# blast are hit too, as secondary hits, which reveals them.
	var primary: SimEnemy = null
	for enemy in hit_enemies:
		if enemy.is_targetable():
			primary = enemy
			break
	for enemy in hit_enemies:
		var was_dead := enemy.is_dead()
		var raw := _raw_damage(tower, enemy, game_state.rng)
		raw = TalentEffects.hit_damage(tower, enemy, raw, enemy == primary)
		var damage := _deal_hit(tower, enemy, raw, game_state)
		_apply_tower_effects(tower, enemy, game_state)
		game_state.tower_attacked.emit(tower, enemy, damage)
		if enemy.is_dead() and not was_dead:
			tower.record_kill()
			_handle_kill_effects(tower, enemy, game_state)


static func _get_line_targets(
	tower: SimTower, primary_target: SimEnemy, all_enemies: Array[SimEnemy]
) -> Array[SimEnemy]:
	## Get all enemies in a line from tower through target (for railgun), out to the
	## tower's range so a shot never crosses the whole board
	var result: Array[SimEnemy] = []
	var tower_pos := tower.get_center()
	var target_pos := primary_target.grid_pos
	var reach := float(tower.get_effective_range())

	# Direction vector
	var dir := (target_pos - tower_pos).normalized()
	var line_width := 0.5  # Half-tile width

	# Check all enemies
	for enemy in all_enemies:
		if not enemy.is_targetable():
			continue

		# Project enemy position onto line
		var to_enemy := enemy.grid_pos - tower_pos
		var proj_length := to_enemy.dot(dir)

		# Must be in front of tower and within its range
		if proj_length < 0 or to_enemy.length() > reach:
			continue

		# Check perpendicular distance to line
		var proj_point := tower_pos + dir * proj_length
		var perp_dist := (enemy.grid_pos - proj_point).length()

		if perp_dist <= line_width:
			result.append(enemy)

	# Sort by distance from tower
	result.sort_custom(
		func(a: SimEnemy, b: SimEnemy) -> bool:
			var da := (a.grid_pos - tower_pos).length_squared()
			var db := (b.grid_pos - tower_pos).length_squared()
			return da < db
	)

	return result


static func _schedule_barrage(tower: SimTower, target_pos: Vector2, game_state: GameState) -> void:
	## Schedule delayed damage for howitzer barrage
	var damage := _with_aura(tower, tower.damage)
	var aoe_radius: float = float(tower.aoe_radius) / 1000.0

	# Schedule 4 hits over 3 seconds
	for i in range(4):
		var delay_ms := (i + 1) * 750  # 750, 1500, 2250, 3000ms
		# Add some randomness to position
		var offset := Vector2(
			game_state.rng.randf_range(-0.5, 0.5), game_state.rng.randf_range(-0.5, 0.5)
		)
		game_state.add_delayed_damage(delay_ms, target_pos + offset, damage, aoe_radius)


static func _spawn_cluster(tower: SimTower, target_pos: Vector2, game_state: GameState) -> void:
	## Spawn cluster sub-explosions
	var cluster_count: int = tower.special.cluster
	var damage := _with_aura(tower, tower.damage)
	var sub_radius: float = float(tower.aoe_radius) / 1000.0
	var spread: float = tower.special.get("cluster_spread", 1000) / 1000.0  # Tiles from impact

	# Spawn smaller explosions around impact point
	for i in range(cluster_count):
		var angle := float(i) / float(cluster_count) * TAU
		var offset := Vector2(cos(angle), sin(angle)) * spread
		var sub_pos := target_pos + offset

		blast(sub_pos, sub_radius, damage, game_state)


static func _spawn_ground_burn(tower: SimTower, target_pos: Vector2, game_state: GameState) -> void:
	## Create ground burn effect (hellfire)
	var burn_dps: int = tower.special.get("burn_dps", tower.scaled_damage(10000))
	var burn_duration: int = tower.special.get("burn_duration_ms", 3000)
	var radius := 1.5  # Tiles

	var effect = SimGroundEffectClass.new(target_pos, radius, burn_dps, burn_duration)
	effect.source_tower_id = tower.id
	game_state.add_ground_effect(effect)


static func _handle_kill_effects(tower: SimTower, enemy: SimEnemy, game_state: GameState) -> void:
	## Handle on-kill effects like shatter
	var special := tower.special
	TalentEffects.on_kill(tower, enemy, game_state)

	# Shatter (frost): on kill, deal AOE damage
	if special.has("shatter_damage"):
		var shatter_damage: int = special.shatter_damage
		var shatter_radius := 1.5  # Tiles
		var radius_sq := shatter_radius * shatter_radius

		for other_enemy in game_state.enemies:
			if other_enemy == enemy:
				continue
			var dx := other_enemy.grid_pos.x - enemy.grid_pos.x
			var dy := other_enemy.grid_pos.y - enemy.grid_pos.y
			var dist_sq := dx * dx + dy * dy
			if dist_sq <= radius_sq:
				other_enemy.take_damage(shatter_damage)
				game_state.total_damage_dealt += shatter_damage


static func process_enemy_deaths(game_state: GameState) -> void:
	## Remove dead enemies and award gold
	var to_remove: Array[SimEnemy] = []

	for enemy in game_state.enemies:
		if enemy.is_dead():
			to_remove.append(enemy)
	OmenEffects.burst(game_state, to_remove)

	for enemy in to_remove:
		TalentEffects.spread_status(enemy, game_state)
		# Handle splitter spawning before removal
		if enemy.splits_into != "" and enemy.split_count > 0:
			for i in range(enemy.split_count):
				var offset := Vector2(
					game_state.rng.randf_range(-0.3, 0.3), game_state.rng.randf_range(-0.3, 0.3)
				)
				var part := game_state.spawn_enemy_at_position(
					enemy.splits_into, enemy.grid_pos + offset
				)
				if part and enemy.gold_value == 0:
					part.gold_value = 0

		# Track for necromancer resurrection, unless an omen has raised it already
		if not OmenEffects.rise(game_state, enemy):
			game_state.track_dead_enemy(enemy)

		game_state.remove_enemy(enemy, true)


static func process_enemy_leaks(game_state: GameState) -> void:
	## Handle enemies reaching shrine
	var to_remove: Array[SimEnemy] = []

	for enemy in game_state.enemies:
		if enemy.has_reached_shrine():
			to_remove.append(enemy)

	for enemy in to_remove:
		var damage := shrine_damage(enemy, game_state.balance_config)
		game_state.damage_shrine(damage)
		game_state.enemy_reached_shrine.emit(enemy, damage)
		game_state.remove_enemy(enemy, false)


static func shrine_damage(enemy: SimEnemy, config: BalanceConfig) -> int:
	## Damage an enemy deals to the shrine on reaching it; stronger enemies hit harder
	var damage := config.enemy_shrine_damage if config else 1
	var whole := 1000 + enemy.omen_hp_pct
	var hp := (enemy.max_hp * 1000 + whole - 1) / whole  # Rounds up to undo the omen exactly
	if hp > 100:
		damage += hp / 50
	return BattleTalents.scaled(damage, enemy.leak_pct)


static func process_status_effects(game_state: GameState, delta_ms: int) -> void:
	## Process DOTs and status effect decay
	for enemy in game_state.enemies:
		var was_alive := not enemy.is_dead()
		enemy.process_status_effects(delta_ms)
		if was_alive and enemy.is_dead():
			TalentEffects.on_burn_death(enemy, game_state)
