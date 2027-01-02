extends GutTest

var _drag_view: SubViewport


func _run_wave(battle) -> void:
	battle.press_launch()
	for tick in 3000:
		battle._tick()
		if battle.ended or not battle.game_state.wave_in_progress:
			return
	fail_test("Wave timed out")


func test_undefended_loss() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	for wave in 10:
		_run_wave(battle)
		if battle.ended:
			break
	assert_true(battle.ended)
	assert_true(battle.game_state.is_game_over())


func test_build_and_survive() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	battle.choose("archer")
	battle.build(Vector2i(2, 2))
	battle.choose("archer")
	battle.build(Vector2i(6, 2))
	assert_eq(state.gold, 40)
	battle.press_launch()
	battle.press_launch()
	battle._process(1.0)
	assert_eq(state.enemies.size(), 0)
	assert_true(battle.paused)
	for wave in 10:
		_run_wave(battle)
		if battle.ended:
			break
		for tower in state.towers:
			battle.build(tower.position)
			if battle._options().size() and not battle.actions[0].disabled:
				battle._action(0)
		if state.gold >= 120 and state.towers.size() == 2:
			battle.choose("cannon")
			battle.build(Vector2i(4, 1))
	assert_true(battle.ended)
	assert_eq(state.current_wave, 10)
	assert_gt(state.shrine.hp, 0)


func test_build_limits_and_sale() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	battle.choose("archer")
	battle.build(state.shrine.position)
	battle.build(state.map_data.spawn_points[0])
	assert_eq(state.gold, 200)
	battle.build(Vector2i(2, 2))
	battle.build(Vector2i(2, 2))
	assert_eq(battle.selected, state.towers[0])
	battle._action(2)
	assert_eq(state.towers.size(), 0)
	assert_gt(state.gold, 120)
	battle.choose("wall")
	battle.build(Vector2i(2, 2))
	assert_eq(state.walls.size(), 1)
	battle.press_launch()
	battle.build(Vector2i(3, 2))
	assert_eq(state.walls.size(), 1)


func test_build_choice_clears_after_one_valid_placement() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	battle.build(Vector2i(2, 2))
	assert_true(battle.game_state.towers.is_empty())
	battle.choose("archer")
	battle.build(battle.game_state.shrine.position)
	assert_eq(battle.choice, "archer")
	battle.build(Vector2i(2, 2))
	assert_eq(battle.choice, "")
	battle.build(Vector2i(6, 2))
	assert_eq(battle.game_state.towers.size(), 1)
	battle.choose("wall")
	battle.build(Vector2i(6, 2))
	battle.build(Vector2i(6, 3))
	assert_eq(battle.game_state.walls.size(), 1)
	assert_true(battle.launch.visible)
	assert_string_contains(battle.launch.text, "Start wave")
	assert_eq(battle.launch.icon, UiGlyphs.icon("play"))


func test_settings_pause_blocks_build_and_speed_and_resumes_same_wave() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	battle.choose("archer")
	var original_speed: int = battle.speed
	battle.pause_button.pressed.emit()
	assert_true(battle.menu.visible)
	battle._retry()
	battle.build(Vector2i(2, 2))
	assert_eq(battle.speed, original_speed)
	assert_eq(battle.game_state.gold, 200)
	battle.menu.resume_requested.emit()
	assert_false(battle.menu.visible)
	assert_eq(battle.game_state.current_wave, 0)
	battle.launch.pressed.emit()
	assert_eq(battle.choice, "")
	assert_string_contains(battle.launch.text, "Pause")
	assert_eq(battle.launch.icon, UiGlyphs.icon("pause"))
	battle._process(0.15)
	battle.launch.pressed.emit()
	var clock: float = battle.effects.time
	battle._process(0.2)
	assert_eq(battle.effects.time, clock)
	battle.menu.resume_requested.emit()
	battle._process(0.1)
	assert_gt(battle.effects.time, clock)
	assert_eq(battle.game_state.current_wave, 1)


