extends GutTest

## Playing on campaign maps that run past the screen, on wide and tall screens.

const SCREEN := preload("res://ui/screens/battle_screen.tscn")
const LEVEL := 7
## A tile of open air beside level 7's lower arm, and one of ground near the shrine
const AIR := Vector2i(6, 10)
const GROUND := Vector2i(11, 5)

var _sandbox := ProgressionSandbox.new("user://test_custom_maps.save")
var _battle: BattleScreen


func before_each() -> void:
	_sandbox.enter()
	ProgressionManager.choose_side("light")
	_battle = _open(LEVEL)


func after_each() -> void:
	if is_instance_valid(_battle):
		_battle.free()
	_sandbox.leave()


func _open(number: int) -> BattleScreen:
	ProgressionManager.current_level = ProgressionManager.campaign_levels()[number - 1]
	var battle: BattleScreen = SCREEN.instantiate()
	battle.omen_seed = 1
	add_child(battle)
	battle.game_state.gold = 5000
	return battle


func _touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = down
	_battle._gui_input(event)


func _tap(tile: Vector2i) -> void:
	var point := _battle.camera.center(tile)
	_touch(point, true)
	_touch(point, false)


func test_a_large_map_opens_at_playing_distance_with_the_shrine_in_view() -> void:
	var camera := _battle.camera

	assert_eq(camera.zoom, 1.0)
	assert_true(camera.is_close())
	assert_true(camera.view.has_point(camera.center(_battle.game_state.shrine.position)))
	assert_false(camera.view.has_point(camera.center(_battle.game_state.map_data.spawn_points[0])))


func test_one_finger_moves_a_large_map_from_the_start() -> void:
	var from := _battle.camera.center(GROUND)
	var before := _battle.camera.offset
	_touch(from, true)
	var slide := InputEventScreenDrag.new()
	for step in 4:
		slide.position = from + Vector2(-30, 0) * (step + 1)
		_battle._gui_input(slide)
	_touch(slide.position, false)

	assert_lt(_battle.camera.offset.x, before.x)
	assert_eq(_battle.game_state.towers.size(), 0)


func test_a_tap_on_open_air_opens_nothing() -> void:
	_battle.camera.fit()
	_battle.show_view()
	_tap(AIR)
	assert_false(_battle.wheel.opened)

	_tap(GROUND)
	assert_true(_battle.wheel.opened)
	assert_eq(_battle.build_tile, GROUND)


func test_a_tall_screen_shows_the_board_between_the_heading_and_the_buttons() -> void:
	_battle._layout(true)
	var camera := _battle.camera

	assert_eq(camera.view, BoardCamera.TALL_VIEW)
	assert_true(camera.view.encloses(camera.shown()))
	assert_true(camera.view.has_point(camera.center(_battle.game_state.shrine.position)))
	for button: Button in [_battle.hud.closer, _battle.hud.further]:
		assert_true(camera.view.encloses(button.get_rect()), button.text)
	for button: Button in [_battle.add_button, _battle.launch, _battle.pause_button]:
		assert_true(button.visible, button.text)
		assert_false(camera.view.intersects(button.get_rect()), button.text)
	# The map runs on under the buttons, where presses must not reach it
	assert_true(_battle.hud.covers(Vector2(400, 1180)))
	assert_eq(_battle.hud.tile_at(Vector2(400, 1180)), BoardGeometry.NO_TILE)


func test_turning_the_phone_keeps_the_place_and_closes_the_build_list() -> void:
	_battle.free()
	_battle = _open(10)  # Runs past the screen both ways, upright too
	var middle := _battle.camera.to_board(_battle.camera.view.get_center())
	_battle._layout(true)
	assert_almost_eq(_battle.camera.to_board(_battle.camera.view.get_center()), middle, Vector2.ONE)
	_battle._toggle_add()
	assert_true(_battle.adding)

	_battle._layout(false)

	assert_false(_battle.adding)
	assert_false(_battle.add_button.visible)
	assert_eq(_battle.camera.view, BoardCamera.VIEW)
	assert_true(WideHud.BAR.encloses(_battle.launch.get_rect()))


