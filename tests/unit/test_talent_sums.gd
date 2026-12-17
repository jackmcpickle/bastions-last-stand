extends GutTest

## How Talents sums effects: unlisted targets, stats that cancel out and invalid ranks.


func test_modifiers_for_unlisted_tower_gets_nothing_from_a_large_effect() -> void:
	# Conflagration adds 1000 burn_dps to cannons only; an archer is not listed.
	var mods := Talents.modifiers_for("archer", {"infernal_conflagration": 1})

	assert_eq(mods, {})


func test_modifiers_for_drops_a_stat_whose_talents_cancel_out() -> void:
	# Lightwell's Grace +100 shrine health and two ranks of Pact -100 sum to zero.
	var ranks := {"purity_lightwells_grace": 1, "infernal_pact": 2}

	var mods := Talents.modifiers_for("team", ranks)

	assert_eq(mods, {"upgrade_cost_pct": -100})


func test_spent_in_school_ignores_unknown_talents_and_rank_zero() -> void:
	var ranks := {"not_a_talent": 3, "purity_radiance": 0, "purity_clarity": 2}

	assert_eq(Talents.spent_in_school(ranks, "purity"), 3)
