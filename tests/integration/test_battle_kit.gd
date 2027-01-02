extends GutTest

## The battle screen offers only what the level's kit allows.

const SCREEN := preload("res://ui/screens/battle_screen.tscn")
const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")
const ALL_SEVEN := ["archer", "cannon", "frost", "flame", "lightning", "support", "wall"]

var _original_level: LevelData


func before_each() -> void:
	_original_level = ProgressionManager.current_level


func after_each() -> void:
	ProgressionManager.current_level = _original_level


func _open(level_number: int, kit: DefenseKit = null) -> Control:
	var levels := ProgressionManager.campaign_levels()
	ProgressionManager.current_level = levels[level_number - 1] if level_number > 0 else null
	var battle: Control = SCREEN.instantiate()
	battle.kit = kit
	add_child_autofree(battle)
	battle.game_state.gold = 5000
	return battle


func _assert_wheel_spreads_evenly(battle: Control, count: int) -> void:
	var wheel = battle.wheel
	wheel.press(BoardGeometry.center(Vector2i(2, 6)))
	wheel.advance(1.0)
	wheel.advance(1.0)
	assert_eq(wheel.options.size(), count)
	var index := 0
	for key in wheel.items:
		var item: Button = wheel.items[key]
		var expected: Vector2 = Vector2.UP.rotated(TAU * index / count) * wheel.radius
		assert_almost_eq(wheel.slots[item], expected, Vector2.ONE, key)
		assert_almost_eq(item.position + item.size / 2, wheel.center + expected, Vector2.ONE, key)
		index += 1


func _select_tier_two(battle: Control, structure: RefCounted, upgrade_id: String) -> void:
	var state: GameState = battle.game_state
	if structure is SimTower:
		assert_true(state.upgrade_tower(structure, upgrade_id))
	else:
		assert_true(state.upgrade_wall(structure, upgrade_id))
	battle.build(structure.position)


func test_ready_restricted_kit_lists_only_allowed_defenses() -> void:
	var battle := _open(3, CAMPAIGN.kit_for(3, true))

	assert_eq(battle.buttons.keys(), ["archer", "cannon", "frost", "wall"])
	battle._layout(true)
	var index := 0
	for key in battle.buttons:
		var place := Vector2(72, TallHud.LIST_TOP)
		place += TallHud.LIST_STEP * Vector2(index % 2, index >> 1)
		assert_eq(battle.buttons[key].position, place, key + " leaves no gap")
		index += 1


func test_ready_restricted_kit_fills_the_wheel_with_only_allowed_defenses() -> void:
	var battle := _open(3, CAMPAIGN.kit_for(3, true))

	assert_eq(battle.wheel.items.keys(), ["archer", "cannon", "frost", "wall"])
	_assert_wheel_spreads_evenly(battle, 4)


func test_ready_first_level_offers_only_archers_and_walls() -> void:
	var battle := _open(1)

	assert_eq(battle.buttons.keys(), ["archer", "wall"])
	assert_eq(battle.wheel.items.keys(), ["archer", "wall"])
	_assert_wheel_spreads_evenly(battle, 2)
	assert_true(battle.game_state.kit.limited)


func test_ready_gate_off_shows_all_seven_on_the_first_level() -> void:
	var battle := _open(1, CAMPAIGN.kit_for(1, false))

	assert_eq(battle.buttons.keys(), ALL_SEVEN)
	assert_eq(battle.wheel.items.keys(), ALL_SEVEN)
	_assert_wheel_spreads_evenly(battle, 7)
	assert_false(battle.game_state.kit.limited)


func test_ready_quick_play_shows_all_seven() -> void:
	var battle := _open(0)

	assert_eq(battle.buttons.keys(), ALL_SEVEN)
	assert_eq(battle.wheel.items.keys(), ALL_SEVEN)
	assert_true(battle.game_state.kit.tier_three)


func test_build_locked_defense_is_refused_by_the_game_state() -> void:
	var battle := _open(3, CAMPAIGN.kit_for(3, true))

	battle.choose("flame")
	battle.build(Vector2i(2, 2))

	assert_eq(battle.game_state.towers.size(), 0)
	assert_eq(battle.game_state.gold, 5000)


func test_show_actions_locked_tier_three_tower_option_is_shown_disabled() -> void:
	var battle := _open(3, CAMPAIGN.kit_for(3, true))
	var tower: SimTower = battle.game_state.place_tower(Vector2i(2, 2), "archer")
	_select_tier_two(battle, tower, "archer_marksman")

	for index in 2:
		assert_true(battle.actions[index].visible, "Option %d stays on the wheel" % index)
		assert_true(battle.actions[index].disabled)
		assert_string_contains(battle.actions[index].text, "Locked")
	assert_string_contains(battle.wheel.titles[battle.actions[0]], "Last Rites")
	battle._action(0)
	assert_eq(tower.tier, 2)


func test_show_actions_locked_tier_three_wall_option_is_shown_disabled() -> void:
	var battle := _open(3, CAMPAIGN.kit_for(3, true))
	var wall: SimWall = battle.game_state.place_wall(Vector2i(2, 2))
	_select_tier_two(battle, wall, "wall_reinforced")

	for index in 2:
		assert_true(battle.actions[index].visible, "Option %d stays on the wheel" % index)
		assert_true(battle.actions[index].disabled)
		assert_string_contains(battle.actions[index].text, "Locked")
	battle._action(0)
	assert_eq(wall.tier, 2)


func test_show_actions_open_tier_three_option_shows_its_price() -> void:
	var battle := _open(6, CAMPAIGN.kit_for(6, true))
	var tower: SimTower = battle.game_state.place_tower(Vector2i(6, 6), "archer")
	_select_tier_two(battle, tower, "archer_marksman")

	assert_false(battle.actions[0].disabled)
	assert_string_contains(battle.actions[0].text, "%d g" % tower.data.upgrade_cost_t3)
	battle._action(0)
	assert_eq(tower.tier, 3)


func test_show_actions_locked_tier_three_leaves_tier_two_open() -> void:
	var battle := _open(3, CAMPAIGN.kit_for(3, true))
	var tower: SimTower = battle.game_state.place_tower(Vector2i(2, 2), "archer")

	battle.build(tower.position)

	assert_false(battle.actions[0].disabled)
	assert_string_contains(battle.actions[0].text, "%d g" % tower.data.upgrade_cost_t2)
