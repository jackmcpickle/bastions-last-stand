extends GutTest

## The same players as test_campaign_guide_open.gd, who also wall a ring round the castle, win
## every level too. A level should suit more than one way to play.

const LEVELS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
const WINS := 2
const TRIES := 12


func test_sensible_walled_play_wins(number: int = use_parameters(LEVELS)) -> void:
	assert_eq(CampaignGuidePlayer.wins(number, true, WINS, TRIES), WINS, "Level %d" % number)
