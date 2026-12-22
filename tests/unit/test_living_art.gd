extends GutTest

## The animated art: every unit has its frames, and motion never changes the game.

const FX := preload("res://visuals/effects/battle_effects.gd")
const SCREEN := preload("res://ui/screens/battle_screen.tscn")
const FRAMES := 4

var _reduced: bool


func before_each() -> void:
	_reduced = SceneManager.reduced_motion
	SceneManager.reduced_motion = false


func after_each() -> void:
	SceneManager.reduced_motion = _reduced


func _battle() -> BattleScreen:
	return add_child_autofree(SCREEN.instantiate())


func test_every_unit_has_four_drawn_frames() -> void:
	for sheet: Array in [
		[DefenseSkin.sheet("light"), BattleScreen.KIT.keys(), BoardPainter.TOWER_ROWS, 32],
		[DefenseSkin.sheet("dark"), BattleScreen.KIT.keys(), BoardPainter.TOWER_ROWS, 32],
		[BoardPainter.ENEMIES, _battle().game_state.enemy_registry.keys(), FX.ROWS, 32],
		[BoardPainter.CASTLES, BoardPainter.CASTLE_ROWS, BoardPainter.CASTLE_ROWS, 40]
	]:
		var image: Image = sheet[0].get_image()
		var cell: int = sheet[3]
		assert_eq(image.get_size(), Vector2i(cell * FRAMES, cell * sheet[2].size()))
		for key: String in sheet[1]:
			var row: int = sheet[2].find(key)
			assert_gte(row, 0, key)
			var seen := {}
			for i in FRAMES:
				var frame := image.get_region(Rect2i(i * cell, row * cell, cell, cell))
				assert_false(frame.is_invisible(), "%s frame %d" % [key, i])
				seen[frame.get_data()] = true
			assert_gt(seen.size(), 1, "%s moves" % key)


func test_glide_moves_between_steps_and_never_past_them() -> void:
	var from := Vector2(2, 3)
	var to := Vector2(2.4, 3)

	assert_eq(BoardPainter.glide(from, to, 0.0), from)
	assert_almost_eq(BoardPainter.glide(from, to, 0.5).x, 2.2, 0.001)
	assert_eq(BoardPainter.glide(from, to, 1.8), to)
	assert_eq(BoardPainter.glide(from, Vector2(7, 3), 0.1), Vector2(7, 3), "A jump is not a step")


func test_painter_leaves_the_battle_as_it_would_be_with_reduced_motion() -> void:
	var results: Array[Array] = []
	for reduced: bool in [false, true]:
		SceneManager.reduced_motion = reduced
		var battle := _battle()
		battle.set_process(false)
		battle.speed = 1
		battle.game_state.place_tower(Vector2i(3, 2), "archer")
		battle.press_launch()
		for i in 80:
			battle._process(0.1)
		var state := battle.game_state
		var spots := state.enemies.map(func(enemy: SimEnemy) -> Vector2: return enemy.grid_pos)
		results.append([state.gold, state.shrine.hp, state.enemies_killed, spots])
	assert_eq(results[0], results[1])


func test_painter_clock_runs_between_waves_and_stops_while_paused() -> void:
	var battle := _battle()
	battle.set_process(false)
	battle._process(0.1)
	assert_almost_eq(battle.painter.clock, 0.1, 0.001)

	battle.paused = true
	battle._process(0.1)

	assert_almost_eq(battle.painter.clock, 0.1, 0.001)


func test_painter_breaches_follow_a_new_ring_after_refresh() -> void:
	var battle := _battle()
	var state := battle.game_state
	state.gold = 9000
	assert_true(battle.painter.breaches().is_empty())
	for x in range(-1, 2):
		for y in range(-1, 2):
			state.place_wall(state.shrine.position + Vector2i(x, y))
	battle._refresh()

	assert_false(battle.painter.breaches().is_empty())
	assert_eq(battle.painter.breaches(), battle._preview_breaches())


func test_ground_plants_grass_on_every_stage_but_not_on_roads() -> void:
	var map: MapData = _battle().game_state.map_data
	for stage in range(0, 11):
		var terrain := ValleyArt.battlefield(stage, "light")
		var ground: BattleGround = autofree(BattleGround.new(terrain, stage, map, "light"))
		assert_gt(ground.tuft_count(), 60, "stage %d" % stage)
		var image := terrain.get_image()
		for tuft: Vector3i in ground._tufts:
			assert_eq(image.get_pixel(tuft.x, tuft.y).a8, 255)


func test_biome_gives_each_part_of_the_campaign_its_own_weather() -> void:
	var stages := range(1, 11).map(func(n: int) -> int: return BattleGround.biome(n, "dark"))
	assert_eq(stages, [0, 0, 0, 1, 1, 1, 2, 2, 2, 3])
	assert_eq(BattleGround.biome(0, "light"), 0)
	assert_eq(BattleGround.biome(0, "dark"), BattleGround.NIGHT_ROW)


func test_wind_bend_stays_on_the_grass_sheet() -> void:
	for x in range(-400, 400, 7):
		for t in 40:
			assert_between(ValleyBackdrop.bend(x, t * 0.37), -3, 3)


