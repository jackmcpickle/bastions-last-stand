extends GutTest

## Reset game: ProgressionManager.reset_progress and the Settings button and question that
## call it, on a throwaway save and settings file. Scene changes are recorded, not made.

const SAVE := "user://test_reset_game.save"
const SETTINGS_FILE := "user://test_reset_game.cfg"
const SETTINGS := "res://ui/screens/settings.tscn"
const TITLE := "res://ui/screens/splash_screen.tscn"
const PICKER := "res://ui/screens/team_select.tscn"
const DARK_TALENT := "nightmare_dread"

var _sandbox := ProgressionSandbox.new(SAVE)
var _original_faction: SceneManager.Faction
var _original_settings_path: String
var _original_music: float
var _visited: Array[String] = []
## What a first launch holds, read before each test changes anything
var _fresh: Dictionary


func before_each() -> void:
	_sandbox.enter()
	_original_faction = SceneManager.current_faction
	_original_settings_path = SceneManager.settings_path
	_original_music = SceneManager.music_volume
	SceneManager.settings_path = SETTINGS_FILE
	SceneManager.select_faction(SceneManager.Faction.NONE)
	_visited = []
	_fresh = ProgressionManager.save_data()


func after_each() -> void:
	_sandbox.leave()
	SceneManager.music_volume = _original_music
	SceneManager.settings_path = _original_settings_path
	SceneManager.select_faction(_original_faction)
	if FileAccess.file_exists(SETTINGS_FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_FILE))


## A dark player with cleared levels, stars, a talent, gold, a story flag and the codex.
func _play_dark_progress() -> void:
	ProgressionManager.choose_side("dark")
	ProgressionSandbox.win("ch1_lv1", "normal", 100)
	ProgressionSandbox.win("ch1_lv2", "easy", 60)
	ProgressionManager.buy_talent(DARK_TALENT, 1)
	ProgressionManager.mark_story_seen("intro_dark")
	ProgressionManager.codex.record("towers", "archer")
	ProgressionManager.save_progression()
	SceneManager.apply_side("dark")


func _open_settings() -> Control:
	var screen: Control = load(SETTINGS).instantiate()
	screen.navigate = func(target: String) -> void: _visited.append(target)
	add_child_autofree(screen)
	return screen


func _escape() -> InputEventAction:
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true
	return escape


func _assert_fresh() -> void:
	assert_eq(ProgressionManager.save_data(), _fresh)
	assert_eq(ProgressionManager.side(), "")
	assert_eq(ProgressionManager.unlocked_levels, ["ch1_lv1"] as Array[String])
	assert_eq(ProgressionManager.get_level_stars("ch1_lv1", "normal"), 0)
	assert_eq(ProgressionManager.talent_ranks(), {})
	assert_eq(ProgressionManager.talent_points_earned(), 0)
	assert_eq(ProgressionManager.total_gold, 0)
	assert_false(ProgressionManager.codex.knows("towers", "archer"))
	assert_false(ProgressionManager.has_seen_story("intro_dark"))


func _assert_dark_progress() -> void:
	assert_eq(ProgressionManager.side(), "dark")
	assert_eq(ProgressionManager.get_level_stars("ch1_lv1", "normal"), 3)
	assert_eq(ProgressionManager.talent_rank(DARK_TALENT), 1)
	assert_true(ProgressionManager.is_level_unlocked("ch1_lv3"))
	assert_true(ProgressionManager.codex.knows("towers", "archer"))


func test_save_path_is_not_the_player_save() -> void:
	assert_ne(ProgressionManager.save_path, ProgressionManager.SAVE_PATH)
	assert_ne(SceneManager.settings_path, SceneManager.SETTINGS_PATH)


func test_reset_progress_wipes_levels_stars_talents_codex_and_the_side() -> void:
	_play_dark_progress()

	assert_true(ProgressionManager.reset_progress())

	_assert_fresh()


