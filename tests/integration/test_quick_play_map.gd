extends GutTest

## Quick play on its own large map: camera, controls and building, held either way up.

const SCREEN := preload("res://ui/screens/battle_screen.tscn")
## A tile of the pit left of the castle, and one of ground beside it
const PIT := Vector2i(5, 8)
const GROUND := Vector2i(13, 7)

var _sandbox := ProgressionSandbox.new("user://test_quick_play_map.save")
var _battle: BattleScreen


func before_each() -> void:
	_sandbox.enter()
	ProgressionManager.choose_side("light")
	ProgressionManager.current_level = null
	_battle = SCREEN.instantiate()
	add_child(_battle)
	_battle.input_grace.duration_ms = 0


func after_each() -> void:
	_battle.free()
	_sandbox.leave()


func _tap(tile: Vector2i) -> void:
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = _battle.camera.center(tile)
		event.pressed = down
		_battle._gui_input(event)


func test_it_fills_the_screen_and_runs_past_it_both_ways_up() -> void:
	for tall: bool in [false, true]:
		_battle._layout(tall)
		var camera := _battle.camera

		assert_true(camera.is_close(), "tall %s" % tall)
		assert_true(camera.view.has_point(camera.center(_battle.game_state.shrine.position)))
		for gate in _battle.game_state.map_data.spawn_points:
			assert_false(camera.view.has_point(camera.center(gate)), "gate %s" % gate)


func test_a_tap_builds_on_ground_and_not_over_a_pit() -> void:
	_battle.camera.fit()
	_battle.show_view()
	_tap(PIT)
	assert_false(_battle.wheel.opened)

	_tap(GROUND)
	assert_true(_battle.wheel.opened)
	assert_eq(_battle.build_tile, GROUND)


func test_every_roster_fits_between_the_screen_edges() -> void:
	for wave in BattleScreen.CAMPAIGN.ROUNDS:
		_battle.game_state.current_wave = wave
		assert_true(Rect2(0, 0, 1280, 720).encloses(_battle.hud.roster_box()), "wave %d" % wave)


func test_a_win_and_a_retry_leave_the_campaign_alone() -> void:
	var before := ProgressionManager.completed_levels.duplicate(true)
	_battle.game_state.current_wave = 10
	_battle._finish()
	_battle._refresh()

	assert_true(_battle.ended)
	assert_false(_battle.omen_picker.visible)
	assert_eq(_battle.talent_line, "")
	assert_eq(ProgressionManager.completed_levels, before)


func test_the_omen_cards_leave_the_long_roster_in_sight() -> void:
	for cleared: int in BattleScreen.CAMPAIGN.ENDLESS_OMEN_ROUNDS:
		_battle.game_state.current_wave = cleared
		_battle._refresh()
		var roster := _battle.hud.roster_box()

		assert_true(_battle.omen_picker.visible)
		assert_true(roster.has_area())
		assert_false(_battle.omen_picker.get_rect().intersects(roster), "round %d" % cleared)


func test_the_hud_counts_waves_without_a_last_one() -> void:
	assert_eq(_battle.hud.wave_text(24), "Wave  24")


func test_a_beaten_wave_is_saved_as_the_best_at_once() -> void:
	_finish_round(1)
	assert_eq(_battle.endless.text(), "You held 1 wave")
	_finish_round(12)

	assert_eq(_battle.endless.text(), "You held 12 waves")
	assert_eq(_battle.endless.best_text(), "New best!")
	assert_eq(int(_sandbox.saved().best_wave), 12)


func test_a_called_wave_does_not_count_until_it_is_beaten() -> void:
	_battle.press_launch()
	_battle.game_state.process_spawns(1000000)
	_battle.call_button.press()

	assert_eq(_battle.game_state.current_wave, 2)
	assert_eq(_battle.endless.held, 0)
	assert_eq(ProgressionManager.best_wave, 0)


func test_a_shorter_run_keeps_the_best() -> void:
	ProgressionManager.best_wave = 30
	_battle.endless = EndlessRun.new()
	_finish_round(4)

	assert_eq(ProgressionManager.best_wave, 30)
	assert_eq(_battle.endless.best_text(), "Best: 30")


func test_the_best_wave_survives_a_reload_and_a_code_but_not_a_reset() -> void:
	ProgressionManager.best_wave = 17
	ProgressionManager.save_progression()
	ProgressionManager.best_wave = 0
	ProgressionManager.load_progression()
	assert_eq(ProgressionManager.best_wave, 17)

	var code := SaveTransfer.export_code(ProgressionManager.save_data())
	assert_eq(SaveTransfer.import_code(code).data.best_wave, 17)

	ProgressionManager.reset_progress()
	assert_eq(ProgressionManager.best_wave, 0)


func test_a_save_without_a_best_wave_has_none_and_an_impossible_one_is_refused() -> void:
	var old := ProgressionManager.save_data()
	old.erase("best_wave")
	assert_eq(SaveMigration.migrate(old).best_wave, 0)

	old.best_wave = -3
	var refused := SaveTransfer.import_code(SaveTransfer.export_code(old))
	assert_false(refused.ok())
	assert_eq(refused.detail, "an impossible best wave")


func _finish_round(wave: int) -> void:
	_battle.game_state.current_wave = wave
	_battle.game_state.wave_in_progress = true
	_battle.game_state.spawn_queue.clear()
	_battle.game_state.enemies.clear()
	_battle._tick()
