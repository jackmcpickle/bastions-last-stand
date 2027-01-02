extends GutTest

## The battle on a phone held upright: the same parts as the wide screen, in reach of a thumb.

const SCREEN := preload("res://ui/screens/battle_screen.tscn")
const VIEWPORT := Rect2(0, 0, 760, 1360)

var _sandbox := ProgressionSandbox.new("user://test_tall_battle.save")
var _battle: BattleScreen


func before_each() -> void:
	_sandbox.enter()
	ProgressionManager.choose_side("light")


func after_each() -> void:
	TouchMode.on = false
	CameraGestures.pinched = false
	if is_instance_valid(_battle):
		_battle.free()
	_sandbox.leave()


func _open(number: int) -> TallHud:
	if is_instance_valid(_battle):
		_battle.free()
	var levels := ProgressionManager.campaign_levels()
	ProgressionManager.current_level = levels[number - 1] if number > 0 else null
	_battle = SCREEN.instantiate()
	_battle.omen_seed = 1
	add_child(_battle)
	_battle._layout(true)
	_battle.game_state.gold = 5000
	return _battle.tall_hud


func _on_screen(box: Rect2) -> Rect2:
	return Rect2(box.position + _battle.position, box.size)


func test_the_settings_cog_stands_in_the_top_corner_and_opens_the_menu() -> void:
	_open(1)
	var cog := _battle.pause_button

	assert_eq(cog.text, "")
	assert_not_null(cog.icon)
	assert_true(Rect2(660, 0, 100, 90).encloses(_on_screen(cog.get_rect())))
	cog.pressed.emit()
	assert_true(_battle.menu.visible)


func test_the_wide_screen_still_names_the_settings_button() -> void:
	_open(1)
	_battle._layout(false)
	assert_eq(_battle.pause_button.text, "Settings")
	assert_null(_battle.pause_button.icon)


func test_every_roster_fits_the_strip_under_the_heading() -> void:
	var font := ThemeDB.fallback_font
	for number in range(0, 11):
		var hud := _open(number)
		for wave in range(1, 31 if number == 0 else 11):
			var data := OmenEffects.wave(_battle.game_state, wave)
			var spots := hud.roster_spots(data)
			assert_eq(spots.size(), data.spawns.size())
			for i in spots.size():
				var caption := "x%d" % data.spawns[i].count
				var count := font.get_string_size(caption, 0, -1, TallHud.ROSTER_FONT).x
				var where := "level %d wave %d %s" % [number, wave, data.spawns[i].enemy_id]
				assert_true(TallHud.ROSTER.encloses(spots[i]), where)
				assert_lte(spots[i].size.y + 2 + count, spots[i].size.x, where)


func test_warnings_lie_on_the_board_clear_of_the_gates_and_their_words_fit() -> void:
	var font := ThemeDB.fallback_font
	var seen := 0
	for number in range(0, 11):
		var hud := _open(number)
		for wave in range(0, 10):
			_battle.game_state.current_wave = wave
			_battle._refresh()
			var box := hud.warning_box()
			if not box.has_area() or _battle.omen_picker.visible:
				continue
			seen += 1
			var where := "level %d wave %d" % [number, wave + 1]
			assert_true(_battle.camera.view.encloses(box), where)
			for gate in _battle.hud.gate_boxes():
				assert_false(box.intersects(gate), where)
			for threat in _battle.hud.warnings():
				var title := font.get_string_size(WaveWarning.title(threat), 0, -1, 22).x
				var advice := font.get_string_size(WaveWarning.advice(threat), 0, -1, 22).x
				assert_lte(58 + title, 340.0, where)
				assert_lte(340 + advice, box.size.x, where)
	assert_gt(seen, 10)


func test_arrows_to_hidden_gates_stand_in_sight_clear_of_the_warnings() -> void:
	var seen := 0
	for number in range(0, 11):
		var hud := _open(number)
		for wave in range(0, 10):
			_battle.game_state.current_wave = wave
			_battle._refresh()
			var hidden := _battle.hud.gate_arrows()
			for arrow in hidden:
				seen += 1
				var spot := Rect2(arrow[0], Vector2.ZERO).grow(14)
				var where := "level %d wave %d" % [number, wave + 1]
				assert_true(_battle.camera.view.encloses(spot), where)
				assert_false(hud.warning_box().intersects(spot), where)
	assert_gt(seen, 10)


func test_the_omen_cards_leave_the_warnings_and_the_buttons_in_sight() -> void:
	for number in range(3, 11):
		var hud := _open(number)
		for wave: int in BattleScreen.CAMPAIGN.OMEN_ROUNDS:
			_battle.game_state.current_wave = wave
			_battle._refresh()
			if not _battle.omen_picker.visible:
				continue
			var cards := _battle.omen_picker.get_rect()
			assert_false(cards.intersects(hud.warning_box()), "level %d" % number)
			assert_false(cards.intersects(_battle.launch.get_rect()), "level %d" % number)
			assert_false(cards.intersects(TallHud.GUIDE), "level %d" % number)


