extends GutTest

## The title and the ways back to it. Screens report where they want to go through
## `navigate`, so no scene changes here.

const SAVE := "user://test_title_navigation.save"
const TITLE := "res://ui/screens/splash_screen.tscn"
const PICKER := "res://ui/screens/team_select.tscn"
const HUB := "res://ui/screens/main_hub.tscn"

var _original_path: String
var _original_faction: SceneManager.Faction
var _visited: Array[String] = []


func before_each() -> void:
	_original_path = ProgressionManager.save_path
	_original_faction = SceneManager.current_faction
	ProgressionManager.save_path = SAVE
	_remove_save()
	_reset()
	_visited = []


func after_each() -> void:
	SceneManager.preview_side = "light"
	_remove_save()
	ProgressionManager.save_path = _original_path
	_reset()
	SceneManager.select_faction(_original_faction)


func _reset() -> void:
	ProgressionManager.talents = TalentProgress.new()
	ProgressionManager.inactive_campaigns = {}
	ProgressionManager.story_seen.clear()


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


## Opens a screen the way a scene change does, with its input grace still running.
func _open_fresh(path: String) -> Control:
	var screen: Control = load(path).instantiate()
	screen.navigate = func(target: String) -> void: _visited.append(target)
	add_child_autofree(screen)
	return screen


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	return event


func _back() -> InputEventAction:
	var event := InputEventAction.new()
	event.action = "ui_cancel"
	event.pressed = true
	return event


func test_title_key_opens_the_picker() -> void:
	var title := _open(TITLE)

	title._input(_key(KEY_SPACE))

	assert_eq(_visited, [PICKER] as Array[String])


func test_title_ignores_back() -> void:
	var title := _open(TITLE)

	title._input(_key(KEY_ESCAPE))
	title._input(_back())

	assert_eq(_visited, [] as Array[String])


func test_reduced_motion_title_does_not_animate() -> void:
	var original := SceneManager.reduced_motion
	SceneManager.reduced_motion = true
	var title := _open(TITLE)
	assert_false(title.is_processing())
	SceneManager.reduced_motion = original


func test_hub_title_button_returns_to_the_title() -> void:
	ProgressionManager.choose_side("light")
	var hub := _open(HUB)
	var button: Button = hub.get_node("Title")

	button.pressed.emit()

	assert_eq(_visited, [SceneManager.TITLE_SCENE] as Array[String])
	assert_eq(button.text, "Title screen")
	assert_gte(button.size.y, 44.0)


func test_hub_back_key_returns_to_the_title() -> void:
	var hub := _open(HUB)

	hub._unhandled_key_input(_back())

	assert_eq(_visited, [TITLE] as Array[String])


func test_hub_title_button_overlaps_nothing_in_either_layout() -> void:
	ProgressionManager.choose_side("dark")
	var hub := _open(HUB)
	for tall: bool in [false, true]:
		hub._layout(tall)
		var viewport := Rect2(
			Vector2.ZERO, Vector2(PortraitLayout.TALL if tall else Vector2i(1280, 720))
		)
		var used: Array[Rect2] = []
		for child: Node in hub.get_children():
			if not child is Button:
				continue
			var box: Rect2 = child.get_rect()
			assert_true(viewport.encloses(box), "%s tall=%s" % [child.name, tall])
			for other in used:
				assert_false(box.intersects(other), "%s tall=%s" % [child.name, tall])
			used.append(box)


func test_title_after_returning_with_a_saved_side_opens_the_hub_again() -> void:
	ProgressionManager.choose_side("dark")
	_open(HUB).back_to_title()
	var title := _open(TITLE)

	title._input(_key(KEY_ENTER))

	assert_eq(_visited, [TITLE, HUB] as Array[String])
	assert_eq(ProgressionManager.side(), "dark")


func test_picker_leave_button_without_a_side_returns_to_the_title_without_saving() -> void:
	var picker := _open(PICKER)

	picker.get_node("Leave").pressed.emit()
	picker.get_node("Leave").pressed.emit()

	assert_eq(_visited, [TITLE] as Array[String])
	assert_eq(ProgressionManager.side(), "")
	assert_false(FileAccess.file_exists(SAVE))
	assert_eq(picker.get_node("Leave").text, "Back to title")


func test_picker_leave_button_while_playing_returns_to_the_level_list() -> void:
	ProgressionManager.choose_side("dark")
	var picker := _open(PICKER)
	var button: Button = picker.get_node("Leave")

	button.pressed.emit()

	assert_eq(button.text, "Back to levels")
	assert_eq(_visited, [HUB] as Array[String])
	assert_eq(ProgressionManager.side(), "dark")


