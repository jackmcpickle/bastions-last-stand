extends GutTest

## Talent table invariants and the pure modifier functions.

const TOWER_DIR := "res://resources/towers/"
const WALL_DIR := "res://resources/walls/"
## Every script that reads tower and wall specials in a fight
const COMBAT_PATHS: Array[String] = [
	"res://simulation/systems/combat.gd",
	"res://simulation/systems/siege_combat.gd",
	"res://simulation/systems/enemy_abilities.gd",
]

# talent, tower, rank, stat, expected value
const VALUE_ROWS: Array = [
	["purity_radiance", "frost", 0, "affinity_pct", 0],
	["purity_radiance", "frost", 1, "affinity_pct", 100],
	["purity_radiance", "frost", 5, "affinity_pct", 500],
	["purity_radiance", "support", 5, "affinity_pct", 500],
	["purity_radiance", "archer", 1, "affinity_pct", 50],
	["purity_radiance", "archer", 5, "affinity_pct", 250],
	["purity_radiance", "wall", 5, "affinity_pct", 0],
	["purity_hallowed_stone", "wall", 0, "hp_pct", 0],
	["purity_hallowed_stone", "wall", 5, "hp_pct", 500],
	["purity_hallowed_stone", "archer", 5, "hp_pct", 0],
	["purity_lightwells_grace", "team", 0, "shrine_hp_pct", 0],
	["purity_lightwells_grace", "team", 5, "shrine_hp_pct", 500],
	["purity_clarity", "frost", 0, "special_pct:slow_duration_ms", 0],
	["purity_clarity", "frost", 5, "special_pct:slow_duration_ms", 500],
	["purity_clarity", "wall", 1, "special_pct:tar_slow", 50],
	["purity_clarity", "wall", 5, "special_pct:tar_slow", 250],
	["purity_benediction", "support", 0, "special_pct:aura_damage_buff", 0],
	["purity_benediction", "support", 5, "special_pct:aura_damage_buff", 500],
	["purity_benediction", "wall", 1, "special_add:self_repair", 1],
	["purity_benediction", "wall", 5, "special_add:self_repair", 5],
	["purity_cleansing", "archer", 0, "special_add:armor_pen", 0],
	["purity_cleansing", "archer", 5, "special_add:armor_pen", 500],
	["purity_cleansing", "lightning", 5, "special_add:armor_pen", 500],
	["righteousness_smite", "cannon", 0, "affinity_pct", 0],
	["righteousness_smite", "cannon", 5, "affinity_pct", 500],
	["righteousness_smite", "lightning", 3, "affinity_pct", 300],
	["righteousness_smite", "frost", 5, "affinity_pct", 250],
	["righteousness_smite", "support", 5, "affinity_pct", 0],
	["righteousness_judgment", "archer", 0, "high_health_damage_pct", 0],
	["righteousness_judgment", "archer", 5, "high_health_damage_pct", 500],
	["righteousness_judgment", "cannon", 5, "high_health_damage_pct", 500],
	["righteousness_zeal", "archer", 0, "kill_haste_pct", 0],
	["righteousness_zeal", "archer", 5, "kill_haste_pct", 500],
	["righteousness_zeal", "flame", 5, "kill_haste_pct", 500],
	["righteousness_conviction", "archer", 0, "special_add:crit_chance", 0],
	["righteousness_conviction", "archer", 5, "special_add:crit_chance", 250],
	["righteousness_conviction", "lightning", 2, "special_add:crit_chance", 200],
	["righteousness_verdict", "cannon", 0, "secondary_hit_damage_pct", 0],
	["righteousness_verdict", "cannon", 1, "secondary_hit_damage_pct", 50],
	["righteousness_verdict", "cannon", 5, "secondary_hit_damage_pct", 250],
	["righteousness_verdict", "lightning", 5, "secondary_hit_damage_pct", 250],
	["righteousness_tithe", "team", 0, "bounty_pct", 0],
	["righteousness_tithe", "team", 5, "bounty_pct", 500],
	["righteousness_tithe", "archer", 5, "bounty_pct", 0],
	["nightmare_dread", "frost", 0, "affinity_pct", 0],
	["nightmare_dread", "frost", 5, "affinity_pct", 500],
	["nightmare_dread", "support", 5, "affinity_pct", 500],
	["nightmare_dread", "cannon", 5, "affinity_pct", 250],
	["nightmare_night_terrors", "frost", 0, "special_add:slow_damage_amp", 0],
	["nightmare_night_terrors", "frost", 5, "special_add:slow_damage_amp", 500],
	["nightmare_night_terrors", "support", 1, "special_add:mark_damage_amp", 50],
	["nightmare_night_terrors", "support", 5, "special_add:mark_damage_amp", 250],
	["nightmare_hex", "flame", 0, "special_add:armor_pen", 0],
	["nightmare_hex", "flame", 5, "special_add:armor_pen", 500],
	["nightmare_hex", "archer", 5, "special_add:armor_pen", 0],
	["nightmare_hex", "cannon", 5, "special_add:armor_pen", 500],
	["nightmare_paralysis", "lightning", 0, "special_add:stun_chance", 0],
	["nightmare_paralysis", "lightning", 5, "special_add:stun_chance", 250],
	["nightmare_paralysis", "wall", 5, "special_pct:stun_on_hit_ms", 500],
	["nightmare_haunting", "frost", 0, "status_spread_pct", 0],
	["nightmare_haunting", "frost", 5, "status_spread_pct", 500],
	["nightmare_haunting", "flame", 5, "status_spread_pct", 500],
	["nightmare_soul_siphon", "cannon", 0, "kill_charge_pct", 0],
	["nightmare_soul_siphon", "cannon", 5, "kill_charge_pct", 500],
	["nightmare_soul_siphon", "archer", 5, "kill_charge_pct", 500],
	["infernal_brand", "flame", 0, "affinity_pct", 0],
	["infernal_brand", "flame", 5, "affinity_pct", 500],
	["infernal_brand", "cannon", 5, "affinity_pct", 500],
	["infernal_brand", "archer", 5, "affinity_pct", 250],
	["infernal_conflagration", "flame", 0, "special_pct:burn_dps", 0],
	["infernal_conflagration", "flame", 5, "special_pct:burn_dps", 500],
	["infernal_conflagration", "cannon", 1, "special_add:burn_dps", 1000],
	["infernal_conflagration", "cannon", 5, "special_add:burn_dps", 5000],
	["infernal_cinders", "cannon", 0, "death_burst_pct", 0],
	["infernal_cinders", "cannon", 5, "death_burst_pct", 200],
	["infernal_cinders", "flame", 5, "death_burst_pct", 200],
	["infernal_furnace", "flame", 0, "ramp_haste_pct", 0],
	["infernal_furnace", "flame", 5, "ramp_haste_pct", 500],
	["infernal_furnace", "archer", 5, "ramp_haste_pct", 500],
	["infernal_blood_price", "cannon", 0, "damage_pct", 0],
	["infernal_blood_price", "cannon", 5, "damage_pct", 250],
	["infernal_blood_price", "wall", 1, "hp_pct", -100],
	["infernal_blood_price", "wall", 5, "hp_pct", -500],
	["infernal_pact", "team", 0, "upgrade_cost_pct", 0],
	["infernal_pact", "team", 5, "upgrade_cost_pct", -250],
	["infernal_pact", "team", 5, "shrine_hp_pct", -250],
]