func test_the_result_never_covers_the_castle() -> void:
	for number in range(1, 11):
		_battle.free()
		_battle = _open(number)
		for tall: bool in [false, true]:
			_battle._layout(tall)
			_battle.camera.fit()
			var box := _battle.panel.scroll_box()
			var castle := _battle.camera.center(_battle.game_state.shrine.position)

			assert_false(box.has_point(castle), "level %d tall %s" % [number, tall])
			assert_true(_battle.camera.view.encloses(box), "level %d tall %s" % [number, tall])


func test_the_omen_cards_stay_on_screen_and_keep_the_board_still() -> void:
	var state := _battle.game_state
	state.current_wave = BattleScreen.CAMPAIGN.OMEN_ROUNDS[0]
	_battle._refresh()
	assert_true(_battle.omen_picker.visible)
	var picker := _battle.omen_picker.get_rect()
	assert_true(Rect2(0, 0, 1280, 720).encloses(picker))
	assert_false(picker.intersects(WideHud.BAR))

	_tap(Vector2i(17, 6))

	assert_false(_battle.wheel.opened)
	assert_eq(state.towers.size(), 0)


func test_the_omen_cards_leave_every_roster_in_sight() -> void:
	for number in range(BattleScreen.CAMPAIGN.OMEN_FIRST_LEVEL, 11):
		_battle.free()
		_battle = _open(number)
		for wave: int in BattleScreen.CAMPAIGN.OMEN_ROUNDS:
			_battle.game_state.current_wave = wave
			_battle._refresh()
			var roster := _battle.hud.roster_box()

			assert_true(roster.has_area(), "level %d" % number)
			assert_false(_battle.omen_picker.get_rect().intersects(roster), "level %d" % number)


func test_a_campaign_win_names_its_gold_and_talent_points() -> void:
	_battle.talent_line = "+3 talent points"
	assert_string_contains(_battle.panel.rewards(), "campaign gold   •   +3 talent points")

	_battle.talent_line = ""
	assert_true(_battle.panel.rewards().ends_with("campaign gold"))


func test_the_roster_and_warnings_never_hide_a_gate() -> void:
	for number in range(1, 11):
		_battle.free()
		_battle = _open(number)
		_battle.camera.fit()
		for wave in BattleScreen.CAMPAIGN.ROUNDS:
			_battle.game_state.current_wave = wave
			var spot := "level %d wave %d" % [number, wave + 1]
			var hud := _battle.hud
			assert_true(Rect2(0, 0, WideHud.ROSTER_END, 720).encloses(hud.roster_box()), spot)
			for gate in _battle.game_state.map_data.spawn_points:
				var portal := Rect2(_battle.camera.center(gate), Vector2.ZERO)
				portal = portal.grow(_battle.camera.tile_size() / 2)
				assert_false(hud.roster_box().intersects(portal), "roster, " + spot)
				assert_false(hud.warning_box().intersects(portal), "warnings, " + spot)


func test_the_warnings_clear_a_gate_beside_the_omen_cards_when_they_fit() -> void:
	_battle.free()
	_battle = _open(5)
	_battle.camera.fit()
	for wave: int in BattleScreen.CAMPAIGN.OMEN_ROUNDS:
		_battle.game_state.current_wave = wave
		_battle._refresh()
		var warnings := _battle.hud.warning_box()

		assert_true(_battle.omen_picker.visible)
		assert_false(_battle.omen_picker.get_rect().intersects(warnings), "round %d" % wave)
		for gate in _battle.game_state.map_data.spawn_points:
			assert_false(warnings.has_point(_battle.camera.center(gate)), "round %d" % wave)


func test_every_result_title_stays_clear_of_the_stars() -> void:
	var font := ThemeDB.fallback_font
	for title: String in ["Shrine defended", "Campaign cleared"]:
		var px := BattlePanel.title_font(title)
		var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x

		assert_true(width <= BattlePanel.TITLE_WIDTH, title)
		assert_gt(px, 28, "%s stays large" % title)
