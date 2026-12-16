extends GutTest

## ProgressionManager saves and loads the side, talents and story flags on a throwaway file.

const SAVE := "user://test_save_progression.save"
const BACKUP := SAVE + ".bak"
const LIGHT_TALENT := "purity_radiance"
const PRICE := TalentProgress.RESPEC_GOLD_COST

var _original_path: String


func before_each() -> void:
	_original_path = ProgressionManager.save_path
	ProgressionManager.save_path = SAVE
	_remove_files()
	_reset()


func after_each() -> void:
	_remove_files()
	ProgressionManager.save_path = _original_path
	_reset()


func _reset() -> void:
	ProgressionManager.unlocked_levels.assign(["ch1_lv1"])
	ProgressionManager.completed_levels = {}
	ProgressionManager.unlocked_chapters.assign(["chapter_1"])
	ProgressionManager.total_gold = 0
	ProgressionManager.talents = TalentProgress.new()
	ProgressionManager.story_seen.clear()
	ProgressionManager.codex = CodexProgress.new()


func _remove_files() -> void:
	for path: String in [SAVE, BACKUP]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _write(data: Variant) -> String:
	var text := JSON.stringify(data)
	FileAccess.open(SAVE, FileAccess.WRITE).store_string(text)
	return text


func _saved() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(SAVE))


func _win(level_id: String, difficulty: String, hp: int) -> void:
	ProgressionManager.complete_level(level_id, difficulty, FakeResult.new(hp))


func test_save_path_is_not_the_player_save() -> void:
	assert_ne(ProgressionManager.save_path, ProgressionManager.SAVE_PATH)


func test_save_and_load_round_trip_keeps_side_talents_and_story() -> void:
	_win("ch1_lv1", "normal", 100)
	ProgressionManager.choose_side("light")
	ProgressionManager.buy_talent(LIGHT_TALENT, 1)
	ProgressionManager.mark_story_seen("intro")
	var gold := ProgressionManager.total_gold
	_reset()

	ProgressionManager.load_progression()

	assert_eq(ProgressionManager.side(), "light")
	assert_eq(ProgressionManager.current_faction, "light")
	assert_eq(ProgressionManager.talent_ranks(), {LIGHT_TALENT: 1})
	assert_eq(ProgressionManager.talent_points_earned(), 3)
	assert_eq(ProgressionManager.talent_points_available(), 2)
	assert_true(ProgressionManager.has_seen_story("intro"))
	assert_false(ProgressionManager.has_seen_story("outro"))
	assert_eq(ProgressionManager.total_gold, gold)
	assert_eq(ProgressionManager.get_level_stars("ch1_lv1", "normal"), 3)
	assert_eq(_saved().version, 2.0)
	assert_false(_saved().has("talent_points"), "Points are derived, never stored")


func test_choose_side_twice_keeps_the_first() -> void:
	watch_signals(ProgressionManager)

	assert_true(ProgressionManager.choose_side("dark"))
	assert_false(ProgressionManager.choose_side("light"))
	ProgressionManager.current_faction = "light"

	assert_eq(ProgressionManager.side(), "dark")
	assert_eq(_saved().current_faction, "dark")
	assert_signal_emit_count(ProgressionManager, "talents_changed", 1)


func test_team_select_second_pick_keeps_the_saved_side_and_its_theme() -> void:
	var screen: Control = autofree(load("res://ui/screens/team_select.gd").new())
	var before: SceneManager.Faction = SceneManager.current_faction

	screen._apply_side(SceneManager.Faction.DARK)
	screen._apply_side(SceneManager.Faction.LIGHT)

	assert_eq(ProgressionManager.side(), "dark")
	assert_eq(SceneManager.current_faction, SceneManager.Faction.DARK)
	SceneManager.select_faction(before)


func test_choose_side_unknown_side_is_refused() -> void:
	assert_false(ProgressionManager.choose_side("grey"))

	assert_eq(ProgressionManager.side(), "")
	assert_false(FileAccess.file_exists(SAVE), "Nothing changed, so nothing is written")


func test_version_1_file_loads_migrates_and_saves_as_version_2() -> void:
	_write(
		{
			"unlocked_levels": ["ch1_lv1", "ch1_lv2"],
			"completed_levels": {"ch1_lv1": {"easy": 1, "normal": 3}},
			"unlocked_chapters": ["chapter_1"],
			"total_gold": 180,
			"current_faction": "",
			"codex": {"towers": ["archer"], "upgrades": [], "enemies": []},
			"version": 1,
		}
	)

	ProgressionManager.load_progression()

	assert_eq(ProgressionManager.side(), "", "Cleared levels without a side still load")
	assert_eq(ProgressionManager.talent_points_earned(), 3, "Old clears give points")
	assert_eq(ProgressionManager.talent_points_available(), 3)
	assert_eq(ProgressionManager.total_gold, 180)
	assert_typeof(ProgressionManager.total_gold, TYPE_INT)
	assert_true(ProgressionManager.is_level_unlocked("ch1_lv2"))
	assert_true(ProgressionManager.codex.knows("towers", "archer"))
	assert_eq(_saved().version, 1.0, "Loading alone does not rewrite the file")

	ProgressionManager.save_progression()

	var saved := _saved()
	assert_eq(saved.version, 2.0)
	assert_eq(saved.talent_ranks, {})
	assert_eq(saved.story_seen, [])
	assert_eq(saved.completed_levels, {"ch1_lv1": {"easy": 1.0, "normal": 3.0}})
	assert_false(FileAccess.file_exists(BACKUP), "A known version needs no backup")


