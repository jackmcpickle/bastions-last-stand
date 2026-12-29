extends GutTest

## When each side's comics play, where they lead, and how the level list's story buttons
## replay them. Runs on a throwaway save.

const BATTLE := "res://ui/screens/battle_screen.tscn"
const HUB := "res://ui/screens/main_hub.tscn"
const PLAYER := ComicLibrary.PLAYER_SCENE
const COMIC := "comic_light_ch1_lv3"
## Each side's story in order
const STORIES := {
	"light": ["intro_light", COMIC, "comic_light_ch2_lv4", "comic_light_ch3_lv3"],
	"dark": ["intro_dark", "comic_dark_ch1_lv3", "comic_dark_ch2_lv4", "comic_dark_ch3_lv3"],
}

var _sandbox := ProgressionSandbox.new("user://test_comic_story.save")
var _visited: Array[String] = []


func before_each() -> void:
	_sandbox.enter()
	ComicLibrary.queued.clear()
	ComicLibrary.onward = ""
	_visited = []


func after_each() -> void:
	ComicLibrary.queued.clear()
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
	assert_true(ComicLibrary.queued.is_empty(), "taken by the player")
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

	battle.retry_button.pressed.emit()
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


func test_player_opened_on_its_own_previews_without_saving() -> void:
	ProgressionManager.choose_side("light")
	var player := _open(PLAYER)

	player.finish()

	assert_eq(ProgressionManager.story_seen, [] as Array[String])
	assert_eq(_visited, [HUB] as Array[String])


## Wins every level up to `number`, counted from 1.
func _win_to(number: int) -> void:
	for level in ProgressionManager.campaign_levels().slice(0, number):
		ProgressionSandbox.win(level.id, "normal", 100)


func test_each_side_has_an_opening_and_one_part_per_chapter() -> void:
	for side: String in STORIES:
		var ids: Array = ComicLibrary.COMICS.keys().filter(
			func(id: String) -> bool: return ComicLibrary.COMICS[id].side == side
		)
		assert_eq(ids, STORIES[side])
		for i in ids.size():
			var comic: Dictionary = ComicLibrary.COMICS[ids[i]]
			assert_eq(comic.chapter, i)
			if i > 0:
				var last: LevelData = ProgressionManager.all_chapters[i - 1].levels[-1]
				assert_eq(comic.after, last.id, "plays when its chapter is cleared")


func test_first_win_of_each_chapters_last_level_plays_that_sides_part() -> void:
	for side: String in STORIES:
		ProgressionManager.choose_side(side)
		for part: Array in [[3, 1], [7, 2], [10, 3]]:
			_win_to(part[0] - 1)
			var battle := _finished(part[0])
			assert_eq(battle.comic, STORIES[side][part[1]])


func test_first_try_at_level_1_plays_the_opening_then_the_battle() -> void:
	for side: String in STORIES:
		_visited.clear()
		ProgressionManager.choose_side(side)
		var hub := _open(HUB)
		var first := ProgressionManager.campaign_levels()[0]

		hub._play(first)

		assert_eq(_visited, [PLAYER] as Array[String])
		var player := _open(PLAYER)
		assert_eq(player.id, STORIES[side][0])
		player.finish()
		assert_eq(_visited, [PLAYER, BATTLE] as Array[String])

		hub._play(first)
		assert_eq(_visited[-1], BATTLE, "only once")


func test_quick_play_later_levels_and_old_saves_skip_the_opening() -> void:
	_reach_level_3("dark")
	var hub := _open(HUB)
	for level: LevelData in [null, ProgressionManager.campaign_levels()[0]]:
		hub._play(level)
	hub._play(ProgressionManager.campaign_levels()[1])

	assert_eq(_visited, [BATTLE, BATTLE, BATTLE] as Array[String])


func test_each_side_keeps_its_own_seen_comics() -> void:
	_reach_level_3("light")
	ProgressionManager.mark_story_seen(COMIC)

	ProgressionManager.choose_side("dark")
	assert_false(ProgressionManager.has_seen_story(COMIC))
	assert_eq(ComicLibrary.unlocked(), ["intro_dark"] as Array[String])

	ProgressionManager.choose_side("light")
	assert_eq(ComicLibrary.unlocked(), ["intro_light", COMIC] as Array[String])


