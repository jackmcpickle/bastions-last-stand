extends GutTest

## How gold flows through whole campaign levels played by CampaignHarness: the harness
## itself, the Planner's unspent gold, the cost of spending late, and talent points.

const SEED := CampaignHarness.SEED
## Mean gold left unspent at the start of a round above which the economy is too generous.
const GENEROUS_UNSPENT := 250
## Early levels give only a few points, so one level may dip a little below the
## talent-free run; no level may fall far behind, and the campaign total must rise.
const TALENT_DIP_ALLOWED := 12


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


func test_planner_spending_a_round_late_wins_early_levels_and_loses_mid_ones() -> void:
	for number in [1, 2, 5, 6, 9]:
		var on_time := _planner(number)

		var late := _lagged_planner(number)

		assert_true(on_time.won, "level %d on time" % number)
		assert_eq(late.won, number <= 2, "level %d one round late" % number)
		assert_lt(late.shrine_pct, on_time.shrine_pct, "level %d one round late" % number)


func test_planner_with_talents_from_earned_bands_wins_every_level_with_more_shrine() -> void:
	var without: Array[int] = []
	for number in range(1, CampaignHarness.LEVELS + 1):
		without.append(_planner(number).shrine_pct)

	for side: String in TalentTable.SIDES:
		var talented := CampaignHarness.play_campaign_with_talents(side, SEED)

		var with_total := 0
		for run in talented:
			var label := "%s level %d" % [side, run.level]
			assert_true(run.won, label)
			assert_gte(run.shrine_pct, without[run.level - 1] - TALENT_DIP_ALLOWED, label)
			with_total += run.shrine_pct
		assert_gt(with_total, without.reduce(func(a: int, b: int) -> int: return a + b), side)


func test_talent_points_add_the_band_each_earlier_level_earned() -> void:
	var runs := CampaignHarness.play_campaign_with_talents("light", SEED)

	assert_eq(runs[0].points, 0, "level 1 has no talents")
	for i in range(1, runs.size()):
		var earned := TalentProgress.band(runs[i - 1].shrine, runs[i - 1].shrine_max)
		assert_eq(runs[i].points, runs[i - 1].points + earned, "level %d" % (i + 1))


func test_realistic_talents_spend_most_points_on_one_side_without_maxing() -> void:
	for side: String in TalentTable.SIDES:
		for points in [0, 5, 13, 27]:
			var talents := CampaignHarness.realistic_talents(side, points)

			assert_between(_points_spent(talents), maxi(points - 4, 0), points)
			for talent_id: String in talents.ranks:
				assert_eq(Talents.side_of(talent_id), side)
				assert_lte(talents.ranks[talent_id], CampaignHarness.MAX_TALENT_RANK)
