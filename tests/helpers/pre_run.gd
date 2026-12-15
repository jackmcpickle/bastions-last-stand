extends GutHookScript

## Keep tests away from the player's save: use a throwaway file and fresh progress.

const TEST_SAVE := "user://test_progression.save"


func run() -> void:
	var progression = Engine.get_main_loop().root.get_node("ProgressionManager")
	progression.save_path = TEST_SAVE
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	progression.unlocked_levels.assign(["ch1_lv1"])
	progression.completed_levels = {}
	progression.unlocked_chapters.assign(["chapter_1"])
	progression.total_gold = 0
	progression.current_faction = ""
	progression.codex = CodexProgress.new()
