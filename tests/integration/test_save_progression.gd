extends GutTest

## ProgressionManager saves and loads each side's campaign, talents and story flags on a
## throwaway file.

const SAVE := "user://test_save_progression.save"
const BACKUP := SAVE + ".bak"
const LIGHT_TALENT := "purity_lightwells_grace"
const DARK_TALENT := "nightmare_dread"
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
	ProgressionManager.inactive_campaigns = {}
	ProgressionManager.story_seen.clear()
	ProgressionManager.codex = CodexProgress.new()
	ProgressionManager.best_wave = 0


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


# The saved campaign of the saved active side
func _active() -> Dictionary:
	var saved := _saved()
	return saved.campaigns[saved.active_side]


# A version 2 save file: one side's progress at the top level
func _v2(side: String) -> Dictionary:
	return {
		"unlocked_levels": ["ch1_lv1", "ch1_lv2"],
		"completed_levels": {"ch1_lv1": {"normal": 3}},
		"unlocked_chapters": ["chapter_1"],
		"total_gold": 180,
		"current_faction": side,
		"codex": {"towers": ["archer"], "upgrades": [], "enemies": ["grunt"]},
		"talent_ranks": {LIGHT_TALENT if side == "light" else DARK_TALENT: 1},
		"story_seen": ["intro_" + side],
		"version": 2,
	}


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
	assert_eq(_saved().version, 3.0)
	assert_false(_active().has("talent_points"), "Points are derived, never stored")


func test_progress_on_one_side_leaves_the_other_side_unchanged() -> void:
	ProgressionManager.choose_side("dark")
	_win("ch1_lv1", "normal", 60)
	ProgressionManager.choose_side("light")

	_win("ch1_lv1", "normal", 100)
	_win("ch1_lv2", "easy", 100)
	ProgressionManager.buy_talent(LIGHT_TALENT, 1)
	ProgressionManager.mark_story_seen("intro_light")

	assert_eq(ProgressionManager.levels_cleared("light"), 2)
	assert_eq(ProgressionManager.stars_earned("light"), 6)
	assert_eq(ProgressionManager.levels_cleared("dark"), 1)
	assert_eq(ProgressionManager.stars_earned("dark"), 2)
	var dark: Dictionary = _saved().campaigns.dark
	assert_eq(dark.completed_levels, {"ch1_lv1": {"normal": 2.0}})
	assert_eq(dark.unlocked_levels, ["ch1_lv1", "ch1_lv2"])
	assert_eq(dark.talent_ranks, {})
	assert_eq(dark.story_seen, [])
	assert_eq(dark.total_gold, 100.0)


func test_progress_on_dark_leaves_light_unchanged() -> void:
	ProgressionManager.choose_side("light")
	_win("ch1_lv1", "hard", 100)
	ProgressionManager.choose_side("dark")

	_win("ch1_lv1", "normal", 40)
	ProgressionManager.buy_talent(DARK_TALENT, 1)

	var light: Dictionary = _saved().campaigns.light
	assert_eq(light.completed_levels, {"ch1_lv1": {"hard": 3.0}})
	assert_eq(light.total_gold, 150.0)
	assert_eq(light.talent_ranks, {})
	assert_eq(ProgressionManager.talent_ranks(), {DARK_TALENT: 1})


