extends GutTest

## ProgressionManager's level catalogue and how winning opens levels and chapters.

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")
const SAVE := "user://test_progression_levels.save"
const CHAPTER_LEVELS := {
	"chapter_1": ["ch1_lv1", "ch1_lv2", "ch1_lv3"],
	"chapter_2": ["ch2_lv1", "ch2_lv2", "ch2_lv3", "ch2_lv4"],
	"chapter_3": ["ch3_lv1", "ch3_lv2", "ch3_lv3"],
}

var _sandbox := ProgressionSandbox.new(SAVE)
## Each chapter's level list, so a test that shortens a shared chapter is undone even if it
## stops early
var _chapter_levels: Array = []


func before_each() -> void:
	_sandbox.enter()
	_chapter_levels = ProgressionManager.all_chapters.map(
		func(chapter: Resource) -> Array: return chapter.levels
	)


func after_each() -> void:
	for i in _chapter_levels.size():
		ProgressionManager.all_chapters[i].levels = _chapter_levels[i]
	_sandbox.leave()


func _level(level_id: String) -> LevelData:
	for level in ProgressionManager.campaign_levels():
		if level.id == level_id:
			return level
	return null


func _ids(levels: Array) -> Array[String]:
	var ids: Array[String] = []
	for level: LevelData in levels:
		ids.append(level.id)
	return ids


func _win_chapter(chapter_id: String) -> void:
	for level_id: String in CHAPTER_LEVELS[chapter_id]:
		ProgressionManager.unlocked_levels.append(level_id)
		ProgressionManager.completed_levels[level_id] = {"normal": 1}


func test_campaign_levels_run_chapter_by_chapter_in_play_order() -> void:
	var expected: Array[String] = []
	for chapter_id: String in ["chapter_1", "chapter_2", "chapter_3"]:
		expected.append_array(CHAPTER_LEVELS[chapter_id])

	var ids := _ids(ProgressionManager.campaign_levels())

	assert_eq(ids, expected)


func test_chapters_hold_their_own_levels_numbered_from_zero() -> void:
	for chapter in ProgressionManager.all_chapters:
		var ids: Array = CHAPTER_LEVELS[chapter.id]

		assert_eq(_ids(chapter.levels), ids, chapter.id)
		for index in chapter.levels.size():
			assert_eq(chapter.levels[index].chapter_id, chapter.id, ids[index])
			assert_eq(chapter.levels[index].level_in_chapter, index, ids[index])


func test_campaign_levels_cover_consecutive_ten_wave_blocks() -> void:
	var levels := ProgressionManager.campaign_levels()

	for index in levels.size():
		var first := 1 + index * CAMPAIGN.ROUNDS
		assert_eq(levels[index].wave_start, first, levels[index].id)
		assert_eq(levels[index].wave_end, first + CAMPAIGN.ROUNDS - 1, levels[index].id)


func test_every_level_pays_more_gold_on_harder_difficulties() -> void:
	var expected := {
		"easy": {"dmg_mult": 0.75, "gold": 80, "hp_mult": 0.75},
		"hard": {"dmg_mult": 1.5, "gold": 150, "hp_mult": 1.5},
		"normal": {"dmg_mult": 1.0, "gold": 100, "hp_mult": 1.0},
	}

	for level in ProgressionManager.campaign_levels():
		assert_eq(level.difficulty_modifiers, expected, level.id)
		assert_eq(level.map_id, BattleScreen.CAMPAIGN.map_for(level).id, level.id)
		assert_eq(level.unlock_requirement, "", level.id)


func test_levels_recommend_towers_and_list_enemies() -> void:
	var first := _level("ch1_lv1")
	var boss := _level("ch3_lv3")

	assert_eq(first.display_name, "First Steps")
	assert_eq(first.recommended_towers, ["archer_tower"] as Array[String])
	assert_eq(first.enemy_types, ["grunt"] as Array[String])
	assert_eq(boss.enemy_types, ["boss_golem", "iron_colossus"] as Array[String])
	for level in ProgressionManager.campaign_levels():
		assert_false(level.recommended_towers.is_empty(), level.id)
		assert_false(level.enemy_types.is_empty(), level.id)
		assert_ne(level.description, "", level.id)


