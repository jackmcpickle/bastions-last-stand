extends GutTest

## What a win pays, how stars and talent points are kept, and what reaches the save file.

const SAVE := "user://test_progression_rewards.save"
const LIGHT_TALENT := "purity_lightwells_grace"

var _sandbox := ProgressionSandbox.new(SAVE)


func before_each() -> void:
	_sandbox.enter()


func after_each() -> void:
	_sandbox.leave()


func _level(level_id: String) -> LevelData:
	for level in ProgressionManager.campaign_levels():
		if level.id == level_id:
			return level
	return null


func test_complete_level_pays_the_difficulty_gold_every_time() -> void:
	ProgressionSandbox.win("ch1_lv1", "easy", 100)
	var after_easy := ProgressionManager.total_gold
	ProgressionSandbox.win("ch1_lv1", "hard", 100)
	var after_hard := ProgressionManager.total_gold
	ProgressionSandbox.win("ch1_lv1", "normal", 10)

	assert_eq(after_easy, 80)
	assert_eq(after_hard, 230)
	assert_eq(ProgressionManager.total_gold, 330)


func test_complete_level_signals_the_level_stars_and_difficulty() -> void:
	watch_signals(ProgressionManager)

	ProgressionSandbox.win("ch1_lv1", "hard", 60)

	assert_signal_emitted_with_parameters(
		ProgressionManager, "level_completed", ["ch1_lv1", 2, "hard"]
	)


func test_complete_level_signals_talents_only_when_more_points_are_earned() -> void:
	ProgressionSandbox.win("ch1_lv1", "normal", 100)
	watch_signals(ProgressionManager)

	ProgressionSandbox.win("ch1_lv1", "normal", 40)

	assert_signal_not_emitted(ProgressionManager, "talents_changed")
	assert_eq(ProgressionManager.get_level_stars("ch1_lv1", "normal"), 3)


func test_complete_level_first_win_signals_talents() -> void:
	watch_signals(ProgressionManager)

	ProgressionSandbox.win("ch1_lv1", "normal", 40)

	assert_signal_emit_count(ProgressionManager, "talents_changed", 1)


func test_complete_level_writes_the_save_file() -> void:
	ProgressionSandbox.win("ch1_lv2", "easy", 100)

	var saved := _sandbox.saved_campaign()

	assert_eq(saved.total_gold, 80.0)
	assert_eq(saved.completed_levels, {"ch1_lv2": {"easy": 3.0}})


func test_calculate_stars_gives_at_least_one_star_for_a_win() -> void:
	assert_eq(ProgressionManager.calculate_stars(0, 100), 1)
	assert_eq(ProgressionManager.calculate_stars(1, 100), 1)
	assert_eq(ProgressionManager.calculate_stars(50, 100), 2)
	assert_eq(ProgressionManager.calculate_stars(100, 100), 3)


func test_get_level_stars_is_zero_for_unplayed_levels_and_difficulties() -> void:
	ProgressionSandbox.win("ch1_lv1", "easy", 100)

	assert_eq(ProgressionManager.get_level_stars("ch1_lv2", "easy"), 0)
	assert_eq(ProgressionManager.get_level_stars("ch1_lv1", "hard"), 0)
	assert_eq(ProgressionManager.get_level_stars("ch1_lv1", "easy"), 3)


func test_best_stars_is_the_highest_band_across_difficulties() -> void:
	ProgressionSandbox.win("ch1_lv1", "easy", 10)
	ProgressionSandbox.win("ch1_lv1", "hard", 60)
	ProgressionSandbox.win("ch1_lv1", "normal", 30)

	assert_eq(ProgressionManager.best_stars(_level("ch1_lv1")), 2)
	assert_eq(ProgressionManager.best_stars(_level("ch1_lv2")), 0)


func test_talent_points_come_from_the_best_band_of_each_level() -> void:
	ProgressionSandbox.win("ch1_lv1", "easy", 10)
	ProgressionSandbox.win("ch1_lv1", "hard", 100)
	ProgressionSandbox.win("ch1_lv2", "normal", 60)

	assert_eq(ProgressionManager.talent_points_earned(), 5)
	assert_eq(ProgressionManager.talent_points_available(), 5)


