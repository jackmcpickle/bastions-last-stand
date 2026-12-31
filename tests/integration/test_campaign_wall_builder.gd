extends GutTest

## Players who wall a spiral around the shrine (CampaignWallBuilder). Walls may help, but
## they must not replace the talents that carry the later levels.

## The most of CampaignSkilledPlayer.RUNS that walls may win without talents, by level: a
## little above what they win now. Levels 6 and 7 have test_campaign_wall_builder_middle.gd.
const LIMITS := {5: 3, 8: 3, 9: 3, 10: 3}


func test_walls_do_not_win_late_levels_without_talents() -> void:
	for number: int in LIMITS:
		var won := CampaignWallBuilder.untalented_wins(number)
		assert_lte(won, LIMITS[number], "level %d" % number)


func test_the_spiral_makes_walkers_go_the_long_way_round() -> void:
	var state := CampaignHarness.new_state(3, 1)
	state.gold = 5000
	var gate: Vector2i = state.map_data.spawn_points[0]
	var direct := state.pathfinding.get_path(gate).size()
	var player := CampaignWallBuilder.new(3, 1)

	player.build(state, 1)

	assert_gt(player.walls_built, 20)
	assert_gt(state.pathfinding.get_path(gate).size(), direct + 10, "an open but longer road")


func test_draws_the_same_order_as_the_player_without_walls() -> void:
	var plain := CampaignSkilledPlayer.new(5, 42)
	var walls := CampaignWallBuilder.new(5, 42)

	assert_eq(walls.swaps, plain.swaps)
	assert_eq(walls.lagged, plain.lagged)