const INVALID_RANKS: Array = [-1, 6, 100, "3", 2.5, null, true]

# rank, cost of buying that rank
const RANK_COSTS: Array = [[0, 0], [1, 1], [2, 2], [3, 3], [4, 4], [5, 5], [6, 0], [-1, 0]]

# ============================================
# Table values
# ============================================


func test_modifiers_for_returns_table_value(row: Array = use_parameters(VALUE_ROWS)) -> void:
	var talent: String = row[0]
	var tower: String = row[1]
	var rank: int = row[2]
	var stat: String = row[3]
	var expected: int = row[4]

	var mods := Talents.modifiers_for(tower, {talent: rank})

	assert_eq(mods.get(stat, 0), expected, "%s rank %d on %s: %s" % [talent, rank, tower, stat])


func test_value_rows_cover_every_talent_at_rank_zero_and_five() -> void:
	var seen := {}
	for row: Array in VALUE_ROWS:
		seen["%s:%d" % [row[0], row[2]]] = true

	for talent_id: String in TalentTable.TALENTS:
		assert_true(seen.has(talent_id + ":0"), talent_id + " has no rank 0 row")
		assert_true(seen.has(talent_id + ":5"), talent_id + " has no rank 5 row")


# ============================================
# Table invariants
# ============================================


