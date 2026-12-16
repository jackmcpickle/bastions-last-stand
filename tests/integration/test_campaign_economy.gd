extends GutTest

## How gold flows through whole campaign levels played by CampaignHarness: the harness
## itself, the Planner's unspent gold, the cost of spending late, and talent points.

const SEED := CampaignHarness.SEED
const OTHER_SEED := 7
## Mean gold left unspent at the start of a round above which the economy is too generous.
const GENEROUS_UNSPENT := 250


func _planner(number: int, run_seed := SEED, talents: BattleTalents = null) -> Dictionary:
	return CampaignHarness.play_id("planner", number, run_seed, talents)


func _lagged_planner(number: int) -> Dictionary:
	return CampaignHarness.play_id("planner_lag", number, SEED)


func _starting_gold(number: int) -> int:
	return CampaignHarness.CAMPAIGN.for_level(CampaignHarness.level(number)).starting_gold


func _points_spent(talents: BattleTalents) -> int:
	var spent := 0
	for talent_id: String in talents.ranks:
		for i in talents.ranks[talent_id]:
			spent += TalentTable.COSTS[i]
	return spent


func test_play_same_seed_and_strategy_gives_identical_results() -> void:
	var first := _planner(5)

	var second := _planner(5)

	assert_eq(second, first)


func test_play_final_gold_is_starting_gold_plus_earned_minus_spent() -> void:
	var run := _planner(1)

	var final_gold: int = run.round_end_gold[-1]

	assert_eq(final_gold, _starting_gold(1) + run.gold_earned - run.gold_spent)
	assert_eq(run.unspent.size(), 10)
	assert_eq(run.shrine_lost.size(), 10)


func test_planner_leaves_under_250_gold_unspent_per_round_on_levels_one_five_and_ten() -> void:
	for number in [1, 5, 10]:
		var run := _planner(number)

		var unspent := CampaignHarness.mean_unspent(run)

		assert_lt(unspent, GENEROUS_UNSPENT, "level %d" % number)


func test_planner_kills_over_90_percent_of_enemy_health_by_round_5_and_round_10() -> void:
	for number in [1, 5, 10]:
		var run := _planner(number)

		assert_gt(CampaignHarness.kill_share(run, 5), 90, "level %d by round 5" % number)
		assert_gt(CampaignHarness.kill_share(run, 10), 90, "level %d by round 10" % number)


func test_planner_spending_one_round_late_loses_levels_the_planner_wins() -> void:
	for number in [2, 5, 10]:
		var on_time := _planner(number)

		var late := _lagged_planner(number)

		assert_true(on_time.won, "level %d on time" % number)
		assert_false(late.won, "level %d one round late" % number)


func test_planner_with_realistic_talents_wins_with_more_shrine_on_levels_five_and_ten() -> void:
	for run_seed in [SEED, OTHER_SEED]:
		for number in [5, 10]:
			var without := _planner(number, run_seed)
			for side: String in TalentTable.SIDES:
				var talents := CampaignHarness.realistic_talents(side, number)

				var with_talents := _planner(number, run_seed, talents)

				var label := "%s level %d seed %d" % [side, number, run_seed]
				assert_true(with_talents.won, label)
				assert_gte(with_talents.shrine_pct, without.shrine_pct, label)


func test_realistic_talents_hold_none_on_level_one() -> void:
	var talents := CampaignHarness.realistic_talents("light", 1)

	assert_true(talents.ranks.is_empty())


func test_realistic_talents_spend_most_of_three_points_per_earlier_level_without_maxing() -> void:
	for side: String in TalentTable.SIDES:
		for number in [2, 5, 10]:
			var available: int = CampaignHarness.POINTS_PER_LEVEL * (number - 1)

			var talents := CampaignHarness.realistic_talents(side, number)

			assert_between(_points_spent(talents), available - 4, available)
			for talent_id: String in talents.ranks:
				assert_eq(Talents.side_of(talent_id), side)
				assert_lte(talents.ranks[talent_id], CampaignHarness.MAX_TALENT_RANK)
