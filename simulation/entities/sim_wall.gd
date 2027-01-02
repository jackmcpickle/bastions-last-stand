class_name SimWall
extends RefCounted

## Wall entity for headless simulation

var data: WallData
var position: Vector2i
var hp: int
var max_hp: int
var tier: int = 1
var branch: String = ""
var special: Dictionary = {}
var total_cost: int = 0
var build_phase_cost: int = 0  # Spent since the last wave and unused; refunded in full
## Whether it has fired, helped or been hit since the last wave started. Then a mistake can no
## longer be undone, and what is spent on it during the wave is not refunded in full.
var used := false
## The least share of its health it had when an upgrade healed it during this wave
var healed_from := 1.0

## Combat / repair state
var combat_idle_ms: int = 999999  # High = start "out of combat"
var stun_cooldown_remaining_ms: int = 0
var repair_accum_ms: int = 0

## Tracking
var total_damage_taken: int = 0

## Talent modifiers for walls, and the specials before they are applied
var _mods: Dictionary = {}
var _own_special: Dictionary = {}
## The upgrades bought, in order
var _upgrades: Array[WallUpgradeData] = []


func initialize(p_data: WallData, p_position: Vector2i, talents: BattleTalents = null) -> void:
	data = p_data
	position = p_position
	_set_base(talents)
	hp = max_hp
	total_cost = p_data.base_cost
	tier = 1
	branch = ""
	combat_idle_ms = 999999
	stun_cooldown_remaining_ms = 0
	repair_accum_ms = 0


func _set_base(talents: BattleTalents) -> void:
	_mods = talents.mods("wall") if talents else {}
	max_hp = BattleTalents.scaled_hp(data.hp, _mods)
	_own_special = data.special.duplicate()
	special = Talents.apply_to_special(_own_special, _mods)


## The talents changed while this wall stood: catch up to one built and upgraded after it.
## It keeps its share of health.
func learn(talents: BattleTalents) -> void:
	if not data:
		return
	var before := max_hp
	_set_base(talents)
	for upgrade in _upgrades:
		_set_upgrade(upgrade)
	hp = ceili(float(hp * max_hp) / before)


func take_damage(amount: int) -> void:
	total_damage_taken += amount
	mark_used()
	hp -= amount
	if hp < 0:
		hp = 0
	combat_idle_ms = 0


func mark_used() -> void:
	used = true
	build_phase_cost = 0


func is_destroyed() -> bool:
	return hp <= 0


func get_hp_percent() -> float:
	if max_hp <= 0:
		return 0.0
	return float(hp) / float(max_hp)


func process_timers(delta_ms: int) -> void:
	combat_idle_ms += delta_ms
	if stun_cooldown_remaining_ms > 0:
		stun_cooldown_remaining_ms -= delta_ms
		if stun_cooldown_remaining_ms < 0:
			stun_cooldown_remaining_ms = 0


func can_upgrade_to(upgrade: WallUpgradeData) -> bool:
	if not upgrade:
		return false
	if upgrade.tier != tier + 1:
		return false
	if upgrade.tier == 2:
		return true
	if upgrade.tier == 3:
		return upgrade.parent_branch == branch
	return false


func restore_health() -> void:
	hp = max_hp
	repair_accum_ms = 0


func apply_upgrade(upgrade: WallUpgradeData) -> void:
	if not upgrade:
		return
	_upgrades.append(upgrade)
	_set_upgrade(upgrade)
	restore_health()
	tier = upgrade.tier
	branch = upgrade.branch


func _set_upgrade(upgrade: WallUpgradeData) -> void:
	if upgrade.hp > 0:
		max_hp = BattleTalents.scaled_hp(upgrade.hp, _mods)
	# Without talents the live dictionary is merged in place, as it always was.
	var merged := special if _mods.is_empty() else _own_special
	for key in upgrade.special:
		merged[key] = upgrade.special[key]
	if not _mods.is_empty():
		special = Talents.apply_to_special(_own_special, _mods)


func get_available_upgrades() -> Array[WallUpgradeData]:
	var result: Array[WallUpgradeData] = []
	if not data:
		return result
	for upgrade in data.upgrades:
		if can_upgrade_to(upgrade):
			result.append(upgrade)
	return result


func is_out_of_combat(threshold_ms: int = 2000) -> bool:
	return combat_idle_ms >= threshold_ms
