extends GutTest

## Players who follow the habits of CampaignGuidePlayer and leave the roads open win every
## level. It is a guide and not a fixed build: the player finds its own tiles and upgrades, so
## a balance change should only fail here when it makes sensible play lose.

const LEVELS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
## A level needs WINS out of at most TRIES. Most levels get there in two or three.
const WINS := 2
const TRIES := 12


func test_sensible_open_play_wins(number: int = use_parameters(LEVELS)) -> void:
	assert_eq(CampaignGuidePlayer.wins(number, false, WINS, TRIES), WINS, "Level %d" % number)