func test_choose_side_saves_and_signals_each_switch() -> void:
	watch_signals(ProgressionManager)

	var first := ProgressionManager.choose_side("dark")
	var second := ProgressionManager.choose_side("light")
	var again := ProgressionManager.choose_side("light")

	assert_true(first)
	assert_true(second)
	assert_true(again, "Choosing the active side is a no-op")
	assert_eq(ProgressionManager.side(), "light")
	assert_signal_emit_count(ProgressionManager, "talents_changed", 2)
	assert_eq(_sandbox.saved().active_side, "light")
	assert_eq(_sandbox.saved().campaigns.keys(), ["dark", "light"])


func test_choose_side_refuses_an_unknown_side() -> void:
	ProgressionManager.choose_side("dark")
	watch_signals(ProgressionManager)

	for side: String in ["", "grey", "Light"]:
		assert_false(ProgressionManager.choose_side(side), side)

	assert_eq(ProgressionManager.side(), "dark")
	assert_signal_not_emitted(ProgressionManager, "talents_changed")


func test_choose_side_that_cannot_be_saved_keeps_the_active_side() -> void:
	ProgressionManager.choose_side("light")
	ProgressionSandbox.win("ch1_lv1", "normal", 100)
	ProgressionManager.save_path = "user://test_missing_folder/test_progression.save"

	var switched := ProgressionManager.choose_side("dark")
	var stars := ProgressionManager.get_level_stars("ch1_lv1", "normal")
	ProgressionManager.save_path = SAVE

	assert_false(switched)
	assert_eq(ProgressionManager.side(), "light")
	assert_eq(stars, 3)


func test_current_faction_assignment_switches_the_side() -> void:
	ProgressionManager.current_faction = "light"
	ProgressionManager.current_faction = "dark"

	assert_eq(ProgressionManager.current_faction, "dark")
	assert_eq(ProgressionManager.side(), "dark")
	assert_true(ProgressionManager.has_started("light"))


func test_can_buy_talent_needs_the_side_and_enough_points() -> void:
	ProgressionManager.choose_side("light")
	var before_points := ProgressionManager.can_buy_talent(LIGHT_TALENT, 1)
	ProgressionSandbox.win("ch1_lv1", "normal", 100)

	assert_false(before_points)
	assert_true(ProgressionManager.can_buy_talent(LIGHT_TALENT, 1))
	assert_false(ProgressionManager.can_buy_talent(LIGHT_TALENT, 2), "rank 1 first")


func test_buy_talent_refused_changes_and_saves_nothing() -> void:
	ProgressionManager.choose_side("light")
	_sandbox.remove_files()
	watch_signals(ProgressionManager)

	var bought := ProgressionManager.buy_talent(LIGHT_TALENT, 1)

	assert_false(bought)
	assert_eq(ProgressionManager.talent_rank(LIGHT_TALENT), 0)
	assert_signal_not_emitted(ProgressionManager, "talents_changed")
	assert_false(FileAccess.file_exists(SAVE))


func test_respec_talents_takes_exactly_the_respec_price() -> void:
	ProgressionSandbox.win("ch1_lv1", "normal", 100)
	ProgressionManager.choose_side("light")
	ProgressionManager.buy_talent(LIGHT_TALENT, 1)
	ProgressionManager.total_gold = TalentProgress.RESPEC_GOLD_COST + 7
	watch_signals(ProgressionManager)

	var refunded := ProgressionManager.respec_talents()

	assert_true(refunded)
	assert_eq(ProgressionManager.total_gold, 7)
	assert_eq(ProgressionManager.talent_rank(LIGHT_TALENT), 0)
	assert_signal_emit_count(ProgressionManager, "talents_changed", 1)
	assert_eq(_sandbox.saved_campaign("light").total_gold, 7.0)


func test_mark_story_seen_saves_the_story_and_has_seen_story_reports_it() -> void:
	var marked := ProgressionManager.mark_story_seen("intro_light")

	assert_true(marked)
	assert_true(ProgressionManager.has_seen_story("intro_light"))
	assert_eq(_sandbox.saved_campaign().story_seen, ["intro_light"])


func test_mark_story_seen_empty_id_writes_nothing() -> void:
	var marked := ProgressionManager.mark_story_seen("")

	assert_false(marked)
	assert_false(FileAccess.file_exists(SAVE))


