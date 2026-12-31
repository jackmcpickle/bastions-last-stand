class_name SimEnemy
extends RefCounted

## Enemy entity for headless simulation

var id: String
var data: EnemyData

## Position (grid coordinates with sub-tile precision)
var grid_pos: Vector2
var spawn_point: Vector2i

## Stats (copied from data, can be modified by effects)
var hp: int
var max_hp: int
var speed: int  # x1000: tiles per second
var armor: int  # x1000: damage reduction
var gold_value: int
var light_taken: int = 1000  # x1000: Light affinity damage taken
var dark_taken: int = 1000  # x1000: Dark affinity damage taken

## Movement
var path: Array[Vector2i] = []
var path_index: int = 0
var path_progress: float = 0.0  # 0-1: distance walked out of the whole way to the shrine
var breach_tiles: Dictionary = {}  # Structure tiles on a siege route -> true
var is_breaching: bool = false  # Halted beside a breach tile, attacking it

## Status effects
var slow_amount: int = 0  # x1000: current slow %
var slow_duration_ms: int = 0
var burn_dps: int = 0  # x1000 (legacy single burn)
var burn_duration_ms: int = 0
var burn_stacks: Array = []  # [{dps: int, remaining_ms: int}]
var burn_carry: int = 0  # x1000: burn damage below one HP, kept for the next tick
var pool_burn_ms: int = 0  # Time until another ground pool may burn this enemy
var is_stunned: bool = false
var stun_duration_ms: int = 0
var is_disabled: bool = false  # Disruptor effect

## Talent bookkeeping, kept by TalentEffects
var status_spread_pct: int = 0  # x1000: share of slow and burn time passed on at death
var burn_source: RefCounted = null  # SimTower that last burned this enemy
var talent_kill_seen: bool = false  # Its death has been handled for kill talents

## Omens, set when it spawns by OmenEffects
var leak_pct: int = 0  # x1000: extra shrine damage when it leaks
var omen_hp_pct: int = 0  # x1000: health it gained from omens, which a leak ignores
var execute_pct: int = 0  # x1000: dies outright at or below this share of max health
var slowed_damage_pct: int = 0  # x1000: extra damage taken while slowed
var is_risen: bool = false  # Came back from the dead and will not again

## Tracking
var total_damage_taken: int = 0  # x1000
var distance_traveled: float = 0.0

## Special flags (from data)
## Share of gold_value a kill pays (x1000), from the wave it came with
var bounty_share := 1000
var is_flying: bool = false
var is_stealth: bool = false
var is_wall_breaker: bool = false
var is_revealed: bool = false  # Stealth broken
var regen_per_sec: int = 0  # x1000: HP regen per second

## Ephemeral mark state (set each tick by support towers)
var is_marked: bool = false
var mark_damage_amp: int = 0  # x1000: +% damage taken
var mark_crit_chance: int = 0  # x1000: crit chance vs this enemy

## Shield mechanic
var shield_hp: int = 0
var max_shield_hp: int = 0
var shield_regen_per_sec: int = 0  # x1000
var regen_carry: int = 0  # x1000: regen below one HP, kept for the next tick
var shield_regen_carry: int = 0  # x1000: shield regen below one point, kept likewise

## Healer mechanic
var healer_range: float = 0
var heal_per_sec: int = 0  # x1000
var heal_carry: int = 0  # x1000: healing below one HP, kept for the next tick

## Splitter mechanic
var splits_into: String = ""
var split_count: int = 0

## Boss abilities
var is_boss: bool = false
var spawns_enemy: String = ""
var spawn_interval_ms: int = 0
var spawn_count: int = 0
var spawn_timer_ms: int = 0
var spawns_remaining: int = 0

var teleport_interval_ms: int = 0
var stealth_delay_ms: int = 0
var teleport_timer_ms: int = 0

var cc_immune: bool = false
var slow_immune: bool = false

