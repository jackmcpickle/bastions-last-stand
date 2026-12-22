extends GutTest

## When the Light comic after level 3 plays, where it leads and how the Story screen
## replays it. Runs on a throwaway save.

const BATTLE := "res://ui/screens/battle_screen.tscn"
const HUB := "res://ui/screens/main_hub.tscn"
const STORY := "res://ui/screens/story_intro.tscn"
const PLAYER := ComicLibrary.PLAYER_SCENE
const COMIC := "comic_light_ch1_lv3"

var _sandbox := ProgressionSandbox.new("user://test_comic_story.save")
var _visited: Array[String] = []


func before_each() -> void:
	_sandbox.enter()
	ComicLibrary.queued = ""
	ComicLibrary.onward = ""
	_visited = []


func after_each() -> void:
	ComicLibrary.queued = ""
	ComicLibrary.onward = ""
	ProgressionManager.talents_from_battle = false
	_sandbox.leave()


func _go(target: String) -> void:
	_visited.append(target)


## A finished battle on campaign level `number`, counted from 1.
func _finished(number: int, won := true) -> BattleScreen:
	ProgressionManager.current_level = ProgressionManager.campaign_levels()[number - 1]
	var battle: BattleScreen = add_child_autofree(load(BATTLE).instantiate())
	battle.set_process(false)
	battle.castle.navigate = _go
	if not won:
		battle.game_state.shrine.hp = 0
	battle._finish()
	return battle


func _reach_level_3(side: String) -> void:
	ProgressionManager.choose_side(side)
	for id in ["ch1_lv1", "ch1_lv2"]:
		ProgressionSandbox.win(id, "normal", 100)


func _open(scene: String) -> Control:
	var screen: Control = load(scene).instantiate()
	screen.navigate = _go
	add_child_autofree(screen)
	return screen


func test_first_win_of_level_3_plays_the_comic_then_the_next_level() -> void:
	_reach_level_3("light")
	var battle := _finished(3)

	battle.press_launch()

	assert_eq(_visited, [PLAYER] as Array[String])
	var player := _open(PLAYER)
	assert_eq(player.id, COMIC)
	assert_eq(ComicLibrary.queued, "", "taken by the player")
	player.finish()
	assert_eq(_visited, [PLAYER, BATTLE] as Array[String])
	assert_eq(ProgressionManager.current_level.id, "ch2_lv1")
	assert_true(ProgressionManager.has_seen_story(COMIC))


func test_first_win_of_level_3_plays_the_comic_then_the_level_list() -> void:
	_reach_level_3("light")
	var battle := _finished(3)

	battle._levels()

	assert_eq(_visited, [PLAYER] as Array[String])
	_open(PLAYER).finish()
	assert_eq(_visited, [PLAYER, HUB] as Array[String])
	assert_null(ProgressionManager.current_level)


func test_first_win_of_level_3_plays_the_comic_then_the_talents() -> void:
	_reach_level_3("light")
	var battle := _finished(3)

	battle.castle.tap()
	_open(PLAYER).finish()

	assert_eq(_visited, [PLAYER, CastleTalents.TALENTS_SCENE] as Array[String])
	assert_true(ProgressionManager.talents_from_battle)


func test_retry_after_the_first_win_plays_the_comic_then_level_3_again() -> void:
	_reach_level_3("light")
	var battle := _finished(3)

	battle._speed()
	_open(PLAYER).finish()

	assert_eq(_visited, [PLAYER, BATTLE] as Array[String])
	assert_eq(ProgressionManager.current_level.id, "ch1_lv3")


func test_replaying_level_3_never_plays_it_again() -> void:
	_reach_level_3("light")
	_finished(3).press_launch()
	_open(PLAYER).finish()
	_visited.clear()

	_finished(3).press_launch()

	assert_eq(_visited, [BATTLE] as Array[String])


func test_a_player_already_past_level_3_is_not_interrupted() -> void:
	_reach_level_3("light")
	ProgressionSandbox.win("ch1_lv3", "easy", 40)
	assert_false(ProgressionManager.has_seen_story(COMIC))

	_finished(3).press_launch()

	assert_eq(_visited, [BATTLE] as Array[String])


func test_losing_level_3_plays_nothing_and_the_win_after_it_does() -> void:
	_reach_level_3("light")
	var lost := _finished(3, false)
	lost.press_launch()
	lost._levels()
	assert_eq(_visited, [BATTLE, HUB] as Array[String])

	_finished(3).press_launch()

	assert_eq(_visited[-1], PLAYER)


func test_other_levels_play_nothing() -> void:
	_reach_level_3("light")
	ProgressionManager.completed_levels = {}

	_finished(2).press_launch()

	assert_eq(_visited, [BATTLE] as Array[String])


func test_dark_side_carries_on_without_a_comic() -> void:
	_reach_level_3("dark")
	var battle := _finished(3)

	battle.press_launch()
	battle._levels()

	assert_eq(battle.comic, "")
	assert_eq(_visited, [BATTLE, HUB] as Array[String])
	assert_eq(ComicLibrary.unlocked(), [] as Array[String])


func test_each_side_keeps_its_own_seen_comics() -> void:
	_reach_level_3("light")
	ProgressionManager.mark_story_seen(COMIC)

	ProgressionManager.choose_side("dark")
	assert_false(ProgressionManager.has_seen_story(COMIC))
	assert_eq(ComicLibrary.unlocked(), [] as Array[String])

	ProgressionManager.choose_side("light")
	assert_eq(ComicLibrary.unlocked(), [COMIC] as Array[String])


