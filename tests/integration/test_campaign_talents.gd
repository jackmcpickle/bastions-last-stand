extends GutTest

## The campaign stays winnable with the Planner's build order, and still needs a defense,
## when either side takes every talent to the top rank.

const SEED := 12345


## Every talent of the side at the top rank.
func _maxed(side: String) -> BattleTalents:
	var ranks := {}
	for talent_id: String in TalentTable.TALENTS:
		if Talents.side_of(talent_id) == side:
			ranks[talent_id] = TalentTable.COSTS.size()
	return BattleTalents.of(side, ranks)


func test_run_wave_maxed_side_planner_wins_and_empty_board_loses() -> void:
	for side in TalentTable.SIDES:
		for number in range(1, 11):
			var empty := CampaignHarness.play_id("idle", number, SEED, _maxed(side))

			assert_false(empty.won, "%s level %d should require a defense" % [side, number])
		for number in [1, 5, 10]:
			var planner := CampaignHarness.play_id("planner", number, SEED, _maxed(side))

			assert_true(planner.won, "%s level %d lost a wave" % [side, number])


func test_run_wave_same_seed_and_loadout_gives_identical_results() -> void:
	var first := CampaignHarness.play_id("planner", 5, SEED, _maxed("dark"))

	var second := CampaignHarness.play_id("planner", 5, SEED, _maxed("dark"))

	assert_true(first.won, "the run is won")
	assert_eq(second, first, "shrine health, gold and kills")