func test_story_button_plays_every_unlocked_part_in_order_and_returns() -> void:
	for side: String in STORIES:
		_visited.clear()
		ProgressionManager.choose_side(side)
		_win_to(7)
		_open(HUB).get_node("Story").pressed.emit()
		assert_eq(_visited, [PLAYER] as Array[String])
		var player := _open(PLAYER)
		var played := []
		for i in 200:
			if _visited.size() > 1:
				break
			if player.id not in played:
				played.append(player.id)
			player.advance()

		assert_eq(played, STORIES[side].slice(0, 3))
		assert_eq(_visited, [PLAYER, HUB] as Array[String])
		for id: String in played:
			assert_true(ProgressionManager.has_seen_story(id), id)


func test_next_part_jumps_ahead_and_skip_all_leaves() -> void:
	ProgressionManager.choose_side("dark")
	_win_to(7)
	_open(HUB).get_node("Story").pressed.emit()
	var player := _open(PLAYER)
	var skip: Button = player.get_node("Skip")
	var next: Button = player.get_node("NextPart")
	assert_eq(skip.text, "Skip all")
	assert_eq(player.heading(), "Opening  •  1 of 3")

	next.pressed.emit()

	assert_eq(player.id, STORIES.dark[1])
	assert_eq(player.beat, 0)
	assert_eq(player.heading(), "Chapter 1  •  2 of 3")
	assert_true(ProgressionManager.has_seen_story("intro_dark"))

	next.pressed.emit()
	assert_false(next.visible, "nothing follows the last part")
	assert_eq(skip.text, "Skip")
	skip.pressed.emit()

	assert_eq(_visited, [PLAYER, HUB] as Array[String])


func test_no_button_takes_the_place_of_next_part_when_it_goes_away() -> void:
	ProgressionManager.choose_side("dark")
	_win_to(3)
	_open(HUB).get_node("Story").pressed.emit()
	var player := _open(PLAYER)
	for tall: bool in [false, true]:
		player._layout(tall)
		var spot: Vector2 = player.get_node("NextPart").get_rect().get_center()
		for key in ["Skip", "Fast"]:
			assert_false(player.get_node(key).get_rect().has_point(spot))
	var fast: Rect2 = player.get_node("Fast").get_rect()

	player.get_node("NextPart").pressed.emit()

	assert_false(player.get_node("NextPart").visible)
	assert_eq(player.get_node("Fast").get_rect(), fast, "a double tap must not turn Fast on")


func test_skip_all_leaves_from_the_first_part() -> void:
	ProgressionManager.choose_side("light")
	_win_to(3)
	_open(HUB).get_node("Story").pressed.emit()

	_open(PLAYER).get_node("Skip").pressed.emit()

	assert_eq(_visited, [PLAYER, HUB] as Array[String])
	assert_false(ProgressionManager.has_seen_story(COMIC), "still marked as new")


func test_chapter_buttons_play_their_own_part_and_lock_until_it_is_earned() -> void:
	ProgressionManager.choose_side("dark")
	_win_to(7)
	ProgressionManager.mark_story_seen("intro_dark")
	ProgressionManager.mark_story_seen("comic_dark_ch1_lv3")
	var hub := _open(HUB)

	assert_eq(hub.get_node("Story1").text, "Story")
	assert_eq(hub.get_node("Story2").text, "New story")
	assert_false(hub.get_node("Story2").disabled)
	assert_true(hub.get_node("Story3").disabled)
	hub.get_node("Story1").pressed.emit()
	assert_eq(ComicLibrary.queued, ["intro_dark", "comic_dark_ch1_lv3"] as Array[String])
	hub.get_node("Story2").pressed.emit()
	assert_eq(ComicLibrary.queued, ["comic_dark_ch2_lv4"] as Array[String])


func test_chapter_buttons_fit_both_layouts() -> void:
	ProgressionManager.choose_side("light")
	var hub := _open(HUB)
	for tall: bool in [false, true]:
		hub._layout(tall)
		var canvas := Rect2(Vector2.ZERO, PortraitLayout.TALL if tall else PortraitLayout.WIDE)
		var buttons := hub.get_children().filter(func(n: Node) -> bool: return n is Button)
		for key in ["Story1", "Story2", "Story3"]:
			var button: Button = hub.get_node(key)
			assert_true(canvas.encloses(button.get_rect()), key)
			assert_lte(button.get_minimum_size().x, button.size.x, key)
			if tall:
				assert_gte(button.size.y, float(PortraitLayout.MIN_TOUCH))
			for other: Button in buttons:
				var box := Rect2(other.position, other.size * other.scale)
				assert_true(other == button or not box.intersects(button.get_rect()), other.name)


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
