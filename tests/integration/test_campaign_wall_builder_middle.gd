extends GutTest

## Walls without talents on levels 6 and 7, where they still win up to about half of the
## runs. A suite of its own, so scripts/run_gut.py can run it beside
## test_campaign_wall_builder.gd.

const LIMITS := {6: 12, 7: 14}


func test_walls_without_talents_do_not_win_most_runs_on_levels_six_and_seven() -> void:
	for number: int in LIMITS:
		var won := CampaignWallBuilder.untalented_wins(number)
		gut.p("level %d: %d wins" % [number, won])
		assert_lte(won, LIMITS[number], "level %d" % number)
