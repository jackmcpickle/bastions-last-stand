extends GutTest

## Who wins which campaign level, played whole by CampaignHarness on seed 12345.
## The full matrix over five seeds is printed by tests/helpers/campaign_harness_cli.gd.

const SEED := CampaignHarness.SEED
const LEVELS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]

## The Planner without talents on every level, played once for the suite and only read by
## the tests.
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


func test_spammer_wins_the_first_chapter_and_loses_level_four() -> void:
	for number in [1, 2, 3, 4]:
		var run := _play("spammer", number)

		assert_eq(run.won, number <= 3, "level %d" % number)


func test_spammer_loses_levels_five_and_ten_from_round_four_on() -> void:
	for number in [5, 10]:
		var run := _play("spammer", number)

		assert_false(run.won, "level %d" % number)
		assert_gte(run.lost_round, 4, "level %d" % number)
		assert_eq(run.upgrades, 0)


func test_mazer_builds_its_walls_and_loses_levels_two_and_ten() -> void:
	for number in [2, 10]:
		var run := _play("mazer", number)

		assert_false(run.won, "level %d" % number)
		assert_gt(run.walls, 0, "level %d" % number)


func test_upgrader_loses_level_ten() -> void:
	var run := _play("upgrader", 10)

	assert_false(run.won)


## Level 3 can go either way without talents, so it is left out.
func test_planner_without_talents_wins_levels_one_and_two_and_loses_from_level_four() -> void:
	var runs := _planner

	for run in runs:
		if run.level != 3:
			assert_eq(run.won, run.level <= 2, "level %d" % run.level)


func test_planner_with_earned_talents_loses_more_shrine_late_than_early_on_most_levels() -> void:
	for side: String in TalentTable.SIDES:
		var runs := CampaignHarness.play_campaign_with_talents(side, SEED)

		var back_loaded := 0
		for run in runs:
			var lost: Array = run.shrine_lost
			var early := 0
			var late := 0
			for i in lost.size():
				if i < 5:
					early += lost[i]
				else:
					late += lost[i]
			back_loaded += int(late >= early)
		# Levels 1, 2 and 4 cost this player a little of the shrine, whenever it falls.
		assert_gte(back_loaded, 7, side)