func test_reset_progress_wipes_both_campaigns_and_the_active_side() -> void:
	ProgressionManager.choose_side("light")
	ProgressionSandbox.win("ch1_lv1", "hard", 100)
	ProgressionManager.mark_story_seen("intro_light")
	_play_dark_progress()
	assert_true(ProgressionManager.has_started("light"))

	assert_true(ProgressionManager.reset_progress())

	_assert_fresh()
	for side: String in ["light", "dark"]:
		assert_false(ProgressionManager.has_started(side), side)
		assert_eq(ProgressionManager.stars_earned(side), 0, side)
	var saved := _sandbox.saved()
	assert_eq(saved.version, float(SaveMigration.VERSION))
	assert_eq(saved.active_side, "")
	assert_eq(saved.campaigns.keys(), [""], "Neither side's campaign is left in the file")
	ProgressionManager.load_progression()
	assert_false(ProgressionManager.has_started("light"), "A reload stays reset")
	ProgressionManager.choose_side("light")
	assert_eq(ProgressionManager.completed_levels, {}, "Light starts over")
	assert_false(ProgressionManager.has_seen_story("intro_light"))


func test_reset_that_cannot_be_saved_keeps_both_campaigns_and_the_file() -> void:
	ProgressionManager.choose_side("light")
	ProgressionSandbox.win("ch1_lv1", "hard", 100)
	_play_dark_progress()
	var before := ProgressionManager.save_data()
	var file_before := FileAccess.get_file_as_string(SAVE)
	ProgressionManager.save_path = "user://no_such_folder/test_reset_game.save"

	var saved := ProgressionManager.reset_progress()
	var after := ProgressionManager.save_data()
	ProgressionManager.save_path = SAVE

	assert_false(saved)
	assert_eq(after, before)
	assert_eq(FileAccess.get_file_as_string(SAVE), file_before)
	ProgressionManager.load_progression()
	assert_eq(ProgressionManager.stars_earned("light"), 3, "Light is still in the file")
	_assert_dark_progress()


func test_reset_progress_keeps_settings_such_as_audio_volume() -> void:
	SceneManager.music_volume = 0.25
	SceneManager.save_settings()
	var settings_before := FileAccess.get_file_as_string(SETTINGS_FILE)
	_play_dark_progress()

	ProgressionManager.reset_progress()

	assert_eq(SceneManager.music_volume, 0.25)
	assert_eq(FileAccess.get_file_as_string(SETTINGS_FILE), settings_before)


func test_reset_progress_is_saved_so_a_reload_stays_reset() -> void:
	_play_dark_progress()
	ProgressionManager.reset_progress()
	# Progress only in memory, which loading the save must replace
	ProgressionManager.talents.choose_side("light")
	ProgressionManager.unlocked_levels.append("ch1_lv2")
	ProgressionManager.total_gold = 999

	ProgressionManager.load_progression()

	_assert_fresh()


func test_reset_progress_tells_screens_the_talents_changed() -> void:
	_play_dark_progress()
	watch_signals(ProgressionManager)

	ProgressionManager.reset_progress()

	assert_signal_emitted(ProgressionManager, "talents_changed")


func test_reset_that_cannot_be_saved_keeps_the_progress() -> void:
	_play_dark_progress()
	var before := ProgressionManager.save_data()
	ProgressionManager.save_path = "user://no_such_folder/test_reset_game.save"

	var saved := ProgressionManager.reset_progress()
	ProgressionManager.save_path = SAVE

	assert_false(saved)
	assert_eq(ProgressionManager.save_data(), before)
	_assert_dark_progress()


func test_reset_progress_keeps_the_previous_save_as_a_backup() -> void:
	_play_dark_progress()
	var previous := FileAccess.get_file_as_string(SAVE)

	ProgressionManager.reset_progress()

	assert_eq(FileAccess.get_file_as_string(SAVE + SaveTransfer.BACKUP_SUFFIX), previous)
	assert_ne(FileAccess.get_file_as_string(SAVE), previous)


func test_settings_reset_asks_first_and_says_what_is_wiped_and_kept() -> void:
	_play_dark_progress()
	var screen := _open_settings()
	var question: Control = screen.get_node("ResetConfirm")
	assert_false(question.visible)

	screen.get_node("ResetGame").pressed.emit()

	assert_true(question.visible)
	assert_true(question.get_node("Cancel").has_focus(), "Enter must not reset")
	var wiped: String = question.get_node("Wiped").text
	for word in ["progress", "both campaigns", "stars", "talents", "side", "codex"]:
		assert_string_contains(wiped, word)
	assert_string_contains(question.get_node("Kept").text, "audio volume and game speed are kept")
	_assert_dark_progress()
	assert_eq(_visited, [] as Array[String])


