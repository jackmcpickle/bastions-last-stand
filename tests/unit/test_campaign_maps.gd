extends GutTest

## The campaign battlefields: every level fills the screen, the later ones run past it, and
## every gate has a road to the shrine that stays on the ground.

const LEVELS := 10
## The first level whose map is larger than the screen
const FIRST_LARGE := 4


func after_each() -> void:
	BoardGeometry.fit()


func _state(number: int) -> GameState:
	return autofree(CampaignHarness.new_state(number, 1))


func test_every_row_of_a_map_has_the_same_length() -> void:
	assert_eq(CampaignMaps.LAYOUTS.size(), LEVELS)
	for rows: Array in CampaignMaps.LAYOUTS:
		for row: String in rows:
			assert_eq(row.length(), rows[0].length(), row)


func test_early_maps_fill_the_screen_and_later_ones_run_past_it() -> void:
	for number in range(1, LEVELS + 1):
		BoardGeometry.fit(CampaignMaps.create(number))
		var camera := BoardCamera.new()
		camera.fit(true)

		if number < FIRST_LARGE:
			assert_almost_eq(camera.zoom, 1.0, 0.001, "level %d" % number)
		else:
			assert_lt(camera.zoom, 0.95, "level %d" % number)


func test_later_maps_have_shapes_of_their_own() -> void:
	var shapes := {}
	for number in range(FIRST_LARGE, LEVELS + 1):
		var map := CampaignMaps.create(number)
		assert_gt(map.blocked_tiles.size(), 0, "level %d" % number)
		shapes[[map.width, map.height, map.blocked_tiles]] = true

	assert_eq(shapes.size(), LEVELS - FIRST_LARGE + 1)


func test_every_gate_has_a_road_of_nine_to_eighteen_steps_on_the_ground() -> void:
	for number in range(1, LEVELS + 1):
		var state := _state(number)
		for gate in state.map_data.spawn_points:
			var road := state.pathfinding.get_path(gate)

			assert_between(road.size() - 1, 9, 18, "level %d gate %s" % [number, gate])
			for tile in road:
				assert_true(state.map_data.is_ground(tile), "level %d %s" % [number, tile])


func test_wall_breakers_go_round_open_air_from_every_gate() -> void:
	var bent := {}
	for number in range(1, LEVELS + 1):
		var state := _state(number)
		for enemy_id: String in ["breaker", "battering_ram"]:
			for gate in state.map_data.spawn_points:
				var enemy := state.spawn_enemy_at_position(enemy_id, Vector2(gate))
				if enemy.path.size() > 2:
					bent[number] = true
				for i in 2000:
					if enemy.has_reached_shrine():
						break
					enemy.move(50)
					var tile := enemy.get_current_tile()
					if not state.map_data.is_ground(tile):
						fail_test("Level %d %s walks on air at %s" % [number, enemy_id, tile])
						return
				assert_true(enemy.has_reached_shrine(), "level %d gate %s" % [number, gate])
	assert_true(bent.has(8), "The causeway's chasms stand in the way of a straight line")


func test_every_gate_stands_on_the_edge_of_the_ground() -> void:
	for number in range(1, LEVELS + 1):
		var map := CampaignMaps.create(number)
		for gate in map.spawn_points:
			var open := SimPathfinding.DIRECTIONS.filter(
				func(way: Vector2i) -> bool: return not map.is_ground(gate + way)
			)
			assert_gt(open.size(), 0, "level %d gate %s" % [number, gate])


func test_the_tiles_round_every_shrine_can_be_built_on() -> void:
	for number in range(1, LEVELS + 1):
		var map := CampaignMaps.create(number)
		for x in range(-3, 5):
			for y in range(-2, 2):
				var tile := map.shrine_zone_start + Vector2i(x, y)
				assert_true(map.can_build_tower(tile), "level %d %s" % [number, tile])


func test_nothing_can_be_built_on_open_air() -> void:
	var state := _state(2)
	state.gold = 5000
	var air := state.map_data.blocked_tiles[0]

	assert_false(state.map_data.is_ground(air))
	assert_null(state.place_tower(air, "archer"))
	assert_null(state.place_wall(air))


func test_the_painted_ground_matches_every_map() -> void:
	for number in range(1, LEVELS + 1):
		var map := CampaignMaps.create(number)
		var image := ValleyArt.battlefield(number, "light").get_image()

		assert_eq(image.get_size(), Vector2i(map.width, map.height) * 34, "level %d" % number)
		for x in map.width:
			for y in map.height:
				var solid := image.get_pixel(x * 34 + 17, y * 34 + 17).a > 0.5
				if solid != map.is_ground(Vector2i(x, y)):
					fail_test("Level %d is painted wrong at (%d, %d)" % [number, x, y])


func test_the_frame_follows_the_edge_of_the_ground() -> void:
	var map := MapData.new()
	map.width = 3
	map.height = 3
	map.blocked_tiles = [Vector2i(1, 1), Vector2i(2, 0)]
	BoardGeometry.fit(map)

	# Twelve sides round the outside and four round the hole
	assert_eq(BattleGround.rim(map).size(), 16)
	assert_eq(BattleGround.strips(map).size(), 4)