func test_buy_and_upgrade_both_structures_in_combat() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	state.gold = 280
	battle.press_launch()
	battle.choose("archer")
	battle.build(Vector2i(8, 8))
	battle.build(Vector2i(8, 8))
	assert_true(battle.actions[0].visible)
	assert_true(battle.actions[2].visible)
	battle.actions[0].pressed.emit()
	assert_eq(state.towers[0].tier, 2)
	battle.choose("wall")
	battle.build(Vector2i(9, 8))
	battle.build(Vector2i(9, 8))
	assert_eq(battle.selected, state.walls[0])
	assert_string_contains(battle.wheel.titles[battle.actions[0]], "Brass Bracing")
	battle.actions[0].pressed.emit()
	assert_eq(state.walls[0].max_hp, 250)
	assert_eq(state.gold, 0)
	assert_true(battle.actions[0].disabled)
	assert_true(state.wave_in_progress)
	state.gold = 80
	battle.build(Vector2i(9, 8))
	battle._action(1)
	assert_eq(state.walls[0].tier, 3)
	assert_false(battle.actions[0].visible)
	assert_eq(state.gold, 0)


func test_shift_click_repeats_until_release_for_walls_and_towers() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	battle.press_launch()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.shift_pressed = true
	var release := InputEventKey.new()
	release.keycode = KEY_SHIFT
	for key in ["wall", "archer"]:
		battle.choose(key)
		for x in [0, 0, 1]:
			click.position = BoardGeometry.center(Vector2(x, 2 if key == "wall" else 3))
			battle._gui_input(click)
			assert_eq(battle.choice, key)
		battle._input(release)
		assert_eq(battle.choice, "")
	assert_eq(battle.game_state.walls.size(), 2)
	assert_eq(battle.game_state.towers.size(), 2)
	assert_eq(battle.game_state.gold, 20)


func test_destroyed_selection_closes_during_combat() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	battle.press_launch()
	battle.choose("archer")
	battle.build(Vector2i(0, 1))
	battle.build(Vector2i(0, 1))
	battle.game_state.destroy_tower(battle.selected)
	battle._tick()
	assert_null(battle.selected)
	assert_false(battle.actions[0].visible)


func test_settings_speed_syncs_without_advancing_paused_wave() -> void:
	var original := SceneManager.game_speed
	var battle = add_child_autofree(FieldBattle.create())
	battle.press_launch()
	battle._toggle_pause()
	for i in 4:
		battle.menu.speeds[i].pressed.emit()
		assert_eq(battle.speed, i + 1)
		assert_true(battle.menu.speeds[i].button_pressed)
		battle._process(0.1)
		assert_eq(battle.elapsed, 0.0)
	battle.menu.speeds[0].pressed.emit()
	battle._toggle_pause()
	assert_eq(battle.speed, 1)
	assert_true(battle.menu.speeds[0].button_pressed)
	assert_false(battle.menu.speeds[3].button_pressed)
	SceneManager.game_speed = original


func test_ground_enemy_prevents_building_under_it() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	battle.press_launch()
	var enemy := state.spawn_enemy_at_position("grunt", Vector2(4, 1))
	var tile := enemy.get_current_tile()
	assert_null(state.place_wall(tile))
	assert_null(state.place_tower(tile, "archer"))
	assert_eq(state.gold, 200)
	assert_not_null(state.place_tower(tile + Vector2i.RIGHT, "archer"))


func test_placing_defenses_preserves_motion_unless_the_next_tile_is_blocked() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	battle.press_launch()
	for step in 4:
		battle._tick()
	var enemy := state.enemies[0]
	var before := enemy.grid_pos
	assert_almost_eq(before.y, 0.4, 0.001)
	assert_not_null(state.place_wall(Vector2i(9, 8)))
	assert_not_null(state.place_tower(Vector2i(8, 8), "archer"))
	enemy.move(50)
	assert_gt(enemy.grid_pos.y, before.y)
	assert_not_null(state.place_wall(Vector2i(2, 1)))
	assert_false(enemy.path.has(Vector2i(2, 1)))
	enemy.move(100)
	assert_lt(enemy.grid_pos.y, before.y)


func test_placement_shortfall_clears_on_kill_without_reselecting() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	battle.press_launch()
	state.gold = 5
	battle.choose("wall")
	battle.build(Vector2i(9, 8))
	assert_eq(battle._placement_hint(), "Need 5 more gold")
	var enemy := state.spawn_enemy_at_position("grunt", Vector2(3, 1))
	state.remove_enemy(enemy, true)
	battle._tick()
	assert_eq(battle._placement_hint(), "")
	battle.build(Vector2i(9, 8))
	assert_eq(state.walls.size(), 1)


