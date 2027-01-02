extends GutTest

## Save codes: a prefix and base64 of a JSON envelope that carries the format, the save
## version, a checksum and the same dictionary the save file holds. Pure, no files.

const DARK_TALENT := "nightmare_dread"
const LIGHT_TALENT := "purity_radiance"


## A save playing Dark, which cleared two levels and spent 3 of 5 points, with a Light
## campaign that cleared one level and spent 1 of 2 points. `changes` apply to the Dark
## campaign and `top` to the save itself.
func _progress(changes := {}, top := {}) -> Dictionary:
	var dark := {
		"unlocked_levels": ["ch1_lv1", "ch1_lv2", "ch1_lv3"],
		"completed_levels": {"ch1_lv1": {"normal": 3}, "ch1_lv2": {"easy": 2, "normal": 1}},
		"unlocked_chapters": ["chapter_1"],
		"total_gold": 340,
		"talent_ranks": {DARK_TALENT: 2},
		"story_seen": ["intro_dark"],
	}
	dark.merge(changes, true)
	var light := {
		"unlocked_levels": ["ch1_lv1", "ch1_lv2"],
		"completed_levels": {"ch1_lv1": {"normal": 2}},
		"unlocked_chapters": ["chapter_1"],
		"total_gold": 100,
		"talent_ranks": {LIGHT_TALENT: 1},
		"story_seen": ["intro_light"],
	}
	var data := {
		"format": SaveTransfer.FORMAT,
		"active_side": "dark",
		"campaigns": {"light": light, "dark": dark},
		"codex": {"towers": ["archer", "cannon"], "upgrades": [], "enemies": ["grunt"]},
		"best_wave": 23,
		"lessons_done": ["towers"],
		"version": 3,
	}
	data.merge(top, true)
	return data


## A version 2 save of a dark player, from before both campaigns were kept.
func _version_2() -> Dictionary:
	return {
		"format": SaveTransfer.FORMAT,
		"unlocked_levels": ["ch1_lv1", "ch1_lv2"],
		"completed_levels": {"ch1_lv1": {"normal": 3}},
		"unlocked_chapters": ["chapter_1"],
		"total_gold": 120,
		"current_faction": "dark",
		"codex": {"towers": ["archer"], "upgrades": [], "enemies": ["grunt"]},
		"talent_ranks": {DARK_TALENT: 1},
		"story_seen": ["intro_dark"],
		"version": 2,
	}


## A version 1 save from before talents and story flags.
func _version_1() -> Dictionary:
	return {
		"unlocked_levels": ["ch1_lv1", "ch1_lv2"],
		"completed_levels": {"ch1_lv1": {"normal": 3}},
		"unlocked_chapters": ["chapter_1"],
		"total_gold": 180,
		"current_faction": "light",
		"codex": {"towers": ["archer"], "upgrades": [], "enemies": []},
		"version": 1,
	}


func _envelope(data: Variant, changes := {}) -> Dictionary:
	var envelope := {
		"format": SaveTransfer.FORMAT,
		"version": SaveMigration.VERSION,
		"exported_at_game_version": "test",
		"checksum": SaveTransfer.checksum(data) if data is Dictionary else "",
		"data": data,
	}
	envelope.merge(changes, true)
	return envelope


func _code_of(text: String) -> String:
	return SaveTransfer.PREFIX + Marshalls.utf8_to_base64(text)


func _decode(code: String) -> Dictionary:
	var text := Marshalls.base64_to_utf8(code.trim_prefix(SaveTransfer.PREFIX))
	return JSON.parse_string(text)


func _assert_refused(code: String, problem: SaveTransfer.Problem, why: String) -> void:
	var result := SaveTransfer.import_code(code)
	assert_false(result.ok(), why)
	assert_eq(result.problem, problem, why)
	assert_eq(result.data, {}, "%s: nothing to apply" % why)
	assert_ne(result.message(), "", why)


func test_export_then_import_returns_every_field_unchanged() -> void:
	var progress := _progress()

	var result := SaveTransfer.import_code(SaveTransfer.export_code(progress))

	assert_true(result.ok())
	assert_eq(result.problem, SaveTransfer.Problem.NONE)
	assert_eq(result.data, progress)
	assert_eq(progress, _progress(), "Exporting does not change the progress")


