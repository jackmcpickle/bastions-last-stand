extends GutTest

## A freshly started ProgressionManager: its defaults and the save it loads on _ready. Each
## test starts its own instance pointed at a throwaway file, never the player's save.

const MANAGER := preload("res://game/progression_manager.gd")
const SAVE := "user://test_progression_startup.save"

var _sandbox := ProgressionSandbox.new(SAVE)
## The shared chapter resources get new level objects from each started manager
var _chapter_levels: Array = []


func before_each() -> void:
	_sandbox.enter()
	_chapter_levels.clear()
	for chapter in ProgressionManager.all_chapters:
		_chapter_levels.append(chapter.levels)


func after_each() -> void:
	for index in _chapter_levels.size():
		ProgressionManager.all_chapters[index].levels = _chapter_levels[index]
	_sandbox.leave()


func _start_manager() -> Node:
	var manager: Node = MANAGER.new()
	manager.save_path = SAVE
	add_child_autofree(manager)
	return manager


func test_new_manager_without_a_save_starts_a_fresh_campaign() -> void:
	var manager := _start_manager()

	assert_eq(manager.total_gold, 0)
	assert_eq(manager.unlocked_levels, ["ch1_lv1"] as Array[String])
	assert_eq(manager.unlocked_chapters, ["chapter_1"] as Array[String])
	assert_eq(manager.completed_levels, {})
	assert_eq(manager.side(), "")
	assert_eq(manager.current_difficulty, "normal")
	assert_eq(manager.campaign_levels().size(), 10)


func test_new_manager_loads_the_saved_progress_when_it_starts() -> void:
	ProgressionSandbox.win("ch1_lv1", "hard", 100)
	ProgressionManager.choose_side("dark")
	ProgressionManager.mark_story_seen("intro_dark")

	var manager := _start_manager()

	assert_eq(manager.total_gold, 150)
	assert_eq(manager.side(), "dark")
	assert_true(manager.is_level_unlocked("ch1_lv2"))
	assert_eq(manager.get_level_stars("ch1_lv1", "hard"), 3)
	assert_true(manager.has_seen_story("intro_dark"))
