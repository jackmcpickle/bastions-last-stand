extends GutTest

## The skilled players of the test_campaign_skill_level_*.gd suites are repeatable.


func test_skilled_player_draws_the_same_build_order_from_the_same_seed() -> void:
	var first := CampaignSkilledPlayer.new(5, 42)

	var second := CampaignSkilledPlayer.new(5, 42)

	assert_eq(second.swaps, first.swaps)
	assert_eq(CampaignHarness.play(5, second, 7), CampaignHarness.play(5, first, 7))