func test_seen_comic_survives_a_reload_and_a_save_code_and_reset_clears_it() -> void:
	_reach_level_3("light")
	ProgressionManager.mark_story_seen(COMIC)
	ProgressionManager.load_progression()
	assert_true(ProgressionManager.has_seen_story(COMIC))
	var code := ProgressionManager.export_save_code()

	assert_true(ProgressionManager.reset_progress())
	assert_false(ProgressionManager.has_seen_story(COMIC))

	assert_true(ProgressionManager.import_save_code(code).ok())
	assert_true(ProgressionManager.has_seen_story(COMIC))


func test_story_screen_offers_no_comic_before_level_3_is_won() -> void:
	_reach_level_3("light")

	assert_null(_open(STORY).get_node_or_null(COMIC))


func test_story_screen_replays_a_comic_and_returns_to_the_story() -> void:
	_reach_level_3("light")
	ProgressionManager.mark_story_seen(COMIC)
	var story := _open(STORY)
	var button: Button = story.get_node(COMIC)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = button.get_global_rect().get_center()

	story.reveal()
	story._input(press)
	assert_eq(_visited, [] as Array[String], "the press belongs to the button")
	button.pressed.emit()

	assert_eq(_visited, [PLAYER] as Array[String])
	var player := _open(PLAYER)
	assert_eq(player.id, COMIC)
	player.finish()
	assert_eq(_visited, [PLAYER, STORY] as Array[String])


func test_story_screen_replays_a_comic_from_its_number_key() -> void:
	_reach_level_3("light")
	ProgressionManager.mark_story_seen(COMIC)
	var story := _open(STORY)
	assert_string_starts_with(story.get_node(COMIC).text, "1  ")
	var press := InputEventKey.new()
	press.pressed = true

	press.keycode = KEY_2
	story._input(press)
	assert_true(story.is_complete(), "a number with no comic acts like any key")
	press.keycode = KEY_1
	story._input(press)

	assert_eq(_visited, [PLAYER] as Array[String])


func test_comic_opens_from_the_number_pad() -> void:
	_reach_level_3("light")
	ProgressionManager.mark_story_seen(COMIC)
	var story := _open(STORY)
	story.reveal()
	var press := InputEventKey.new()
	press.keycode = KEY_KP_1
	press.physical_keycode = KEY_KP_1
	press.pressed = true

	story._input(press)

	assert_eq(_visited, [PLAYER] as Array[String])


func test_quick_clicks_through_the_comic_do_not_start_the_next_wave() -> void:
	_reach_level_3("light")
	ProgressionManager.current_level = ProgressionManager.campaign_levels()[3]
	# Its own viewport: the test runner's panel would take the clicks.
	var view: SubViewport = add_child_autofree(SubViewport.new())
	view.size = Vector2i(1280, 720)
	var battle: BattleScreen = load(BATTLE).instantiate()
	view.add_child(battle)
	battle.set_process(false)

	for tall: bool in [false, true]:
		battle._layout(tall)
		battle.input_grace.duration_ms = 60000
		_click(view, battle.launch)
		assert_false(battle.game_state.wave_in_progress)
	battle._layout(false)
	battle.input_grace.duration_ms = 0
	_click(view, battle.launch)

	assert_true(battle.game_state.wave_in_progress)


## A real click, so the button gets it unless the screen takes it first.
func _click(view: SubViewport, button: Button) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		view.push_input(event, true)


func test_comic_number_key_goes_by_position_on_an_azerty_keyboard() -> void:
	_reach_level_3("light")
	ProgressionManager.mark_story_seen(COMIC)
	var story := _open(STORY)
	var press := InputEventKey.new()
	press.keycode = KEY_AMPERSAND
	press.physical_keycode = KEY_1
	press.pressed = true

	story._input(press)

	assert_eq(_visited, [PLAYER] as Array[String])


func test_quick_presses_through_the_comic_do_not_start_the_next_wave() -> void:
	_reach_level_3("light")
	ProgressionManager.current_level = ProgressionManager.campaign_levels()[3]
	var battle: BattleScreen = add_child_autofree(load(BATTLE).instantiate())
	battle.set_process(false)
	battle.input_grace.duration_ms = 60000
	var press := InputEventKey.new()
	press.keycode = KEY_SPACE
	press.pressed = true

	battle._input(press)
	assert_false(battle.game_state.wave_in_progress)
	battle.input_grace.duration_ms = 0
	battle._input(press)

	assert_true(battle.game_state.wave_in_progress)


func test_story_screen_offers_the_comic_to_a_player_already_past_level_3() -> void:
	_reach_level_3("light")
	ProgressionSandbox.win("ch1_lv3", "normal", 100)

	assert_not_null(_open(STORY).get_node_or_null(COMIC))


func test_story_buttons_fit_both_layouts() -> void:
	_reach_level_3("light")
	ProgressionManager.mark_story_seen(COMIC)
	var story := _open(STORY)
	for tall: bool in [false, true]:
		story._layout(tall)
		var button: Button = story.get_node(COMIC)
		assert_true(story._page.encloses(button.get_rect()))
		assert_lte(button.get_minimum_size().x, button.size.x, "the caption fits")
		if tall:
			assert_gte(button.size.y, float(PortraitLayout.MIN_TOUCH))


func test_player_opened_on_its_own_previews_without_saving() -> void:
	ProgressionManager.choose_side("light")
	var player := _open(PLAYER)

	player.finish()

	assert_eq(ProgressionManager.story_seen, [] as Array[String])
	assert_eq(_visited, [HUB] as Array[String])