func test_table_has_two_sides_with_two_schools_each() -> void:
	var per_side := {}
	for school: String in TalentTable.SCHOOLS:
		var side: String = TalentTable.SCHOOLS[school]
		per_side[side] = per_side.get(side, 0) + 1

	assert_eq(TalentTable.SIDES, ["light", "dark"])
	assert_eq(TalentTable.SCHOOLS.size(), 4)
	assert_eq(per_side, {"light": 2, "dark": 2})


func test_each_school_has_six_talents() -> void:
	var per_school := {}
	for talent_id: String in TalentTable.TALENTS:
		var school: String = TalentTable.TALENTS[talent_id].school
		per_school[school] = per_school.get(school, 0) + 1

	assert_eq(TalentTable.TALENTS.size(), 24)
	assert_eq(per_school, {"purity": 6, "righteousness": 6, "nightmare": 6, "infernal": 6})


func test_talent_ids_carry_their_school_and_names_are_unique() -> void:
	var names := {}
	for talent_id: String in TalentTable.TALENTS:
		var talent: Dictionary = TalentTable.TALENTS[talent_id]
		assert_true(talent_id.begins_with(talent.school + "_"), talent_id + " lacks school prefix")
		assert_false(names.has(talent.name), "duplicate talent name " + talent.name)
		names[talent.name] = true

	assert_eq(names.size(), 24)


func test_costs_has_five_strictly_rising_entries() -> void:
	assert_eq(TalentTable.COSTS.size(), 5)
	for i in range(1, TalentTable.COSTS.size()):
		assert_gt(TalentTable.COSTS[i], TalentTable.COSTS[i - 1], "cost of rank %d" % (i + 1))
	assert_gt(TalentTable.COSTS[0], 0)


func test_stat_vocabulary_is_closed_and_fully_used() -> void:
	var used := {}
	for talent_id: String in TalentTable.TALENTS:
		for effect: Dictionary in TalentTable.TALENTS[talent_id].effects:
			assert_has(TalentTable.STATS, effect.stat, talent_id + " uses an unknown stat")
			assert_ne(effect.per_rank, 0, talent_id + " has an effect that does nothing")
			used[effect.stat] = true

	for stat: String in TalentTable.STATS:
		assert_true(used.has(stat), stat + " is in STATS but no talent uses it")


func test_every_talent_weights_two_targets_differently_or_is_team_only() -> void:
	var targets := _shipped_target_ids()
	for talent_id: String in TalentTable.TALENTS:
		var talent: Dictionary = TalentTable.TALENTS[talent_id]
		var totals := _total_weights(talent)
		if talent.get("team_only", false):
			assert_eq(totals.keys(), ["team"], talent_id + " is team-only")
			continue
		var distinct := {}
		for target: String in targets:
			distinct[totals.get(target, 0)] = true
		assert_gt(distinct.size(), 1, talent_id + " treats every target the same")
		assert_does_not_have(totals, "team", talent_id + " must be marked team_only")


func test_every_weighted_target_exists_in_shipped_data() -> void:
	var targets := _shipped_target_ids()

	assert_eq(targets.size(), 8, "six towers, the wall and the team")
	for talent_id: String in TalentTable.TALENTS:
		for effect: Dictionary in TalentTable.TALENTS[talent_id].effects:
			assert_gt(effect.towers.size(), 0, talent_id + " has an effect with no targets")
			for target: String in effect.towers:
				assert_has(targets, target, talent_id + " weights an unknown target")
				assert_ne(effect.towers[target], 0, talent_id + " has a zero weight")


func test_every_special_key_is_shipped_on_its_tower_or_read_by_combat() -> void:
	var combat_source := ""
	for path in COMBAT_PATHS:
		combat_source += FileAccess.get_file_as_string(path)
	var shipped := _shipped_special_keys()
	var checked := 0

	for talent_id: String in TalentTable.TALENTS:
		for effect: Dictionary in TalentTable.TALENTS[talent_id].effects:
			var stat: String = effect.stat
			if not stat.begins_with("special_"):
				continue
			var key := stat.get_slice(":", 1)
			for target: String in effect.towers:
				var on_tower: bool = shipped.get(target, {}).has(key)
				var in_combat := combat_source.contains('"%s"' % key)
				assert_true(on_tower or in_combat, "%s: %s has no %s" % [talent_id, target, key])
				checked += 1

	assert_gt(checked, 0)