func test_the_details_never_cover_the_defense_they_describe() -> void:
	for number in [1, 7, 10]:
		var hud := _open(number)
		var map := _battle.game_state.map_data
		for y in map.height:
			for x in map.width:
				var tile := Vector2i(x, y)
				if not map.can_build_wall(tile) or tile == _battle.game_state.shrine.position:
					continue
				_battle.camera.look_at(tile)
				if not Purchases.build(_battle.game_state, tile, "archer"):
					continue
				_battle.build(tile)
				var box := hud.details_box()
				var defense := Rect2(_battle.camera.center(tile), Vector2.ZERO).grow(30)
				assert_true(TallHud.PANEL.encloses(box), str(tile))
				assert_false(box.intersects(defense), "level %d %s" % [number, tile])
				assert_false(box.intersects(TallHud.GUIDE), str(tile))
				_battle.selected = null
				_battle.game_state.gold = 5000
				break  # One tile a row is enough


func test_upgrade_descriptions_fit_beside_their_buttons() -> void:
	var font := ThemeDB.fallback_font
	_open(10)
	var state := _battle.game_state
	var tile := state.shrine.position + Vector2i(3, 0)
	for side in ["light", "dark"]:
		for key: String in _battle.KIT:
			state.gold = 5000
			assert_not_null(Purchases.build(state, tile, key), key)
			_battle.build(tile)
			for i in _battle._options().size():
				var words: String = _battle.actions[i].tooltip_text
				var tall := font.get_multiline_string_size(
					words, 0, TallHud.DESCRIPTION.size.x, TallHud.DESCRIPTION_FONT
				)
				assert_lte(tall.y, TallHud.UPGRADE_STEP, "%s path %d" % [key, i])
				var lines := roundi(tall.y / font.get_height(TallHud.DESCRIPTION_FONT))
				assert_lte(lines, int(TallHud.DESCRIPTION.size.y), "%s path %d" % [key, i])
			_battle.selection.sell(state)
			_battle.selected = null


func test_the_build_list_leaves_every_tile_of_a_small_board_in_reach() -> void:
	_open(1)
	_battle._toggle_add()
	var view := _battle.camera.view
	for button: Button in _battle.buttons.values():
		assert_false(view.intersects(button.get_rect()), button.text)
	var shown := _battle.camera.shown()
	assert_almost_eq(shown.size.y, BoardGeometry.board.size.y * _battle.camera.zoom, 0.5)
	assert_eq(_battle.get_node("Ground").position, _battle.camera.offset)

	_battle._toggle_add()
	assert_eq(_battle.camera.view, BoardCamera.TALL_VIEW)
	assert_eq(_battle.get_node("Ground").position, _battle.camera.offset)


func test_result_buttons_stay_apart_after_a_win() -> void:
	_open(1)
	_battle.game_state.current_wave = 10
	_battle._finish()
	_battle._refresh()
	assert_not_null(_battle.following)
	var used: Array[Rect2] = [_battle.panel.scroll_box()]
	for button: Button in [_battle.launch, _battle.levels_button, _battle.retry_button]:
		assert_true(button.visible, button.text)
		assert_true(VIEWPORT.encloses(_on_screen(button.get_rect())), button.text)
		for other in used:
			assert_false(button.get_rect().intersects(other), button.text)
		used.append(button.get_rect())


func test_guidance_and_the_call_button_stand_clear_of_the_board() -> void:
	for box: Rect2 in [TallHud.GUIDE, TallHud.CALL]:
		assert_false(BoardCamera.TALL_VIEW.intersects(box), "No tile or gate lies under it")
		assert_false(TallHud.PANEL.intersects(box))
		assert_false(TallHud.LAUNCH.intersects(box))
	_open(1)
	assert_true(_battle.hud.covers(TallHud.GUIDE.get_center()), "a press there never builds")


func test_the_build_list_says_what_is_missing_during_a_wave() -> void:
	_open(1)
	_battle.press_launch()
	for tick in 600:
		if EarlyCall.can_call(_battle.game_state):
			break
		_battle._tick()
	assert_true(_battle.call_button.button.visible)

	_battle._toggle_add()
	assert_false(_battle.call_button.button.visible, "its room is the guidance line's")
	assert_eq(_battle._guide(), "Tap a defense, then tap a tile")
	_battle.game_state.gold = 0
	_battle.choose("archer")
	assert_string_starts_with(_battle._guide(), "Need")

	_battle._toggle_add()
	assert_false(_battle.adding)
	assert_true(_battle.call_button.button.visible)


func test_the_zoom_buttons_return_when_an_inspected_enemy_falls() -> void:
	_open(1)
	_battle.press_launch()
	for tick in 100:
		if not _battle.game_state.enemies.is_empty():
			break
		_battle._tick()
	_battle.inspected = _battle.game_state.enemies[0]
	_battle._refresh()
	assert_false(_battle.hud.closer.visible)

	_battle.game_state.remove_enemy(_battle.inspected, true)
	_battle._tick()

	assert_null(_battle.inspected)
	assert_true(_battle.hud.closer.visible)
