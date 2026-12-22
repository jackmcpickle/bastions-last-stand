extends GutTest

## How gold flows through whole campaign levels played by CampaignHarness: the harness
## itself, the Planner's unspent gold, the cost of spending late, and talent points.

const SEED := CampaignHarness.SEED
## Mean gold left unspent at the start of a round above which the economy is too generous.
const GENEROUS_UNSPENT := 250
## Share of the on-time campaign's shrine, in percent, that spending every round's gold a
## round late may keep at most.
const LATE_SHRINE_SHARE := 85

## The Planner with earned talents on every level, by side, played once for the suite and
## only read by the tests.
var _talented := {}
## The same without talents. Index 0 is level 1.
var _untalented: Array[Dictionary] = []


func before_all() -> void:
	for side: String in TalentTable.SIDES:
		_talented[side] = CampaignHarness.play_campaign_with_talents(side, SEED)
		_lock(_talented[side])
	for number in range(1, CampaignHarness.LEVELS + 1):
		_untalented.append(_planner(number))
	_lock(_untalented)


## A test that changed a shared run could hide a failure in another, so it logs an error.
func _lock(runs: Array[Dictionary]) -> void:
	for run in runs:
		run.make_read_only()
	runs.make_read_only()


func _planner(number: int, run_seed := SEED, talents: BattleTalents = null) -> Dictionary:
	return CampaignHarness.play_id("planner", number, run_seed, talents)


func _lagged_planner(number: int, talents: BattleTalents) -> Dictionary:
	return CampaignHarness.play_id("planner_lag", number, SEED, talents)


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
		var run := _untalented[number - 1]

		var unspent := CampaignHarness.mean_unspent(run)

		assert_lt(unspent, GENEROUS_UNSPENT, "level %d" % number)


func test_planner_with_earned_talents_kills_over_90_percent_of_enemy_health() -> void:
	var runs: Array[Dictionary] = _talented.light

	for number in [1, 5, 10]:
		var run: Dictionary = runs[number - 1]
		assert_gt(CampaignHarness.kill_share(run, 5), 90, "level %d by round 5" % number)
		assert_gt(CampaignHarness.kill_share(run, 10), 90, "level %d by round 10" % number)


func test_planner_spending_a_round_late_keeps_much_less_shrine_over_the_campaign() -> void:
	for side: String in TalentTable.SIDES:
		var on_time_total := 0
		var late_total := 0
		for on_time: Dictionary in _talented[side]:
			var talents := CampaignHarness.realistic_talents(side, on_time.points)

			var late := _lagged_planner(on_time.level, talents)

			assert_true(on_time.won, "%s level %d" % [side, on_time.level])
			on_time_total += on_time.shrine_pct
			late_total += late.shrine_pct
		assert_lt(late_total * 100, on_time_total * LATE_SHRINE_SHARE, side)


func test_planner_needs_earned_talents_to_win_from_level_three() -> void:
	for side: String in TalentTable.SIDES:
		for run: Dictionary in _talented[side]:
			var without := _untalented[run.level - 1]
			var label := "%s level %d" % [side, run.level]
			assert_true(run.won, label)
			assert_eq(without.won, run.level <= 2, label)
			assert_gte(run.shrine_pct, without.shrine_pct, label)


func test_talent_points_add_the_band_each_earlier_level_earned() -> void:
	var runs: Array[Dictionary] = _talented.light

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
