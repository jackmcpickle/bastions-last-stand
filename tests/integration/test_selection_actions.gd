extends GutTest

## The selection panel's Upgrade, Repair and Sell buttons, for players without hotkeys.

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")
const MIDDLE := Vector2i(2, 6)

var _view: SubViewport
var _level: LevelData


func before_each() -> void:
	_level = ProgressionManager.current_level
	ProgressionManager.current_level = null


func after_each() -> void:
	ProgressionManager.current_level = _level


func _battle(kit: DefenseKit = null) -> Control:
	_view = add_child_autofree(SubViewport.new())
	_view.size = Vector2i(1280, 720)
	var battle: Control = FieldBattle.create()
	battle.kit = kit
	_view.add_child(battle)
	return battle


func _select_tower(battle: Control, gold: int) -> SimTower:
	var state: GameState = battle.game_state
	state.gold = 1000
	var tower: SimTower = state.place_tower(MIDDLE, "archer")
	state.gold = gold
	battle.build(MIDDLE)
	return tower


func _price(battle: Control, tier: int) -> int:
	return Economy.upgrade_price(battle.game_state.get_tower_data("archer"), tier, null)


func _click(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		_view.push_input(event, true)


func _key(battle: Control, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	battle._input(event)


func test_selecting_a_tower_shows_each_upgrade_path_with_its_price() -> void:
	var battle := _battle()
	var tower := _select_tower(battle, 1000)
	var panel: SelectionActions = battle.selection_actions
	var options := tower.get_available_upgrades()

	for i in 2:
		var button: Button = panel.upgrades[i]
		assert_true(button.visible)
		assert_false(button.disabled)
		assert_eq(
			button.text,
			"%s   ·   %d g" % [battle.skin_name(options[i].id), _price(battle, 2)],
		)
	assert_true(panel.repair.visible)
	assert_eq(panel.repair.text, "Repair   ·   0 g\nAlready at full HP")
	assert_eq(panel.reason, "")


func test_clicking_upgrade_buys_the_path_and_gold_the_hotkey_buys() -> void:
	var by_key := _battle()
	var keyed := _select_tower(by_key, 500)
	_key(by_key, KEY_E)
	var by_button := _battle()
	var clicked := _select_tower(by_button, 500)

	_click(by_button.selection_actions.upgrades[1])

	assert_eq(clicked.tier, 2)
	assert_eq(clicked.branch, keyed.branch)
	assert_eq(by_button.game_state.gold, by_key.game_state.gold)
	assert_eq(by_button.game_state.gold, 500 - _price(by_button, 2))
	assert_eq(by_button.selected, clicked, "The tower stays selected")
	var next := clicked.get_available_upgrades()[0]
	assert_string_contains(
		by_button.selection_actions.upgrades[0].text, by_button.skin_name(next.id)
	)


func test_upgrade_works_during_a_wave() -> void:
	var battle := _battle()
	battle.press_launch()
	var tower := _select_tower(battle, 500)

	battle.selection_actions.upgrades[0].pressed.emit()

	assert_true(battle.game_state.wave_in_progress)
	assert_eq(tower.tier, 2)
	assert_eq(tower.branch, "A")
	assert_eq(battle.game_state.gold, 500 - _price(battle, 2))


func test_upgrade_short_of_gold_is_disabled_with_the_shortfall() -> void:
	var battle := _battle()
	var tower := _select_tower(battle, _price(battle, 2) - 7)
	var button: Button = battle.selection_actions.upgrades[0]

	assert_true(button.visible)
	assert_true(button.disabled)
	assert_string_contains(button.text, "%d g" % _price(battle, 2))
	assert_string_ends_with(button.text, "\nNeed 7 more gold")
	assert_eq(battle.selection_actions.reason, "Need 7 more gold")
	button.pressed.emit()
	assert_eq(tower.tier, 1)
	assert_eq(battle.game_state.gold, _price(battle, 2) - 7)


func test_max_tier_shows_one_disabled_button_that_says_so() -> void:
	var battle := _battle()
	var tower := _select_tower(battle, 5000)
	var panel: SelectionActions = battle.selection_actions
	panel.upgrades[0].pressed.emit()
	panel.upgrades[0].pressed.emit()
	assert_eq(tower.tier, 3)
	var gold: int = battle.game_state.gold

	assert_true(panel.upgrades[0].visible)
	assert_true(panel.upgrades[0].disabled)
	assert_eq(panel.upgrades[0].text, "Max tier")
	assert_false(panel.upgrades[1].visible)
	panel.upgrades[0].pressed.emit()
	assert_eq(battle.game_state.gold, gold)


func test_tier_three_locked_by_the_campaign_names_the_level() -> void:
	ProgressionManager.current_level = ProgressionManager.campaign_levels()[2]
	var battle := _battle(CAMPAIGN.kit_for(3, true))
	var tower := _select_tower(battle, 5000)
	battle.selection_actions.upgrades[0].pressed.emit()
	assert_eq(tower.tier, 2)

	var button: Button = battle.selection_actions.upgrades[0]
	assert_true(button.disabled)
	assert_string_contains(button.text, "Tier 3 opens on level %d" % CAMPAIGN.TIER_THREE_LEVEL)
	button.pressed.emit()
	assert_eq(tower.tier, 2)


func test_buttons_follow_gold_during_a_wave() -> void:
	var battle := _battle()
	battle.press_launch()
	var price := _price(battle, 2)
	_select_tower(battle, price - 1)
	var button: Button = battle.selection_actions.upgrades[0]
	assert_true(button.disabled)

	battle.game_state.gold = price
	battle._tick()
	assert_false(button.disabled)
	assert_eq(battle.selection_actions.reason, "")

	battle.game_state.gold = price - 3
	battle._tick()
	assert_true(button.disabled)
	assert_string_ends_with(button.text, "Need 3 more gold")


func test_deselecting_hides_the_buttons() -> void:
	var battle := _battle()
	_select_tower(battle, 1000)
	var panel: SelectionActions = battle.selection_actions

	battle.choose("")

	for button: Button in panel.upgrades + [panel.repair, panel.sell]:
		assert_false(button.visible)
	_select_tower(battle, 1000)
	battle.choose("archer")
	assert_false(panel.upgrades[0].visible, "Taking a tool drops the selection")


func test_wall_repair_button_shows_the_price_and_why_it_is_refused() -> void:
	var battle := _battle()
	var state: GameState = battle.game_state
	var wall: SimWall = state.place_wall(MIDDLE)
	battle.build(MIDDLE)
	var repair: Button = battle.selection_actions.repair

	assert_true(repair.visible)
	assert_true(repair.disabled)
	assert_eq(repair.text, "Repair   ·   %d g\nAlready at full HP" % wall.total_cost)
	assert_true(battle.selection_actions.upgrades[0].visible, "Walls upgrade too")

	battle.press_launch()
	battle.build(MIDDLE)
	wall.take_damage(40)
	state.gold = wall.total_cost - 5
	battle._tick()
	assert_true(repair.disabled)
	assert_eq(battle.selection_actions.repair_reason, "Need 5 more gold")

	state.gold = wall.total_cost
	battle._tick()
	assert_false(repair.disabled)
	_click(repair)
	assert_eq(wall.hp, wall.max_hp)
	assert_eq(state.gold, 0)


func test_buttons_fit_each_layout_with_touch_sized_targets() -> void:
	var battle = add_child_autofree(FieldBattle.create())
	var state: GameState = battle.game_state
	state.place_wall(MIDDLE)
	battle.build(MIDDLE)
	var panel: SelectionActions = battle.selection_actions
	for tall in [false, true]:
		battle._layout(tall)
		var view := Vector2(PortraitLayout.TALL if tall else PortraitLayout.WIDE)
		# The details lie over the half of the board the wall is not in
		var clear := Rect2(battle.camera.center(MIDDLE), Vector2.ZERO).grow(battle.TILE / 2.0)
		var used: Array[Rect2] = [Rect2(battle.position + clear.position, clear.size)]
		for control: Button in [battle.launch, battle.add_button, battle.pause_button]:
			if control.visible:
				used.append(control.get_global_rect())
		for button: Button in panel.upgrades + [panel.repair, panel.sell]:
			assert_true(button.visible)
			var box := button.get_global_rect()
			assert_true(Rect2(Vector2.ZERO, view).encloses(box), button.text)
			assert_gte(box.size.y, 62.0 if tall else 46.0, "Touch sized")
			for other in used:
				assert_false(box.intersects(other), button.text)
			used.append(box)
	battle._layout(false)


func test_landscape_path_descriptions_clear_the_next_button_for_every_defense() -> void:
	var battle := _battle()
	var state: GameState = battle.game_state
	var panel: SelectionActions = battle.selection_actions
	var font := ThemeDB.fallback_font
	var line := font.get_height(panel.DESCRIPTION_FONT)
	for key: String in battle.KIT.keys():
		state.gold = 1000
		assert_not_null(Purchases.build(state, MIDDLE, key), key)
		battle.build(MIDDLE)
		var options: Array = battle.selected.get_available_upgrades()
		assert_eq(options.size(), 2, key)
		for i in 2:
			var text: String = battle.actions[i].tooltip_text
			var lines := font.get_multiline_string_size(
				text, HORIZONTAL_ALIGNMENT_LEFT, 340, panel.DESCRIPTION_FONT
			)
			var used := mini(roundi(lines.y / line), panel.DESCRIPTION_LINES)
			var box := panel.description_rect(i)
			assert_almost_eq(box.size.y, used * line, 0.5, "%s %d is measured" % [key, i])
			assert_false(box.intersects(panel.upgrades[i].get_rect()), key)
			var floor_y: float = WideHud.DETAILS.end.y
			if i == 0:
				floor_y = panel.upgrades[1].position.y
			assert_lte(box.end.y, floor_y, "%s path %d clears what follows" % [key, i])
		state.sell(battle.selected)
		battle.choose("")


func test_a_three_line_path_description_pushes_the_next_button_down() -> void:
	var battle := _battle()
	_select_tower(battle, 1000)
	var panel: SelectionActions = battle.selection_actions
	battle.actions[0].tooltip_text = "Short."
	panel.refresh()
	var short_top := panel.upgrades[1].position.y
	battle.actions[0].tooltip_text = "A path whose effect needs every line it can get. ".repeat(4)

	panel.refresh()

	var box := panel.description_rect(0)
	assert_almost_eq(box.size.y, 3 * ThemeDB.fallback_font.get_height(panel.DESCRIPTION_FONT), 0.5)
	assert_gt(panel.upgrades[1].position.y, short_top)
	assert_false(box.intersects(panel.upgrades[1].get_rect()))
	assert_lte(panel.description_rect(1).end.y, WideHud.DETAILS.end.y)


func _refund(battle: Control, structure: RefCounted) -> int:
	var rate: int = battle.game_state.balance_config.sell_rate_percent
	return Economy.get_sell_value(structure, rate)


func test_sell_shows_the_refund_for_a_tower_and_a_wall() -> void:
	var battle := _battle()
	var tower := _select_tower(battle, 1000)
	battle.selection_actions.upgrades[0].pressed.emit()
	var sell: Button = battle.selection_actions.sell

	assert_true(sell.visible)
	assert_false(sell.disabled)
	assert_eq(sell.text, "Sell   ·   +%d g" % _refund(battle, tower))

	var wall: SimWall = battle.game_state.place_wall(Vector2i(4, 6))
	battle.build(wall.position)
	assert_eq(sell.text, "Sell   ·   +%d g" % _refund(battle, wall))


func test_clicking_sell_refunds_and_clears_the_selection_like_the_hotkey() -> void:
	var by_key := _battle()
	_select_tower(by_key, 300)
	_key(by_key, KEY_S)
	var by_button := _battle()
	var tower := _select_tower(by_button, 300)
	var refund := _refund(by_button, tower)

	_click(by_button.selection_actions.sell)

	assert_true(by_button.game_state.towers.is_empty())
	assert_eq(by_button.game_state.gold, 300 + refund)
	assert_eq(by_button.game_state.gold, by_key.game_state.gold)
	assert_null(by_button.selected)
	assert_null(by_key.selected)
	assert_false(by_button.selection_actions.sell.visible)


func test_sell_works_during_a_wave_and_its_price_follows_the_health() -> void:
	var battle := _battle()
	var tower := _select_tower(battle, 300)
	battle.press_launch()
	battle.build(MIDDLE)
	var sell: Button = battle.selection_actions.sell
	assert_true(sell.visible)
	assert_false(sell.disabled)
	assert_eq(sell.text, "Sell   ·   +%d g" % _refund(battle, tower))

	tower.take_damage(tower.max_hp / 2)
	battle._tick()
	var half := Economy.sale_value(tower, battle.game_state)
	assert_lt(half, _refund(battle, tower))
	assert_eq(sell.text, "Sell   ·   +%d g" % half)
	assert_eq(battle.actions[2].text, "Sell\n+%d" % half, "the wheel agrees")

	var gold: int = battle.game_state.gold
	_click(sell)
	assert_true(battle.game_state.towers.is_empty())
	assert_eq(battle.game_state.gold, gold + half)
	assert_null(battle.selected)


func test_the_sell_key_works_during_a_wave() -> void:
	var battle := _battle()
	_select_tower(battle, 300)
	battle.press_launch()
	battle.build(MIDDLE)

	_key(battle, KEY_S)

	assert_true(battle.game_state.towers.is_empty())
