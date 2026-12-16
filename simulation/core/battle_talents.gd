class_name BattleTalents
extends RefCounted

## The side and talent ranks one battle runs with. A new object has neither and changes
## nothing. Only talents of `side` count; ranks of the other side are ignored.
##
## Every stat in TalentTable.STATS is read in battle. Towers and walls take theirs when
## placed; the seven that act during a fight are handled in TalentEffects.

var side := ""
var ranks := {}


static func of(p_side: String, p_ranks: Dictionary) -> BattleTalents:
	var talents := BattleTalents.new()
	talents.side = p_side
	talents.ranks = p_ranks.duplicate()
	return talents


## Stat -> value for a tower id, "wall" or "team". See Talents.modifiers_for.
func mods(target: String) -> Dictionary:
	if side not in TalentTable.SIDES:
		return {}
	var own := {}
	for talent_id: Variant in ranks:
		if talent_id is String and Talents.side_of(talent_id) == side:
			own[talent_id] = ranks[talent_id]
	return Talents.modifiers_for(target, own)


## `value` raised or lowered by a percent stat of the team (x1000). Truncates.
func team_scaled(value: int, stat: String) -> int:
	return scaled(value, mods("team").get(stat, 0))


## `value` plus `pct` (x1000: 100 = +10%). Truncates; never below zero.
static func scaled(value: int, pct: int) -> int:
	if pct == 0:
		return value
	return maxi(0, value * (1000 + pct) / 1000)


## Health of a tower or wall with its `hp_pct` talent stat. Never below one.
static func scaled_hp(base_hp: int, structure_mods: Dictionary) -> int:
	return maxi(1, scaled(base_hp, structure_mods.get("hp_pct", 0)))
