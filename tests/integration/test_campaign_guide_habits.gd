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


func test_one_frost_and_one_support_are_enough(number: int = use_parameters(LEVELS)) -> void:
	var state := _built(number, false)
	for id: String in CampaignGuidePlayer.SINGLE:
		var built := state.towers.filter(func(tower: SimTower) -> bool: return tower.id == id)
		assert_eq(built.size(), int(state.kit.allows(id)), "level %d, %s" % [number, id])


func test_upgrades_start_before_the_core_is_full() -> void:
	var state := CampaignHarness.new_state(8, 1)
	state.gold = 900
	CampaignGuidePlayer.new(1).build(state, 1)

	assert_lt(state.towers.size(), CampaignGuidePlayer.CORE)
	assert_true(state.towers.any(func(tower: SimTower) -> bool: return tower.tier > 1))


func test_it_rebuilds_what_fell_and_repairs_what_is_worn() -> void:
	var state := CampaignHarness.new_state(8, 1)
	state.gold = 4000
	var player := CampaignGuidePlayer.new(1, true)
	player.build(state, 1)
	# Not the first tower: ordinary buying would put that one back by itself
	var fallen: SimTower = state.towers[2]
	var worn: SimTower = state.towers[1]
	var wall: SimWall = state.walls[0]
	state.destroy_tower(fallen)
	state.sell(wall)
	worn.hp = worn.max_hp * 2 / 5
	# Enough to mend, and too little to add a tower of every kind
	state.gold = 1000

	player.build(state, 2)

	var rebuilt := state.structure_at(fallen.position) as SimTower
	assert_not_null(rebuilt, "the tower is back")
	assert_eq(rebuilt.id if rebuilt else "", fallen.id)
	assert_not_null(state.structure_at(wall.position), "the gap in the ring is closed")
	assert_eq(worn.hp, worn.max_hp, "the worn tower is repaired")


func test_players_share_the_habits_and_not_a_build() -> void:
	var builds := {}
	for player_seed in 6:
		var state := _built(8, false, player_seed)
		builds[str(state.towers.map(func(t: SimTower) -> Array: return [t.id, t.position]))] = true

	assert_gt(builds.size(), 2)
