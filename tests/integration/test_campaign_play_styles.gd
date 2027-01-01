extends GutTest

## A level should suit more than one way to play. The test_campaign_skill*.gd suites cover
## players who leave the roads open; here players who wall a spiral round the shrine
## (CampaignWallBuilder) also win every level with the talents they have earned.

const LEVELS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
## Wins a level needs, and the most tries it gets, with room for the hardest level for walls
## (2), which wins about half. Sides and omens differ between tries.
const WINS := 2
const TRIES := 12


func test_walled_players_win_with_their_talents(number: int = use_parameters(LEVELS)) -> void:
	var won := 0
	for i in TRIES:
		var side: String = TalentTable.SIDES[i % 2]
		var run := CampaignHarness.play(
			number,
			CampaignWallBuilder.new(number, 7919 * i + number),
			1000 * number + i,
			CampaignHarness.skilled_talents(side, number),
			CampaignHarness.RANDOM_OMENS
		)
		won += int(run.won)
		if won == WINS:
			break

	assert_eq(won, WINS, "Level %d" % number)