func test_switching_sides_keeps_and_restores_each_campaign() -> void:
	ProgressionManager.choose_side("light")
	_win("ch1_lv1", "normal", 100)
	ProgressionManager.buy_talent(LIGHT_TALENT, 1)
	ProgressionManager.mark_story_seen("intro_light")
	var light_gold := ProgressionManager.total_gold

	assert_true(ProgressionManager.choose_side("dark"))

	assert_eq(ProgressionManager.side(), "dark")
	assert_eq(ProgressionManager.unlocked_levels, ["ch1_lv1"] as Array[String], "Dark is fresh")
	assert_eq(ProgressionManager.completed_levels, {})
	assert_eq(ProgressionManager.total_gold, 0)
	assert_eq(ProgressionManager.talent_ranks(), {})
	assert_false(ProgressionManager.has_seen_story("intro_light"))
	_win("ch1_lv1", "easy", 30)

	assert_true(ProgressionManager.choose_side("light"))

	assert_eq(ProgressionManager.unlocked_levels, ["ch1_lv1", "ch1_lv2"] as Array[String])
	assert_eq(ProgressionManager.get_level_stars("ch1_lv1", "normal"), 3)
	assert_eq(ProgressionManager.get_level_stars("ch1_lv1", "easy"), 0)
	assert_eq(ProgressionManager.total_gold, light_gold)
	assert_eq(ProgressionManager.talent_ranks(), {LIGHT_TALENT: 1})
	assert_eq(ProgressionManager.talent_points_available(), 2)
	assert_true(ProgressionManager.has_seen_story("intro_light"))

	ProgressionManager.choose_side("dark")

	assert_eq(ProgressionManager.get_level_stars("ch1_lv1", "easy"), 1, "Dark resumes too")
	assert_eq(ProgressionManager.total_gold, 80)


func test_switching_sides_survives_a_reload() -> void:
	ProgressionManager.choose_side("dark")
	_win("ch1_lv1", "normal", 100)
	ProgressionManager.choose_side("light")
	_win("ch1_lv1", "normal", 30)
	_reset()

	ProgressionManager.load_progression()

	assert_eq(ProgressionManager.side(), "light")
	assert_eq(ProgressionManager.get_level_stars("ch1_lv1", "normal"), 1)
	assert_true(ProgressionManager.has_started("dark"))
	assert_eq(ProgressionManager.stars_earned("dark"), 3)
	ProgressionManager.choose_side("dark")
	assert_eq(ProgressionManager.get_level_stars("ch1_lv1", "normal"), 3)


func test_talent_points_earned_on_one_side_cannot_be_spent_on_the_other() -> void:
	ProgressionManager.choose_side("light")
	_win("ch1_lv1", "normal", 100)
	_win("ch1_lv2", "normal", 100)
	assert_eq(ProgressionManager.talent_points_available(), 6)

	ProgressionManager.choose_side("dark")

	assert_eq(ProgressionManager.talent_points_earned(), 0)
	assert_eq(ProgressionManager.talent_points_available(), 0)
	assert_false(ProgressionManager.can_buy_talent(DARK_TALENT, 1))
	assert_false(ProgressionManager.buy_talent(DARK_TALENT, 1))
	assert_false(ProgressionManager.buy_talent(LIGHT_TALENT, 1), "Light talents stay on Light")
	assert_eq(ProgressionManager.talent_ranks(), {})


func test_gold_earned_on_one_side_cannot_pay_for_a_respec_on_the_other() -> void:
	ProgressionManager.choose_side("dark")
	_win("ch1_lv1", "normal", 100)
	ProgressionManager.buy_talent(DARK_TALENT, 1)
	ProgressionManager.choose_side("light")
	ProgressionManager.total_gold = PRICE * 2
	ProgressionManager.choose_side("dark")

	assert_false(ProgressionManager.respec_talents(), "Dark has only its own 100 gold")
	assert_eq(ProgressionManager.talent_ranks(), {DARK_TALENT: 1})


func test_has_started_is_true_only_for_sides_that_were_chosen() -> void:
	assert_false(ProgressionManager.has_started("light"))
	assert_false(ProgressionManager.has_started("dark"))
	assert_false(ProgressionManager.has_started(""))

	ProgressionManager.choose_side("dark")

	assert_false(ProgressionManager.has_started("light"))
	assert_true(ProgressionManager.has_started("dark"))
	ProgressionManager.choose_side("light")
	assert_true(ProgressionManager.has_started("light"))
	assert_true(ProgressionManager.has_started("dark"))


func test_progress_before_a_side_goes_to_the_first_side_only() -> void:
	_win("ch1_lv1", "normal", 100)

	ProgressionManager.choose_side("dark")
	ProgressionManager.choose_side("light")

	assert_eq(ProgressionManager.stars_earned("dark"), 3)
	assert_eq(ProgressionManager.stars_earned("light"), 0)
	assert_false(_saved().campaigns.has(""), "No unsided campaign is left behind")


