extends GutTest

## Switching between the Light and Dark campaigns from the level list. Each side keeps its
## own progress; a side already played opens at once and a new one asks first. Screens
## report where they want to go through `navigate`, so no scene changes here.

const SAVE := "user://test_switch_side.save"
const UNWRITABLE := "user://no_such_folder/test_switch_side.save"
const TITLE := "res://ui/screens/splash_screen.tscn"
const PICKER := "res://ui/screens/team_select.tscn"
const HUB := "res://ui/screens/main_hub.tscn"

var _sandbox := ProgressionSandbox.new(SAVE)
var _original_faction: SceneManager.Faction
var _visited: Array[String] = []


func before_each() -> void:
	_original_faction = SceneManager.current_faction
	_sandbox.enter()
	SceneManager.select_faction(SceneManager.Faction.NONE)
	_visited = []


func after_each() -> void:
	SceneManager.preview_side = "light"
	_sandbox.leave()
	SceneManager.select_faction(_original_faction)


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


func _win(level_id: String, difficulty: String, shrine_hp: int) -> void:
	ProgressionSandbox.win(level_id, difficulty, shrine_hp)


func test_save_path_is_not_the_player_save() -> void:
	assert_ne(ProgressionManager.save_path, ProgressionManager.SAVE_PATH)


func test_hub_switch_side_button_opens_the_picker() -> void:
	ProgressionManager.choose_side("light")
	var hub := _open(HUB)
	var button: Button = hub.get_node("SwitchSide")

	button.pressed.emit()

	assert_eq(button.text, "Switch side")
	assert_gte(button.size.y, 44.0)
	assert_eq(_visited, [PICKER] as Array[String])


func test_picker_opened_while_playing_offers_both_sides_and_focuses_the_active_one() -> void:
	ProgressionManager.choose_side("dark")
	SceneManager.preview_side = "light"

	var picker := _open(PICKER)
	await wait_process_frames(2)

	assert_eq(picker.find_children("*", "FactionCard", true, false).size(), 2)
	assert_true(picker.get_node("dark").has_focus())
	assert_eq(_visited, [] as Array[String], "The picker stays open")


func test_picker_new_side_while_playing_asks_first_and_cancel_keeps_the_old_side() -> void:
	ProgressionManager.choose_side("light")
	_win("ch1_lv1", "normal", 100)
	var picker := _open(PICKER)

	picker.pick("dark")

	assert_true(picker.get_node("Confirm").visible)
	assert_eq(ProgressionManager.side(), "light")
	picker.cancel()
	assert_eq(ProgressionManager.side(), "light")
	assert_false(ProgressionManager.has_started("dark"))
	assert_eq(_visited, [] as Array[String])


func test_picker_new_side_while_playing_starts_it_fresh_after_confirming() -> void:
	ProgressionManager.choose_side("light")
	_win("ch1_lv1", "normal", 100)
	var picker := _open(PICKER)

	picker.pick("dark")
	picker.confirm()

	assert_eq(ProgressionManager.side(), "dark")
	assert_eq(ProgressionManager.completed_levels, {})
	assert_eq(ProgressionManager.stars_earned("light"), 3, "Light keeps its progress")
	assert_eq(SceneManager.current_faction, SceneManager.Faction.DARK)
	assert_eq(_visited, [HUB] as Array[String])


func test_picker_started_side_switches_at_once_without_asking() -> void:
	ProgressionManager.choose_side("dark")
	_win("ch1_lv1", "easy", 30)
	ProgressionManager.choose_side("light")
	SceneManager.apply_side("light")
	var picker := _open(PICKER)

	picker.get_node("dark").pressed.emit()

	assert_false(picker.get_node("Confirm").visible, "No confirmation for a started side")
	assert_eq(picker.pending, "")
	assert_eq(ProgressionManager.side(), "dark")
	assert_eq(ProgressionManager.get_level_stars("ch1_lv1", "easy"), 1)
	assert_eq(SceneManager.current_faction, SceneManager.Faction.DARK)
	assert_eq(SceneManager.current_theme, SceneManager.DARK_THEME)
	assert_eq(_visited, [HUB] as Array[String])