# ============================================
# modifiers_for()
# ============================================


func test_modifiers_for_sums_across_talents() -> void:
	var ranks := {"infernal_brand": 2, "infernal_blood_price": 3, "nightmare_dread": 4}

	var mods := Talents.modifiers_for("cannon", ranks)

	assert_eq(mods, {"affinity_pct": 200 + 200, "damage_pct": 150})


func test_modifiers_for_keeps_stats_separate_per_target() -> void:
	var ranks := {"purity_hallowed_stone": 5, "infernal_blood_price": 2}

	assert_eq(Talents.modifiers_for("wall", ranks), {"hp_pct": 500 - 200})
	assert_eq(Talents.modifiers_for("archer", ranks), {"damage_pct": 100})


func test_modifiers_for_returns_empty_for_no_ranks() -> void:
	assert_eq(Talents.modifiers_for("archer", {}), {})
	assert_eq(Talents.modifiers_for("team", {}), {})


func test_modifiers_for_omits_zero_values() -> void:
	assert_eq(Talents.modifiers_for("frost", {"purity_radiance": 0}), {})
	assert_eq(Talents.modifiers_for("archer", {"infernal_blood_price": 5}).has("hp_pct"), false)


func test_modifiers_for_ignores_unknown_talents_and_towers() -> void:
	var ranks := {"not_a_talent": 5, 7: 3, "purity_radiance": 1}

	assert_eq(Talents.modifiers_for("frost", ranks), {"affinity_pct": 100})
	assert_eq(Talents.modifiers_for("trebuchet", ranks), {})
	assert_eq(Talents.modifiers_for("", ranks), {})


func test_modifiers_for_ignores_invalid_rank(rank: Variant = use_parameters(INVALID_RANKS)) -> void:
	var mods := Talents.modifiers_for("frost", {"purity_radiance": rank, "nightmare_dread": 1})

	assert_eq(mods, {"affinity_pct": 100})


func test_modifiers_for_accepts_whole_float_ranks_from_json() -> void:
	assert_eq(Talents.modifiers_for("frost", {"purity_radiance": 2.0}), {"affinity_pct": 200})


func test_modifiers_for_does_not_mutate_ranks() -> void:
	var ranks := {"purity_radiance": 3, "bogus": 9}

	Talents.modifiers_for("frost", ranks)

	assert_eq(ranks, {"purity_radiance": 3, "bogus": 9})


# ============================================
# apply_to_special()
# ============================================


func test_apply_to_special_scales_percent_stats_in_integers() -> void:
	var special := {"slow": 400, "slow_duration_ms": 2500}

	var result := Talents.apply_to_special(special, {"special_pct:slow_duration_ms": 300})

	assert_eq(result, {"slow": 400, "slow_duration_ms": 3250})


func test_apply_to_special_scales_down_with_negative_percent() -> void:
	var result := Talents.apply_to_special({"burn_dps": 10000}, {"special_pct:burn_dps": -250})

	assert_eq(result, {"burn_dps": 7500})


func test_apply_to_special_adds_to_existing_key() -> void:
	var result := Talents.apply_to_special({"crit_chance": 500}, {"special_add:crit_chance": 200})

	assert_eq(result, {"crit_chance": 700})


func test_apply_to_special_add_creates_a_missing_key() -> void:
	var result := Talents.apply_to_special({}, {"special_add:armor_pen": 300})

	assert_eq(result, {"armor_pen": 300})


func test_apply_to_special_leaves_absent_percent_keys_absent() -> void:
	var result := Talents.apply_to_special({"chain": 4}, {"special_pct:burn_dps": 500})

	assert_eq(result, {"chain": 4})


func test_apply_to_special_scales_before_adding() -> void:
	var mods := {"special_add:burn_dps": 1000, "special_pct:burn_dps": 500}

	var result := Talents.apply_to_special({"burn_dps": 10000}, mods)

	assert_eq(result, {"burn_dps": 16000})


