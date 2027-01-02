class_name ProgressionSandbox
extends RefCounted

## Points ProgressionManager at a throwaway save file and puts its state back afterwards, so
## tests never read or write the player's save.

var _path: String
var _original_path: String
var _original_level = null
var _original_difficulty: String


func _init(path: String) -> void:
	assert(path.begins_with("user://test_"), "Sandbox saves must be throwaway test files")
	_path = path


## Call from before_each.
func enter() -> void:
	_original_path = ProgressionManager.save_path
	_original_level = ProgressionManager.current_level
	_original_difficulty = ProgressionManager.current_difficulty
	ProgressionManager.save_path = _path
	TouchMode.on = false  # Another suite may have tapped
	remove_files()
	reset()


## Call from after_each.
func leave() -> void:
	remove_files()
	ProgressionManager.save_path = _original_path
	ProgressionManager.current_level = _original_level
	ProgressionManager.current_difficulty = _original_difficulty
	reset()


## A fresh player: only the first level and chapter open, nothing earned.
func reset() -> void:
	ProgressionManager.unlocked_levels.assign(["ch1_lv1"])
	ProgressionManager.completed_levels = {}
	ProgressionManager.unlocked_chapters.assign(["chapter_1"])
	ProgressionManager.total_gold = 0
	ProgressionManager.talents = TalentProgress.new()
	ProgressionManager.inactive_campaigns = {}
	ProgressionManager.story_seen.clear()
	ProgressionManager.codex = CodexProgress.new()
	ProgressionManager.best_wave = 0
	ProgressionManager.lessons_done.clear()
	ProgressionManager.current_lesson = 0


func remove_files() -> void:
	for path: String in [
		_path, _path + SaveTransfer.BACKUP_SUFFIX, _path + SaveMigration.BACKUP_SUFFIX
	]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func saved() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(_path))


## The saved campaign of `side`, or of the saved active side when `side` is null.
func saved_campaign(side: Variant = null) -> Dictionary:
	var data := saved()
	return data.campaigns[data.active_side if side == null else side]


static func win(level_id: String, difficulty: String, shrine_hp: int, max_hp := 100) -> void:
	ProgressionManager.complete_level(level_id, difficulty, BattleOutcome.new(shrine_hp, max_hp))


## The two fields ProgressionManager.complete_level reads from a battle result.
class BattleOutcome:
	var final_shrine_hp: int
	var max_shrine_hp: int

	func _init(hp: int, max_hp: int) -> void:
		final_shrine_hp = hp
		max_shrine_hp = max_hp
