extends GutTest

## Exporting and importing save codes through ProgressionManager and the Settings screen,
## on a throwaway save file. The clipboard and scene changes are stubbed.

const SAVE := "user://test_save_import.save"
const BACKUP := SAVE + SaveTransfer.BACKUP_SUFFIX
const SETTINGS := "res://ui/screens/settings.tscn"
const HUB := "res://ui/screens/main_hub.tscn"
const DARK_TALENT := "nightmare_dread"

var _original_path: String
var _original_faction: SceneManager.Faction
var _visited: Array[String] = []
var _clipboard: Array[String] = []


func before_each() -> void:
	_original_path = ProgressionManager.save_path
	_original_faction = SceneManager.current_faction
	ProgressionManager.save_path = SAVE
	_remove_files()
	_reset()
	SceneManager.select_faction(SceneManager.Faction.NONE)
	_visited = []
	_clipboard = []


func after_each() -> void:
	_remove_files()
	ProgressionManager.save_path = _original_path
	_reset()
	SceneManager.select_faction(_original_faction)


func _reset() -> void:
	ProgressionManager.unlocked_levels.assign(["ch1_lv1"])
	ProgressionManager.completed_levels = {}
	ProgressionManager.unlocked_chapters.assign(["chapter_1"])
	ProgressionManager.total_gold = 0
	ProgressionManager.talents = TalentProgress.new()
	ProgressionManager.story_seen.clear()
	ProgressionManager.codex = CodexProgress.new()


func _remove_files() -> void:
	for path: String in [SAVE, BACKUP, SAVE + SaveMigration.BACKUP_SUFFIX]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## A dark player with two levels cleared, a talent, a story flag and a codex entry.
func _play_dark_progress() -> void:
	ProgressionManager.choose_side("dark")
	ProgressionManager.complete_level("ch1_lv1", "normal", FakeResult.new(100))
	ProgressionManager.complete_level("ch1_lv2", "easy", FakeResult.new(60))
	ProgressionManager.buy_talent(DARK_TALENT, 1)
	ProgressionManager.mark_story_seen("intro_dark")
	ProgressionManager.codex.record("towers", "archer")
	ProgressionManager.save_progression()


## A code holding the dark progress, made while this run's own progress is set aside.
func _dark_code() -> String:
	_play_dark_progress()
	var code := ProgressionManager.export_save_code()
	_reset()
	_remove_files()
	return code


## A light player with one cleared level, saved to the throwaway file.
func _save_light_progress() -> String:
	ProgressionManager.choose_side("light")
	ProgressionManager.complete_level("ch1_lv1", "normal", FakeResult.new(40))
	return FileAccess.get_file_as_string(SAVE)


func _open_settings() -> Control:
	var screen: Control = load(SETTINGS).instantiate()
	screen.navigate = func(target: String) -> void: _visited.append(target)
	screen.clipboard = func(text: String) -> void: _clipboard.append(text)
	add_child_autofree(screen)
	return screen


func test_save_path_is_not_the_player_save() -> void:
	assert_ne(ProgressionManager.save_path, ProgressionManager.SAVE_PATH)


func test_save_file_carries_the_format_marker_and_version() -> void:
	ProgressionManager.save_progression()

	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))

	assert_eq(saved.format, SaveTransfer.FORMAT)
	assert_eq(saved.version, float(SaveMigration.VERSION))


func test_export_then_import_restores_every_field() -> void:
	_play_dark_progress()
	var before := ProgressionManager.save_data()
	var code := ProgressionManager.export_save_code()
	_reset()

	var result := ProgressionManager.import_save_code(code)

	assert_true(result.ok(), result.message())
	assert_eq(SaveTransfer.canonical(ProgressionManager.save_data()), before)
	assert_eq(ProgressionManager.side(), "dark")
	assert_eq(ProgressionManager.talent_rank(DARK_TALENT), 1)
	assert_eq(ProgressionManager.get_level_stars("ch1_lv2", "easy"), 2)
	assert_true(ProgressionManager.has_seen_story("intro_dark"))
	assert_true(ProgressionManager.codex.knows("towers", "archer"))


func test_import_backs_up_the_previous_save_then_writes_the_new_one() -> void:
	var code := _dark_code()
	var previous := _save_light_progress()

	ProgressionManager.import_save_code(code)

	assert_eq(FileAccess.get_file_as_string(BACKUP), previous)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	assert_eq(saved.current_faction, "dark")
	assert_eq(saved.format, SaveTransfer.FORMAT)


func test_import_replaces_a_side_that_was_already_chosen() -> void:
	var code := _dark_code()
	_save_light_progress()

	ProgressionManager.import_save_code(code)

	assert_eq(ProgressionManager.side(), "dark")
	assert_eq(ProgressionManager.talent_points_earned(), 5)


func test_failed_import_leaves_the_save_and_progress_untouched() -> void:
	var previous := _save_light_progress()
	var envelope := {"format": SaveTransfer.FORMAT, "version": 99, "data": {}}
	var newer := SaveTransfer.PREFIX + Marshalls.utf8_to_base64(JSON.stringify(envelope))

	for code: String in ["", "hello", SaveTransfer.PREFIX + "abc", newer]:
		var result := ProgressionManager.import_save_code(code)

		assert_false(result.ok(), code)
		assert_eq(FileAccess.get_file_as_string(SAVE), previous, code)
		assert_false(FileAccess.file_exists(BACKUP), code)
		assert_eq(ProgressionManager.side(), "light", code)
		assert_eq(ProgressionManager.get_level_stars("ch1_lv1", "normal"), 1, code)