func test_apply_to_special_ignores_other_stats_and_non_integer_values() -> void:
	var special := {"beam": true, "chain_range": 2.5}
	var mods := {
		"affinity_pct": 500,
		"hp_pct": 100,
		"special_pct:beam": 500,
		"special_add:chain_range": 2,
		"special_add:crit_chance": 0,
	}

	var result := Talents.apply_to_special(special, mods)

	assert_eq(result, {"beam": true, "chain_range": 2.5})


func test_apply_to_special_does_not_mutate_its_inputs() -> void:
	var special := {"burn_dps": 10000, "burn_duration_ms": 4000}
	var mods := {"special_pct:burn_dps": 500, "special_add:armor_pen": 100}

	var result := Talents.apply_to_special(special, mods)
	result["burn_duration_ms"] = 1

	assert_eq(special, {"burn_dps": 10000, "burn_duration_ms": 4000})
	assert_eq(mods, {"special_pct:burn_dps": 500, "special_add:armor_pen": 100})


func test_apply_to_special_with_table_modifiers_changes_shipped_frost() -> void:
	var frost: TowerData = load(TOWER_DIR + "frost_tower.tres")
	var mods := Talents.modifiers_for("frost", {"purity_clarity": 2, "nightmare_night_terrors": 1})

	var result := Talents.apply_to_special(frost.special, mods)

	assert_eq(result, {"slow": 400, "slow_duration_ms": 3000, "slow_damage_amp": 100})


# ============================================
# Costs and sides
# ============================================


func test_rank_cost_returns_cost_of_that_rank(row: Array = use_parameters(RANK_COSTS)) -> void:
	assert_eq(Talents.rank_cost(row[0]), row[1])


func test_spent_sums_every_bought_rank() -> void:
	assert_eq(Talents.spent({}), 0)
	assert_eq(Talents.spent({"purity_radiance": 1}), 1)
	assert_eq(Talents.spent({"purity_radiance": 3}), 1 + 2 + 3)
	assert_eq(Talents.spent({"purity_radiance": 5, "infernal_pact": 2}), 15 + 3)


func test_spent_ignores_unknown_talents_and_invalid_ranks() -> void:
	var ranks := {"not_a_talent": 5, "purity_radiance": 9, "purity_clarity": -2, "infernal_pact": 1}

	assert_eq(Talents.spent(ranks), 1)


func test_spent_in_school_counts_only_that_school() -> void:
	var ranks := {"purity_radiance": 2, "purity_clarity": 1, "righteousness_smite": 5}

	assert_eq(Talents.spent_in_school(ranks, "purity"), 3 + 1)
	assert_eq(Talents.spent_in_school(ranks, "righteousness"), 15)
	assert_eq(Talents.spent_in_school(ranks, "nightmare"), 0)
	assert_eq(Talents.spent_in_school(ranks, "not_a_school"), 0)


func test_side_of_returns_the_side_of_the_talents_school() -> void:
	assert_eq(Talents.side_of("purity_radiance"), "light")
	assert_eq(Talents.side_of("righteousness_tithe"), "light")
	assert_eq(Talents.side_of("nightmare_hex"), "dark")
	assert_eq(Talents.side_of("infernal_pact"), "dark")
	assert_eq(Talents.side_of("not_a_talent"), "")


# ============================================
# Helpers
# ============================================


func _total_weights(talent: Dictionary) -> Dictionary:
	var totals := {}
	for effect: Dictionary in talent.effects:
		for target: String in effect.towers:
			totals[target] = totals.get(target, 0) + effect.towers[target]
	return totals


func _shipped_resources(dir_path: String) -> Array[Resource]:
	var found: Array[Resource] = []
	for file_name in DirAccess.get_files_at(dir_path):
		if file_name.ends_with(".tres"):
			found.append(load(dir_path + file_name))
	return found


func _shipped_target_ids() -> Array[String]:
	var ids: Array[String] = ["team"]
	for data in _shipped_resources(TOWER_DIR) + _shipped_resources(WALL_DIR):
		ids.append(data.id)
	return ids


# target id -> set of special keys on the base resource or any upgrade tier
func _shipped_special_keys() -> Dictionary:
	var keys := {}
	for data in _shipped_resources(TOWER_DIR) + _shipped_resources(WALL_DIR):
		var found: Dictionary = data.special.duplicate()
		for upgrade in data.upgrades:
			found.merge(upgrade.special)
		keys[data.id] = found
	return keys
