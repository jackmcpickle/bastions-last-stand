extends GutTest

## Tapping the castle in a campaign battle opens the talents before the first wave and
## after the battle ends, and Back on the talents returns to the battle.

const SCREEN := preload("res://ui/screens/battle_screen.tscn")
const TALENTS := preload("res://ui/screens/talents.tscn")
const SAVE := "user://test_castle_talents.save"
const BUILD_TILE := Vector2i(2, 2)

var _sandbox := ProgressionSandbox.new(SAVE)
var _visited: Array[String] = []


func before_each() -> void:
	_sandbox.enter()
	_visited.clear()
	ProgressionManager.talents = TalentProgress.from_dict({"current_faction": "light"})
	ProgressionManager.completed_levels = {"ch1_lv1": {"normal": 3}}
	ProgressionManager.talents_from_battle = false


func after_each() -> void:
	ProgressionManager.talents_from_battle = false
	_sandbox.leave()


func _open(level_number: int) -> BattleScreen:
	var levels := ProgressionManager.campaign_levels()
	ProgressionManager.current_level = levels[level_number - 1] if level_number > 0 else null
	var battle: BattleScreen = SCREEN.instantiate()
	add_child_autofree(battle)
	battle.castle.navigate = func(target: String) -> void: _visited.append(target)
	return battle


func _castle(battle: BattleScreen) -> Vector2:
	return BoardGeometry.center(battle.game_state.shrine.position)