func test_import_that_cannot_be_saved_reports_failure_and_keeps_current_progress() -> void:
	var code := _dark_code()
	ProgressionManager.choose_side("light")
	ProgressionManager.save_path = "user://no_such_folder/test_import.save"

	var result := ProgressionManager.import_save_code(code)
	ProgressionManager.save_path = SAVE

	assert_eq(result.problem, SaveTransfer.Problem.SAVE_FAILED)
	assert_string_contains(result.message(), "could not be saved")
	assert_eq(ProgressionManager.side(), "light")
	assert_eq(ProgressionManager.talent_ranks(), {})


func test_hub_settings_button_opens_settings_and_keeps_the_level_rows() -> void:
	ProgressionManager.choose_side("light")
	var hub: Control = load(HUB).instantiate()
	hub.navigate = func(target: String) -> void: _visited.append(target)
	add_child_autofree(hub)
	var button: Button = hub.get_node("Settings")

	button.pressed.emit()

	assert_eq(_visited, [SETTINGS] as Array[String])
	assert_gte(button.size.y, 44.0)
	var row: Button = hub.get_node("ch1_lv1")
	assert_true(Rect2(row.position, row.size).has_point(Vector2(247, 336)))
	for other: String in ["Music", "Codex", "Talents", "QuickPlay"]:
		var rect := Rect2(hub.get_node(other).position, hub.get_node(other).size)
		assert_false(rect.intersects(Rect2(button.position, button.size)), other)


func test_settings_export_shows_the_code_and_copy_puts_it_on_the_clipboard() -> void:
	_play_dark_progress()
	var screen := _open_settings()

	screen.get_node("Export").pressed.emit()
	var box: TextEdit = screen.get_node("ExportBox")
	screen.get_node("Copy").pressed.emit()

	assert_eq(box.text, ProgressionManager.export_save_code())
	assert_false(box.editable, "The code can be selected but not edited")
	assert_eq(_clipboard, [box.text] as Array[String])
	assert_string_contains(screen.get_node("ExportStatus").text, "Copied")


func test_settings_copy_before_export_copies_nothing() -> void:
	var screen := _open_settings()

	screen.get_node("Copy").pressed.emit()

	assert_eq(_clipboard, [] as Array[String])


func test_settings_import_asks_first_with_a_summary_and_cancel_changes_nothing() -> void:
	var code := _dark_code()
	var previous := _save_light_progress()
	var screen := _open_settings()
	var confirm: Control = screen.get_node("Confirm")

	screen.get_node("ImportBox").text = code
	screen.get_node("Import").pressed.emit()

	assert_true(confirm.visible)
	assert_string_contains(confirm.get_node("Warning").text, "This replaces your current progress")
	var summary: String = confirm.get_node("Summary").text
	assert_string_contains(summary, "The Shadow Covenant")
	assert_string_contains(summary, "2 levels cleared")
	assert_string_contains(summary, "5 talent points")

	confirm.get_node("Keep").pressed.emit()

	assert_false(confirm.visible)
	assert_eq(FileAccess.get_file_as_string(SAVE), previous)
	assert_false(FileAccess.file_exists(BACKUP))
	assert_eq(ProgressionManager.side(), "light")


func test_settings_import_confirm_applies_the_side_theme_and_says_so() -> void:
	var code := _dark_code()
	_save_light_progress()
	SceneManager.apply_side("light")
	var screen := _open_settings()
	screen.get_node("ImportBox").text = code
	screen.get_node("Import").pressed.emit()
	await wait_process_frames(2)
	watch_signals(screen)

	screen.get_node("Confirm/Replace").pressed.emit()
	await wait_process_frames(2)
	assert_signal_emitted(screen, "draw")

	assert_false(screen.get_node("Confirm").visible)
	assert_eq(ProgressionManager.side(), "dark")
	assert_eq(SceneManager.current_faction, SceneManager.Faction.DARK)
	assert_eq(SceneManager.current_theme, SceneManager.DARK_THEME)
	assert_eq(MusicPlayer.current, "dark_calm")
	assert_true(FileAccess.file_exists(BACKUP))
	assert_string_contains(screen.get_node("ImportStatus").text, "imported")


func test_settings_import_of_a_bad_code_shows_why_and_asks_nothing() -> void:
	var previous := _save_light_progress()
	var screen := _open_settings()
	screen.get_node("ImportBox").text = "not a code"

	screen.get_node("Import").pressed.emit()

	assert_false(screen.get_node("Confirm").visible)
	assert_string_contains(screen.get_node("ImportStatus").text, "not a Bastion")
	assert_eq(FileAccess.get_file_as_string(SAVE), previous)


func test_settings_back_returns_to_the_hub_so_it_redraws() -> void:
	var screen := _open_settings()

	screen.get_node("Back").pressed.emit()

	assert_eq(_visited, [HUB] as Array[String])


func test_settings_controls_are_at_least_44_pixels_tall() -> void:
	var screen := _open_settings()
	var buttons := screen.find_children("*", "Button", true, false)

	assert_gt(buttons.size(), 5)
	for button: Button in buttons:
		assert_gte(button.size.y, 44.0, button.name)


class FakeResult:
	var final_shrine_hp: int
	var max_shrine_hp := 100

	func _init(hp: int) -> void:
		final_shrine_hp = hp