func test_newer_version_file_is_backed_up_before_the_first_write() -> void:
	var original := _write(
		{
			"version": 3,
			"total_gold": 40,
			"current_faction": "light",
			"completed_levels": {"ch1_lv1": {"normal": 2}},
			"talent_ranks": {LIGHT_TALENT: 1},
			"loadouts": ["frost"],
		}
	)

	ProgressionManager.load_progression()

	assert_eq(FileAccess.get_file_as_string(SAVE), original, "Loading leaves the file alone")
	assert_false(FileAccess.file_exists(BACKUP))
	assert_eq(ProgressionManager.side(), "light")
	assert_eq(ProgressionManager.talent_ranks(), {LIGHT_TALENT: 1})
	assert_eq(ProgressionManager.total_gold, 40)

	ProgressionManager.save_progression()

	assert_eq(FileAccess.get_file_as_string(BACKUP), original)
	assert_eq(_saved().version, 2.0)

	ProgressionManager.total_gold = 90
	ProgressionManager.save_progression()

	assert_eq(FileAccess.get_file_as_string(BACKUP), original, "Only the first write backs up")


func test_unreadable_file_loads_defaults_and_is_backed_up_before_a_write() -> void:
	FileAccess.open(SAVE, FileAccess.WRITE).store_string("[1, 2")
	ProgressionManager.total_gold = 55

	ProgressionManager.load_progression()
	ProgressionManager.save_progression()

	assert_eq(ProgressionManager.total_gold, 0)
	assert_eq(ProgressionManager.unlocked_levels, ["ch1_lv1"] as Array[String])
	assert_eq(FileAccess.get_file_as_string(BACKUP), "[1, 2")


func test_complete_level_replays_only_earn_the_difference() -> void:
	# [name, level, difficulty, shrine hp out of 100, points earned afterwards]
	var rows: Array = [
		["first win at 49%", "ch1_lv1", "normal", 49, 1],
		["same band again", "ch1_lv1", "normal", 30, 1],
		["same band on another difficulty", "ch1_lv1", "hard", 10, 1],
		["50% raises the level to two", "ch1_lv1", "easy", 50, 2],
		["99% is still two", "ch1_lv1", "normal", 99, 2],
		["flawless raises it to three", "ch1_lv1", "hard", 100, 3],
		["a worse replay takes nothing away", "ch1_lv1", "hard", 60, 3],
		["a second level adds its own band", "ch1_lv2", "normal", 75, 5],
	]
	for row: Array in rows:
		_win(row[1], row[2], row[3])

		assert_eq(ProgressionManager.talent_points_earned(), row[4], row[0])


func test_calculate_stars_uses_the_talent_point_bands() -> void:
	assert_eq(ProgressionManager.calculate_stars(49, 100), 1)
	assert_eq(ProgressionManager.calculate_stars(75, 100), 2)
	assert_eq(ProgressionManager.calculate_stars(100, 100), 3)


func test_buy_talent_spends_points_saves_and_signals() -> void:
	_win("ch1_lv1", "normal", 100)
	ProgressionManager.choose_side("light")
	watch_signals(ProgressionManager)

	assert_true(ProgressionManager.can_buy_talent(LIGHT_TALENT, 1))
	assert_true(ProgressionManager.buy_talent(LIGHT_TALENT, 1))
	assert_true(ProgressionManager.buy_talent(LIGHT_TALENT, 2))
	assert_false(ProgressionManager.buy_talent(LIGHT_TALENT, 3), "No points left")

	assert_eq(ProgressionManager.talent_rank(LIGHT_TALENT), 2)
	assert_eq(ProgressionManager.talent_points_available(), 0)
	assert_eq(_saved().talent_ranks, {LIGHT_TALENT: 2.0})
	assert_signal_emit_count(ProgressionManager, "talents_changed", 2)


func test_respec_talents_charges_gold_and_refunds_points() -> void:
	_win("ch1_lv1", "normal", 100)
	ProgressionManager.choose_side("light")
	ProgressionManager.buy_talent(LIGHT_TALENT, 1)
	ProgressionManager.total_gold = PRICE + 30
	watch_signals(ProgressionManager)

	assert_true(ProgressionManager.respec_talents())

	assert_eq(ProgressionManager.total_gold, 30)
	assert_eq(ProgressionManager.talent_ranks(), {})
	assert_eq(ProgressionManager.talent_points_available(), 3)
	assert_eq(ProgressionManager.side(), "light", "The side is permanent")
	assert_eq(_saved().total_gold, 30.0)
	assert_signal_emit_count(ProgressionManager, "talents_changed", 1)


func test_respec_talents_without_enough_gold_changes_nothing() -> void:
	_win("ch1_lv1", "normal", 100)
	ProgressionManager.choose_side("light")
	ProgressionManager.buy_talent(LIGHT_TALENT, 1)
	ProgressionManager.total_gold = PRICE - 1

	assert_false(ProgressionManager.respec_talents())

	assert_eq(ProgressionManager.total_gold, PRICE - 1)
	assert_eq(ProgressionManager.talent_ranks(), {LIGHT_TALENT: 1})


func test_mark_story_seen_records_each_id_once() -> void:
	assert_true(ProgressionManager.mark_story_seen("intro"))
	assert_false(ProgressionManager.mark_story_seen("intro"))
	assert_false(ProgressionManager.mark_story_seen(""))

	assert_eq(_saved().story_seen, ["intro"])


class FakeResult:
	var final_shrine_hp: int
	var max_shrine_hp := 100

	func _init(hp: int) -> void:
		final_shrine_hp = hp
