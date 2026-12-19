extends GutTest

## First launch: title, the one permanent side pick, then the hub. The intro is replayed
## from the hub's Story button.
## Screens report where they want to go through `navigate`, so no scene changes here.

const SAVE := "user://test_choose_a_side.save"
const TITLE := "res://ui/screens/splash_screen.tscn"
const PICKER := "res://ui/screens/team_select.tscn"
const INTRO := "res://ui/screens/story_intro.tscn"
const HUB := "res://ui/screens/main_hub.tscn"
const STORY := preload("res://ui/screens/story_intro.gd")

var _original_path: String
var _original_faction: SceneManager.Faction
var _visited: Array[String] = []


func before_each() -> void:
	_original_path = ProgressionManager.save_path
	_original_faction = SceneManager.current_faction
	ProgressionManager.save_path = SAVE
	_remove_save()
	_reset()
	SceneManager.select_faction(SceneManager.Faction.NONE)
	_visited = []


func after_each() -> void:
	SceneManager.preview_side = "light"
	_remove_save()
	ProgressionManager.save_path = _original_path
	_reset()
	SceneManager.select_faction(_original_faction)


func _reset() -> void:
	ProgressionManager.unlocked_levels.assign(["ch1_lv1"])
	ProgressionManager.completed_levels = {}
	ProgressionManager.unlocked_chapters.assign(["chapter_1"])
	ProgressionManager.total_gold = 0
	ProgressionManager.talents = TalentProgress.new()
	ProgressionManager.inactive_campaigns = {}
	ProgressionManager.story_seen.clear()
	ProgressionManager.codex = CodexProgress.new()


func _remove_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _open(path: String) -> Control:
	var screen: Control = load(path).instantiate()
	screen.navigate = func(target: String) -> void: _visited.append(target)
	if "input_grace" in screen:
		screen.input_grace.duration_ms = 0
	add_child_autofree(screen)
	return screen


func _click() -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	return event


func _key() -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.pressed = true
	return event


func test_save_path_is_not_the_player_save() -> void:
	assert_ne(ProgressionManager.save_path, ProgressionManager.SAVE_PATH)


func test_launch_scene_without_a_side_is_the_title() -> void:
	assert_eq(SceneManager.launch_scene(), TITLE)
	assert_eq(SceneManager.current_faction, SceneManager.Faction.NONE)


func test_launch_scene_with_a_saved_side_is_the_hub_in_that_theme() -> void:
	var rows := [
		["light", SceneManager.Faction.LIGHT, SceneManager.LIGHT_THEME],
		["dark", SceneManager.Faction.DARK, SceneManager.DARK_THEME],
	]
	for row: Array in rows:
		_reset()
		SceneManager.select_faction(SceneManager.Faction.NONE)
		ProgressionManager.choose_side(row[0])
		_reset()
		ProgressionManager.load_progression()

		assert_eq(SceneManager.launch_scene(), HUB, row[0])
		assert_eq(SceneManager.current_faction, row[1], row[0])
		assert_eq(SceneManager.current_theme, row[2], row[0])
		_remove_save()


func test_title_advance_on_click_or_key_opens_the_picker_once() -> void:
	var title := _open(TITLE)

	var click := _click()
	click.position = Vector2(640, 490)
	title._input(click)
	title._input(_key())

	assert_eq(_visited, [PICKER] as Array[String])


func test_first_launch_offers_exactly_one_side_choice() -> void:
	var title := _open(TITLE)
	SceneManager.preview_side = "light"

	assert_eq(title.find_children("*", "BaseButton", true, false), [], "Title has no side buttons")
	var click := _click()
	click.position = Vector2(790, 490)
	title._input(click)

	assert_eq(SceneManager.preview_side, "light", "Tapping the title never picks a side")
	assert_eq(_visited, [PICKER] as Array[String])
	var picker := _open(PICKER)
	assert_eq(picker.find_children("*", "FactionCard", true, false).size(), 2)
	assert_eq(ProgressionManager.side(), "")


