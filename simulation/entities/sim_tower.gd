class_name SimTower
extends RefCounted

## Tower entity for headless simulation

## Talent additions a beam leaves out: it hits every tick and skips the damage roll, so a
## chance would roll ten times a second and a crit would never be rolled.
const BEAM_SKIPPED := ["stun_chance", "freeze_chance", "crit_chance"]
## Shares of 1000 that talents must not push past the whole
const CAPPED := ["armor_pen", "crit_chance"]
## Specials that hold flat damage, so damage bonuses scale them
const FLAT_DAMAGE := ["burn_dps", "shatter_damage"]

var id: String
var data: TowerData
var position: Vector2i

## Stats (from data, can be upgraded)
var damage: int  # x1000
var attack_speed_ms: int
var range_tiles: int
var aoe_radius: int  # x1000, 0 = single target

## Special abilities
var special: Dictionary = {}

## Affinity: share of each direct hit dealt again as Light or Dark damage
var affinity_pct: int = 0  # x1000: 100 = +10% of the hit, ignores armor
var affinity_kind: String = ""  # "light" or "dark"; empty deals none
var affinity_carry: int = 0  # x1000: beam affinity below one health, kept for later ticks

## Upgrade state
var tier: int = 1
var branch: String = ""  # "A", "B", "A1", etc.
var total_cost: int = 0  # For sell value calculation
var build_phase_cost: int = 0  # Spent since the last wave and unused; refunded in full
## Whether it has fired, helped or been hit since the last wave started. Then a mistake can no
## longer be undone, and what is spent on it during the wave is not refunded in full.
var used := false
## The least share of its health it had when an upgrade healed it during this wave
var healed_from := 1.0

## Combat state
var cooldown_ms: int = 0
var target_priority: Targeting.Priority = Targeting.Priority.FIRST
var frozen_ms: int = 0  # Frost Wyrm freeze duration
var capacitor_charge_ms: int = 0  # Accumulated charge for capacitor special

## Talent combat state, kept by TalentEffects
var kill_haste_ms: int = 0  # Time left of the attack speed a kill gave
var ramp_steps: int = 0  # Shots in a row that count toward ramp_haste_pct
var haste_idle_ms: int = 0  # Time spent ready to fire since the last shot
var haste_carry_ms: int = 0  # Part of a hasted cooldown a whole tick cut off; zero or less
var kill_charge_earned: bool = false  # A kill charged the next volley
var kill_charge_armed: bool = false  # This volley's primary hit spends the charge

## Durability (raw int, not x1000)
var hp: int
var max_hp: int

## Ephemeral aura buffs (set each tick by support towers)
var aura_damage_buff: int = 0  # x1000: +% damage
var aura_speed_buff: int = 0  # x1000: +% attack speed
var aura_bonus_range: int = 0  # flat tiles
var aura_regen_per_sec: int = 0  # raw HP/s
var aura_affinity_pct: int = 0  # x1000: a support tower's affinity share, added to our own
var regen_accum_ms: int = 0  # accumulates rate*ms for fractional HP/s

## Tracking
var total_damage_dealt: int = 0  # x1000
var kills: int = 0
var shots_fired: int = 0

var _damage_multiplier: float = 1.0
## Talent modifiers for this tower id, and the merged specials before they are applied
var _mods: Dictionary = {}
var _own_special: Dictionary = {}
## The upgrades bought, in order
var _upgrades: Array[TowerUpgradeData] = []
## Powers of the omens in force (OmenTable), last to scale any stat
var _omens: Dictionary = {}


func initialize(
	p_data: TowerData,
	p_position: Vector2i,
	damage_multiplier: float = 1.0,
	talents: BattleTalents = null,
	omens: BattleOmens = null
) -> void:
	data = p_data
	id = data.id
	position = p_position
	_omens = omens.power() if omens else {}
	_damage_multiplier = maxf(0.0, damage_multiplier)
	_set_base(talents)
	hp = max_hp

	total_cost = data.base_cost
	tier = 1


## Stats of a tower placed with these talents, before any upgrade
func _set_base(talents: BattleTalents) -> void:
	_mods = talents.mods(id) if talents else {}
	if talents and talents.side in TalentTable.SIDES:
		# Set even at a zero share: a support tower's aura can lend this tower one.
		affinity_kind = talents.side
		affinity_pct = maxi(0, _mods.get("affinity_pct", 0))
	damage = scaled_damage(data.damage)
	attack_speed_ms = data.attack_speed_ms
	range_tiles = data.range_tiles
	aoe_radius = data.aoe_radius
	special = {}
	_own_special = {}
	_merge_special(data.special)
	max_hp = BattleTalents.scaled_hp(data.hp, _mods)


## The talents changed while this tower stood: catch up to one built and upgraded after it.
## It keeps its share of health and everything it was doing.
func learn(talents: BattleTalents) -> void:
	var before := max_hp
	_set_base(talents)
	for upgrade in _upgrades:
		_set_upgrade(upgrade)
	hp = ceili(float(hp * max_hp) / before)


