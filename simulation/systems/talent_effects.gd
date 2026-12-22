class_name TalentEffects
extends RefCounted

## Combat handlers for the talent stats that act during a fight. Combat calls in at each
## point a stat can matter; every call returns at once for a tower without that stat, and
## none draws from the random stream. The rules are written out in TalentTable.

## Health share (x1000) an enemy must be above for high_health_damage_pct to apply
const HIGH_HEALTH := 800
const KILL_HASTE_MS := 3000
## ramp_haste_pct is reached in this many equal steps, one per shot
const RAMP_STEPS := 5
## A ramp is lost once the tower has been ready this long without firing
const RAMP_RESET_MS := 2000
const SPREAD_RADIUS := 1.5
const BURST_RADIUS := 1.5


## Per-tick timers of one tower. Call after its cooldown has been processed.
static func tick(tower: SimTower, delta_ms: int) -> void:
	if tower.kill_haste_ms > 0:
		tower.kill_haste_ms = maxi(tower.kill_haste_ms - delta_ms, 0)
	if tower.ramp_steps == 0 and tower.haste_carry_ms == 0:
		return
	if not tower.can_attack():
		return
	# Ready to fire. On the tick it does fire, after_shot clears this again.
	tower.haste_idle_ms += delta_ms
	if tower.haste_idle_ms >= RAMP_RESET_MS:
		tower.ramp_steps = 0
		tower.haste_carry_ms = 0
		tower.haste_idle_ms = 0


## Start of a volley: a charge earned by an earlier kill is ready for this one.
static func begin_volley(tower: SimTower) -> void:
	if tower.kill_charge_earned:
		tower.kill_charge_earned = false
		tower.kill_charge_armed = true


## A raw hit with the tower's talent bonuses, which add to each other. Leaves instakills
## and empty hits alone. A beam has no volley to charge, so it never spends a kill charge.
## A body waiting to be cleared away can still be hit; that hit is nobody's kill.
static func hit_damage(
	tower: SimTower, enemy: SimEnemy, raw: int, is_primary: bool, is_beam := false
) -> int:
	if enemy.is_dead():
		enemy.talent_kill_seen = true
		return raw
	if not tower.has_talents():
		return raw
	# The aimed hit of a volley spends the charge even when it has no damage to raise
	var charged := is_primary and tower.kill_charge_armed and not is_beam
	if charged:
		tower.kill_charge_armed = false
	if raw <= 0:
		return raw
	var pct := 0
	if enemy.hp * 1000 > enemy.max_hp * HIGH_HEALTH:
		pct += tower.talent_stat("high_health_damage_pct")
	if not is_primary:
		pct += tower.talent_stat("secondary_hit_damage_pct")
	elif charged:
		pct += tower.talent_stat("kill_charge_pct")
	if pct <= 0:
		return raw
	return raw * (1000 + pct) / 1000


## End of a volley: shortens the cooldown the shot just started by the tower's haste.
## A cooldown ends on a whole tick, so the part a tick cuts off is carried to the next
## shot and even a small haste adds up to its exact share over time.
static func after_shot(tower: SimTower, delta_ms: int) -> void:
	var haste := tower.omen_stat("haste_pct")
	if not tower.has_talents() and haste == 0:
		return
	var was_waiting := tower.haste_idle_ms > delta_ms
	tower.haste_idle_ms = 0
	if tower.kill_haste_ms > 0:
		haste += tower.talent_stat("kill_haste_pct")
	var ramp := tower.talent_stat("ramp_haste_pct")
	if ramp > 0:
		haste += ramp * tower.ramp_steps / RAMP_STEPS
		tower.ramp_steps = mini(tower.ramp_steps + 1, RAMP_STEPS)
	if haste <= 0 or was_waiting:
		tower.haste_carry_ms = 0
	if haste <= 0:
		return
	var wanted := tower.cooldown_ms * 1000 / (1000 + haste) + tower.haste_carry_ms
	var waited := maxi((wanted + delta_ms - 1) / delta_ms, 1) * delta_ms
	tower.haste_carry_ms = maxi(wanted - waited, -delta_ms)
	tower.cooldown_ms = maxi(wanted, 0)


## A tower applied its on-hit effects to an enemy: remember what its slows and burns carry.
static func on_status(tower: SimTower, enemy: SimEnemy) -> void:
	if not tower.has_talents():
		return
	var burns := tower.special.has("burn_dps")
	if burns:
		enemy.burn_source = tower
	if burns or tower.special.has("slow"):
		var spread := tower.talent_stat("status_spread_pct")
		enemy.status_spread_pct = maxi(enemy.status_spread_pct, spread)