func test_picker_back_key_returns_to_the_title() -> void:
	var picker := _open(PICKER)

	picker._unhandled_key_input(_back())

	assert_eq(_visited, [TITLE] as Array[String])


func test_picker_back_closes_an_open_confirmation_before_leaving() -> void:
	var picker := _open(PICKER)
	picker.pick("dark")

	assert_true(picker.get_node("Leave").disabled)
	picker.back()
	picker._unhandled_key_input(_back())

	assert_eq(_visited, [] as Array[String])
	assert_false(picker.get_node("Confirm").visible)
	assert_false(picker.get_node("Leave").disabled)

	picker._unhandled_key_input(_back())

	assert_eq(_visited, [TITLE] as Array[String])
	assert_eq(ProgressionManager.side(), "")


func test_picker_leave_button_clears_the_cards_in_either_layout() -> void:
	var picker := _open(PICKER)
	for tall: bool in [false, true]:
		picker._layout(tall)
		var button: Control = picker.get_node("Leave")
		for card: Control in picker.find_children("*", "FactionCard", true, false):
			assert_false(button.get_rect().intersects(card.get_rect()), "tall=%s" % tall)


func test_title_drops_an_unsaved_preview_after_back_from_the_picker() -> void:
	var picker := _open(PICKER)
	picker.get_node("dark").mouse_entered.emit()
	assert_eq(MusicPlayer.current, "dark_calm")
	picker.back()

	var title := _open(TITLE)

	assert_eq(SceneManager.preview_side, "light")
	assert_eq(title.castle(), CastleArt.texture("light"))
	assert_eq(MusicPlayer.current, "light_calm")
	assert_true(_open(PICKER).get_node("light").has_focus(), "The picker starts on Light again")


func test_title_keeps_the_saved_side_after_back_from_the_hub() -> void:
	ProgressionManager.choose_side("dark")
	SceneManager.preview_side = "light"

	var title := _open(TITLE)

	assert_eq(SceneManager.preview_side, "dark")
	assert_eq(title.castle(), CastleArt.texture("dark"))
	assert_eq(MusicPlayer.current, "dark_calm")


func test_title_ignores_the_second_click_of_a_double_click_on_title_screen() -> void:
	ProgressionManager.choose_side("light")
	_open(HUB).get_node("Title").pressed.emit()
	var title := _open_fresh(TITLE)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true

	title._input(click)
	title._input(_key(KEY_ENTER))

	assert_eq(_visited, [TITLE] as Array[String], "The title stays open")
	title.input_grace.duration_ms = 0
	title._input(click)
	assert_eq(_visited, [TITLE, HUB] as Array[String])


func test_picker_ignores_the_rest_of_a_double_press_from_the_title() -> void:
	var picker := _open_fresh(PICKER)
	assert_true(picker.get_node("light").has_focus())

	for pressed: bool in [true, false]:
		var accept := InputEventAction.new()
		accept.action = "ui_accept"
		accept.pressed = pressed
		get_viewport().push_input(accept)

	assert_eq(picker.pending, "", "No confirmation opens from the title's key press")
	assert_false(picker.get_node("Confirm").visible)
	picker.input_grace.duration_ms = 0
	for pressed: bool in [true, false]:
		var accept := InputEventAction.new()
		accept.action = "ui_accept"
		accept.pressed = pressed
		get_viewport().push_input(accept)
	assert_eq(picker.pending, "light")


func test_input_grace_blocks_presses_only_while_it_runs() -> void:
	var grace := InputGrace.new()
	var click := InputEventMouseButton.new()
	click.pressed = true
	var release := InputEventMouseButton.new()

	assert_true(grace.blocks(click))
	assert_true(grace.blocks(_key(KEY_SPACE)))
	assert_false(grace.blocks(release))
	assert_false(grace.blocks(InputEventMouseMotion.new()))
	grace.duration_ms = 0
	assert_false(grace.blocks(click))


func test_input_grace_holds_until_the_presses_stop() -> void:
	var now := [Time.get_ticks_msec()]
	var grace := InputGrace.new()
	grace.clock = func() -> int: return now[0]

	for i in 4:
		assert_true(grace.holds(_key(KEY_SPACE)), "press %d" % i)
		now[0] += InputGrace.DURATION_MS - 50
	assert_true(grace.holds(_key(KEY_SPACE)), "still pressing, long after it opened")
	now[0] += InputGrace.DURATION_MS

	assert_false(grace.holds(_key(KEY_SPACE)))


func test_go_to_with_navigate_reports_the_scene_instead_of_changing_it() -> void:
	var scene := get_tree().current_scene

	SceneManager.go_to(TITLE, func(target: String) -> void: _visited.append(target))

	assert_eq(_visited, [TITLE] as Array[String])
	assert_eq(get_tree().current_scene, scene)