func test_picker_active_side_returns_to_the_level_list_unchanged() -> void:
	ProgressionManager.choose_side("light")
	var picker := _open(PICKER)

	picker.get_node("light").pressed.emit()

	assert_false(picker.get_node("Confirm").visible)
	assert_eq(ProgressionManager.side(), "light")
	assert_eq(_visited, [HUB] as Array[String])


func test_picker_cards_show_each_sides_progress() -> void:
	ProgressionManager.choose_side("dark")
	_win("ch1_lv1", "normal", 100)
	_win("ch1_lv2", "normal", 60)
	ProgressionManager.choose_side("light")
	_win("ch1_lv1", "normal", 10)

	var picker := _open(PICKER)

	var light: FactionCard = picker.get_node("light")
	var dark: FactionCard = picker.get_node("dark")
	assert_eq(light.progress, "Playing  •  1 / 10 cleared  •  1 star")
	assert_eq(dark.progress, "Continue  •  2 / 10 cleared  •  5 stars")


func test_picker_cards_for_a_new_player_and_an_unstarted_side() -> void:
	var first := _open(PICKER)
	assert_eq(first.get_node("light").progress, "Choose this side")
	assert_eq(first.get_node("dark").progress, "Choose this side")

	ProgressionManager.choose_side("light")
	var later := _open(PICKER)

	assert_eq(later.get_node("light").progress, "Playing  •  0 / 10 cleared  •  0 stars")
	assert_eq(later.get_node("dark").progress, "Start this campaign")


func test_title_leads_to_the_side_that_was_switched_to() -> void:
	ProgressionManager.choose_side("light")
	ProgressionManager.choose_side("dark")
	SceneManager.preview_side = "light"

	var title := _open(TITLE)
	title._input(_click())

	assert_eq(SceneManager.preview_side, "dark")
	assert_eq(_visited, [HUB] as Array[String])
	assert_eq(ProgressionManager.side(), "dark")


func test_picker_new_side_that_cannot_be_saved_stays_and_says_so() -> void:
	ProgressionManager.choose_side("light")
	SceneManager.apply_side("light")
	var picker := _open(PICKER)
	picker.pick("dark")
	ProgressionManager.save_path = UNWRITABLE

	picker.confirm()
	ProgressionManager.save_path = SAVE

	assert_eq(ProgressionManager.side(), "light")
	assert_false(ProgressionManager.has_started("dark"))
	assert_eq(SceneManager.current_faction, SceneManager.Faction.LIGHT)
	assert_false(picker.get_node("Confirm").visible)
	assert_string_contains(picker.problem, "could not be saved")
	assert_eq(_visited, [] as Array[String])


func test_picker_first_pick_that_cannot_be_saved_leaves_no_side() -> void:
	var picker := _open(PICKER)
	picker.pick("light")
	ProgressionManager.save_path = UNWRITABLE

	picker.confirm()
	ProgressionManager.save_path = SAVE

	assert_eq(ProgressionManager.side(), "")
	assert_eq(SceneManager.current_faction, SceneManager.Faction.NONE)
	assert_string_contains(picker.problem, "could not be saved")
	assert_eq(_visited, [] as Array[String])


func test_picker_started_side_that_cannot_be_saved_stays_on_the_old_side() -> void:
	ProgressionManager.choose_side("dark")
	ProgressionManager.choose_side("light")
	var picker := _open(PICKER)
	ProgressionManager.save_path = UNWRITABLE

	picker.pick("dark")
	ProgressionManager.save_path = SAVE

	assert_eq(ProgressionManager.side(), "light")
	assert_string_contains(picker.problem, "could not be saved")
	assert_eq(_visited, [] as Array[String])
	picker.pick("dark")
	assert_eq(ProgressionManager.side(), "dark", "A later try can still switch")
	assert_eq(picker.problem, "")
	assert_eq(_visited, [HUB] as Array[String])