func take_damage(amount: int) -> void:
	mark_used()
	hp -= amount
	if hp < 0:
		hp = 0


func mark_used() -> void:
	used = true
	build_phase_cost = 0


func is_destroyed() -> bool:
	return hp <= 0


func get_center() -> Vector2:
	# Simulation coordinates refer to tile centers, just like enemy.grid_pos.
	return Vector2(position)


func can_attack() -> bool:
	return cooldown_ms <= 0 and frozen_ms <= 0


func process_cooldown(delta_ms: int) -> void:
	if cooldown_ms > 0:
		cooldown_ms -= delta_ms
		if cooldown_ms < 0:
			cooldown_ms = 0
	if frozen_ms > 0:
		frozen_ms -= delta_ms
		if frozen_ms < 0:
			frozen_ms = 0


func attack(target: SimEnemy, all_enemies: Array[SimEnemy]) -> Array[SimEnemy]:
	## Performs attack, returns list of enemies hit
	## Caller is responsible for applying damage

	if not can_attack():
		return []

	cooldown_ms = get_attack_cooldown_ms()
	shots_fired += 1

	var hit_enemies: Array[SimEnemy] = []

	if aoe_radius > 0:
		# AOE attack centered on target
		var radius := float(aoe_radius) / 1000.0
		hit_enemies = Targeting.get_enemies_in_aoe(target.grid_pos, all_enemies, radius)
	elif special.has("chain"):
		# Chain attack - hits primary target then chains to nearby
		hit_enemies = _get_chain_targets(target, all_enemies)
	elif special.has("pierce"):
		# Pierce attack - hits multiple enemies in a line
		hit_enemies = get_pierce_targets(target, all_enemies)
	else:
		# Single target
		hit_enemies = [target]

	return hit_enemies


func _get_chain_targets(target: SimEnemy, all_enemies: Array[SimEnemy]) -> Array[SimEnemy]:
	## Returns list of chain targets starting from primary target
	var chain_count: int = special.get("chain", 1) + omen_stat("chain_add")
	var chain_range: float = special.get("chain_range", 2.0)

	var hit: Array[SimEnemy] = [target]
	var current := target

	for i in range(chain_count - 1):
		var next := _find_nearest_unchained(current, all_enemies, hit, chain_range)
		if not next:
			break
		hit.append(next)
		current = next

	return hit


func _find_nearest_unchained(
	from: SimEnemy, all_enemies: Array[SimEnemy], exclude: Array[SimEnemy], max_range: float
) -> SimEnemy:
	var best: SimEnemy = null
	var best_dist := max_range * max_range

	for enemy in all_enemies:
		if enemy in exclude or not enemy.is_targetable():
			continue
		var dx := from.grid_pos.x - enemy.grid_pos.x
		var dy := from.grid_pos.y - enemy.grid_pos.y
		var dist_sq := dx * dx + dy * dy
		if dist_sq < best_dist:
			best_dist = dist_sq
			best = enemy

	return best


func get_damage_for_target(target: SimEnemy) -> int:
	## Returns damage to deal to target (x1000)
	## Can be modified by specials
	var final_damage := damage

	# Hunter bonus vs fast enemies
	if special.has("fast_bonus") and target.speed >= 1500:  # 1.5+ tiles/sec
		final_damage = final_damage * (1000 + special.fast_bonus) / 1000

	return final_damage


func get_effective_range() -> int:
	return range_tiles + aura_bonus_range


func get_attack_cooldown_ms() -> int:
	if aura_speed_buff <= 0:
		return attack_speed_ms
	return attack_speed_ms * 1000 / (1000 + aura_speed_buff)


func clear_aura_buffs() -> void:
	aura_damage_buff = 0
	aura_speed_buff = 0
	aura_bonus_range = 0
	aura_regen_per_sec = 0
	aura_affinity_pct = 0


## Banks a beam tick's affinity damage and returns the whole health it adds up to (x1000).
## An enemy drops fractions of a health point, so a small share would otherwise vanish.
func whole_affinity(bonus: int) -> int:
	affinity_carry += bonus
	var whole := affinity_carry / 1000 * 1000
	affinity_carry -= whole
	return whole


func has_talents() -> bool:
	return not _mods.is_empty()


## Value of a talent stat for this tower (x1000), or 0 without it.
func talent_stat(stat: String) -> int:
	return _mods.get(stat, 0)


## Value of an omen power for this tower, or 0 without it.
func omen_stat(stat: String) -> int:
	return _omens.get(stat, 0)


## An omen was taken while this tower stood: catch up to a tower placed after it.
func join_omen(power: Dictionary) -> void:
	for stat: String in power:
		_omens[stat] = omen_stat(stat) + power[stat]
	var pct: int = power.get("damage_pct", 0)
	if pct == 0:
		return
	damage = BattleTalents.scaled(damage, pct)
	var own := special if _mods.is_empty() else _own_special
	for key: String in FLAT_DAMAGE:
		if own.has(key):
			own[key] = BattleTalents.scaled(own[key], pct)
	if not _mods.is_empty():
		special = _with_talents(_own_special)