## Wall-breaker structure combat / charge
var structure_attack_interval_ms: int = 1000
var structure_attack_cooldown_ms: int = 0
var charge_impact_bonus: int = 0  # x1000 +% on charged hit
var charge_range: int = 0
var charge_speed_bonus: int = 0  # x1000 +% move speed while charging
var charge_cooldown_ms: int = 0
var charge_cooldown_remaining_ms: int = 0
var is_charging: bool = false

var freeze_towers_range: float = 0
var freeze_duration_ms: int = 0
var freeze_interval_ms: int = 0
var freeze_timer_ms: int = 0

var resurrect_range: float = 0
var resurrect_hp_percent: int = 0
var resurrect_interval_ms: int = 0
var resurrect_timer_ms: int = 0


func initialize(p_data: EnemyData, p_spawn_point: Vector2i, pathfinding: SimPathfinding) -> void:
	data = p_data
	id = data.id
	spawn_point = p_spawn_point
	grid_pos = Vector2(p_spawn_point)

	# Copy base stats
	hp = data.hp
	max_hp = data.hp
	speed = data.speed
	armor = data.armor
	gold_value = data.gold_value
	light_taken = data.light_taken
	dark_taken = data.dark_taken

	# Parse special flags
	is_flying = data.special.get("flying", false)
	is_stealth = data.special.get("stealth", false)
	is_wall_breaker = data.special.get("wall_breaker", false)
	regen_per_sec = data.special.get("regen_per_sec", 0)

	# Shield mechanic
	shield_hp = data.special.get("shield_hp", 0)
	max_shield_hp = shield_hp
	shield_regen_per_sec = data.special.get("shield_regen_per_sec", 0)

	# Healer mechanic
	healer_range = data.special.get("healer_range", 0)
	heal_per_sec = data.special.get("heal_per_sec", 0)

	# Splitter mechanic
	splits_into = data.special.get("splits_into", "")
	split_count = data.special.get("split_count", 0)

	# Boss abilities
	is_boss = data.is_boss
	spawns_enemy = data.special.get("spawns_enemy", "")
	spawn_interval_ms = data.special.get("spawn_interval_ms", 0)
	spawn_count = data.special.get("spawn_count", 0)
	spawns_remaining = spawn_count

	teleport_interval_ms = data.special.get("teleport_interval_ms", 0)
	stealth_delay_ms = data.special.get("stealth_delay_ms", 0)
	teleport_timer_ms = teleport_interval_ms

	cc_immune = data.special.get("cc_immune", false)
	slow_immune = data.special.get("slow_immune", false)

	structure_attack_interval_ms = data.special.get("structure_attack_interval_ms", 1000)
	structure_attack_cooldown_ms = 0
	charge_impact_bonus = data.special.get("charge_impact_bonus", 0)
	charge_range = data.special.get("charge_range", 0)
	charge_speed_bonus = data.special.get("charge_speed_bonus", 0)
	charge_cooldown_ms = data.special.get("charge_cooldown_ms", 0)
	charge_cooldown_remaining_ms = 0
	is_charging = false

	freeze_towers_range = data.special.get("freeze_towers_range", 0)
	freeze_duration_ms = data.special.get("freeze_duration_ms", 0)
	freeze_interval_ms = data.special.get("freeze_interval_ms", 0)
	freeze_timer_ms = freeze_interval_ms

	resurrect_range = data.special.get("resurrect_range", 0)
	resurrect_hp_percent = data.special.get("resurrect_hp_percent", 0)
	resurrect_interval_ms = data.special.get("resurrect_interval_ms", 0)
	resurrect_timer_ms = resurrect_interval_ms

	if is_flying:
		path = [spawn_point, pathfinding.get_shrine_position()]
	elif is_wall_breaker:
		path = pathfinding.get_breaker_path(spawn_point)
	else:
		path = pathfinding.get_path(spawn_point)

	path_index = 0
	if not path.is_empty():
		path_progress = 0.0