func test_valley_is_hidden_from_screen_children_and_covers_any_shape() -> void:
	var screen: Control = add_child_autofree(Control.new())
	var valley := ValleyBackdrop.behind(screen, "dark")
	assert_eq(screen.get_child_count(), 0)
	assert_eq(valley.side(), "dark")
	for extent: Vector2 in [Vector2(1280, 720), Vector2(760, 1360), Vector2(1600, 720)]:
		valley.set_deferred("size", extent)
		await wait_process_frames(2)
		var cover := ValleyBackdrop.ART * valley.pixel()
		assert_true(cover.x >= extent.x and cover.y >= extent.y, str(extent))


func test_reduced_motion_holds_the_board_lights_still() -> void:
	var battle := _battle()
	battle.set_process(false)
	battle._process(0.1)
	assert_almost_eq(battle.painter.beat_clock(), 0.1, 0.001)

	SceneManager.reduced_motion = true
	battle._process(0.1)
	assert_eq(battle.painter.beat_clock(), 0.0)


func test_codex_opens_over_the_valley() -> void:
	var codex: Control = add_child_autofree(load("res://ui/screens/codex.tscn").instantiate())
	assert_not_null(codex.find_child("Valley", false, false))


func test_two_open_valleys_move_the_shared_clock_once() -> void:
	var under := ValleyBackdrop.behind(add_child_autofree(Control.new()), "light")
	var over := ValleyBackdrop.behind(add_child_autofree(Control.new()), "light")
	under.set_process(false)
	over.set_process(false)
	var before := ValleyBackdrop.clock

	under._process(0.1)
	over._process(0.1)

	assert_almost_eq(ValleyBackdrop.clock, before + 0.1, 0.001)


func test_castles_keep_their_outline_on_every_edge() -> void:
	var image: Image = BoardPainter.CASTLES.get_image()
	for row in BoardPainter.CASTLE_ROWS.size():
		for column in FRAMES:
			var at := Vector2i(column, row) * 40
			var gaps := 0
			for i in 40:
				for edge: Vector2i in [Vector2i(0, i), Vector2i(39, i), Vector2i(i, 39)]:
					var color := image.get_pixelv(at + edge)
					# A side's glow and steam are part clear; walls and roofs are not.
					if color.a == 1.0 and not color.is_equal_approx(Color("1a1636")):
						gaps += 1
			assert_eq(gaps, 0, "castle %d frame %d" % [row, column])


## Pieces cut off by a cell's edge would vanish in mid-air.
func test_boss_deaths_stay_inside_their_cells() -> void:
	var image: Image = FX.SHEET.get_image()
	for key: String in ["boss_golem", "swarm_queen", "frost_wyrm", "iron_colossus"]:
		var row := FX.ROWS.find(key)
		for column in 24:
			var cell := image.get_region(Rect2i(column * FX.CELL, row * FX.CELL, FX.CELL, FX.CELL))
			var used := cell.get_used_rect()
			if not used.has_area():
				continue  # Faded away
			assert_true(Rect2i(1, 1, 70, 70).encloses(used), "%s frame %d" % [key, column])


func test_reduced_motion_holds_the_valley() -> void:
	SceneManager.reduced_motion = true
	var valley := ValleyBackdrop.behind(add_child_autofree(Control.new()), "light")
	var before := ValleyBackdrop.clock

	valley._process(1.0)
	valley.show_side("dark")

	assert_eq(ValleyBackdrop.clock, before)
	assert_eq(valley._blend, 1.0)


func test_button_edges_turn_gold_on_hover_tap_and_key_focus() -> void:
	var ring := SceneManager.focus_ring
	var button := FactionCard.action_button("Go", Rect2(0, 0, 200, 60), Color.WHITE)
	add_child_autofree(button)
	assert_same(button.get_theme_stylebox("focus"), ring)
	assert_true(ring.bold, "Stands out from a gold button edge")
	for state: String in ["hover", "pressed"]:
		assert_eq(button.get_theme_stylebox(state).border_color, SceneManager.FOCUS_GOLD)
	assert_eq(button.get_theme_stylebox("normal").border_color, Color.WHITE)
	var stick := InputEventJoypadMotion.new()
	stick.axis_value = -1.0
	for keys: InputEvent in [InputEventKey.new(), InputEventJoypadButton.new(), stick]:
		SceneManager._input(InputEventMouseMotion.new())
		SceneManager._input(keys)
		assert_eq(ring.border_color, SceneManager.FOCUS_GOLD)
	for pointer: InputEvent in [
		InputEventMouseMotion.new(), InputEventMouseButton.new(), InputEventScreenTouch.new()
	]:
		SceneManager._input(InputEventKey.new())
		assert_eq(ring.border_color, SceneManager.FOCUS_GOLD)
		SceneManager._input(pointer)
		assert_eq(ring.border_color, Color.TRANSPARENT)
	stick.axis_value = 0.1
	SceneManager._input(stick)
	assert_eq(ring.border_color, Color.TRANSPARENT, "A drifting stick shows nothing")