func test_save_data_holds_every_field_with_format_and_version() -> void:
	ProgressionSandbox.win("ch1_lv1", "normal", 100)
	ProgressionManager.choose_side("light")
	ProgressionManager.codex.record("towers", "archer")
	ProgressionManager.mark_story_seen("intro")

	var data := ProgressionManager.save_data()

	assert_eq(data.format, SaveTransfer.FORMAT)
	assert_eq(data.version, SaveMigration.VERSION)
	assert_eq(data.active_side, "light")
	assert_eq(data.campaigns.keys(), ["light"], "Unsided progress went to the first side")
	assert_eq(data.codex.towers, ["archer"])
	var light: Dictionary = data.campaigns.light
	assert_eq(light.unlocked_levels, ["ch1_lv1", "ch1_lv2"])
	assert_eq(light.completed_levels, {"ch1_lv1": {"normal": 3}})
	assert_eq(light.unlocked_chapters, ["chapter_1"])
	assert_eq(light.total_gold, 100)
	assert_eq(light.talent_ranks, {})
	assert_eq(light.story_seen, ["intro"])


func test_save_data_is_a_copy_that_does_not_change_progress() -> void:
	ProgressionSandbox.win("ch1_lv1", "normal", 100)
	var data: Dictionary = ProgressionManager.save_data().campaigns[""]

	data.unlocked_levels.append("ch3_lv3")
	data.completed_levels.ch1_lv1.normal = 0
	data.unlocked_chapters.append("chapter_3")
	data.story_seen.append("outro")

	assert_false(ProgressionManager.is_level_unlocked("ch3_lv3"))
	assert_eq(ProgressionManager.get_level_stars("ch1_lv1", "normal"), 3)
	assert_false(ProgressionManager.is_chapter_unlocked("chapter_3"))
	assert_false(ProgressionManager.has_seen_story("outro"))


func test_save_progression_reports_success_and_failure() -> void:
	var written := ProgressionManager.save_progression()
	ProgressionManager.save_path = "user://test_missing_folder/test_progression.save"
	var unwritable := ProgressionManager.save_progression()
	ProgressionManager.save_path = SAVE

	assert_true(written)
	assert_false(unwritable)


func test_load_progression_without_a_file_keeps_current_progress() -> void:
	ProgressionManager.total_gold = 55

	ProgressionManager.load_progression()

	assert_eq(ProgressionManager.total_gold, 55)


func test_load_progression_restores_codex_chapters_and_gold() -> void:
	ProgressionManager.codex.record("enemies", "grunt")
	ProgressionManager.unlock_next_chapter("chapter_1")
	ProgressionManager.total_gold = 420
	ProgressionManager.save_progression()
	_sandbox.reset()

	ProgressionManager.load_progression()

	assert_true(ProgressionManager.codex.knows("enemies", "grunt"))
	assert_true(ProgressionManager.is_chapter_unlocked("chapter_2"))
	assert_true(ProgressionManager.is_level_unlocked("ch2_lv1"))
	assert_eq(ProgressionManager.total_gold, 420)


func test_export_save_code_imports_back_to_the_same_progress() -> void:
	ProgressionSandbox.win("ch1_lv1", "hard", 100)
	ProgressionManager.choose_side("light")
	var code := ProgressionManager.export_save_code()
	_sandbox.reset()
	watch_signals(ProgressionManager)

	var result := ProgressionManager.import_save_code(code)

	assert_true(result.ok(), result.message())
	assert_eq(ProgressionManager.side(), "light")
	assert_eq(ProgressionManager.get_level_stars("ch1_lv1", "hard"), 3)
	assert_eq(ProgressionManager.total_gold, 150)
	assert_signal_emit_count(ProgressionManager, "talents_changed", 1)


func test_import_save_code_without_an_existing_save_makes_no_backup() -> void:
	var code := ProgressionManager.export_save_code()

	var result := ProgressionManager.import_save_code(code)

	assert_true(result.ok(), result.message())
	assert_false(FileAccess.file_exists(SAVE + SaveTransfer.BACKUP_SUFFIX))
	assert_true(FileAccess.file_exists(SAVE))


func test_import_save_code_refused_code_sends_no_signal() -> void:
	watch_signals(ProgressionManager)

	var result := ProgressionManager.import_save_code("hello")

	assert_eq(result.problem, SaveTransfer.Problem.NOT_A_CODE)
	assert_signal_not_emitted(ProgressionManager, "talents_changed")
	assert_false(FileAccess.file_exists(SAVE))
