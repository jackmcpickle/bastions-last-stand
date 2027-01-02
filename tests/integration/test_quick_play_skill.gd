extends GutTest

## Quick play is a hard siege with omens. Its own talents come too late for the first waves and
## the ones bought in the campaign never count, so a skilled player has to be able to hold
## these without any, and a careless one should not.

const QUICK_PLAY := 0


func test_skilled_players_win_most_runs_without_talents() -> void:
	var wins := CampaignSkilledPlayer.wins(QUICK_PLAY, false, CampaignHarness.RANDOM_OMENS)

	assert_gte(wins, CampaignSkilledPlayer.TALENTED_WINS)


func test_cheap_or_careless_play_loses() -> void:
	for strategy: String in ["idle", "hoarder", "spammer"]:
		assert_false(CampaignHarness.play_id(strategy, QUICK_PLAY).won, strategy)