func is_support_tower() -> bool:
	return special.get("support_aura", false)


func record_damage(amount: int) -> void:
	mark_used()
	total_damage_dealt += amount


func record_kill() -> void:
	kills += 1


func get_dps() -> float:
	## Returns theoretical DPS for display
	if attack_speed_ms <= 0:
		return 0.0
	var dps := (float(damage) / 1000.0) / (float(attack_speed_ms) / 1000.0)
	return dps * (1000 + omen_stat("haste_pct")) / 1000.0


## Upgrade methods
func can_upgrade_to(upgrade: TowerUpgradeData) -> bool:
	## Validates if tower can take this upgrade
	if not upgrade:
		return false

	# Check tier progression
	if upgrade.tier != tier + 1:
		return false

	# Tier 2: Any branch allowed
	if upgrade.tier == 2:
		return true

	# Tier 3: Must match parent branch
	if upgrade.tier == 3:
		return upgrade.parent_branch == branch

	return false


## Flat damage after the battle's multiplier and the damage_pct talent stat
func scaled_damage(base_damage: int) -> int:
	var scaled := roundi(base_damage * _damage_multiplier)
	scaled = BattleTalents.scaled(scaled, _mods.get("damage_pct", 0))
	return BattleTalents.scaled(scaled, omen_stat("damage_pct"))


# Only scale incoming flat damage. Inherited effects are already scaled.
func _merge_special(incoming: Dictionary) -> void:
	# Without talents the live dictionary is merged in place, as it always was.
	var merged := special if _mods.is_empty() else _own_special
	for key in incoming:
		if key in FLAT_DAMAGE:
			merged[key] = scaled_damage(incoming[key])
		else:
			merged[key] = incoming[key]
	if not _mods.is_empty():
		special = _with_talents(_own_special)


# Talents apply to the merged specials as a whole, so an upgrade never applies them twice.
func _with_talents(own: Dictionary) -> Dictionary:
	var mods := _mods.duplicate()
	if own.get("beam", false):
		for key: String in BEAM_SKIPPED:
			mods.erase(Talents.ADD_PREFIX + key)
	if not own.get("mark_enemies", false):
		mods.erase(Talents.ADD_PREFIX + "mark_damage_amp")
	var result := Talents.apply_to_special(own, mods)
	for key: String in CAPPED:
		if result.get(key) is int:
			result[key] = mini(result[key], 1000)
	return result


func restore_health() -> void:
	hp = max_hp
	regen_accum_ms = 0


func apply_upgrade(upgrade: TowerUpgradeData) -> void:
	## Applies upgrade stats to tower and repairs it in full, as a wall's upgrade does
	if not upgrade:
		return

	_upgrades.append(upgrade)
	_set_upgrade(upgrade)
	restore_health()
	tier = upgrade.tier
	branch = upgrade.branch


func _set_upgrade(upgrade: TowerUpgradeData) -> void:
	if upgrade.damage > 0:
		damage = scaled_damage(upgrade.damage)
	if upgrade.attack_speed_ms > 0:
		attack_speed_ms = upgrade.attack_speed_ms
	if upgrade.range_tiles > 0:
		range_tiles = upgrade.range_tiles
	aoe_radius = upgrade.aoe_radius
	if upgrade.hp > 0:
		max_hp = BattleTalents.scaled_hp(upgrade.hp, _mods)
	_merge_special(upgrade.special)


func get_available_upgrades() -> Array[TowerUpgradeData]:
	## Returns list of valid upgrades for current state
	var result: Array[TowerUpgradeData] = []
	for upgrade in data.upgrades:
		if can_upgrade_to(upgrade):
			result.append(upgrade)
	return result


func get_pierce_targets(target: SimEnemy, all_enemies: Array[SimEnemy]) -> Array[SimEnemy]:
	## Get enemies for pierce attack (in line through target)
	var pierce_count: int = special.get("pierce", 1)
	if pierce_count <= 1:
		return [target]

	var result: Array[SimEnemy] = [target]
	var tower_pos := get_center()
	var target_pos := target.grid_pos

	# Direction from tower to target
	var dir := (target_pos - tower_pos).normalized()

	# Find enemies beyond target in same direction
	var candidates: Array[SimEnemy] = []
	for enemy in all_enemies:
		if enemy == target or not enemy.is_targetable():
			continue

		# Check if enemy is roughly in the same direction
		var to_enemy := (enemy.grid_pos - tower_pos).normalized()
		var dot := dir.dot(to_enemy)

		if dot > 0.9:  # Within ~25 degrees of target direction
			candidates.append(enemy)

	# Sort by distance and take pierce_count - 1 additional targets
	candidates.sort_custom(
		func(a: SimEnemy, b: SimEnemy) -> bool:
			var da := (a.grid_pos - tower_pos).length()
			var db := (b.grid_pos - tower_pos).length()
			return da < db
	)

	for i in range(mini(pierce_count - 1, candidates.size())):
		result.append(candidates[i])

	return result
