extends GutTest

## Leaving a battle and coming back. An unfinished battle is offered again; one that was won
## or lost never is.

const SCREEN := preload("res://ui/screens/battle_screen.tscn")
const HUB := preload("res://ui/screens/main_hub.tscn")
const FOLDER := "user://test_battles"

var _sandbox := ProgressionSandbox.new("user://test_battle_resume.save")
var _battle: BattleScreen


func before_each() -> void:
	_sandbox.enter()
	ProgressionManager.choose_side("light")
	BattleStore.folder = FOLDER
	BattleStore.erase_all()


func after_each() -> void:
	if is_instance_valid(_battle):
		_battle.free()
	BattleStore.erase_all()
	BattleStore.folder = ""
	_sandbox.leave()


## Level `number`, or Endless play for 0. The screen before it is closed, as when switching.
func _open(number: int) -> BattleScreen:
	if is_instance_valid(_battle):
		_battle.free()
	ProgressionManager.current_level = _level(number)
	_battle = SCREEN.instantiate()
	_battle.omen_seed = 1
	add_child(_battle)
	if _battle.keeper.card:
		_battle.keeper.card.grace.duration_ms = 0
	return _battle


func _level(number: int) -> LevelData:
	return ProgressionManager.campaign_levels()[number - 1] if number else null


## Two towers and some ticks into the first wave
func _fight(number: int, ticks := 120) -> BattleScreen:
	var battle := _open(number)
	battle.game_state.gold = 500
	var shrine := battle.game_state.shrine.position
	battle.game_state.place_tower(shrine + Vector2i(-2, -2), "archer")
	battle.game_state.place_tower(shrine + Vector2i(2, -2), "archer")
	battle.press_launch()
	for tick in ticks:
		battle._tick()
	return battle


func _saved_now() -> Dictionary:
	return BattleSnapshot.take(_battle.game_state)


func test_switching_away_and_losing_the_app_keeps_the_battle() -> void:
	for number: int in [0, 1]:
		for what: int in [
			NOTIFICATION_APPLICATION_PAUSED,
			NOTIFICATION_APPLICATION_FOCUS_OUT,
			NOTIFICATION_WM_CLOSE_REQUEST,
		]:
			if is_instance_valid(_battle):
				_battle.free()  # Keeps the battle once more
			BattleStore.erase_all()
			var battle := _fight(number)
			battle.keeper.notification(what)
			var left := _saved_now()
			# The app is gone without another word
			battle.keeper._battle = null

			_open(number)
			assert_not_null(_battle.keeper.card, "level %d" % number)
			_battle.keeper.card.go_on.pressed.emit()

			assert_eq(_saved_now(), left, "level %d goes on exactly" % number)
			assert_null(_battle.keeper.card)


func test_a_crash_costs_only_the_last_seconds() -> void:
	_fight(0)
	_battle.keeper._process(BattleKeeper.EVERY + 0.1)
	var left := _saved_now()
	for tick in 20:
		_battle._tick()
	_battle.keeper._battle = null

	_open(0)
	_battle.keeper.card.go_on.pressed.emit()

	assert_eq(_saved_now(), left)


func test_what_is_built_before_and_between_waves_is_kept_too() -> void:
	for cleared: int in [0, 1]:
		_open(1)
		var state := _battle.game_state
		state.current_wave = cleared
		state.gold = 500
		state.place_tower(state.shrine.position + Vector2i(-2, -2), "archer")
		_battle.keeper._process(BattleKeeper.EVERY + 0.1)
		_battle.keeper._battle = null  # A crash

		_open(1)
		assert_eq(BattleKeeper.on_file(_level(1)).towers, 1, "after wave %d" % cleared)
		_battle.keeper.card.start_again.pressed.emit()


func test_selling_everything_before_the_first_wave_leaves_no_battle() -> void:
	_open(1)
	var state := _battle.game_state
	var tower := state.place_tower(state.shrine.position + Vector2i(-2, -2), "archer")
	_battle.keeper.keep()
	assert_false(BattleKeeper.on_file(_level(1)).is_empty())

	state.sell(tower)
	_open(1)

	assert_null(_battle.keeper.card)


func test_every_wave_is_kept_as_it_starts_and_ends() -> void:
	_open(0)
	_battle.press_launch()
	await wait_process_frames(1)
	assert_true(BattleKeeper.on_file(null).fighting)
	_battle.game_state.spawn_queue.clear()
	_battle.game_state.enemies.clear()
	_battle._tick()
	await wait_process_frames(1)

	var left := BattleKeeper.on_file(null)
	assert_eq([left.wave, left.fighting], [2, false])


