extends GutTest

## Edge rules of save codes: checksums, number handling, prefixes, star bands, talent rank
## limits, and the summary an import result gives the player.

const DARK_TALENT := "nightmare_dread"
const FULL_MARKS := {"normal": 3}


## A dark player with two levels cleared and 3 of 5 talent points spent. `changes` apply
## to the Dark campaign and `top` to the save itself.
func _progress(changes := {}, top := {}) -> Dictionary:
	var dark := {
		"unlocked_levels": ["ch1_lv1", "ch1_lv2", "ch1_lv3"],
		"completed_levels": {"ch1_lv1": {"normal": 3}, "ch1_lv2": {"easy": 2}},
		"unlocked_chapters": ["chapter_1"],
		"total_gold": 340,
		"talent_ranks": {DARK_TALENT: 2},
		"story_seen": [],
	}
	dark.merge(changes, true)
	var data := {
		"format": SaveTransfer.FORMAT,
		"active_side": "dark",
		"campaigns": {"dark": dark},
		"codex": {"towers": ["archer"], "upgrades": [], "enemies": []},
		"version": SaveMigration.VERSION,
	}
	data.merge(top, true)
	return data


func _code(data: Dictionary) -> String:
	var envelope := {
		"format": SaveTransfer.FORMAT,
		"version": SaveMigration.VERSION,
		"exported_at_game_version": "test",
		"checksum": SaveTransfer.checksum(data),
		"data": data,
	}
	return SaveTransfer.PREFIX + Marshalls.utf8_to_base64(JSON.stringify(envelope))


func _import(changes: Dictionary, top := {}) -> SaveImportResult:
	return SaveTransfer.import_code(_code(_progress(changes, top)))


func _result_with(data: Dictionary) -> SaveImportResult:
	var result := SaveImportResult.new()
	result.data = data
	return result


func test_checksum_is_sixteen_hex_digits_of_the_sha256() -> void:
	var data := _progress()

	var checksum := SaveTransfer.checksum(data)

	assert_eq(checksum.length(), 16)
	assert_eq(checksum, JSON.stringify(SaveTransfer.canonical(data)).sha256_text().left(16))


func test_canonical_keeps_numbers_too_large_to_be_exact_as_floats() -> void:
	var below: Variant = SaveTransfer.canonical(999999999999999.0)
	var limit: Variant = SaveTransfer.canonical(1e15)
	var fraction: Variant = SaveTransfer.canonical(2.5)

	assert_typeof(below, TYPE_INT)
	assert_typeof(limit, TYPE_FLOAT)
	assert_typeof(fraction, TYPE_FLOAT)


func test_game_version_falls_back_to_dev_without_a_project_version() -> void:
	var configured := str(ProjectSettings.get_setting("application/config/version", ""))

	var version := SaveTransfer.game_version()

	assert_eq(version, configured if configured != "" else "dev")
	assert_ne(version, "")


func test_import_prefix_with_version_one_written_differently_is_not_a_code() -> void:
	for code: String in ["BLS01:abcd", "BLS0:abcd"]:
		var result := SaveTransfer.import_code(code)

		assert_eq(result.problem, SaveTransfer.Problem.NOT_A_CODE, code)


func test_import_side_that_is_not_text_is_refused_as_an_unknown_side() -> void:
	var result := _import({}, {"active_side": 5})

	assert_eq(result.problem, SaveTransfer.Problem.INVALID)
	assert_eq(result.detail, "an unknown side")


func test_import_completed_levels_that_are_not_a_table_is_an_impossible_star_rating() -> void:
	var result := _import({"completed_levels": []})

	assert_eq(result.problem, SaveTransfer.Problem.INVALID)
	assert_eq(result.detail, "an impossible star rating")


func test_import_zero_star_results_are_accepted() -> void:
	var levels := {"ch1_lv1": {"normal": 3, "easy": 0}, "ch1_lv2": {"easy": 2}}

	var result := _import({"completed_levels": levels})

	assert_true(result.ok(), result.message())
	assert_eq(result.levels_cleared("dark"), 2)


func test_import_highest_talent_rank_is_accepted_when_earned() -> void:
	var levels := {}
	for index in 5:
		levels["ch1_lv%d" % index] = FULL_MARKS.duplicate()

	var result := _import({"completed_levels": levels, "talent_ranks": {DARK_TALENT: 5}})

	assert_true(result.ok(), result.message())


func test_import_codex_with_a_category_that_is_not_a_list_is_damaged() -> void:
	var result := _import({}, {"codex": {"towers": "archer", "upgrades": [], "enemies": []}})

	assert_eq(result.problem, SaveTransfer.Problem.INVALID)
	assert_eq(result.detail, "a damaged codex")


func test_import_result_without_data_is_not_ok() -> void:
	var empty := SaveImportResult.new()
	var refused := _result_with(_progress())
	refused.problem = SaveTransfer.Problem.CORRUPT

	assert_false(empty.ok())
	assert_false(refused.ok())
	assert_true(_result_with(_progress()).ok())


func test_import_result_levels_cleared_skips_levels_without_a_star() -> void:
	var levels := {"ch1_lv1": {"normal": 0}, "ch1_lv2": {"easy": 1}, "ch1_lv3": {"hard": 3}}

	var data := {"campaigns": {"dark": {"completed_levels": levels}}}

	var cleared := _result_with(data).levels_cleared("dark")

	assert_eq(cleared, 2)


func test_import_result_summary_of_a_fresh_result_is_empty() -> void:
	var result := SaveImportResult.new()

	assert_eq(result.side(), "")
	assert_eq(result.sides(), [] as Array[String])
	assert_eq(result.levels_cleared("light"), 0)
	assert_eq(result.talent_points("dark"), 0)


func test_import_result_message_fills_in_the_detail_only_when_invalid() -> void:
	var invalid := SaveImportResult.new()
	invalid.problem = SaveTransfer.Problem.INVALID
	invalid.detail = "negative gold"
	var corrupt := SaveImportResult.new()
	corrupt.problem = SaveTransfer.Problem.CORRUPT
	corrupt.detail = "ignored"

	assert_eq(invalid.message(), "This save code holds impossible progress: negative gold.")
	assert_eq(corrupt.message(), SaveImportResult.MESSAGES[SaveTransfer.Problem.CORRUPT])