## A tower's hit killed an enemy. An enemy counts once, and a death burst kill never does.
static func on_kill(tower: SimTower, enemy: SimEnemy, game_state: GameState) -> void:
	if enemy.talent_kill_seen:
		return
	enemy.talent_kill_seen = true
	if not tower.has_talents():
		return
	if tower.talent_stat("kill_haste_pct") > 0:
		tower.kill_haste_ms = KILL_HASTE_MS
	if tower.talent_stat("kill_charge_pct") > 0:
		tower.kill_charge_earned = true
	_death_burst(tower, enemy, game_state)


## A burn finished an enemy: the kill goes to the standing tower that last burned it.
static func on_burn_death(enemy: SimEnemy, game_state: GameState) -> void:
	var tower := enemy.burn_source as SimTower
	if tower and tower in game_state.towers:
		on_kill(tower, enemy, game_state)


## An enemy died of any cause: pass on a share of its remaining slow and burn time.
static func spread_status(dead: SimEnemy, game_state: GameState) -> void:
	var pct := mini(dead.status_spread_pct, 1000)
	if pct <= 0:
		return
	var heir := _nearest_living(dead, game_state.enemies)
	if not heir:
		return
	if dead.slow_amount > 0:
		heir.apply_slow(dead.slow_amount, dead.slow_duration_ms * pct / 1000)
	if dead.burn_duration_ms > 0:
		heir.apply_burn(dead.burn_dps, dead.burn_duration_ms * pct / 1000)
	# Stacks fill the heir up to the burning tower's limit. Past it, an inherited stack
	# only replaces the heir's weakest stack when it has more damage left to deal.
	var source := dead.burn_source as SimTower
	var limit: int = dead.burn_stacks.size()
	if source:
		limit = maxi(limit, source.special.get("burn_stacks", 1))
	for stack: Dictionary in dead.burn_stacks:
		var left: int = stack.remaining_ms * pct / 1000
		if left > 0:
			_inherit_stack(heir, {"dps": stack.dps, "remaining_ms": left}, limit)
	# What was passed on keeps spreading, a shorter time with every death.
	heir.status_spread_pct = maxi(heir.status_spread_pct, pct)
	if dead.burn_source and not heir.burn_source:
		heir.burn_source = dead.burn_source


static func _inherit_stack(heir: SimEnemy, stack: Dictionary, limit: int) -> void:
	if heir.burn_stacks.size() < limit:
		heir.burn_stacks.append(stack)
		return
	var weakest := 0
	for index in heir.burn_stacks.size():
		if _burn_left(heir.burn_stacks[index]) < _burn_left(heir.burn_stacks[weakest]):
			weakest = index
	if _burn_left(stack) > _burn_left(heir.burn_stacks[weakest]):
		heir.burn_stacks[weakest] = stack


static func _burn_left(stack: Dictionary) -> int:
	return stack.dps * stack.remaining_ms


static func _death_burst(tower: SimTower, dead: SimEnemy, game_state: GameState) -> void:
	var pct := tower.talent_stat("death_burst_pct")
	if pct <= 0:
		return
	var amount := dead.max_hp * pct  # whole health times x1000 share is x1000 damage
	game_state.blast_triggered.emit(dead.grid_pos, BURST_RADIUS)
	for other in game_state.enemies:
		if other == dead or other.is_dead():
			continue
		if dead.grid_pos.distance_squared_to(other.grid_pos) > BURST_RADIUS * BURST_RADIUS:
			continue
		other.take_damage(amount)
		tower.record_damage(amount)
		game_state.total_damage_dealt += amount
		# Dying here is not the tower's kill, so the burst cannot set off another.
		other.talent_kill_seen = other.is_dead()


static func _nearest_living(from: SimEnemy, enemies: Array[SimEnemy]) -> SimEnemy:
	var best: SimEnemy = null
	var best_dist := SPREAD_RADIUS * SPREAD_RADIUS
	for enemy in enemies:
		if enemy == from or enemy.is_dead():
			continue
		var dist := from.grid_pos.distance_squared_to(enemy.grid_pos)
		# The first enemy found wins a tie, so the result never depends on float noise.
		if dist < best_dist or (best == null and dist == best_dist):
			best_dist = dist
			best = enemy
	return best