func test_a_battle_taken_up_mid_wave_waits_for_the_player() -> void:
	_fight(1)
	_open(1)
	_battle.keeper.card.go_on.pressed.emit()
	var before := _saved_now()

	_battle._process(0.25)
	assert_eq(_saved_now(), before, "nothing moves yet")
	assert_eq(_battle.launch.text, "Resume")
	assert_false(_battle.menu.visible, "the board can be looked at")
	assert_string_contains(_battle._guide(), "Resume")
	_battle.pause_button.pressed.emit()
	assert_true(_battle.menu.visible, "Settings still opens")
	assert_true(_battle.paused)
	_battle.menu.resume_requested.emit()
	assert_false(_battle.paused)
	_battle._process(0.25)
	assert_ne(_saved_now(), before)


func test_a_lost_battle_is_over_for_good() -> void:
	for number: int in [0, 1]:
		_fight(number)
		_battle.keeper.keep()
		assert_false(BattleKeeper.on_file(_level(number)).is_empty())

		_battle.game_state.damage_shrine(1000000)
		assert_true(BattleKeeper.on_file(_level(number)).is_empty(), "at once")
		_battle._tick()
		_battle.keeper.notification(NOTIFICATION_APPLICATION_PAUSED)
		_open(number)

		assert_null(_battle.keeper.card, "level %d" % number)
		assert_true(_battle.untouched())


func test_a_won_battle_is_over_too() -> void:
	_fight(1)
	_battle.keeper.keep()
	_battle.game_state.current_wave = 10
	_battle.game_state.spawn_queue.clear()
	_battle.game_state.enemies.clear()
	_battle._tick()
	assert_true(_battle.ended)
	await wait_process_frames(1)

	_open(1)
	assert_null(_battle.keeper.card)


func test_starting_again_gives_the_old_battle_up() -> void:
	_fight(1)
	_open(1)
	_battle.keeper.card.start_again.pressed.emit()

	assert_true(_battle.untouched())
	assert_false(_battle.paused)
	_open(1)
	assert_null(_battle.keeper.card)


func test_looking_at_the_question_and_leaving_changes_nothing() -> void:
	_fight(1)
	_battle.keeper.keep()
	var left := BattleStore.read(BattleStore.key(_level(1), "light"))
	_open(1)
	_battle.keeper.notification(NOTIFICATION_APPLICATION_PAUSED)
	_battle.press_launch()
	assert_not_null(_battle.keeper.card)
	assert_false(_battle.game_state.wave_in_progress, "nothing starts behind it")

	_open(1)

	assert_not_null(_battle.keeper.card)
	assert_eq(BattleStore.read(BattleStore.key(_level(1), "light")).battle, left.battle)


func test_an_untouched_battle_is_not_kept() -> void:
	_open(1)
	_battle.keeper.keep()
	_open(1)
	assert_null(_battle.keeper.card)


func test_each_map_and_side_keeps_its_own_battle() -> void:
	_fight(1, 60)
	_fight(0, 30)
	_open(2)
	assert_null(_battle.keeper.card, "level 2 has none")
	assert_eq(BattleKeeper.on_file(_level(1)).wave, 1)
	assert_eq(BattleKeeper.on_file(null).wave, 1)

	ProgressionManager.choose_side("dark")
	_open(1)
	assert_null(_battle.keeper.card, "the other side has its own")
	_fight(1, 90)

	ProgressionManager.choose_side("light")
	assert_eq(BattleKeeper.on_file(null).wave, 1, "switching sides drops nothing")
	_open(1)
	assert_not_null(_battle.keeper.card)
	ProgressionManager.choose_side("dark")
	_open(1)
	assert_not_null(_battle.keeper.card)


func test_endless_play_goes_on_with_its_omens_talents_and_count() -> void:
	_open(0)
	var state := _battle.game_state
	OmenEffects.grant(state, "war_drums")
	state.current_wave = 5
	_battle.endless.hold(5)
	assert_true(state.draft.take(state, "righteousness_smite"))
	_battle.keeper.keep()

	_open(0)
	_battle.keeper.card.go_on.pressed.emit()

	assert_eq(_battle.game_state.omens.taken, ["war_drums"] as Array[String])
	assert_eq(_battle.game_state.talents.ranks, {"righteousness_smite": 5})
	assert_eq(_battle.endless.held, 5)
	assert_eq(_battle.omen_badges.badges.size(), 1)
	assert_false(_battle.omen_picker.visible, "already answered")


