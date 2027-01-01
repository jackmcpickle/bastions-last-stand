extends GutTest

## The habits CampaignGuidePlayer plays by, checked on every level with plenty of gold. They
## hold on any map and name no tiles.

const LEVELS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]


func _built(number: int, walled: bool, player_seed := 1) -> GameState:
	var state := CampaignHarness.new_state(number, 1)
	state.gold = 4000
	CampaignGuidePlayer.new(player_seed, walled).build(state, 1)
	return state


func test_every_gate_keeps_an_open_road(number: int = use_parameters(LEVELS)) -> void:
	for walled: bool in [false, true]:
		var state := _built(number, walled)

		for gate in state.map_data.spawn_points:
			var spot := "level %d, walled %s, gate %s" % [number, walled, gate]
			assert_true(state.pathfinding.has_valid_path(gate), spot)


func test_it_builds_every_kind_the_level_offers(number: int = use_parameters(LEVELS)) -> void:
	var state := _built(number, false)
	var kinds := {}
	for tower in state.towers:
		kinds[tower.id] = true

	for id: String in state.tower_registry:
		assert_eq(kinds.has(id), state.kit.allows(id), "level %d, %s" % [number, id])


func test_walls_make_the_roads_longer(number: int = use_parameters(LEVELS)) -> void:
	var plain := CampaignHarness.new_state(number, 1)
	var walled := _built(number, true)
	var before := 0
	var after := 0
	for gate in plain.map_data.spawn_points:
		before += plain.pathfinding.get_path_length(gate)
		after += walled.pathfinding.get_path_length(gate)

	assert_gt(after, before, "level %d" % number)


func test_players_share_the_habits_and_not_a_build() -> void:
	var builds := {}
	for player_seed in 6:
		var state := _built(8, false, player_seed)
		builds[str(state.towers.map(func(t: SimTower) -> Array: return [t.id, t.position]))] = true

	assert_gt(builds.size(), 2)
