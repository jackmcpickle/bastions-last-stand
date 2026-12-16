class_name Talents
extends RefCounted

## Pure functions over TalentTable. No state, no randomness and no autoloads.
## `ranks` maps a talent id to its rank, 0 to 5. Unknown ids and other ranks count as 0.

const PCT_PREFIX := "special_pct:"
const ADD_PREFIX := "special_add:"


## Returns stat -> summed integer value for one tower id, "wall" or "team".
## Stats that sum to zero are left out.
static func modifiers_for(tower_id: String, ranks: Dictionary) -> Dictionary:
	var mods := {}
	for talent_id: Variant in ranks:
		var rank := _valid_rank(talent_id, ranks[talent_id])
		if rank == 0:
			continue
		for effect: Dictionary in TalentTable.TALENTS[talent_id].effects:
			var weight: int = effect.towers.get(tower_id, 0)
			var value: int = effect.per_rank * rank * weight / 1000
			if value != 0:
				mods[effect.stat] = mods.get(effect.stat, 0) + value
	for stat: String in mods.keys():
		if mods[stat] == 0:
			mods.erase(stat)
	return mods


## Returns a copy of `special` with the "special_pct:" and "special_add:" modifiers applied.
## Scaling runs before adding. Scaling skips keys the tower lacks; adding creates them.
## Only integer values change.
static func apply_to_special(special: Dictionary, mods: Dictionary) -> Dictionary:
	var result := special.duplicate(true)
	for stat: String in mods:
		var key := stat.trim_prefix(PCT_PREFIX)
		if stat.begins_with(PCT_PREFIX) and result.get(key) is int:
			result[key] = result[key] * (1000 + mods[stat]) / 1000
	for stat: String in mods:
		var key := stat.trim_prefix(ADD_PREFIX)
		if not stat.begins_with(ADD_PREFIX) or mods[stat] == 0:
			continue
		if result.get(key, 0) is int:
			result[key] = result.get(key, 0) + mods[stat]
	return result


## Talent points needed to buy `rank`, or 0 when there is no such rank.
static func rank_cost(rank: int) -> int:
	if rank < 1 or rank > TalentTable.COSTS.size():
		return 0
	return TalentTable.COSTS[rank - 1]


## Talent points spent on every rank in `ranks`.
static func spent(ranks: Dictionary) -> int:
	var total := 0
	for talent_id: Variant in ranks:
		total += _cost_up_to(_valid_rank(talent_id, ranks[talent_id]))
	return total


## Talent points spent on talents of one school.
static func spent_in_school(ranks: Dictionary, school: String) -> int:
	var total := 0
	for talent_id: Variant in ranks:
		var rank := _valid_rank(talent_id, ranks[talent_id])
		if rank > 0 and TalentTable.TALENTS[talent_id].school == school:
			total += _cost_up_to(rank)
	return total


## Returns "light" or "dark", or "" for an unknown talent.
static func side_of(talent_id: String) -> String:
	if not TalentTable.TALENTS.has(talent_id):
		return ""
	return TalentTable.SCHOOLS[TalentTable.TALENTS[talent_id].school]


# Returns the rank as an int from 1 to 5, or 0 when the talent or the rank is not valid.
# Whole floats are accepted because ranks loaded from JSON arrive as floats.
static func _valid_rank(talent_id: Variant, rank: Variant) -> int:
	if not (talent_id is String and TalentTable.TALENTS.has(talent_id)):
		return 0
	if not (rank is int or (rank is float and rank == floorf(rank))):
		return 0
	if rank < 1 or rank > TalentTable.COSTS.size():
		return 0
	return int(rank)


static func _cost_up_to(rank: int) -> int:
	var total := 0
	for i in rank:
		total += TalentTable.COSTS[i]
	return total