func move(delta_ms: int) -> void:
	if is_stunned:
		return

	if path.is_empty() or path_index >= path.size():
		return

	# Calculate effective speed (with slow / charge)
	var effective_speed := speed
	if slow_amount > 0:
		effective_speed = speed * (1000 - slow_amount) / 1000
	if is_charging and charge_speed_bonus > 0:
		effective_speed = effective_speed * (1000 + charge_speed_bonus) / 1000

	# Convert to distance per tick
	# speed is x1000 tiles/sec, delta_ms is milliseconds
	var move_distance := float(effective_speed) / 1000.0 * float(delta_ms) / 1000.0

	while move_distance > 0 and path_index < path.size():
		if breach_tiles.has(path[path_index]):
			is_breaching = true  # Stop in front of the structure and break it
			break
		var target := Vector2(path[path_index])
		var to_target := target - grid_pos
		var dist_to_target := to_target.length()

		if dist_to_target <= move_distance:
			# Reached waypoint
			grid_pos = target
			move_distance -= dist_to_target
			distance_traveled += dist_to_target
			path_index += 1
		else:
			# Move toward waypoint
			var direction := to_target.normalized()
			grid_pos += direction * move_distance
			distance_traveled += move_distance
			move_distance = 0

	# Update progress
	_update_progress()


func _update_progress() -> void:
	## By distance, not by waypoint: a direct path has only two waypoints, and a new path
	## after a build starts at its first waypoint again.
	var remaining := 0.0
	var from := grid_pos
	for i in range(path_index, path.size()):
		remaining += from.distance_to(Vector2(path[i]))
		from = Vector2(path[i])
	var whole := distance_traveled + remaining
	path_progress = distance_traveled / whole if whole > 0.0 else 1.0


func process_status_effects(delta_ms: int) -> int:
	## Process DOTs and status effects, returns damage taken this tick (x1000)
	var damage_taken := 0

	# Legacy single burn damage
	if burn_duration_ms > 0:
		damage_taken += burn_dps * delta_ms / 1000
		burn_duration_ms -= delta_ms
		if burn_duration_ms <= 0:
			burn_dps = 0
			burn_duration_ms = 0

	# Stacking burn damage
	var expired_stacks: Array[int] = []
	for i in range(burn_stacks.size()):
		var stack: Dictionary = burn_stacks[i]
		damage_taken += stack.dps * delta_ms / 1000
		stack.remaining_ms -= delta_ms
		if stack.remaining_ms <= 0:
			expired_stacks.push_front(i)  # Add to front so we remove from back
	for idx in expired_stacks:
		burn_stacks.remove_at(idx)

	pool_burn_ms = maxi(pool_burn_ms - delta_ms, 0)

	# Slow decay
	if slow_duration_ms > 0:
		slow_duration_ms -= delta_ms
		if slow_duration_ms <= 0:
			slow_amount = 0

	# Stun decay
	if stun_duration_ms > 0:
		stun_duration_ms -= delta_ms
		if stun_duration_ms <= 0:
			is_stunned = false

	# HP regen (disabled and dead enemies can't regen). Regen builds up in x1000 HP across
	# ticks, so a slow rate still regenerates at the 100 ms tick.
	if regen_per_sec > 0 and hp < max_hp and not is_disabled and not is_dead():
		regen_carry += regen_per_sec * delta_ms / 1000
		hp = mini(hp + regen_carry / 1000, max_hp)
		regen_carry %= 1000

	# Shield regen (disabled and dead enemies can't regen)
	if shield_regen_per_sec > 0 and shield_hp < max_shield_hp and not is_disabled and not is_dead():
		shield_regen_carry += shield_regen_per_sec * delta_ms / 1000
		shield_hp = mini(shield_hp + shield_regen_carry / 1000, max_shield_hp)
		shield_regen_carry %= 1000

	# Apply DOT damage. A tick is often worth less than one HP after armor, and an enemy
	# drops fractions, so the rest is carried to the next tick.
	if damage_taken > 0:
		var dealt := _while_slowed(damage_taken * (1000 - armor) / 1000)
		burn_carry += dealt
		var whole := burn_carry / 1000 * 1000
		burn_carry -= whole
		_lose(whole)
		total_damage_taken += dealt - whole  # The tally keeps the fraction at once

	return damage_taken


