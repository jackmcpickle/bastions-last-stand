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
var build_phase_cost: int = 0  # Spent since the last wave started; refunded in full

## Combat / repair state
var combat_idle_ms: int = 999999  # High = start "out of combat"
var stun_cooldown_remaining_ms: int = 0
var repair_accum_ms: int = 0

## Tracking
var total_damage_taken: int = 0

## Talent modifiers for walls, and the specials before they are applied
var _mods: Dictionary = {}
var _own_special: Dictionary = {}


func initialize(p_data: WallData, p_position: Vector2i, talents: BattleTalents = null) -> void:
	data = p_data
	position = p_position
	_mods = talents.mods("wall") if talents else {}
	max_hp = _talent_hp(p_data.hp)
	hp = max_hp
	_own_special = p_data.special.duplicate()
	special = Talents.apply_to_special(_own_special, _mods)
	total_cost = p_data.base_cost
	tier = 1
	branch = ""
	combat_idle_ms = 999999
	stun_cooldown_remaining_ms = 0
	repair_accum_ms = 0


func take_damage(amount: int) -> void:
	total_damage_taken += amount
	hp -= amount
	if hp < 0:
		hp = 0
	combat_idle_ms = 0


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
	if upgrade.hp > 0:
		max_hp = _talent_hp(upgrade.hp)
	restore_health()
	# Without talents the live dictionary is merged in place, as it always was.
	var merged := special if _mods.is_empty() else _own_special
	for key in upgrade.special:
		merged[key] = upgrade.special[key]
	if not _mods.is_empty():
		special = Talents.apply_to_special(_own_special, _mods)
	tier = upgrade.tier
	branch = upgrade.branch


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


func _talent_hp(base_hp: int) -> int:
	return maxi(1, BattleTalents.scaled(base_hp, _mods.get("hp_pct", 0)))