func test_settings_reset_cancel_and_escape_change_nothing() -> void:
	_play_dark_progress()
	var before := ProgressionManager.save_data()
	var file_before := FileAccess.get_file_as_string(SAVE)
	var screen := _open_settings()
	var question: Control = screen.get_node("ResetConfirm")

	screen.get_node("ResetGame").pressed.emit()
	question.get_node("Cancel").pressed.emit()
	assert_false(question.visible)
	assert_true(screen.get_node("ResetGame").has_focus())

	screen.get_node("ResetGame").pressed.emit()
	screen._unhandled_key_input(_escape())
	assert_false(question.visible)

	assert_eq(_visited, [] as Array[String], "Escape closes the question, not the screen")
	assert_eq(ProgressionManager.save_data(), before)
	assert_eq(FileAccess.get_file_as_string(SAVE), file_before)
	assert_eq(SceneManager.current_faction, SceneManager.Faction.DARK)


func test_settings_reset_everything_wipes_and_returns_to_the_title() -> void:
	_play_dark_progress()
	var screen := _open_settings()

	screen.get_node("ResetGame").pressed.emit()
	screen.get_node("ResetConfirm/ResetEverything").pressed.emit()

	assert_eq(_visited, [TITLE] as Array[String])
	assert_false(screen.get_node("ResetConfirm").visible)
	assert_eq(SceneManager.current_faction, SceneManager.Faction.NONE)
	_assert_fresh()
	screen.get_node("ResetGame").pressed.emit()
	screen.get_node("Back").pressed.emit()
	assert_eq(_visited, [TITLE] as Array[String], "Nothing else runs once it is leaving")


func test_after_a_reset_the_next_launch_asks_for_a_side() -> void:
	_play_dark_progress()
	var screen := _open_settings()
	screen.get_node("ResetGame").pressed.emit()
	screen.get_node("ResetConfirm/ResetEverything").pressed.emit()
	ProgressionManager.load_progression()

	assert_eq(SceneManager.launch_scene(), TITLE)
	var title: Control = load(TITLE).instantiate()
	title.navigate = func(target: String) -> void: _visited.append(target)
	title.input_grace.duration_ms = 0
	add_child_autofree(title)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	title._input(click)
	assert_eq(_visited, [TITLE, PICKER] as Array[String])


func test_settings_reset_everything_does_nothing_unless_asked() -> void:
	_play_dark_progress()
	var screen := _open_settings()

	screen.confirm_reset()

	assert_eq(_visited, [] as Array[String])
	_assert_dark_progress()


func test_settings_reset_that_cannot_be_saved_stays_and_says_so() -> void:
	_play_dark_progress()
	var screen := _open_settings()
	ProgressionManager.save_path = "user://no_such_folder/test_reset_game.save"

	screen.get_node("ResetGame").pressed.emit()
	screen.get_node("ResetConfirm/ResetEverything").pressed.emit()
	ProgressionManager.save_path = SAVE

	assert_eq(_visited, [] as Array[String])
	assert_string_contains(screen.get_node("ResetNote").text, "could not be saved")
	_assert_dark_progress()


func test_settings_reset_buttons_are_red_and_labelled() -> void:
	var screen := _open_settings()
	var first: Button = screen.get_node("ResetGame")
	var second: Button = screen.get_node("ResetConfirm/ResetEverything")

	assert_eq(first.text, "Reset game")
	assert_eq(second.text, "Reset everything")
	for button: Button in [first, second]:
		var style: StyleBoxFlat = button.get_theme_stylebox("normal")
		assert_eq(style.border_color, screen.DANGER, button.name)
		assert_gt(style.bg_color.r, style.bg_color.g * 2.0, "%s is filled red" % button.name)
		assert_gte(button.size.y, 44.0, button.name)