func test_title_with_a_saved_side_opens_the_level_list_not_the_picker() -> void:
	ProgressionManager.choose_side("dark")
	var title := _open(TITLE)

	assert_eq(title.castle(), CastleArt.texture("dark"))
	title._input(_click())

	assert_eq(_visited, [HUB] as Array[String])
	assert_eq(ProgressionManager.side(), "dark")


func test_title_advance_ignores_key_release_and_mouse_motion() -> void:
	var title := _open(TITLE)
	var release := _key()
	release.pressed = false

	title._input(release)
	title._input(InputEventMouseMotion.new())

	assert_eq(_visited, [] as Array[String])


func test_picker_cards_name_each_side_and_its_talent_schools() -> void:
	var picker := _open(PICKER)

	var light: FactionCard = picker.get_node("light")
	var dark: FactionCard = picker.get_node("dark")

	assert_eq(light.title, "The Radiant Order")
	assert_string_contains(light.schools, "Purity and Righteousness")
	assert_eq(dark.title, "The Shadow Covenant")
	assert_string_contains(dark.schools, "Nightmare and Infernal")
	assert_ne(light.about, "")
	assert_ne(dark.about, "")


func test_picker_pick_asks_first_and_saves_nothing() -> void:
	var picker := _open(PICKER)

	picker.get_node("dark").pressed.emit()

	assert_eq(picker.pending, "dark")
	assert_true(picker.get_node("Confirm").visible)
	assert_string_contains(picker.get_node("Confirm/Warning").text, "cannot be changed")
	assert_string_contains(picker.get_node("Confirm/Join").text, "Shadow Covenant")
	assert_true(picker.get_node("light").disabled, "Cards are inert behind the question")
	assert_eq(ProgressionManager.side(), "")
	assert_eq(SceneManager.current_faction, SceneManager.Faction.NONE)
	assert_false(FileAccess.file_exists(SAVE))
	assert_eq(_visited, [] as Array[String])


func test_picker_pick_shows_that_sides_story() -> void:
	var rows := [["light", "Lightwell"], ["dark", "Soul Crucible"]]
	for row: Array in rows:
		var picker := _open(PICKER)

		picker.get_node(row[0]).pressed.emit()

		var lore: Label = picker.get_node("Confirm/Lore")
		assert_eq(lore.text, FactionCard.SIDES[row[0]].lore, row[0])
		assert_eq(picker.lore_text(), lore.text, row[0])
		assert_string_contains(lore.text, row[1])
		assert_eq(picker.get_node("Confirm/Tagline").text, FactionCard.SIDES[row[0]].tagline)
		picker.cancel()
		assert_eq(picker.lore_text(), "", row[0])


func test_picker_back_key_closes_the_confirmation_without_saving() -> void:
	var picker := _open(PICKER)
	picker.get_node("light").pressed.emit()
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true

	picker._unhandled_key_input(escape)

	assert_false(picker.get_node("Confirm").visible)
	assert_eq(picker.pending, "")
	assert_eq(ProgressionManager.side(), "")
	assert_false(FileAccess.file_exists(SAVE))
	assert_eq(_visited, [] as Array[String])


func test_picker_focus_or_hover_previews_the_sky_and_music_without_saving() -> void:
	var picker := _open(PICKER)

	picker.get_node("dark").mouse_entered.emit()

	assert_eq(SceneManager.preview_side, "dark")
	assert_eq(MusicPlayer.current, "dark_calm")
	picker.get_node("light").mouse_entered.emit()
	assert_eq(SceneManager.preview_side, "light")
	picker.get_node("dark").grab_focus()
	assert_eq(SceneManager.preview_side, "dark")
	assert_eq(MusicPlayer.current, "dark_calm")
	assert_eq(ProgressionManager.side(), "")


func test_picker_cancel_leaves_no_side_and_allows_the_other_pick() -> void:
	var picker := _open(PICKER)
	picker.get_node("dark").pressed.emit()

	picker.get_node("Confirm/Back").pressed.emit()

	assert_eq(picker.pending, "")
	assert_false(picker.get_node("Confirm").visible)
	assert_false(picker.get_node("light").disabled)
	assert_eq(ProgressionManager.side(), "")
	assert_false(FileAccess.file_exists(SAVE))

	picker.get_node("light").pressed.emit()

	assert_eq(picker.pending, "light")
	assert_string_contains(picker.get_node("Confirm/Join").text, "Radiant Order")