func test_switching_defenses_updates_previews_and_sale_access() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	var tower := state.place_tower(Vector2i(2, 2), "archer")
	var wall := state.place_wall(Vector2i(3, 2))
	battle.build(tower.position)
	assert_string_contains(battle.actions[0].tooltip_text, "Direct DPS")
	assert_string_contains(battle.actions[0].tooltip_text, "Range  6")
	assert_eq(battle.selection.title(), "Seraph Ballista  •  Tier 1")
	tower.kills += 1
	assert_string_contains(battle.selection.status(), "Kills 1")
	assert_eq(tower.tier, 1)
	assert_true(battle.actions[2].visible)

	battle.build(wall.position)
	assert_string_contains(battle.actions[0].tooltip_text, "Restores full HP.")
	assert_true(battle.actions[2].visible)
	assert_eq(battle.selected, wall)
	assert_eq(battle.selection.title(), "Brass Bulwark  •  Tier 1")
	wall.hp -= 1
	assert_eq(battle.selection.status(), "HP   99 / 100")
	assert_eq(state.walls.size(), 1)

	battle.press_launch()
	battle.build(tower.position)
	assert_true(battle.actions[2].visible)
	battle._action(2)
	assert_null(battle.selected)
	assert_eq(state.towers.size(), 0)


func test_buying_and_selling_between_waves_costs_nothing() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	var gold_before := state.gold
	battle.choose("archer")
	battle.build(Vector2i(8, 8))
	battle.build(Vector2i(8, 8))
	assert_eq(battle.actions[2].text, "Sell\n+%d" % (gold_before - state.gold))

	battle.actions[2].pressed.emit()

	assert_eq(state.towers.size(), 0)
	assert_eq(state.gold, gold_before)


func test_selling_a_wall_frees_its_tile() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	var gold_before := state.gold
	var wall := state.place_wall(Vector2i(9, 8))
	battle.build(wall.position)

	battle.actions[2].pressed.emit()

	assert_eq(state.walls.size(), 0)
	assert_eq(state.gold, gold_before)
	assert_null(battle.selected)
	assert_false(state.pathfinding.is_blocked(Vector2i(9, 8)))


func test_selling_works_during_a_wave() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	var wall := state.place_wall(Vector2i(9, 8))
	battle.press_launch()
	battle.build(wall.position)

	assert_true(battle.actions[2].visible)
	battle._action(2)
	assert_eq(state.walls.size(), 0)
	assert_null(battle.selected)


