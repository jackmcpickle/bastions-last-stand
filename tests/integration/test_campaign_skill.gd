extends GutTest

## Many skilled players drawn by CampaignSkilledPlayer, each with its own swaps in the
## Planner's build order. The game assumes a skilled player, and talents carry the later
## levels: with the talents a skilled player earns most runs win, without them almost
## none do. The full table comes from tests/helpers/campaign_montecarlo_cli.gd.

const LEVELS: Array[int] = [4, 7, 10]
const RUNS := 20
## Wins out of RUNS a level must reach with a skilled player's talents.
const TALENTED_WINS := 12
## Wins out of RUNS a level may reach without talents.
const UNTALENTED_WINS := 2


func _wins(number: int, talented: bool) -> int:
	var wins := 0
	for i in RUNS:
		var player := CampaignSkilledPlayer.new(number, 7919 * i + number)
		var side: String = TalentTable.SIDES[i % 2]
		var talents := CampaignHarness.skilled_talents(side, number) if talented else null
		wins += int(CampaignHarness.play(number, player, 1000 * number + i, talents).won)
	return wins


func test_skilled_players_with_earned_talents_win_most_late_levels() -> void:
	for number in LEVELS:
		var wins := _wins(number, true)

		assert_gte(wins, TALENTED_WINS, "level %d" % number)


func test_skilled_players_without_talents_almost_never_win_late_levels() -> void:
	for number in LEVELS:
		var wins := _wins(number, false)

		assert_lte(wins, UNTALENTED_WINS, "level %d" % number)


func test_skilled_player_draws_the_same_build_order_from_the_same_seed() -> void:
	var first := CampaignSkilledPlayer.new(5, 42)

	var second := CampaignSkilledPlayer.new(5, 42)

	assert_eq(second.swaps, first.swaps)
	assert_eq(CampaignHarness.play(5, second, 7), CampaignHarness.play(5, first, 7))
