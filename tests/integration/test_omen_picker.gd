extends GutTest

const SCREEN := preload("res://ui/screens/battle_screen.tscn")

var _sandbox := ProgressionSandbox.new("user://test_omen_picker.save")


func before_each() -> void:
	_sandbox.enter()
	ProgressionManager.current_level = ProgressionManager.campaign_levels()[4]


func after_each() -> void:
	_sandbox.leave()


func _battle(offer_seed := 4) -> BattleScreen:
	var battle: BattleScreen = SCREEN.instantiate()
	battle.omen_seed = offer_seed
	add_child_autofree(battle)
	battle.input_grace.duration_ms = 0
	return battle


## Plays round `number` through the screen's own tick with nothing left to fight.
func _clear_round(battle: BattleScreen, number: int) -> void:
	battle.game_state.current_wave = number - 1
	battle.press_launch()
	battle.game_state.spawn_queue.clear()
	battle.game_state.enemies.clear()
	battle._tick()
	battle.omen_picker.grace.duration_ms = 0


func _key(battle: BattleScreen, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	battle.get_viewport().push_input(event)


func _click(battle: BattleScreen, control: Control) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		battle.get_viewport().push_input(event, true)


func test_round_three_opens_the_picker_and_holds_the_next_wave() -> void:
	var battle := _battle()
	_clear_round(battle, 2)
	assert_false(battle.omen_picker.visible)
	battle.choose("archer")

	_clear_round(battle, 3)

	assert_true(battle.omen_picker.visible)
	assert_eq(battle.omen_picker.cards.size(), 3)
	assert_eq(battle.choice, "", "the tool is put down")
	assert_true(battle.launch.disabled)
	assert_false(battle.add_button.visible)
	battle.press_launch()
	assert_false(battle.game_state.wave_in_progress)


func test_keyboard_chooses_and_accepts() -> void:
	var battle := _battle()
	_clear_round(battle, 3)
	_key(battle, KEY_SPACE)
	assert_true(battle.omen_picker.visible, "Space takes nothing before a card is chosen")

	_key(battle, KEY_2)
	_key(battle, KEY_DOWN)
	var id := battle.omen_picker.cards[2].id
	assert_eq(battle.omen_picker.chosen, 2)
	_key(battle, KEY_ENTER)

	assert_false(battle.omen_picker.visible)
	assert_eq(battle.game_state.omens.taken, [id] as Array[String])
	assert_eq(battle.omen_badges.badges.size(), 1)
	assert_false(battle.launch.disabled)
	_key(battle, KEY_SPACE)
	assert_true(battle.game_state.wave_in_progress)


func test_pointer_chooses_then_accepts_in_both_layouts() -> void:
	var window := get_tree().root
	var before := window.size
	var report: CanvasLayer = window.get_node_or_null("GutRunner/GutLayer")
	if report:
		report.hide()  # GUT's own window lies over the right half and takes the clicks
	for tall: bool in [false, true]:
		window.size = PortraitLayout.TALL if tall else PortraitLayout.WIDE
		window.content_scale_size = window.size
		var battle := _battle()
		battle._layout(tall)
		_clear_round(battle, 3)
		var screen := Vector2(PortraitLayout.TALL if tall else PortraitLayout.WIDE)
		for button: Button in battle.omen_picker.cards + [battle.omen_picker.accept]:
			assert_true(Rect2(Vector2.ZERO, screen).encloses(button.get_global_rect()))
			assert_gte(button.size.y, 64.0)
		_click(battle, battle.omen_picker.accept)
		assert_eq(battle.game_state.omens.taken.size(), 0)
		_click(battle, battle.omen_picker.cards[0])
		assert_eq(battle.omen_picker.chosen, 0)
		_click(battle, battle.omen_picker.accept)
		assert_eq(battle.game_state.omens.taken.size(), 1, "tall %s" % tall)
		battle.queue_free()
		await get_tree().process_frame
	if report:
		report.show()
	window.size = before
	window.content_scale_size = PortraitLayout.WIDE


func test_a_stray_press_as_the_wave_ends_chooses_nothing() -> void:
	var battle := _battle()
	_clear_round(battle, 3)
	battle.omen_picker.grace.duration_ms = 60000

	_key(battle, KEY_1)
	_click(battle, battle.omen_picker.cards[0])

	assert_eq(battle.omen_picker.chosen, -1)


func test_escape_pauses_over_the_picker_and_resumes_to_the_same_cards() -> void:
	var battle := _battle()
	_clear_round(battle, 3)
	var ids := battle.game_state.omens.offer(battle.game_state)
	_key(battle, KEY_1)

	_key(battle, KEY_ESCAPE)
	assert_true(battle.paused)
	assert_gt(battle.menu.get_index(), battle.omen_picker.get_index(), "the menu is on top")
	battle.omen_picker.take()
	assert_eq(battle.game_state.omens.taken.size(), 0)
	_key(battle, KEY_ESCAPE)

	assert_false(battle.paused)
	assert_true(battle.omen_picker.visible)
	assert_eq(battle.game_state.omens.offer(battle.game_state), ids)
	assert_eq(battle.omen_picker.chosen, 0, "the choice is kept")


func test_leave_dialog_holds_the_picker() -> void:
	var battle := _battle()
	_clear_round(battle, 3)
	battle.omen_picker.choose(0)

	battle._levels()
	assert_true(battle.leave_dialog.visible)
	battle.omen_picker.take()
	assert_eq(battle.game_state.omens.taken.size(), 0)
	battle.leave_dialog.hide()
	battle.omen_picker.take()

	assert_eq(battle.game_state.omens.taken.size(), 1)


func test_second_offer_leaves_out_the_first_omen_and_the_badges_explain_both() -> void:
	var battle := _battle()
	for number in [3, 6]:
		_clear_round(battle, number)
		battle.omen_picker.choose(0)
		battle.omen_picker.take()
	var taken := battle.game_state.omens.taken

	assert_eq(taken.size(), 2)
	assert_ne(taken[0], taken[1])
	assert_eq(battle.omen_badges.badges.size(), 2)
	battle.omen_badges.badges[1].pressed.emit()
	assert_eq(battle.omen_badges.open, taken[1])


func test_a_new_attempt_has_no_omens_and_draws_its_own_offers() -> void:
	var first := _battle()
	_clear_round(first, 3)
	first.omen_picker.choose(0)
	first.omen_picker.take()

	var retry := _battle()
	assert_eq(retry.game_state.omens.taken.size(), 0)
	assert_eq(retry.omen_badges.badges.size(), 0)

	var seen := {}
	for attempt in 12:
		var battle := _battle(-1)
		battle.game_state.current_wave = 3
		seen[battle.game_state.omens.offer(battle.game_state)] = true
	assert_gt(seen.size(), 1)


func test_roster_shows_the_wave_the_omen_will_send() -> void:
	var battle := _battle()
	var state := battle.game_state
	var wave := state.wave_data.get_wave(4)
	var plain := OmenEffects.enemy_hp(
		battle.game_state, battle.game_state.get_enemy_data("grunt"), wave
	)

	OmenEffects.grant(state, "blood_moon")

	assert_gt(
		OmenEffects.enemy_hp(battle.game_state, battle.game_state.get_enemy_data("grunt"), wave),
		plain
	)
	state.current_wave = 4
	assert_eq(
		OmenEffects.enemy_hp(battle.game_state, battle.game_state.get_enemy_data("grunt"), wave),
		state.spawn_enemy_at_position("grunt", Vector2.ONE).hp
	)


func test_the_first_two_levels_never_open_the_picker() -> void:
	for index in 2:
		ProgressionManager.current_level = ProgressionManager.campaign_levels()[index]
		var battle := _battle()

		_clear_round(battle, 3)

		assert_false(battle.omen_picker.visible, "level %d" % (index + 1))
		battle.press_launch()
		assert_true(battle.game_state.wave_in_progress)


func test_quick_play_offers_omens_and_needs_an_answer() -> void:
	ProgressionManager.current_level = null
	var battle := _battle()

	for number: int in BattleScreen.CAMPAIGN.OMEN_ROUNDS:
		_clear_round(battle, number)
		assert_true(battle.omen_picker.visible, "round %d" % number)
		assert_true(battle.launch.disabled)
		battle.omen_picker.choose(0)
		battle.omen_picker.take()
		assert_false(battle.omen_picker.visible)

	assert_eq(battle.game_state.omens.taken.size(), 2)
	assert_eq(battle.omen_badges.badges.size(), 2)