func test_export_code_starts_with_the_prefix_and_carries_format_version_and_data() -> void:
	var code := SaveTransfer.export_code(_progress())

	var envelope := _decode(code)

	assert_true(code.begins_with("BLS1:"))
	assert_eq(envelope.format, "bastions-last-stand-save")
	assert_eq(envelope.version, float(SaveMigration.VERSION))
	assert_eq(envelope.exported_at_game_version, SaveTransfer.game_version())
	assert_eq(envelope.checksum, SaveTransfer.checksum(_progress()))
	assert_eq(envelope.data.campaigns.dark.total_gold, 340.0)
	assert_eq(envelope.data.campaigns.light.total_gold, 100.0, "Both sides travel")


func test_export_is_the_same_for_the_same_progress() -> void:
	var reordered := {}
	var progress := _progress()
	var keys := progress.keys()
	keys.reverse()
	for key: String in keys:
		reordered[key] = progress[key]

	assert_eq(SaveTransfer.export_code(reordered), SaveTransfer.export_code(_progress()))


func test_export_uses_only_code_characters() -> void:
	var code := SaveTransfer.export_code(_progress())

	assert_true(RegEx.create_from_string("^BLS1:[A-Za-z0-9+/=]+$").search(code) != null)


func test_import_ignores_spaces_and_line_breaks_around_and_inside_a_pasted_code() -> void:
	var code := SaveTransfer.export_code(_progress())
	var pasted := "  \n%s\r\n%s\t\n " % [code.substr(0, 30), code.substr(30)]

	var result := SaveTransfer.import_code(pasted)

	assert_true(result.ok())
	assert_eq(result.data, _progress())


func test_import_whole_numbers_come_back_as_ints() -> void:
	var result := SaveTransfer.import_code(SaveTransfer.export_code(_progress()))

	var dark: Dictionary = result.data.campaigns.dark
	assert_typeof(dark.total_gold, TYPE_INT)
	assert_typeof(dark.completed_levels.ch1_lv1.normal, TYPE_INT)
	assert_typeof(dark.talent_ranks[DARK_TALENT], TYPE_INT)


func test_import_a_version_1_code_is_migrated_to_the_current_layout() -> void:
	var code := _code_of(JSON.stringify(_envelope(_version_1(), {"version": 1})))

	var result := SaveTransfer.import_code(code)

	assert_true(result.ok())
	assert_false(result.whole_save, "A version 1 code holds one side")
	assert_eq(result.data.version, SaveMigration.VERSION)
	assert_eq(result.data.format, SaveTransfer.FORMAT)
	assert_eq(result.side(), "light")
	assert_eq(result.sides(), ["light"] as Array[String])
	var light: Dictionary = result.data.campaigns.light
	assert_eq(light.talent_ranks, {})
	assert_eq(light.story_seen, [])
	assert_eq(light.total_gold, 180)
	assert_eq(light.completed_levels, {"ch1_lv1": {"normal": 3}})


func test_import_a_version_2_code_becomes_the_campaign_of_its_side() -> void:
	var data := _version_2()
	var code := _code_of(JSON.stringify(_envelope(data, {"version": 2})))

	var result := SaveTransfer.import_code(code)

	assert_true(result.ok(), result.message())
	assert_false(result.whole_save)
	assert_eq(result.side(), "dark")
	assert_eq(result.sides(), ["dark"] as Array[String])
	assert_eq(result.data.campaigns.dark.talent_ranks, {DARK_TALENT: 1})
	assert_eq(result.data.campaigns.dark.story_seen, ["intro_dark"])
	assert_eq(result.data.codex, data.codex)
	assert_eq(result.levels_cleared("dark"), 1)
	assert_eq(result.talent_points("dark"), 3)


func test_import_a_version_2_code_with_impossible_progress_is_still_refused() -> void:
	var cases := [
		[{"current_faction": "purple"}, "unknown side"],
		[{"current_faction": "", "talent_ranks": {DARK_TALENT: 1}}, "other side"],
		[{"total_gold": -1}, "negative gold"],
		[{"talent_ranks": {DARK_TALENT: 3}}, "more talent points"],
	]
	for row: Array in cases:
		var data := _version_2()
		data.merge(row[0], true)
		var code := _code_of(JSON.stringify(_envelope(data, {"version": 2})))

		var result := SaveTransfer.import_code(code)

		assert_eq(result.problem, SaveTransfer.Problem.INVALID, str(row[0]))
		assert_string_contains(result.message(), row[1])


