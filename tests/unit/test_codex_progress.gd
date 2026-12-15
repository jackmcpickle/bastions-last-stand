extends GutTest

## The codex remembers which defenses, upgrades and enemies the player has met.

var _codex: CodexProgress


func before_each() -> void:
	_codex = CodexProgress.new()


func test_new_codex_knows_nothing() -> void:
	assert_false(_codex.knows("towers", "archer"))
	assert_false(_codex.knows("upgrades", "archer_marksman"))
	assert_false(_codex.knows("enemies", "grunt"))


func test_record_returns_true_only_the_first_time() -> void:
	assert_true(_codex.record("enemies", "grunt"))
	assert_false(_codex.record("enemies", "grunt"))
	assert_true(_codex.knows("enemies", "grunt"))


func test_categories_are_separate() -> void:
	_codex.record("towers", "archer")

	assert_false(_codex.knows("enemies", "archer"))


func test_count_reports_entries_per_category() -> void:
	_codex.record("enemies", "grunt")
	_codex.record("enemies", "runner")
	_codex.record("towers", "archer")

	assert_eq(_codex.count("enemies"), 2)
	assert_eq(_codex.count("towers"), 1)


func test_round_trips_through_a_dictionary() -> void:
	_codex.record("towers", "archer")
	_codex.record("upgrades", "archer_marksman")
	_codex.record("enemies", "grunt")

	var restored := CodexProgress.from_dict(JSON.parse_string(JSON.stringify(_codex.to_dict())))

	assert_true(restored.knows("towers", "archer"))
	assert_true(restored.knows("upgrades", "archer_marksman"))
	assert_true(restored.knows("enemies", "grunt"))


func test_from_dict_tolerates_old_saves_and_bad_values() -> void:
	var restored := CodexProgress.from_dict({"enemies": "grunt", "towers": [3, "cannon"]})

	assert_eq(restored.count("enemies"), 0)
	assert_true(restored.knows("towers", "cannon"))
	assert_eq(CodexProgress.from_dict({}).count("towers"), 0)


func test_unknown_category_is_ignored() -> void:
	assert_false(_codex.record("spells", "fireball"))
	assert_false(_codex.knows("spells", "fireball"))
