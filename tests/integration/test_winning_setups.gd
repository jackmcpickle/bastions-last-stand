extends GutTest

## Replays one example build per campaign level that won with 3 stars in the real game. The
## builds are not the best or only ones: when a balance change breaks one on purpose, save any
## other build that wins. test_campaign_play_styles.gd covers different ways to play.

const LEVELS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]


func test_setup_keeps_the_shrine_untouched(number: int = use_parameters(LEVELS)) -> void:
	var run := WinningSetup.replay(WinningSetup.read(number))

	assert_eq(run.refused, [], "Level %d allows every purchase" % number)
	assert_true(run.won, "Level %d is won" % number)
	assert_eq(run.shrine, run.shrine_max, "Level %d keeps its shrine whole" % number)