func test_import_summary_names_the_active_side_and_each_sides_progress() -> void:
	var result := SaveTransfer.import_code(SaveTransfer.export_code(_progress()))

	assert_true(result.whole_save)
	assert_eq(result.side(), "dark")
	assert_eq(result.sides(), ["light", "dark"] as Array[String])
	assert_eq(result.levels_cleared("dark"), 2)
	assert_eq(result.talent_points("dark"), 5)
	assert_eq(result.levels_cleared("light"), 1)
	assert_eq(result.talent_points("light"), 2)


func test_import_text_without_the_prefix_is_not_a_code() -> void:
	var envelope_text := JSON.stringify(_envelope(_progress()))
	for text: String in ["", "   ", "hello", Marshalls.utf8_to_base64(envelope_text), "BLS:"]:
		_assert_refused(text, SaveTransfer.Problem.NOT_A_CODE, "'%s'" % text.left(12))


func test_import_bad_base64_is_corrupt() -> void:
	for body: String in ["", "abc", "a*b=", "====", "YWJj=YWJj"]:
		_assert_refused(SaveTransfer.PREFIX + body, SaveTransfer.Problem.CORRUPT, body)


func test_import_bytes_that_are_not_text_are_corrupt() -> void:
	var bytes := PackedByteArray([0xff, 0xfe, 0x80, 0x7b])
	var code := SaveTransfer.PREFIX + Marshalls.raw_to_base64(bytes)

	_assert_refused(code, SaveTransfer.Problem.CORRUPT, "binary")


func test_import_accepts_a_code_whose_text_is_not_ascii() -> void:
	var data := _progress()
	var envelope := _envelope(data, {"exported_at_game_version": "1.0 – beta"})

	var result := SaveTransfer.import_code(_code_of(JSON.stringify(envelope)))

	assert_true(result.ok(), result.message())


func test_import_bad_json_is_corrupt() -> void:
	for text: String in ["{", "not json", '{"format": "bastions-last-stand-save",']:
		_assert_refused(_code_of(text), SaveTransfer.Problem.CORRUPT, text)


func test_import_json_that_is_not_a_save_envelope_is_not_a_code() -> void:
	var cases := [
		JSON.stringify([1, 2, 3]),
		JSON.stringify("save"),
		JSON.stringify(_envelope(_progress(), {"format": "another-game-save"})),
		JSON.stringify(_version_1()),
	]
	for text: String in cases:
		_assert_refused(_code_of(text), SaveTransfer.Problem.NOT_A_CODE, text.left(40))


func test_import_checksum_mismatch_is_corrupt() -> void:
	var tampered := _envelope(_progress())
	tampered.data.campaigns.dark.total_gold = 99999

	_assert_refused(_code_of(JSON.stringify(tampered)), SaveTransfer.Problem.CORRUPT, "edited gold")


func test_import_missing_checksum_is_corrupt() -> void:
	var envelope := _envelope(_progress())
	envelope.erase("checksum")

	_assert_refused(_code_of(JSON.stringify(envelope)), SaveTransfer.Problem.CORRUPT, "none")


func test_import_from_a_newer_version_is_refused() -> void:
	var newer := SaveMigration.VERSION + 1
	var newer_data := _progress({}, {"version": newer})
	var cases := [
		_envelope(_progress(), {"version": newer}),
		_envelope(newer_data),
	]
	for envelope: Dictionary in cases:
		var code := _code_of(JSON.stringify(envelope))
		_assert_refused(code, SaveTransfer.Problem.NEWER_VERSION, str(envelope.version))
	_assert_refused("BLS2:abcd", SaveTransfer.Problem.NEWER_VERSION, "newer prefix")


func test_import_newer_version_message_says_to_update_the_game() -> void:
	var code := _code_of(JSON.stringify(_envelope(_progress(), {"version": 99})))

	assert_string_contains(SaveTransfer.import_code(code).message(), "newer version")


