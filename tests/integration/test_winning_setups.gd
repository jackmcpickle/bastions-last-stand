extends GutTest

## Every campaign level can be won with 3 stars, by the saved setup that did it in the real
## game. When a balance change breaks one on purpose, save a new setup for that level.

const LEVELS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]


func test_setup_keeps_the_shrine_untouched(number: int = use_parameters(LEVELS)) -> void:
	var run := WinningSetup.replay(WinningSetup.read(number))

	assert_eq(run.refused, [], "Level %d allows every purchase" % number)
	assert_true(run.won, "Level %d is won" % number)
	assert_eq(run.shrine, run.shrine_max, "Level %d keeps its shrine whole" % number)
