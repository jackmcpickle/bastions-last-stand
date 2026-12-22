extends GutTest

## Hold a tile to open a defense wheel, slide and release to choose, and use hotkeys.

const SCREEN := preload("res://ui/screens/battle_screen.tscn")
const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")
const HOLD := 0.25
const VIEW := Rect2(0, 0, 1280, 720)
const MIDDLE := Vector2i(2, 6)
const CORNERS := [Vector2i(0, 0), Vector2i(9, 0), Vector2i(0, 9), Vector2i(9, 9)]

var _view: SubViewport
var _reduced := false
var _level: LevelData


func before_each() -> void:
	_reduced = SceneManager.reduced_motion
	SceneManager.reduced_motion = false
	_level = ProgressionManager.current_level
	ProgressionManager.current_level = null


func after_each() -> void:
	SceneManager.reduced_motion = _reduced
	ProgressionManager.current_level = _level


func _battle(kit: DefenseKit = null) -> Control:
	_view = add_child_autofree(SubViewport.new())
	_view.size = Vector2i(1280, 720)
	var battle: Control = SCREEN.instantiate()
	battle.kit = kit
	_view.add_child(battle)
	battle.input_grace.duration_ms = 0
	return battle


func _mouse(point: Vector2, down: bool, shift := false, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = button
	event.pressed = down
	event.shift_pressed = shift
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	_view.push_input(event, true)


func _move(point: Vector2, held := true) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	_view.push_input(motion, true)


func _touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = down
	_view.push_input(event, true)


func _key(battle: Control, code: int, shift := false, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code as Key
	event.pressed = down
	event.shift_pressed = shift
	battle._input(event)


func _hold(battle: Control, tile: Vector2i) -> Vector2:
	var point: Vector2 = BoardGeometry.center(tile)
	_mouse(point, true)
	battle.wheel.advance(HOLD)
	return point


func _spot(battle: Control, option: Button) -> Vector2:
	return battle.wheel.center + battle.wheel.slots[option]


func _cost(battle: Control, key: String) -> int:
	return battle.game_state.get_tower_data(key).base_cost


func _choose(battle: Control, tile: Vector2i, option: Button, shift := false) -> void:
	_hold(battle, tile)
	var spot := _spot(battle, option)
	_move(spot)
	_mouse(spot, false, shift)


func test_hold_opens_the_build_wheel_and_a_short_tap_opens_it_on_release() -> void:
	var battle := _battle()
	var point: Vector2 = BoardGeometry.center(MIDDLE)

	_mouse(point, true)
	battle.wheel.advance(battle.wheel.HOLD_TIME * 0.5)
	assert_false(battle.wheel.opened, "Still waiting for the hold")
	_mouse(point, false)
	assert_true(battle.wheel.opened, "A short click opens it on release")
	assert_false(battle.wheel.holding)
	assert_eq(battle.game_state.gold, 200)
	_mouse(point, true)
	_mouse(point, false)
	assert_false(battle.wheel.opened, "A click off the options closes it")

	_mouse(point, true)
	battle.wheel.advance(battle.wheel.HOLD_TIME * 0.6)
	battle.wheel.advance(battle.wheel.HOLD_TIME * 0.6)
	assert_true(battle.wheel.opened)
	assert_true(battle.wheel.building)
	assert_eq(battle.build_tile, MIDDLE)


func test_release_on_an_option_builds_on_the_held_tile() -> void:
	var battle := _battle()

	_choose(battle, MIDDLE, battle.wheel.items.archer)

	var tower: SimTower = battle.game_state.structure_at(MIDDLE)
	assert_not_null(tower)
	assert_eq(tower.data.id, "archer")
	assert_eq(battle.game_state.gold, 120)
	assert_false(battle.wheel.opened)
	assert_eq(battle.build_tile, BoardGeometry.NO_TILE)


func test_release_in_the_centre_or_outside_the_ring_cancels_without_spending() -> void:
	var battle := _battle()
	var point := _hold(battle, MIDDLE)
	_mouse(point, false)
	assert_false(battle.wheel.opened)

	_hold(battle, MIDDLE)
	var outside := point + Vector2(300, 0)
	_move(outside)
	assert_null(battle.wheel.highlighted)
	_mouse(outside, false)

	assert_false(battle.wheel.opened)
	assert_eq(battle.game_state.gold, 200)
	assert_true(battle.game_state.towers.is_empty())
	assert_true(battle.game_state.walls.is_empty())
	assert_eq(battle.build_tile, BoardGeometry.NO_TILE)


func test_release_on_a_disabled_option_does_nothing_and_says_why() -> void:
	var battle := _battle()
	battle.game_state.gold = 50

	_hold(battle, MIDDLE)
	assert_true(battle.wheel.items.archer.disabled)
	_move(_spot(battle, battle.wheel.items.archer))
	assert_eq(battle.wheel.highlighted, battle.wheel.items.archer)
	_mouse(_spot(battle, battle.wheel.items.archer), false)

	assert_null(battle.game_state.structure_at(MIDDLE))
	assert_eq(battle.game_state.gold, 50)
	assert_false(battle.wheel.opened)
	assert_eq(battle.wheel.notice, "Need %d more gold" % (_cost(battle, "archer") - 50))


func test_touch_hold_builds_and_a_touch_tap_selects() -> void:
	var battle := _battle()
	var point: Vector2 = BoardGeometry.center(MIDDLE)

	_touch(point, true)
	battle.wheel.advance(HOLD)
	assert_true(battle.wheel.opened)
	var spot := _spot(battle, battle.wheel.items.wall)
	var drag := InputEventScreenDrag.new()
	drag.position = spot
	_view.push_input(drag, true)
	assert_eq(battle.wheel.highlighted, battle.wheel.items.wall)
	_touch(spot, false)

	var wall: SimWall = battle.game_state.structure_at(MIDDLE)
	assert_not_null(wall)
	_touch(point, true)
	_touch(point, false)
	assert_eq(battle.selected, wall)
	assert_false(battle.wheel.opened)


func test_emulated_mouse_from_touch_is_ignored_so_a_tap_counts_once() -> void:
	var battle := _battle()
	var tower: SimTower = battle.game_state.place_tower(MIDDLE, "archer")
	var event := InputEventMouseButton.new()
	event.device = InputEvent.DEVICE_ID_EMULATION
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = BoardGeometry.center(MIDDLE)
	event.pressed = true
	battle._gui_input(event)
	event.pressed = false
	battle._gui_input(event)

	assert_null(battle.selected)
	assert_eq(battle.game_state.structure_at(MIDDLE), tower)


func test_emulated_touch_from_a_mouse_click_is_ignored_so_shift_is_kept() -> void:
	var battle := _battle()
	_hold(battle, MIDDLE)
	var spot := _spot(battle, battle.wheel.items.wall)
	_move(spot)
	var copy := InputEventScreenTouch.new()
	copy.device = InputEvent.DEVICE_ID_EMULATION
	copy.position = spot
	copy.pressed = false
	battle._gui_input(copy)
	assert_true(battle.wheel.opened, "The emulated release does not choose")

	_mouse(spot, false, true)

	assert_eq(battle.choice, "wall")
	assert_true(battle.repeating)


func test_a_second_finger_does_not_steer_the_wheel() -> void:
	var battle := _battle()
	var point: Vector2 = BoardGeometry.center(MIDDLE)
	_touch(point, true)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = point + Vector2(60, 0)
	battle._gui_input(drag)

	assert_false(battle.wheel.opened, "Only the first finger's slide opens it early")


func test_escape_and_right_click_cancel_an_open_wheel() -> void:
	var battle := _battle()
	var point := _hold(battle, MIDDLE)
	_key(battle, KEY_ESCAPE)
	assert_false(battle.wheel.opened)
	assert_false(battle.paused, "Esc closes the wheel before it opens the menu")
	var spot := _spot(battle, battle.wheel.items.archer)
	_move(spot)
	_mouse(spot, false)

	_hold(battle, MIDDLE)
	_mouse(point, true, false, MOUSE_BUTTON_RIGHT)
	assert_false(battle.wheel.opened)
	_mouse(spot, false)

	assert_true(battle.game_state.towers.is_empty())
	assert_eq(battle.game_state.gold, 200)


func test_shift_release_on_a_build_option_keeps_that_tool() -> void:
	var battle := _battle()

	_choose(battle, MIDDLE, battle.wheel.items.wall, true)
	assert_eq(battle.choice, "wall")
	assert_true(battle.repeating)
	_mouse(BoardGeometry.center(Vector2i(3, 6)), true, true)
	_mouse(BoardGeometry.center(Vector2i(3, 6)), false, true)
	assert_eq(battle.game_state.walls.size(), 2)
	_key(battle, KEY_SHIFT, false, false)

	assert_eq(battle.choice, "")
	assert_eq(battle.game_state.gold, 180)


func test_slide_before_the_hold_time_opens_the_wheel_at_once() -> void:
	var battle := _battle()
	var point: Vector2 = BoardGeometry.center(MIDDLE)
	_mouse(point, true)
	_move(point + Vector2(0, -40))

	assert_true(battle.wheel.opened)


func test_short_tap_on_a_tower_selects_it_without_a_wheel() -> void:
	var battle := _battle()
	var tower: SimTower = battle.game_state.place_tower(MIDDLE, "archer")

	_mouse(BoardGeometry.center(MIDDLE), true)
	_mouse(BoardGeometry.center(MIDDLE), false)

	assert_eq(battle.selected, tower)
	assert_false(battle.wheel.opened)


func test_hold_on_a_tower_offers_round_upgrades_and_sale() -> void:
	var battle := _battle()
	var state: GameState = battle.game_state
	state.gold = 1000
	var tower: SimTower = state.place_tower(MIDDLE, "archer")
	_hold(battle, MIDDLE)

	assert_true(battle.wheel.opened)
	assert_false(battle.wheel.building)
	assert_eq(battle.selected, tower)
	assert_eq(
		battle.wheel.options,
		[battle.actions[0], battle.actions[1], battle.repair_button, battle.actions[2]]
	)
	for option: Button in battle.wheel.options:
		assert_almost_eq(option.size.x, option.size.y, 0.5, "Round")
		assert_between(option.size.x, 44.0, 72.0)
	assert_string_contains(battle.wheel.titles[battle.actions[0]], "Seraph's Eye")
	# Both upgrades show the tower's own icon, so each is named beside its circle
	assert_eq(battle.wheel.labels[battle.actions[0]], "Seraph's Eye")
	assert_eq(
		battle.wheel.labels[battle.actions[1]],
		battle.skin_name(tower.get_available_upgrades()[1].id)
	)
	assert_false(battle.wheel.labels.has(battle.actions[2]), "Sell names itself")
	var gold := state.gold
	var spot := _spot(battle, battle.actions[0])
	_move(spot)
	_mouse(spot, false)

	assert_eq(tower.tier, 2)
	assert_eq(tower.branch, "A")
	assert_lt(state.gold, gold)
	assert_false(battle.wheel.opened)
	assert_eq(battle.selected, tower, "The tower stays selected after the wheel closes")


func test_hold_on_a_wall_offers_repair_and_sale() -> void:
	var battle := _battle()
	var state: GameState = battle.game_state
	var wall: SimWall = state.place_wall(MIDDLE)
	wall.take_damage(30)
	_hold(battle, MIDDLE)
	assert_has(battle.wheel.options, battle.repair_button)
	var spot := _spot(battle, battle.repair_button)
	_move(spot)
	_mouse(spot, false)
	assert_eq(wall.hp, wall.max_hp)

	_hold(battle, MIDDLE)
	spot = _spot(battle, battle.actions[2])
	_move(spot)
	_mouse(spot, false)
	assert_true(state.walls.is_empty())
	assert_null(battle.selected)


func test_every_build_hotkey_builds_its_defense_on_the_hovered_tile() -> void:
	var battle := _battle()
	var state: GameState = battle.game_state
	state.gold = 5000
	var keys: Array = battle.wheel.items.keys()
	assert_eq(keys.size(), 7)
	for index in keys.size():
		var tile := Vector2i(index, 8)
		_move(BoardGeometry.center(tile), false)
		_key(battle, KEY_1 + index)
		var built: RefCounted = state.structure_at(tile)
		assert_not_null(built, keys[index])
		if built:
			assert_eq(built.data.id if built is SimTower else "wall", keys[index])
		assert_eq(battle.wheel.badges[battle.wheel.items[keys[index]]], str(index + 1))
	assert_eq(battle.choice, "")


func test_build_hotkeys_match_the_digit_row_by_position_and_the_number_pad() -> void:
	var battle := _battle()
	var state: GameState = battle.game_state
	state.gold = 5000
	var azerty := InputEventKey.new()
	azerty.physical_keycode = KEY_1
	azerty.keycode = KEY_AMPERSAND
	azerty.pressed = true
	_move(BoardGeometry.center(Vector2i(0, 8)), false)
	battle._input(azerty)
	_move(BoardGeometry.center(Vector2i(1, 8)), false)
	_key(battle, KEY_KP_2)

	var first: Array = battle.wheel.items.keys()
	assert_eq(state.structure_at(Vector2i(0, 8)).data.id, first[0])
	assert_eq(state.structure_at(Vector2i(1, 8)).data.id, first[1])


func test_build_hotkey_on_an_invalid_tile_builds_nothing() -> void:
	var battle := _battle()
	var state: GameState = battle.game_state
	state.place_tower(MIDDLE, "archer")
	var gold := state.gold
	for point in [
		BoardGeometry.center(MIDDLE),
		BoardGeometry.center(state.shrine.position),
		Vector2(1000, 300)
	]:
		_move(point, false)
		_key(battle, KEY_2)
	_move(BoardGeometry.center(Vector2i(3, 6)), false)
	_key(battle, KEY_8)

	assert_eq(state.gold, gold)
	assert_eq(state.towers.size(), 1)
	assert_true(state.walls.is_empty())


func test_build_hotkeys_respect_gold_and_the_unlock_kit() -> void:
	ProgressionManager.current_level = ProgressionManager.campaign_levels()[2]
	var battle := _battle(CAMPAIGN.kit_for(3, true))
	var state: GameState = battle.game_state
	state.gold = 50
	_move(BoardGeometry.center(MIDDLE), false)
	_key(battle, KEY_1)
	assert_null(state.structure_at(MIDDLE))
	assert_eq(battle.wheel.notice, "Need %d more gold" % (_cost(battle, "archer") - 50))

	state.gold = 5000
	_key(battle, KEY_5)
	assert_null(state.structure_at(MIDDLE), "Only four defenses are unlocked")
	_key(battle, KEY_4)
	assert_true(state.structure_at(MIDDLE) is SimWall)


func test_number_key_in_an_open_build_wheel_picks_that_option() -> void:
	var battle := _battle()
	var point := _hold(battle, MIDDLE)
	_move(BoardGeometry.center(Vector2i(7, 7)))

	_key(battle, KEY_2)
	_mouse(BoardGeometry.center(Vector2i(7, 7)), false)

	var tower: SimTower = battle.game_state.structure_at(MIDDLE)
	assert_not_null(tower)
	assert_eq(tower.data.id, "cannon")
	assert_false(battle.wheel.opened)
	assert_null(battle.selected)
	assert_ne(point, Vector2.ZERO)


func test_upgrade_sell_and_repair_hotkeys_act_on_the_selection() -> void:
	var battle := _battle()
	var state: GameState = battle.game_state
	state.gold = 1000
	var tower: SimTower = state.place_tower(MIDDLE, "archer")
	battle.build(MIDDLE)

	_key(battle, KEY_E)
	assert_eq(tower.tier, 2)
	assert_eq(tower.branch, "B")
	var gold := state.gold
	_key(battle, KEY_S)
	assert_true(state.towers.is_empty())
	assert_gt(state.gold, gold)

	var wall: SimWall = state.place_wall(MIDDLE)
	battle.build(MIDDLE)
	_key(battle, KEY_R)
	assert_eq(state.walls[0].hp, wall.max_hp, "Nothing to repair yet")
	wall.take_damage(40)
	battle._refresh()
	gold = state.gold
	_key(battle, KEY_R)
	assert_eq(wall.hp, wall.max_hp)
	assert_eq(state.gold, gold - wall.total_cost)
	_key(battle, KEY_Q)
	assert_eq(wall.tier, 2)


func test_upgrade_hotkeys_follow_gold_talent_prices_and_the_wave_rules() -> void:
	var battle := _battle()
	var state: GameState = battle.game_state
	var tower: SimTower = state.place_tower(MIDDLE, "archer")
	var price := Economy.upgrade_price(tower.data, 2, state.talents)
	state.gold = price - 1
	battle.build(MIDDLE)
	_key(battle, KEY_Q)
	assert_eq(tower.tier, 1)
	assert_eq(battle.wheel.notice, "Need 1 more gold")

	battle.press_launch()
	battle.build(MIDDLE)
	_key(battle, KEY_S)
	assert_eq(state.towers.size(), 1, "No sales during a wave")
	state.gold = price
	battle._refresh()
	_key(battle, KEY_Q)
	assert_eq(tower.tier, 2)
	assert_eq(state.gold, 0)


func test_tier_three_lock_blocks_the_upgrade_hotkey() -> void:
	ProgressionManager.current_level = ProgressionManager.campaign_levels()[2]
	var battle := _battle(CAMPAIGN.kit_for(3, true))
	var state: GameState = battle.game_state
	state.gold = 5000
	var tower: SimTower = state.place_tower(MIDDLE, "archer")
	assert_true(state.upgrade_tower(tower, "archer_marksman"))
	battle.build(MIDDLE)

	_key(battle, KEY_Q)
	_key(battle, KEY_E)

	assert_eq(tower.tier, 2)
	assert_string_contains(battle.wheel.notice, "Tier 3 opens")


func test_hotkeys_do_not_clash_with_space_escape_or_shift() -> void:
	var battle := _battle()
	_move(BoardGeometry.center(MIDDLE), false)
	_key(battle, KEY_SPACE)
	assert_true(battle.game_state.wave_in_progress)
	assert_true(battle.game_state.towers.is_empty())
	_key(battle, KEY_SHIFT)
	assert_true(battle.game_state.towers.is_empty())
	_key(battle, KEY_ESCAPE)
	assert_true(battle.paused)
	_key(battle, KEY_1)
	assert_true(battle.game_state.towers.is_empty(), "Hotkeys wait while paused")


func _assert_tooltips_clear(battle: Control, tile: Vector2i) -> void:
	var wheel = battle.wheel
	for option: Button in wheel.options:
		_move(_spot(battle, option))
		assert_eq(wheel.highlighted, option)
		var tip: Rect2 = wheel.tooltip_rect()
		assert_true(VIEW.encloses(tip), "%s tooltip on screen at %s" % [option.text, tile])
		for rect: Rect2 in wheel.option_rects():
			assert_false(tip.intersects(rect), "%s tooltip clear at %s" % [option.text, tile])
	_mouse(BoardGeometry.center(tile), false)


func test_tooltip_never_covers_an_option_and_stays_on_screen() -> void:
	var battle := _battle()
	battle.game_state.gold = 5000
	for tile in CORNERS + [MIDDLE, Vector2i(9, 5), Vector2i(5, 0)]:
		_hold(battle, tile)
		assert_true(battle.wheel.opened, str(tile))
		_assert_tooltips_clear(battle, tile)
	for tile in CORNERS:
		battle.game_state.place_wall(tile)
		_hold(battle, tile)
		assert_false(battle.wheel.building)
		_assert_tooltips_clear(battle, tile)


func test_wheel_stays_inside_the_board_and_clear_of_the_press_for_edge_tiles() -> void:
	var battle := _battle()
	for tile in CORNERS + [Vector2i(0, 5), Vector2i(9, 4), Vector2i(4, 0), Vector2i(6, 9)]:
		var point := _hold(battle, tile)
		assert_true(battle.wheel.opened, str(tile))
		for rect: Rect2 in battle.wheel.option_rects():
			assert_true(BoardGeometry.BOARD.encloses(rect), "%s inside the board" % tile)
		assert_null(battle.wheel.option_at(point), "%s: releasing in place cancels" % tile)
		_mouse(point, false)
		assert_eq(battle.game_state.gold, 200)


func test_options_bloom_with_a_stagger_and_release_is_not_delayed() -> void:
	var battle := _battle()
	var wheel = battle.wheel
	_mouse(BoardGeometry.center(MIDDLE), true)
	wheel.advance(wheel.HOLD_TIME)
	assert_true(wheel.opened)
	assert_almost_eq(wheel.bloom, 0.0, 0.001, "The wheel opens from the centre")
	wheel.advance(wheel.OPEN_TIME * 0.4)
	var first: Button = wheel.options[0]
	var last: Button = wheel.options[-1]
	assert_gt(first.scale.x, last.scale.x, "Options grow in turn")
	assert_lt(first.scale.x, 1.0)
	var spot := _spot(battle, wheel.items.archer)
	_move(spot)
	_mouse(spot, false)
	assert_not_null(battle.game_state.structure_at(MIDDLE), "Release acts mid-animation")
	assert_true(wheel.visible)
	wheel.advance(wheel.CLOSE_TIME * 2)
	assert_almost_eq(wheel.bloom, 0.0, 0.001)
	assert_false(wheel.items.archer.is_visible_in_tree())


func test_highlighted_option_grows_slightly() -> void:
	var battle := _battle()
	_hold(battle, MIDDLE)
	battle.wheel.advance(1.0)
	_move(_spot(battle, battle.wheel.items.frost))

	assert_gt(battle.wheel.items.frost.scale.x, 1.05)
	assert_almost_eq(battle.wheel.items.archer.scale.x, 1.0, 0.001)


func test_reduced_motion_opens_and_closes_instantly() -> void:
	SceneManager.reduced_motion = true
	var battle := _battle()
	var point := _hold(battle, MIDDLE)

	assert_eq(battle.wheel.bloom, 1.0)
	for option: Button in battle.wheel.options:
		assert_almost_eq(option.scale.x, 1.0, 0.001)
		var center: Vector2 = option.position + option.size / 2
		assert_almost_eq(center, _spot(battle, option), Vector2.ONE * 0.5)
	_mouse(point, false)
	assert_eq(battle.wheel.bloom, 0.0)
	assert_false(battle.wheel.items.archer.is_visible_in_tree())


func test_build_wheel_opens_after_an_upgrade_wheel_was_shown() -> void:
	var battle := _battle()
	battle.game_state.place_tower(MIDDLE, "archer")
	var upgrade_point := _hold(battle, MIDDLE)
	assert_true(battle.wheel.opened, "the upgrade wheel opens")
	_mouse(upgrade_point, false)

	_hold(battle, CORNERS[0])

	assert_true(battle.wheel.opened, "the build wheel opens again")
	assert_true(battle.wheel.building)


func test_hold_on_a_fully_upgraded_tower_during_a_wave_offers_repair() -> void:
	var battle := _battle()
	var state: GameState = battle.game_state
	state.gold = 50000
	var tower: SimTower = state.place_tower(MIDDLE, "archer")
	state.upgrade_tower(tower, "archer_marksman")
	state.upgrade_tower(tower, "archer_sniper")
	battle.press_launch()
	tower.hp -= 30

	_hold(battle, MIDDLE)

	assert_true(battle.wheel.opened)
	assert_eq(battle.wheel.options, [battle.repair_button])
	var spot := _spot(battle, battle.repair_button)
	_move(spot)
	_mouse(spot, false)
	assert_eq(tower.hp, tower.max_hp)