func test_import_without_data_is_missing_data() -> void:
	var no_levels := _progress()
	no_levels.campaigns.dark.erase("completed_levels")
	var no_gold := _progress()
	no_gold.campaigns.light.erase("total_gold")
	var no_campaigns := _progress({}, {"campaigns": {}})
	var broken_campaign := _progress({}, {"campaigns": {"dark": []}})
	var without := _envelope(_progress())
	without.erase("data")
	var cases := [without, _envelope(null), _envelope([]), _envelope(no_levels)]
	cases.append_array([_envelope(no_gold), _envelope(no_campaigns)])
	cases.append(_envelope(broken_campaign))
	for envelope: Dictionary in cases:
		var code := _code_of(JSON.stringify(envelope))
		_assert_refused(code, SaveTransfer.Problem.MISSING_DATA, str(envelope.get("data")))


func test_import_impossible_progress_is_invalid_and_says_why() -> void:
	var unsided := {"": {"talent_ranks": {DARK_TALENT: 1}}}
	unsided[""].merge(_progress().campaigns.dark)
	# [changes to the Dark campaign, changes to the save, expected detail]
	var cases := [
		[{}, {"active_side": "purple"}, "unknown side"],
		[{}, {"active_side": 4}, "unknown side"],
		[{}, {"campaigns": {"purple": _progress().campaigns.dark}}, "unknown side"],
		[{}, {"active_side": "light", "campaigns": {"dark": _progress().campaigns.dark}}, "active"],
		[{"total_gold": -1}, {}, "negative gold"],
		[{"total_gold": 1.5}, {}, "gold"],
		[{"talent_ranks": {DARK_TALENT: 6}}, {}, "above 5"],
		[{"talent_ranks": {DARK_TALENT: 0}}, {}, "talent rank"],
		[{"talent_ranks": {LIGHT_TALENT: 1}}, {}, "other side"],
		[{"talent_ranks": {"made_up": 1}}, {}, "unknown talent"],
		[{}, {"active_side": "", "campaigns": unsided}, "other side"],
		[{"talent_ranks": {DARK_TALENT: 3}}, {}, "more talent points"],
		[{"completed_levels": {"ch1_lv1": {"normal": 4}}}, {}, "star"],
		[{"completed_levels": {"ch1_lv1": 3}}, {}, "star"],
		[{"unlocked_levels": "ch1_lv1"}, {}, "level list"],
		[{"story_seen": [1, 2]}, {}, "story"],
		[{}, {"codex": []}, "codex"],
	]
	for row: Array in cases:
		var data := _progress(row[0], row[1])
		var code := _code_of(JSON.stringify(_envelope(data)))
		var result := SaveTransfer.import_code(code)

		assert_eq(result.problem, SaveTransfer.Problem.INVALID, str(row))
		assert_eq(result.data, {}, str(row))
		assert_string_contains(result.message(), row[2])


func test_import_points_earned_on_one_side_cannot_pay_for_the_other() -> void:
	# Light earned 2 points; buying 2 Light ranks would need 3 even though Dark has 5
	var data := _progress()
	data.campaigns.light.talent_ranks = {LIGHT_TALENT: 2}

	var result := SaveTransfer.import_code(_code_of(JSON.stringify(_envelope(data))))

	assert_eq(result.problem, SaveTransfer.Problem.INVALID)
	assert_string_contains(result.message(), "more talent points")


func test_import_spending_exactly_what_was_earned_is_accepted() -> void:
	# 5 points earned; ranks 1 and 2 of one talent cost 3, rank 1 of another costs 1
	var data := _progress({"talent_ranks": {DARK_TALENT: 2, "nightmare_night_terrors": 1}})
	data.campaigns.dark.completed_levels.ch1_lv3 = {"hard": 1}

	var result := SaveTransfer.import_code(_code_of(JSON.stringify(_envelope(data))))

	assert_true(result.ok(), result.message())


func test_import_a_fresh_save_with_no_side_is_accepted() -> void:
	var fresh := SaveMigration.defaults()
	fresh.format = SaveTransfer.FORMAT

	var result := SaveTransfer.import_code(SaveTransfer.export_code(fresh))

	assert_true(result.ok(), result.message())
	assert_eq(result.side(), "")
	assert_eq(result.sides(), [] as Array[String])
	assert_eq(result.levels_cleared(""), 0)


func test_every_problem_has_a_player_message_without_em_dashes() -> void:
	for problem: SaveTransfer.Problem in SaveTransfer.Problem.values():
		var result := SaveImportResult.new()
		result.problem = problem
		var text := result.message()

		assert_ne(text, "", str(problem))
		assert_false(text.contains("—"), str(problem))