func test_switching_sides_clears_the_battle_in_progress() -> void:
	ProgressionManager.choose_side("light")
	ProgressionManager.current_level = ProgressionManager.campaign_levels()[0]
	ProgressionManager.last_battle_result = GameResult.new()

	ProgressionManager.choose_side("dark")

	assert_null(ProgressionManager.current_level)
	assert_null(ProgressionManager.last_battle_result)


func test_version_2_file_moves_its_progress_under_its_side() -> void:
	for side: String in ["light", "dark"]:
		_reset()
		_write(_v2(side))

		ProgressionManager.load_progression()

		assert_eq(ProgressionManager.side(), side, side)
		assert_eq(ProgressionManager.get_level_stars("ch1_lv1", "normal"), 3, side)
		assert_eq(ProgressionManager.total_gold, 180, side)
		assert_eq(ProgressionManager.talent_ranks().size(), 1, side)
		assert_true(ProgressionManager.has_seen_story("intro_" + side), side)
		assert_true(ProgressionManager.codex.knows("enemies", "grunt"), side)
		var other := "dark" if side == "light" else "light"
		assert_false(ProgressionManager.has_started(other), side)
		assert_eq(ProgressionManager.stars_earned(other), 0, side)

		ProgressionManager.save_progression()

		var saved := _saved()
		assert_eq(saved.version, 3.0, side)
		assert_eq(saved.active_side, side)
		assert_eq(saved.campaigns.keys(), [side])
		assert_false(saved.has("current_faction"), side)
		assert_false(FileAccess.file_exists(BACKUP), "A known version needs no backup")


func test_version_2_file_starts_the_other_side_fresh_on_switching() -> void:
	_write(_v2("light"))
	ProgressionManager.load_progression()

	ProgressionManager.choose_side("dark")

	assert_eq(ProgressionManager.completed_levels, {})
	assert_eq(ProgressionManager.total_gold, 0)
	assert_eq(ProgressionManager.talent_ranks(), {})
	assert_true(ProgressionManager.codex.knows("enemies", "grunt"), "The codex is shared")
	ProgressionManager.choose_side("light")
	assert_eq(ProgressionManager.talent_ranks(), {LIGHT_TALENT: 1})


func test_choose_side_unknown_side_is_refused() -> void:
	assert_false(ProgressionManager.choose_side("grey"))

	assert_eq(ProgressionManager.side(), "")
	assert_false(FileAccess.file_exists(SAVE), "Nothing changed, so nothing is written")


func test_version_1_file_loads_migrates_and_saves_as_version_3() -> void:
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
	assert_eq(saved.version, 3.0)
	assert_eq(saved.active_side, "")
	assert_eq(_active().talent_ranks, {})
	assert_eq(_active().story_seen, [])
	assert_eq(_active().completed_levels, {"ch1_lv1": {"easy": 1.0, "normal": 3.0}})
	assert_false(FileAccess.file_exists(BACKUP), "A known version needs no backup")


func test_newer_version_file_is_backed_up_before_the_first_write() -> void:
	var original := _write(
		{
			"version": 4,
			"active_side": "light",
			"campaigns":
			{
				"light":
				{
					"total_gold": 40,
					"completed_levels": {"ch1_lv1": {"normal": 2}},
					"talent_ranks": {LIGHT_TALENT: 1},
				},
			},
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
	assert_eq(_saved().version, 3.0)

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
	assert_eq(_active().talent_ranks, {LIGHT_TALENT: 2.0})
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
	assert_eq(ProgressionManager.side(), "light", "A respec keeps the side")
	assert_eq(_active().total_gold, 30.0)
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

	assert_eq(_active().story_seen, ["intro"])


class FakeResult:
	var final_shrine_hp: int
	var max_shrine_hp := 100

	func _init(hp: int) -> void:
		final_shrine_hp = hp
