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

		assert_true(_battle.wide)
		assert_true(camera.is_close(), "tall %s" % tall)
		assert_true(camera.view.has_point(camera.center(_battle.game_state.shrine.position)))
		for gate in _battle.game_state.map_data.spawn_points:
			assert_false(camera.view.has_point(camera.center(gate)), "gate %s" % gate)


func test_a_tap_builds_on_ground_and_not_over_a_pit() -> void:
	_battle.camera.fit(true)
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
	for cleared: int in BattleScreen.CAMPAIGN.OMEN_ROUNDS:
		_battle.game_state.current_wave = cleared
		_battle._refresh()
		var roster := _battle.hud.roster_box()

		assert_true(_battle.omen_picker.visible)
		assert_true(roster.has_area())
		assert_false(_battle.omen_picker.get_rect().intersects(roster), "round %d" % cleared)
