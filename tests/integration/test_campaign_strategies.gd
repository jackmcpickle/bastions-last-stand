extends GutTest

## Who wins which campaign level, played whole by CampaignHarness on seed 12345.
## The full matrix over five seeds is printed by tests/helpers/campaign_harness_cli.gd.

const SEED := CampaignHarness.SEED
const LEVELS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]

## The Planner on every level, played once for the suite and only read by the tests.
var _planner: Array[Dictionary] = []


func _play(strategy_id: String, number: int) -> Dictionary:
	return CampaignHarness.play_id(strategy_id, number, SEED)


func before_all() -> void:
	for number in LEVELS:
		_planner.append(_play("planner", number))


func test_idle_loses_levels_one_five_and_ten() -> void:
	for number in [1, 5, 10]:
		var run := _play("idle", number)

		assert_false(run.won, "level %d" % number)


func test_hoarder_loses_levels_one_five_and_ten() -> void:
	for number in [1, 5, 10]:
		var run := _play("hoarder", number)

		assert_false(run.won, "level %d" % number)
		assert_eq(run.towers, 1)


func test_spammer_wins_levels_one_to_three() -> void:
	for number in [1, 2, 3]:
		var run := _play("spammer", number)

		assert_true(run.won, "level %d" % number)


func test_spammer_loses_levels_five_and_ten_from_round_five_on() -> void:
	for number in [5, 10]:
		var run := _play("spammer", number)

		assert_false(run.won, "level %d" % number)
		assert_gte(run.lost_round, 5, "level %d" % number)
		assert_eq(run.upgrades, 0)


func test_mazer_wins_level_two_and_loses_level_ten() -> void:
	var early := _play("mazer", 2)
	var late := _play("mazer", 10)

	assert_true(early.won)
	assert_false(late.won)
	assert_gt(early.walls, 0)


func test_upgrader_loses_level_ten() -> void:
	var run := _play("upgrader", 10)

	assert_false(run.won)


func test_planner_wins_every_level_and_keeps_30_to_90_percent_on_most() -> void:
	var runs := _planner

	var in_band := 0
	for run in runs:
		assert_true(run.won, "level %d" % run.level)
		in_band += int(run.shrine_pct >= 30 and run.shrine_pct <= 90)

	assert_gte(in_band, 8)


func test_planner_ends_lower_on_the_last_three_levels_than_the_first_three() -> void:
	var runs := _planner

	var first: int = runs[0].shrine_pct + runs[1].shrine_pct + runs[2].shrine_pct
	var last: int = runs[7].shrine_pct + runs[8].shrine_pct + runs[9].shrine_pct

	assert_lt(last, first)


func test_planner_loses_no_more_shrine_in_rounds_1_to_5_than_in_rounds_6_to_10() -> void:
	var runs := _planner

	for run in runs:
		var lost: Array = run.shrine_lost
		var early := 0
		var late := 0
		for i in lost.size():
			if i < 5:
				early += lost[i]
			else:
				late += lost[i]
		assert_true(late >= early, "level %d: %d early, %d late" % [run.level, early, late])
