extends GutTest

## The battle screen of Endless play: a talent every five waves and three omens in every ten.

const SCREEN := preload("res://ui/screens/battle_screen.tscn")

var _sandbox := ProgressionSandbox.new("user://test_endless_choices.save")
var _battle: BattleScreen


func before_each() -> void:
	_sandbox.enter()
	ProgressionManager.choose_side("light")
	_battle = _open()


func after_each() -> void:
	if is_instance_valid(_battle):
		_battle.free()
	_sandbox.leave()


func _open(number := 0) -> BattleScreen:
	if is_instance_valid(_battle):
		_battle.free()
	var level: LevelData = ProgressionManager.campaign_levels()[number - 1] if number else null
	ProgressionManager.current_level = level
	var battle: BattleScreen = SCREEN.instantiate()
	battle.omen_seed = 1
	add_child(battle)
	battle.omen_picker.grace.duration_ms = 0
	return battle


func _clear(wave: int) -> OmenPicker:
	_battle.game_state.current_wave = wave
	_battle._refresh()
	_battle.omen_picker.grace.duration_ms = 0
	return _battle.omen_picker


func test_a_cleared_fifth_wave_offers_talents_and_taking_one_goes_on() -> void:
	var picker := _clear(5)
	assert_true(picker.visible)
	assert_true(picker.cards.all(func(card: OmenCard) -> bool: return card is TalentCard))
	assert_eq(_battle.launch.text, "Choose a talent")
	assert_true(_battle.launch.disabled)
	assert_string_contains(_battle._guide(), "talent")
	assert_true(picker.accept.disabled)

	picker.cards[0].pressed.emit()
	var id := picker.cards[0].id
	assert_eq(picker.accept.text, "Learn %s" % TalentTable.TALENTS[id].name)
	picker.accept.pressed.emit()

	assert_false(picker.visible)
	assert_eq(_battle.game_state.draft.taken, [id] as Array[String])
	assert_false(_battle.launch.disabled)
	_battle.press_launch()
	assert_true(_battle.game_state.wave_in_progress)


func test_omen_waves_still_offer_omens() -> void:
	for wave: int in [3, 6, 9, 13]:
		var picker := _clear(wave)
		assert_true(picker.visible, "wave %d" % wave)
		assert_false(picker.cards[0] is TalentCard)
		assert_eq(_battle.launch.text, "Choose an omen")
		picker.choose(0)
		assert_string_starts_with(picker.accept.text, "Accept")
		picker.take()
		assert_false(picker.visible)


func test_no_choice_comes_after_other_waves_or_in_the_campaign() -> void:
	for wave: int in [1, 2, 4, 7, 8]:
		assert_false(_clear(wave).visible, "wave %d" % wave)
	_battle = _open(4)
	assert_false(_clear(5).visible)


func test_talents_learned_in_a_run_never_reach_the_campaign() -> void:
	var picker := _clear(5)
	picker.choose(0)
	picker.take()

	assert_eq(ProgressionManager.talent_ranks(), {})
	_battle = _open()
	assert_eq(_battle.game_state.talents.ranks, {}, "nor the next run")


func test_ranks_bought_in_the_campaign_do_not_start_an_endless_run() -> void:
	ProgressionSandbox.win("ch1_lv1", "normal", 100)
	assert_true(ProgressionManager.buy_talent("righteousness_smite", 1))
	_battle = _open()

	assert_eq(_battle.game_state.talents.ranks, {})


func test_every_talents_words_fit_its_card_in_both_layouts() -> void:
	var font := ThemeDB.fallback_font
	for id: String in TalentTree.PATHS:
		var card: TalentCard = add_child_autofree(TalentCard.new(id))
		card.size = OmenPicker.CARD.size
		for large: bool in [false, true]:
			card.large = large
			var tall := font.get_multiline_string_size(
				TalentCard.words(id), 0, card.words_width(), card.words_size()
			)
			var lines := roundi(tall.y / font.get_height(card.words_size()))
			assert_between(lines, 1, TalentCard.TEXT_LINES, id)


func test_six_omens_leave_the_roster_and_the_name_in_sight() -> void:
	for id: String in OmenTable.OMENS:
		OmenEffects.grant(_battle.game_state, id)
	for tall: bool in [false, true]:
		_battle._layout(tall)
		for wave: int in [20, 29]:
			_battle.game_state.current_wave = wave
			_battle._refresh()
			_battle.omen_picker.hide()
			var badges := _battle.omen_badges
			assert_eq(badges.badges.size(), 6)
			var left := badges.position.x + badges.badges[0].position.x
			if tall:
				var title := ThemeDB.fallback_font.get_string_size("Endless play", 0, -1, 28).x
				assert_gt(left, 72 + title)
			else:
				assert_lt(_battle.hud.roster_box().end.x, left, "wave %d" % wave)
				assert_lte(_battle.call_button.button.get_rect().end.x, left)


func test_the_breakers_trail_shows_only_before_waves_with_breakers() -> void:
	for number in [1, 5]:
		_battle = _open(number)
		_battle.omen_picker.hide()
		var state := _battle.game_state
		for wave in range(0, 10):
			state.current_wave = wave
			_battle.painter.forget_routes()
			var kinds := state.wave_data.get_wave(wave + 1).get_enemy_types()
			var come := "breaker" in kinds or "battering_ram" in kinds or "siege_golem" in kinds
			var roads := _battle.painter.breaker_roads()
			assert_eq(roads.size(), state.map_data.spawn_points.size() if come else 0)
			for i in roads.size():
				var gate := state.map_data.spawn_points[i]
				assert_eq(roads[i], state.pathfinding.get_breaker_path(gate))


func test_the_breakers_trail_stays_while_their_wave_is_fought() -> void:
	_battle = _open(5)
	_battle.press_launch()
	assert_eq(_battle.painter.breaker_roads().size(), 2 if _breakers_in(1) else 0)
	_battle = _open(5)
	_battle.game_state.current_wave = 1
	_battle._refresh()
	_battle.press_launch()

	assert_true(_battle.game_state.wave_in_progress)
	assert_true(_breakers_in(2))
	assert_eq(_battle.painter.breaker_roads().size(), 2)


func _breakers_in(wave: int) -> bool:
	return "breaker" in _battle.game_state.wave_data.get_wave(wave).get_enemy_types()


func test_what_stands_on_the_breakers_trail_is_marked() -> void:
	_battle = _open(5)
	var state := _battle.game_state
	state.gold = 5000
	state.current_wave = 1
	var road := state.pathfinding.get_breaker_path(state.map_data.spawn_points[0])
	var ahead := road[road.size() / 2]
	assert_not_null(state.place_wall(ahead))
	_battle.painter.forget_routes()

	assert_has(_battle.painter.breaches(), ahead)