func test_a_file_that_makes_no_sense_is_ignored() -> void:
	_fight(1)
	_battle.keeper.keep()
	var path := BattleStore._path(BattleStore.key(_level(1), "light"))
	_battle.free()
	var whole := FileAccess.get_file_as_bytes(path)
	var flipped := whole.duplicate()
	flipped[whole.size() / 2] ^= 1
	for bytes: PackedByteArray in [PackedByteArray(), whole.slice(0, 900), flipped]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer(bytes)
		file.close()
		_open(1)
		assert_null(_battle.keeper.card)
		_battle.free()


func test_a_battle_that_no_longer_fits_says_so_and_starts_fresh() -> void:
	_fight(1)
	_battle.keeper.keep()
	var name := BattleStore.key(_level(1), "light")
	var file := BattleStore.read(name)
	_battle.free()
	file.battle.towers[0].id = "trebuchet"
	BattleStore.write(name, file)
	_open(1)
	_battle.keeper.card.go_on.pressed.emit()

	assert_true(_battle.untouched())
	assert_false(_battle.paused)
	assert_string_contains(_battle.wheel.notice, "can't be continued")
	assert_false(BattleStore.has(name))


func test_leaving_says_that_the_battle_waits() -> void:
	_fight(1)
	_battle._levels()
	assert_true(_battle.leave_dialog.visible)
	assert_string_contains(_battle.leave_dialog.dialog_text, "waits for you")
	_battle.leave_dialog.hide()


func test_the_level_list_marks_unfinished_battles() -> void:
	_fight(1)
	_battle.free()
	_fight(0)
	_battle.free()
	var hub = add_child_autofree(HUB.instantiate())

	assert_string_contains(hub.get_node("QuickPlay").text, "wave 1 ›")
	assert_eq(hub._rows[0]._status.text, "Wave 1 ›")
	assert_string_contains(hub._rows[0].tooltip_text, "Continue")
	assert_false(hub._rows[1]._status.text.begins_with("Wave"))


func test_resetting_the_game_drops_the_battles() -> void:
	_fight(1)
	_battle.keeper.keep()
	_battle.keeper._battle = null
	assert_true(ProgressionManager.reset_progress())
	assert_true(BattleKeeper.on_file(null).is_empty())
	assert_eq(DirAccess.get_files_at(FOLDER).size(), 0)


## An online save is applied like a code, by itself, when another device has moved on.
func test_a_save_code_or_an_online_save_leaves_the_battles() -> void:
	var code := ProgressionManager.export_save_code()
	_fight(1)
	_battle.keeper.keep()
	_battle.keeper._battle = null

	assert_true(ProgressionManager.import_save_code(code).ok())

	assert_eq(BattleKeeper.on_file(_level(1)).wave, 1)


func test_lessons_and_made_up_battles_are_not_kept() -> void:
	ProgressionManager.current_level = null
	var battle = add_child_autofree(FieldBattle.create())
	assert_null(battle.keeper)


func test_the_card_fits_and_reads_well_both_ways_up() -> void:
	_fight(1)
	_open(1)
	var card := _battle.keeper.card
	await wait_process_frames(1)
	var font := ThemeDB.fallback_font
	for tall: bool in [false, true]:
		_battle._layout(tall)
		var canvas := Vector2(PortraitLayout.TALL if tall else PortraitLayout.WIDE)
		assert_eq(card.get_global_rect().position, Vector2.ZERO)
		assert_eq(card.size, canvas)
		assert_true(Rect2(Vector2.ZERO, canvas).encloses(card._panel.get_global_rect()))
		for button: Button in [card.go_on, card.start_again]:
			assert_gte(button.get_global_rect().size.y, 64.0 if tall else 46.0)
	for words in card.lines():
		assert_lt(font.get_string_size(words, 0, -1, 24).x, ResumeCard.PANEL.x - 20, words)
	assert_eq(ResumeCard.ago(20), "just now")
	assert_eq(ResumeCard.ago(3700), "1 hour ago")
	assert_eq(ResumeCard.ago(172800), "2 days ago")


func test_keys_answer_the_card() -> void:
	_fight(1)
	_open(1)
	await wait_process_frames(1)
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_ENTER
	_battle.keeper.card._input(key)
	assert_null(_battle.keeper.card)
	assert_eq(_battle.game_state.current_wave, 1)
