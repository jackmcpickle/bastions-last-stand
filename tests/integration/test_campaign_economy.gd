extends GutTest

## Scripted strategies play whole campaign levels through CampaignHarness. The full matrix
## of strategies, levels and seeds is printed by tests/helpers/campaign_harness_cli.gd;
## this suite keeps a representative subset.

const SEED := CampaignHarness.SEED


func test_play_same_seed_and_strategy_gives_identical_results() -> void:
	var first := CampaignHarness.play_id("planner", 5, SEED)
	var second := CampaignHarness.play_id("planner", 5, SEED)

	assert_eq(second, first)


func test_play_reports_the_economy_of_every_round_played() -> void:
	var run := CampaignHarness.play_id("planner", 1, SEED)

	assert_true(run.won)
	assert_eq(run.unspent.size(), 10)
	assert_eq(run.round_end_gold.size(), 10)
	assert_eq(run.shrine_lost.size(), 10)
	var starting: int = CampaignHarness.CAMPAIGN.for_level(CampaignHarness.level(1)).starting_gold
	assert_eq(run.round_end_gold[-1], starting + run.gold_earned - run.gold_spent)
	assert_gt(run.gold_spent, 0)
	assert_gt(run.towers, 0)
	assert_gt(run.upgrades, 0)
	assert_gt(CampaignHarness.kill_share(run, 10), 0)


func test_realistic_talents_spend_three_points_per_earlier_level_without_maxing() -> void:
	assert_true(CampaignHarness.realistic_talents("light", 1).ranks.is_empty())
	for side: String in TalentTable.SIDES:
		for number in [2, 5, 10]:
			var talents := CampaignHarness.realistic_talents(side, number)
			var spent := 0
			for talent_id: String in talents.ranks:
				var rank: int = talents.ranks[talent_id]
				assert_eq(Talents.side_of(talent_id), side)
				assert_lte(rank, CampaignHarness.MAX_TALENT_RANK)
				for i in rank:
					spent += TalentTable.COSTS[i]
			assert_lte(spent, CampaignHarness.POINTS_PER_LEVEL * (number - 1))
			assert_gt(spent, CampaignHarness.POINTS_PER_LEVEL * (number - 1) - 5)


func test_play_idle_loses_levels_one_five_and_ten() -> void:
	for number in [1, 5, 10]:
		var run := CampaignHarness.play_id("idle", number, SEED)

		assert_false(run.won, "level %d" % number)
		assert_eq(run.towers, 0)
		assert_eq(run.gold_spent, 0)
