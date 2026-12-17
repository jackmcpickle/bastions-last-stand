extends GutTest

## BattleTalents percent scaling at its edges: no talent, the smallest step, and the
## floors for values and structure health.

var _talents: BattleTalents


func before_each() -> void:
	_talents = BattleTalents.new()


func after_each() -> void:
	_talents = null


func test_team_scaled_without_the_stat_leaves_the_value_alone() -> void:
	_talents = BattleTalents.of("light", {})

	var value := _talents.team_scaled(1000, "bounty_pct")

	assert_eq(value, 1000)


func test_team_scaled_with_a_ranked_team_talent_raises_the_value() -> void:
	_talents = BattleTalents.of("light", {"righteousness_tithe": 1})

	var value := _talents.team_scaled(1000, "bounty_pct")

	assert_eq(value, 1100, "rank one of Tithe adds 10%")


func test_scaled_by_the_smallest_step_changes_the_value() -> void:
	var value := BattleTalents.scaled(1000, 1)

	assert_eq(value, 1001)


func test_scaled_down_by_the_whole_value_floors_at_zero() -> void:
	var value := BattleTalents.scaled(10, -1000)

	assert_eq(value, 0)


func test_scaled_hp_without_a_talent_keeps_the_base_health() -> void:
	var hp := BattleTalents.scaled_hp(1000, {})

	assert_eq(hp, 1000)


func test_scaled_hp_of_a_one_health_structure_stays_at_one() -> void:
	var hp := BattleTalents.scaled_hp(1, {})

	assert_eq(hp, 1)


func test_scaled_hp_cut_below_one_floors_at_one() -> void:
	var hp := BattleTalents.scaled_hp(10, {"hp_pct": -1000})

	assert_eq(hp, 1)