func _click(battle: BattleScreen, point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = point
	battle._gui_input(event)


func _tap(battle: BattleScreen, point: Vector2) -> void:
	_click(battle, point, true)
	_click(battle, point, false)


func test_tap_castle_before_the_first_wave_opens_talents() -> void:
	var battle := _open(2)
	var level: LevelData = ProgressionManager.current_level

	_tap(battle, _castle(battle))

	assert_eq(_visited, [CastleTalents.TALENTS_SCENE])
	assert_true(ProgressionManager.talents_from_battle)
	assert_eq(ProgressionManager.current_level, level, "Back replays the same level")


func test_tap_castle_after_a_win_opens_talents_and_queues_the_next_level() -> void:
	var battle := _open(1)
	var following: LevelData = ProgressionManager.campaign_levels()[1]
	battle.ended = true
	battle.following = following

	_click(battle, _castle(battle), true)

	assert_eq(_visited, [CastleTalents.TALENTS_SCENE])
	assert_eq(ProgressionManager.current_level, following)


func test_tap_castle_after_a_loss_returns_to_the_same_level() -> void:
	var battle := _open(2)
	var level: LevelData = ProgressionManager.current_level
	battle.ended = true

	_click(battle, _castle(battle), true)

	assert_eq(_visited, [CastleTalents.TALENTS_SCENE])
	assert_eq(ProgressionManager.current_level, level)


func test_tap_castle_after_building_explains_instead_of_leaving() -> void:
	var battle := _open(1)
	battle.game_state.gold = 5000
	battle.game_state.place_tower(BUILD_TILE, "archer")

	_tap(battle, _castle(battle))

	assert_eq(_visited, [])
	assert_false(ProgressionManager.talents_from_battle)
	assert_string_contains(battle.wheel.notice, "before wave 1")


func test_tap_castle_in_quick_play_explains_instead_of_leaving() -> void:
	var battle := _open(0)

	_tap(battle, _castle(battle))

	assert_eq(_visited, [])
	assert_string_contains(battle.wheel.notice, "without talents")


func test_tap_off_the_castle_after_the_battle_stays() -> void:
	var battle := _open(1)
	battle.ended = true

	_click(battle, BoardGeometry.center(BUILD_TILE), true)

	assert_eq(_visited, [])


func test_back_on_talents_opened_from_the_castle_returns_to_the_battle() -> void:
	ProgressionManager.current_level = ProgressionManager.campaign_levels()[0]
	ProgressionManager.talents_from_battle = true
	var screen: Control = add_child_autofree(TALENTS.instantiate())
	screen.navigate = func(target: String) -> void: _visited.append(target)

	screen.back()

	assert_eq(_visited, [screen.BATTLE_SCENE])
	assert_false(ProgressionManager.talents_from_battle)


func test_back_on_talents_from_the_hub_returns_to_the_hub() -> void:
	ProgressionManager.current_level = null
	var screen: Control = add_child_autofree(TALENTS.instantiate())
	screen.navigate = func(target: String) -> void: _visited.append(target)

	screen.back()

	assert_eq(_visited, [screen.MAIN_HUB_SCENE])


func test_back_without_a_level_ignores_a_stale_battle_flag() -> void:
	ProgressionManager.current_level = null
	ProgressionManager.talents_from_battle = true
	var screen: Control = add_child_autofree(TALENTS.instantiate())
	screen.navigate = func(target: String) -> void: _visited.append(target)

	screen.back()

	assert_eq(_visited, [screen.MAIN_HUB_SCENE])
	assert_false(ProgressionManager.talents_from_battle)


func test_talents_bought_after_a_real_win_apply_to_the_next_battle() -> void:
	ProgressionManager.completed_levels = {}
	var battle := _open(1)
	battle._finish()
	assert_eq(ProgressionManager.talent_points_available(), 3, "A flawless win earns 3 points")

	_click(battle, _castle(battle), true)
	var talent := _first_affordable_talent()
	assert_true(ProgressionManager.buy_talent(talent, 1))
	var next: BattleScreen = add_child_autofree(SCREEN.instantiate())

	assert_eq(next.level, ProgressionManager.campaign_levels()[1])
	assert_eq(next.game_state.talents.ranks, {talent: 1})


func test_tap_castle_while_paused_does_nothing() -> void:
	var battle := _open(1)
	battle._toggle_pause()

	_tap(battle, _castle(battle))
	battle.castle.tap()

	assert_eq(_visited, [])


func test_tap_castle_during_a_wave_keeps_the_battle_running() -> void:
	var battle := _open(1)
	battle.press_launch()

	_tap(battle, _castle(battle))

	assert_eq(_visited, [])
	assert_true(battle.game_state.wave_in_progress)
	assert_string_contains(battle.wheel.notice, "after the battle")


func test_tap_castle_with_a_defense_in_hand_opens_talents() -> void:
	var battle := _open(1)
	battle.choose("archer")

	_tap(battle, _castle(battle))

	assert_eq(_visited, [CastleTalents.TALENTS_SCENE])


func test_tap_castle_with_a_defense_in_hand_after_building_keeps_the_tool() -> void:
	var battle := _open(1)
	battle.game_state.place_tower(BUILD_TILE, "archer")
	battle.choose("archer")

	_tap(battle, _castle(battle))

	assert_eq(_visited, [])
	assert_eq(battle.choice, "archer")
	assert_eq(battle.hint, "Choose an empty tile")


func test_right_click_on_the_castle_after_the_battle_stays() -> void:
	var battle := _open(1)
	battle.ended = true
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	event.position = _castle(battle)

	battle._gui_input(event)

	assert_eq(_visited, [])


## Portrait moves the board, and each touch also arrives as an emulated mouse press.
func test_touch_castle_in_either_layout_opens_talents_once() -> void:
	for tall: bool in [false, true]:
		for ended: bool in [false, true]:
			_visited.clear()
			var view: SubViewport = autofree(SubViewport.new())
			add_child(view)
			view.size = PortraitLayout.TALL if tall else PortraitLayout.WIDE
			ProgressionManager.current_level = ProgressionManager.campaign_levels()[0]
			var battle: BattleScreen = SCREEN.instantiate()
			view.add_child(battle)
			battle.castle.navigate = func(target: String) -> void: _visited.append(target)
			battle._layout(tall)
			battle.ended = ended
			var point := battle.position + _castle(battle)

			for down: bool in [true, false]:
				var touch := InputEventScreenTouch.new()
				touch.index = 7
				touch.pressed = down
				touch.position = point
				view.push_input(touch)
				var copy := InputEventMouseButton.new()
				copy.button_index = MOUSE_BUTTON_LEFT
				copy.pressed = down
				copy.device = InputEvent.DEVICE_ID_EMULATION
				copy.position = point
				view.push_input(copy)

			assert_eq(_visited, [CastleTalents.TALENTS_SCENE], "tall %s, ended %s" % [tall, ended])


func _first_affordable_talent() -> String:
	for talent: String in TalentTable.TALENTS:
		if ProgressionManager.can_buy_talent(talent, 1):
			return talent
	return ""


func test_chosen_speed_and_school_tab_do_not_look_focused() -> void:
	var toggles: Array[Button] = []
	var menu: Node = load("res://ui/screens/pause_menu.gd").new()
	for screen: Node in [menu, TALENTS.instantiate()]:
		add_child_autofree(screen)
		for button: Button in screen.find_children("*", "Button", true, false):
			if button.toggle_mode:
				toggles.append(button)
	assert_eq(toggles.size(), 6, "Four speeds and two school tabs")
	for button in toggles:
		assert_ne(button.get_theme_stylebox("pressed").border_color, SceneManager.FOCUS_GOLD)