func test_picker_confirm_saves_the_side_sets_the_theme_and_opens_the_hub() -> void:
	var picker := _open(PICKER)
	picker.get_node("dark").pressed.emit()

	picker.get_node("Confirm/Join").pressed.emit()
	picker.get_node("Confirm/Join").pressed.emit()

	assert_eq(ProgressionManager.side(), "dark")
	assert_eq(JSON.parse_string(FileAccess.get_file_as_string(SAVE)).current_faction, "dark")
	assert_eq(SceneManager.current_faction, SceneManager.Faction.DARK)
	assert_eq(SceneManager.current_theme, SceneManager.DARK_THEME)
	assert_eq(_visited, [HUB] as Array[String], "Joining skips the intro")


func test_picker_confirm_without_a_pick_does_nothing() -> void:
	var picker := _open(PICKER)

	picker.confirm()

	assert_eq(ProgressionManager.side(), "")
	assert_eq(_visited, [] as Array[String])


func test_picker_opened_with_a_saved_side_skips_ahead_and_keeps_it() -> void:
	ProgressionManager.choose_side("light")

	var picker := _open(PICKER)
	picker.pick("dark")
	picker.confirm()
	await wait_process_frames(2)

	assert_null(picker.get_node_or_null("light"), "No cards are offered")
	assert_eq(_visited, [HUB] as Array[String])
	assert_eq(ProgressionManager.side(), "light")
	assert_eq(SceneManager.current_faction, SceneManager.Faction.LIGHT)


func test_joining_skips_the_intro_and_the_hub_story_still_replays_it() -> void:
	var picker := _open(PICKER)
	picker.pick("light")
	picker.confirm()

	assert_eq(_visited, [HUB] as Array[String])
	assert_false(ProgressionManager.has_seen_story("intro_light"))
	_open(HUB).get_node("Story").pressed.emit()

	assert_eq(_visited, [HUB, INTRO] as Array[String])


func test_intro_shows_the_chosen_sides_text() -> void:
	ProgressionManager.choose_side("light")
	var light := _open(INTRO)
	_reset()
	ProgressionManager.choose_side("dark")
	var dark := _open(INTRO)

	assert_eq(light.story_text(), STORY.LIGHT_STORY)
	assert_eq(dark.story_text(), STORY.DARK_STORY)
	assert_string_contains(STORY.LIGHT_STORY, "The Lightwell must not fall.")
	assert_string_contains(STORY.DARK_STORY, "forbidden energy: souls freely given")


func test_intro_types_the_text_out_over_time() -> void:
	ProgressionManager.choose_side("light")
	var intro := _open(INTRO)

	intro._process(0.5)

	assert_eq(intro.shown_text(), STORY.LIGHT_STORY.left(20))
	assert_false(intro.is_complete())

	intro._process(60.0)

	assert_eq(intro.shown_text(), STORY.LIGHT_STORY)
	assert_true(intro.is_complete())
	assert_eq(_visited, [] as Array[String], "Typing never leaves on its own")


func test_intro_tap_reveals_the_text_and_the_next_tap_continues_to_the_hub() -> void:
	ProgressionManager.choose_side("dark")
	var intro := _open(INTRO)

	intro._input(_click())

	assert_eq(intro.shown_text(), STORY.DARK_STORY)
	assert_eq(_visited, [] as Array[String])
	assert_false(ProgressionManager.has_seen_story("intro_dark"))

	intro._input(_key())

	assert_eq(_visited, [HUB] as Array[String])
	assert_true(ProgressionManager.has_seen_story("intro_dark"))


func test_intro_ignores_the_scroll_wheel_and_right_click() -> void:
	ProgressionManager.choose_side("light")
	var intro := _open(INTRO)

	for button: MouseButton in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_RIGHT]:
		var event := _click()
		event.button_index = button
		intro._input(event)
		intro._input(event)

	assert_false(intro.is_complete())
	assert_eq(_visited, [] as Array[String])
	assert_false(ProgressionManager.has_seen_story("intro_light"))