func take_damage(amount: int, unmitigated: int = 0) -> void:
	## amount and unmitigated are x1000 fixed-point
	# Apply armor to amount only; unmitigated (affinity) damage ignores it
	_lose(_while_slowed(amount * (1000 - armor) / 1000 + unmitigated))


func _while_slowed(damage: int) -> int:
	if slowed_damage_pct <= 0 or slow_amount <= 0:
		return damage
	return damage * (1000 + slowed_damage_pct) / 1000


func _lose(effective_damage: int) -> void:
	## Damage after armor (x1000), taken from the shield and then from health
	total_damage_taken += effective_damage

	# Convert to actual HP (HP is not fixed-point)
	var hp_damage := effective_damage / 1000

	# Shield absorbs damage first
	if shield_hp > 0:
		if hp_damage <= shield_hp:
			shield_hp -= hp_damage
			hp_damage = 0
		else:
			hp_damage -= shield_hp
			shield_hp = 0

	hp -= hp_damage
	if execute_pct > 0 and hp > 0 and hp * 1000 <= max_hp * execute_pct:
		hp = 0

	# Reveal stealth on damage
	if is_stealth and not is_revealed:
		is_revealed = true


func affinity_taken(kind: String) -> int:
	## x1000 multiplier for a tower's affinity kind; 0 for no or unknown kind
	match kind:
		Affinity.LIGHT:
			return light_taken
		Affinity.DARK:
			return dark_taken
	return 0


func apply_slow(amount: int, duration_ms: int) -> void:
	## amount is x1000 (300 = 30% slow)
	if duration_ms <= 0 or cc_immune or slow_immune:
		return
	# Take the stronger slow
	if amount > slow_amount:
		slow_amount = amount
		slow_duration_ms = duration_ms
	elif amount == slow_amount and duration_ms > slow_duration_ms:
		slow_duration_ms = duration_ms


func apply_burn(dps: int, duration_ms: int, max_stacks: int = 1) -> void:
	## dps is x1000
	## max_stacks: how many burn instances can stack (1 = no stacking)
	if duration_ms <= 0:
		return
	if max_stacks <= 1:
		# Legacy behavior - take stronger
		if dps > burn_dps:
			burn_dps = dps
			burn_duration_ms = duration_ms
		elif dps == burn_dps and duration_ms > burn_duration_ms:
			burn_duration_ms = duration_ms
	else:
		# Stacking burns
		# Check if we have room for more stacks
		if burn_stacks.size() < max_stacks:
			burn_stacks.append({"dps": dps, "remaining_ms": duration_ms})
		else:
			# Refresh weakest/shortest stack
			var weakest_idx := 0
			var weakest_value: int = burn_stacks[0].dps * burn_stacks[0].remaining_ms
			for i in range(1, burn_stacks.size()):
				var val: int = burn_stacks[i].dps * burn_stacks[i].remaining_ms
				if val < weakest_value:
					weakest_value = val
					weakest_idx = i
			burn_stacks[weakest_idx] = {"dps": dps, "remaining_ms": duration_ms}


func apply_stun(duration_ms: int) -> void:
	if duration_ms <= 0 or cc_immune:
		return
	is_stunned = true
	if duration_ms > stun_duration_ms:
		stun_duration_ms = duration_ms


func is_dead() -> bool:
	return hp <= 0


func has_reached_shrine() -> bool:
	if path.is_empty():
		return false
	return path_index >= path.size()


func get_current_tile() -> Vector2i:
	return Vector2i(roundi(grid_pos.x), roundi(grid_pos.y))


func clear_mark_state() -> void:
	is_marked = false
	mark_damage_amp = 0
	mark_crit_chance = 0


func is_targetable() -> bool:
	## Can towers target this enemy?
	if is_stealth and not is_revealed:
		return false
	return true