func test_next_level_returns_the_following_level_once_it_is_unlocked() -> void:
	ProgressionManager.unlocked_levels.append("ch1_lv2")

	var following := ProgressionManager.next_level(_level("ch1_lv1"))

	assert_eq(following, _level("ch1_lv2"))


func test_next_level_crosses_into_the_next_chapter() -> void:
	ProgressionManager.unlocked_levels.append("ch2_lv1")

	var following := ProgressionManager.next_level(_level("ch1_lv3"))

	assert_eq(following, _level("ch2_lv1"))


func test_next_level_is_null_while_the_following_level_is_locked() -> void:
	var following := ProgressionManager.next_level(_level("ch1_lv1"))

	assert_null(following)


func test_next_level_from_the_second_to_last_level_is_the_final_level() -> void:
	ProgressionManager.unlocked_levels.append("ch3_lv3")

	var following := ProgressionManager.next_level(_level("ch3_lv2"))

	assert_eq(following, _level("ch3_lv3"))


func test_next_level_is_null_after_the_last_level() -> void:
	var levels := ProgressionManager.campaign_levels()
	ProgressionManager.unlocked_levels.assign(_ids(levels))

	var following := ProgressionManager.next_level(levels.back())

	assert_null(following)


func test_next_level_is_null_for_a_level_outside_the_campaign() -> void:
	var stranger := LevelData.new()
	stranger.id = "custom"
	ProgressionManager.unlocked_levels.append("ch1_lv1")

	var following := ProgressionManager.next_level(stranger)

	assert_null(following)


func test_first_win_unlocks_the_next_level_and_signals_it() -> void:
	watch_signals(ProgressionManager)

	ProgressionSandbox.win("ch1_lv1", "normal", 100)

	assert_true(ProgressionManager.is_level_unlocked("ch1_lv2"))
	assert_false(ProgressionManager.is_level_unlocked("ch1_lv3"))
	assert_signal_emitted_with_parameters(ProgressionManager, "level_unlocked", ["ch1_lv2"])
	assert_eq(ProgressionManager.unlocked_levels, ["ch1_lv1", "ch1_lv2"] as Array[String])


func test_replaying_a_won_level_unlocks_nothing_more() -> void:
	ProgressionSandbox.win("ch1_lv1", "easy", 30)
	ProgressionManager.unlocked_levels.erase("ch1_lv2")
	watch_signals(ProgressionManager)

	ProgressionSandbox.win("ch1_lv1", "hard", 100)

	assert_false(ProgressionManager.is_level_unlocked("ch1_lv2"))
	assert_signal_not_emitted(ProgressionManager, "level_unlocked")


func test_winning_the_last_level_of_a_chapter_opens_the_next_chapter() -> void:
	_win_chapter("chapter_1")
	ProgressionManager.completed_levels.erase("ch1_lv3")
	watch_signals(ProgressionManager)

	ProgressionSandbox.win("ch1_lv3", "normal", 100)

	assert_true(ProgressionManager.is_chapter_complete("chapter_1"))
	assert_true(ProgressionManager.is_chapter_unlocked("chapter_2"))
	assert_true(ProgressionManager.is_level_unlocked("ch2_lv1"))
	assert_false(ProgressionManager.is_chapter_unlocked("chapter_3"))
	assert_signal_emitted_with_parameters(ProgressionManager, "chapter_unlocked", ["chapter_2"])
	assert_signal_emitted_with_parameters(ProgressionManager, "level_unlocked", ["ch2_lv1"])


func test_first_win_inside_an_unfinished_chapter_opens_no_chapter() -> void:
	watch_signals(ProgressionManager)

	ProgressionSandbox.win("ch1_lv2", "normal", 100)

	assert_false(ProgressionManager.is_chapter_unlocked("chapter_2"))
	assert_signal_not_emitted(ProgressionManager, "chapter_unlocked")


