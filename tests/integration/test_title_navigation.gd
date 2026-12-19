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
	ProgressionManager.story_seen.clear()


func _remove_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _open(path: String) -> Control:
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
