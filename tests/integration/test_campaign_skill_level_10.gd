extends GutTest

## Many skilled players drawn by CampaignSkilledPlayer, each with its own swaps in the
## Planner's build order. The game assumes a skilled player, and talents carry the later
## levels: with the talents a skilled player earns most runs win, without them almost
## none do. The full table comes from tests/helpers/campaign_montecarlo_cli.gd.
##
## Levels 4, 7 and 10 have a suite each, so scripts/run_gut.py can run them in parallel.

const LEVEL := 10


func test_skilled_players_with_earned_talents_win_most_runs() -> void:
	var wins := CampaignSkilledPlayer.wins(LEVEL, true)

	assert_gte(wins, CampaignSkilledPlayer.TALENTED_WINS, "level %d" % LEVEL)


func test_skilled_players_without_talents_almost_never_win() -> void:
	var wins := CampaignSkilledPlayer.wins(LEVEL, false)

	assert_lte(wins, CampaignSkilledPlayer.UNTALENTED_WINS, "level %d" % LEVEL)