func test_is_chapter_complete_needs_every_level_won() -> void:
	_win_chapter("chapter_2")
	ProgressionManager.completed_levels.erase("ch2_lv4")

	var partial := ProgressionManager.is_chapter_complete("chapter_2")
	ProgressionManager.completed_levels["ch2_lv4"] = {"easy": 1}
	var whole := ProgressionManager.is_chapter_complete("chapter_2")

	assert_false(partial)
	assert_true(whole)


func test_is_chapter_complete_is_false_for_an_unknown_chapter() -> void:
	assert_false(ProgressionManager.is_chapter_complete("chapter_9"))


func test_unlock_next_level_ignores_an_unknown_level() -> void:
	ProgressionManager.unlock_next_level("ch9_lv1")

	assert_eq(ProgressionManager.unlocked_levels, ["ch1_lv1"] as Array[String])


func test_unlock_next_level_after_a_chapter_end_unlocks_nothing() -> void:
	ProgressionManager.unlocked_levels.assign(CHAPTER_LEVELS["chapter_1"])

	ProgressionManager.unlock_next_level("ch1_lv3")

	assert_eq(ProgressionManager.unlocked_levels.size(), 3)


func test_unlock_next_chapter_opens_the_following_chapter_and_its_first_level() -> void:
	ProgressionManager.unlock_next_chapter("chapter_2")

	assert_eq(ProgressionManager.unlocked_chapters, ["chapter_1", "chapter_3"] as Array[String])
	assert_eq(ProgressionManager.unlocked_levels, ["ch1_lv1", "ch3_lv1"] as Array[String])


func test_unlock_next_chapter_after_the_last_chapter_changes_nothing() -> void:
	watch_signals(ProgressionManager)

	ProgressionManager.unlock_next_chapter("chapter_3")
	ProgressionManager.unlock_next_chapter("chapter_9")

	assert_eq(ProgressionManager.unlocked_chapters, ["chapter_1"] as Array[String])
	assert_signal_not_emitted(ProgressionManager, "chapter_unlocked")


func test_unlock_next_chapter_twice_signals_once() -> void:
	watch_signals(ProgressionManager)

	ProgressionManager.unlock_next_chapter("chapter_1")
	ProgressionManager.unlock_next_chapter("chapter_1")

	assert_signal_emit_count(ProgressionManager, "chapter_unlocked", 1)
	assert_signal_emit_count(ProgressionManager, "level_unlocked", 1)
	assert_eq(ProgressionManager.unlocked_chapters.count("chapter_2"), 1)


func test_unlock_next_chapter_keeps_an_already_open_first_level_once() -> void:
	ProgressionManager.unlocked_levels.append("ch2_lv1")
	watch_signals(ProgressionManager)

	ProgressionManager.unlock_next_chapter("chapter_1")

	assert_eq(ProgressionManager.unlocked_levels.count("ch2_lv1"), 1)
	assert_signal_not_emitted(ProgressionManager, "level_unlocked")
	assert_signal_emitted_with_parameters(ProgressionManager, "chapter_unlocked", ["chapter_2"])


func test_unlock_next_chapter_opens_the_only_level_of_a_short_chapter() -> void:
	var chapter_2 = ProgressionManager.all_chapters[1]
	var chapter_3 = ProgressionManager.all_chapters[2]
	chapter_2.levels = [chapter_2.levels[0]]
	chapter_3.levels = []

	ProgressionManager.unlock_next_chapter("chapter_1")
	ProgressionManager.unlock_next_chapter("chapter_2")

	assert_eq(ProgressionManager.unlocked_levels, ["ch1_lv1", "ch2_lv1"] as Array[String])
	assert_true(ProgressionManager.is_chapter_unlocked("chapter_3"))


func test_is_level_and_chapter_unlocked_reflect_the_open_lists() -> void:
	assert_true(ProgressionManager.is_level_unlocked("ch1_lv1"))
	assert_false(ProgressionManager.is_level_unlocked("ch1_lv2"))
	assert_true(ProgressionManager.is_chapter_unlocked("chapter_1"))
	assert_false(ProgressionManager.is_chapter_unlocked("chapter_2"))