func test_intro_skip_button_leaves_at_once_and_marks_the_story_once() -> void:
	ProgressionManager.choose_side("light")
	var intro := _open(INTRO)
	var button: Button = intro.get_node("Skip")

	assert_eq(button.text, "Skip")
	button.pressed.emit()
	button.pressed.emit()
	intro._input(_click())

	assert_eq(_visited, [HUB] as Array[String])
	assert_eq(ProgressionManager.story_seen, ["intro_light"] as Array[String])
	assert_false(ProgressionManager.has_seen_story("intro_dark"))


func test_intro_button_reads_continue_once_the_text_is_out() -> void:
	ProgressionManager.choose_side("light")
	var intro := _open(INTRO)

	intro.reveal()

	assert_eq(intro.get_node("Skip").text, "Continue")


func test_intro_replay_does_not_mark_the_story_again() -> void:
	ProgressionManager.choose_side("light")
	ProgressionManager.mark_story_seen("intro_light")
	var intro := _open(INTRO)

	intro.finish()

	assert_eq(ProgressionManager.story_seen, ["intro_light"] as Array[String])
	assert_eq(_visited, [HUB] as Array[String])


func test_hub_shows_the_saved_side() -> void:
	var rows := [["light", "The Radiant Order"], ["dark", "The Shadow Covenant"]]
	for row: Array in rows:
		_reset()
		ProgressionManager.choose_side(row[0])

		var hub := _open(HUB)

		assert_eq(hub.side_name, row[1])
		assert_eq(hub.get_node("SideBadge").side, row[0])


func test_hub_without_a_side_shows_no_badge() -> void:
	var hub := _open(HUB)

	assert_eq(hub.side_name, "")
	assert_null(hub.get_node_or_null("SideBadge"))
	assert_null(hub.get_node_or_null("Story"))


func test_hub_story_button_replays_the_intro() -> void:
	ProgressionManager.choose_side("dark")
	var hub := _open(HUB)

	hub.get_node("Story").pressed.emit()

	assert_eq(_visited, [INTRO] as Array[String])


func test_hub_keeps_the_first_level_row_where_the_web_check_clicks() -> void:
	ProgressionManager.choose_side("light")
	var hub := _open(HUB)

	var row: Button = hub.get_node("ch1_lv1")

	assert_true(Rect2(row.position, row.size).has_point(Vector2(247, 336)))


func test_old_save_with_cleared_levels_and_no_side_picks_and_keeps_progress() -> void:
	var old := {
		"unlocked_levels": ["ch1_lv1", "ch1_lv2", "ch1_lv3"],
		"completed_levels": {"ch1_lv1": {"normal": 3}, "ch1_lv2": {"normal": 2}},
		"unlocked_chapters": ["chapter_1"],
		"total_gold": 180,
		"current_faction": "",
		"codex": {"towers": ["archer"], "upgrades": [], "enemies": []},
		"version": 1,
	}
	FileAccess.open(SAVE, FileAccess.WRITE).store_string(JSON.stringify(old))
	ProgressionManager.load_progression()

	assert_eq(SceneManager.launch_scene(), TITLE)

	var picker := _open(PICKER)
	picker.pick("light")
	picker.confirm()
	_reset()
	ProgressionManager.load_progression()

	assert_eq(SceneManager.launch_scene(), HUB)
	assert_eq(ProgressionManager.side(), "light")
	assert_eq(ProgressionManager.total_gold, 180)
	assert_eq(ProgressionManager.get_level_stars("ch1_lv1", "normal"), 3)
	assert_eq(ProgressionManager.get_level_stars("ch1_lv2", "normal"), 2)
	assert_true(ProgressionManager.is_level_unlocked("ch1_lv3"))
	assert_true(ProgressionManager.codex.knows("towers", "archer"))
	assert_eq(ProgressionManager.talent_points_earned(), 5)
