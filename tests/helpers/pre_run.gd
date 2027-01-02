extends GutHookScript

## Keep tests away from the player's save and settings: use throwaway files and fresh
## progress.

const TEST_SAVE := "user://test_progression.save"
const TEST_SETTINGS := "user://test_settings.cfg"


func run() -> void:
	var progression = Engine.get_main_loop().root.get_node("ProgressionManager")
	progression.save_path = TEST_SAVE
	BattleStore.folder = ""  # Suites that keep battles say where
	for path: String in [TEST_SAVE, TEST_SAVE + SaveMigration.BACKUP_SUFFIX]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	progression.unlocked_levels.assign(["ch1_lv1"])
	progression.completed_levels = {}
	progression.unlocked_chapters.assign(["chapter_1"])
	progression.total_gold = 0
	# A fresh object clears the side and the ranks; the side cannot be unset by assignment.
	progression.talents = TalentProgress.new()
	progression.story_seen.clear()
	progression.codex = CodexProgress.new()
	var scenes = Engine.get_main_loop().root.get_node("SceneManager")
	scenes.settings_path = TEST_SETTINGS
	# The player's own settings were read before the path changed; start from defaults.
	scenes.music_volume = scenes.DEFAULT_MUSIC_VOLUME
	scenes.sfx_volume = 1.0
	scenes.music_muted = false
	scenes.sfx_muted = false
	scenes.health_bars = true
	scenes.reduced_motion = false
	scenes.game_speed = 1
	if FileAccess.file_exists(TEST_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