func _click(battle, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = BoardGeometry.center(point)
	battle._gui_input(event)
	event.pressed = false
	battle._gui_input(event)


func test_clicking_an_enemy_during_a_wave_shows_its_live_health() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	battle.press_launch()
	var enemy := state.spawn_enemy_at_position("grunt", Vector2(4.2, 3))

	_click(battle, enemy.grid_pos)
	enemy.take_damage(5000)

	assert_eq(battle.inspected, enemy)
	assert_has(
		EnemyInspection.describe(enemy, state.balance_config),
		"HP   %d / %d" % [enemy.hp, enemy.max_hp]
	)
	assert_eq(state.towers.size(), 0)


func test_inspection_clears_when_the_enemy_dies() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	battle.press_launch()
	var enemy := state.spawn_enemy_at_position("grunt", Vector2(4, 3))
	_click(battle, enemy.grid_pos)

	state.remove_enemy(enemy, true)
	battle._tick()

	assert_null(battle.inspected)


func test_selecting_a_defense_replaces_the_enemy_inspection() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	var tower := state.place_tower(Vector2i(2, 2), "archer")
	battle.press_launch()
	var enemy := state.spawn_enemy_at_position("grunt", Vector2(4, 3))
	_click(battle, enemy.grid_pos)

	_click(battle, Vector2(tower.position))

	assert_null(battle.inspected)
	assert_eq(battle.selected, tower)
	_click(battle, enemy.grid_pos)
	assert_eq(battle.inspected, enemy)
	assert_null(battle.selected)


func test_escape_key_clears_the_enemy_inspection_without_pausing() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	battle.press_launch()
	var enemy := state.spawn_enemy_at_position("grunt", Vector2(4, 3))
	_click(battle, enemy.grid_pos)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true

	battle._input(escape)

	assert_null(battle.inspected)
	assert_false(battle.paused, "Esc stops inspecting before it opens the menu")
	assert_false(battle.menu.visible)
	battle._input(escape)
	assert_true(battle.paused, "A second Esc pauses as usual")


func test_losing_the_battle_clears_the_enemy_inspection() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	battle.press_launch()
	var enemy := state.spawn_enemy_at_position("grunt", Vector2(4, 3))
	_click(battle, enemy.grid_pos)

	state.damage_shrine(state.shrine.hp)
	battle._tick()

	assert_true(battle.ended)
	assert_null(battle.inspected, "The panel shows the defeat, not the enemy")

	assert_null(battle.inspected)


func _ring_the_shrine(state: GameState) -> void:
	state.gold = 1000
	for cell in [
		Vector2i(4, 3),
		Vector2i(5, 3),
		Vector2i(3, 4),
		Vector2i(3, 5),
		Vector2i(6, 4),
		Vector2i(6, 5),
		Vector2i(4, 6),
		Vector2i(5, 6),
	]:
		assert_not_null(state.place_wall(cell))


func test_build_preview_marks_where_a_sealed_horde_will_break_through() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	assert_eq(battle._preview_breaches(), [] as Array[Vector2i])

	_ring_the_shrine(state)

	var breaches: Array[Vector2i] = battle._preview_breaches()
	assert_false(breaches.is_empty())
	for cell in breaches:
		assert_true(state.structure_at(cell) is SimWall, "%s is a ring wall" % cell)


func test_sealed_wave_is_broken_open_by_the_horde() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	_ring_the_shrine(state)
	var breach: Vector2i = battle._preview_breaches()[0]
	var wall: SimWall = state.structure_at(breach)
	battle.press_launch()

	for tick in 2000:
		battle._tick()
		if wall not in state.walls:
			break

	assert_false(wall in state.walls, "The marked wall fell")
	assert_false(state.pathfinding.is_blocked(breach))


func _pointer(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	_drag_view.push_input(event, true)


func _move_pointer(start: Vector2, point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	motion.relative = point - start
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	_drag_view.push_input(motion, true)


func test_drag_from_build_menu_previews_then_places_once_on_release() -> void:
	var battle = _drag_battle(true)
	var state: GameState = battle.game_state
	battle.add_button.pressed.emit()
	var start: Vector2 = battle.buttons.archer.get_global_rect().get_center()
	var first: Vector2 = _on_screen(battle, Vector2(2, 2))
	var last: Vector2 = _on_screen(battle, Vector2(3, 2))
	var gold := state.gold
	_pointer(first, true)
	_pointer(first, false)
	battle.add_button.pressed.emit()
	var over_menu := start + Vector2(32, 0)
	_pointer(start, true)
	_move_pointer(start, over_menu)
	assert_true(battle.dragging)
	assert_false(state.map_data.is_in_bounds(battle.hover))
	_move_pointer(over_menu, first)
	_move_pointer(first, over_menu)
	assert_false(state.map_data.is_in_bounds(battle.hover))
	_move_pointer(over_menu, first)
	_move_pointer(first, last)
	assert_eq(battle.hover, Vector2i(3, 2))
	assert_eq(state.gold, gold)
	assert_true(state.towers.is_empty())
	_pointer(last, false)
	assert_eq(state.towers.size(), 1)
	assert_not_null(state.structure_at(Vector2i(3, 2)))
	assert_eq(state.gold, gold - state.get_tower_data("archer").base_cost)
	assert_eq(battle.choice, "")


func test_drag_to_occupied_tile_or_off_board_cancels_without_spending() -> void:
	var battle = _drag_battle(true)
	var state: GameState = battle.game_state
	battle.choose("archer")
	battle.build(Vector2i(2, 2))
	var gold := state.gold
	battle.add_button.pressed.emit()
	var start: Vector2 = battle.buttons.wall.get_global_rect().get_center()
	for point in [_on_screen(battle, Vector2(2, 2)), Vector2(380, 1340)]:
		_pointer(start, true)
		_move_pointer(start, point)
		_pointer(point, false)
		assert_eq(battle.choice, "")
		assert_null(battle.selected)
		assert_eq(state.gold, gold)
		assert_true(state.walls.is_empty())


func _drag_battle(tall := false):
	## The list of defenses to drag from is only on the tall screen
	_drag_view = add_child_autofree(SubViewport.new())
	_drag_view.size = PortraitLayout.TALL if tall else PortraitLayout.WIDE
	var battle = FieldBattle.create()
	_drag_view.add_child(battle)
	if tall:
		FieldBattle.stand_up(battle)
	return battle


func _on_screen(battle, tile: Vector2) -> Vector2:
	return battle.position + battle.camera.center(tile)


func test_drag_after_tap_uses_final_tile_and_tap_alone_still_builds() -> void:
	var battle = _drag_battle(true)
	var state: GameState = battle.game_state
	battle.add_button.pressed.emit()
	var start: Vector2 = battle.buttons.wall.get_global_rect().get_center()
	var first: Vector2 = _on_screen(battle, Vector2(2, 2))
	var last: Vector2 = _on_screen(battle, Vector2(3, 2))
	_pointer(start, true)
	_pointer(start, false)
	assert_eq(battle.choice, "wall")
	_pointer(first, true)
	_move_pointer(first, last)
	assert_true(state.walls.is_empty())
	_pointer(last, false)
	assert_not_null(state.structure_at(Vector2i(3, 2)))
	assert_null(state.structure_at(Vector2i(2, 2)))
	_pointer(start, true)
	_pointer(start, false)
	_pointer(first, true)
	_pointer(first, false)
	assert_eq(state.walls.size(), 2)


func test_wall_repair_button_tracks_damage_price_and_gold_during_a_wave() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	var wall := state.place_wall(Vector2i(9, 8))
	battle.press_launch()
	battle.build(wall.position)
	assert_true(battle.repair_button.visible)
	assert_true(battle.repair_button.disabled)
	wall.take_damage(25)
	battle._tick()
	assert_false(battle.repair_button.disabled)
	battle.actions[0].pressed.emit()
	assert_eq(wall.hp, 250)
	assert_true(battle.repair_button.disabled)
	assert_eq(battle.repair_button.text, "Repair\n50 g")
	wall.take_damage(100)
	state.gold = 49
	battle._tick()
	assert_true(battle.repair_button.disabled)
	state.gold = 50
	battle._tick()
	assert_false(battle.repair_button.disabled)
	battle.repair_button.pressed.emit()
	assert_eq(state.gold, 0)
	assert_eq(wall.hp, 250)
	assert_true(battle.repair_button.disabled)
	battle.choose("archer")
	assert_false(battle.repair_button.visible)


func _tap_point(point: Vector2) -> void:
	_pointer(point, true)
	_pointer(point, false)


func _hold_point(battle, point: Vector2) -> void:
	_pointer(point, true)
	battle.wheel.advance(0.25)


func _release_on(battle, option: Button) -> void:
	var spot: Vector2 = battle.wheel.center + battle.wheel.slots[option]
	_move_pointer(spot, spot)
	_pointer(spot, false)


func test_wheel_builds_at_original_corner_then_upgrades_with_one_hold() -> void:
	var battle = _drag_battle()
	var state: GameState = battle.game_state
	state.gold = 500
	assert_false(battle.buttons.archer.visible)
	for tile in [Vector2i.ZERO, Vector2i(17, 0), Vector2i(0, 8), Vector2i(17, 8)]:
		_hold_point(battle, BoardGeometry.center(tile))
		assert_true(battle.wheel.opened)
		assert_eq(battle.build_tile, tile)
		assert_eq(battle.wheel.items.size(), 7)
		for rect: Rect2 in battle.wheel.option_rects():
			assert_true(BoardGeometry.board.encloses(rect))
		if tile != Vector2i(17, 8):
			_pointer(BoardGeometry.center(tile), false)
	assert_eq(state.gold, 500)
	_release_on(battle, battle.wheel.items.archer)
	var tower := state.structure_at(Vector2i(17, 8))
	assert_not_null(tower)
	assert_false(battle.wheel.opened)
	assert_eq(state.gold, 420)
	_hold_point(battle, BoardGeometry.center(Vector2i(17, 8)))
	assert_eq(battle.selected, tower)
	battle.wheel.advance(1.0)
	assert_true(battle.actions[0].is_visible_in_tree())
	assert_false(battle.wheel.items.archer.is_visible_in_tree())
	_release_on(battle, battle.actions[0])
	assert_eq(tower.tier, 2)
	assert_eq(state.gold, 270)


func test_enemy_owns_entire_tile_even_with_add_tool_or_defense_underneath() -> void:
	var battle = _drag_battle(true)
	var state: GameState = battle.game_state
	var tile := Vector2i(3, 3)
	var tower := state.place_tower(tile, "archer")
	var enemy := state.spawn_enemy_at_position("flyer", Vector2(3.4, 3))
	assert_not_null(enemy)
	var edge: Vector2 = _on_screen(battle, tile) - Vector2(30, 27)
	_tap_point(edge)
	assert_eq(battle.inspected, enemy)
	assert_null(battle.selected)
	assert_false(battle.wheel.opened)
	_tap_point(battle.add_button.get_global_rect().get_center())
	_tap_point(battle.buttons.wall.get_global_rect().get_center())
	assert_eq(battle.choice, "wall")
	_tap_point(_on_screen(battle, tile) - Vector2(30, 27))  # The list moved the board up
	assert_eq(battle.inspected, enemy)
	assert_eq(battle.choice, "")
	assert_eq(state.structure_at(tile), tower)
	assert_true(state.walls.is_empty())


func test_wheel_rechecks_occupancy_and_gold_and_can_be_cancelled() -> void:
	var battle = _drag_battle()
	var state: GameState = battle.game_state
	battle.press_launch()
	state.gold = 10
	var tile := Vector2i(5, 7)
	_hold_point(battle, BoardGeometry.center(tile))
	assert_true(battle.wheel.items.archer.disabled)
	assert_false(battle.wheel.items.wall.disabled)
	var enemy := state.spawn_enemy_at_position("grunt", Vector2(tile))
	battle._tick()
	assert_true(battle.wheel.items.wall.disabled)
	state.remove_enemy(enemy, true)
	battle._tick()
	assert_false(battle.wheel.items.wall.disabled)
	state.spawn_enemy_at_position("grunt", Vector2(tile))
	state.gold = 10
	battle._buy("wall")
	assert_eq(state.gold, 10)
	assert_true(state.walls.is_empty())
	assert_true(battle.wheel.opened, "A refused pick keeps the hold")
	_pointer(BoardGeometry.center(tile), false)
	assert_false(battle.wheel.opened)
	_hold_point(battle, BoardGeometry.center(state.shrine.position))
	assert_false(battle.wheel.opened)
	_pointer(BoardGeometry.center(state.shrine.position), false)


func test_wall_wheel_keeps_repair_and_sale_separate_from_upgrades() -> void:
	var battle = _drag_battle()
	var state: GameState = battle.game_state
	var point: Vector2 = BoardGeometry.center(Vector2(3, 4))
	_hold_point(battle, point)
	_release_on(battle, battle.wheel.items.wall)
	var wall: SimWall = state.structure_at(Vector2i(3, 4))
	assert_not_null(wall)
	wall.take_damage(5)
	_hold_point(battle, point)
	_release_on(battle, battle.actions[0])
	assert_eq(wall.hp, 250)
	assert_eq(state.gold, 150)
	wall.take_damage(10)
	_hold_point(battle, point)
	_release_on(battle, battle.repair_button)
	assert_eq(wall.hp, 250)
	assert_eq(state.gold, 100)
	_hold_point(battle, point)
	_release_on(battle, battle.actions[2])
	assert_eq(state.gold, 145, "90% of its price, since it was hit")
	assert_true(state.walls.is_empty())
	assert_false(battle.wheel.opened)


func test_tap_opens_the_build_wheel_selects_a_defense_and_clears_it() -> void:
	var battle = _drag_battle()
	var state: GameState = battle.game_state
	state.gold = 500
	var wall := state.place_wall(Vector2i(2, 7))
	var empty: Vector2 = BoardGeometry.center(Vector2i(2, 6))
	_tap_point(empty)
	assert_true(battle.wheel.opened)
	assert_true(battle.wheel.building)
	assert_eq(battle.build_tile, Vector2i(2, 6))
	_tap_point(empty)
	assert_false(battle.wheel.opened, "A tap off the options closes the wheel")
	assert_eq(battle.build_tile, BoardGeometry.NO_TILE)
	_tap_point(BoardGeometry.center(Vector2i(2, 7)))
	assert_eq(battle.selected, wall)
	assert_false(battle.wheel.opened)
	_tap_point(empty)
	assert_null(battle.selected)
	assert_true(battle.wheel.opened)
	assert_eq(state.gold, 490)
