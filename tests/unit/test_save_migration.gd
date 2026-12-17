extends GutTest

## Save files of every known shape load into the version 2 layout.

const BACKUP_SOURCE := "user://test_migration.save"

const V1 := {
	"unlocked_levels": ["ch1_lv1", "ch1_lv2"],
	"completed_levels": {"ch1_lv1": {"normal": 3}},
	"unlocked_chapters": ["chapter_1"],
	"total_gold": 180,
	"current_faction": "dark",
	"codex": {"towers": ["archer"], "upgrades": [], "enemies": ["grunt"]},
	"version": 1,
}


func after_each() -> void:
	for path: String in [BACKUP_SOURCE, BACKUP_SOURCE + SaveMigration.BACKUP_SUFFIX]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _v2(ranks: Dictionary, side := "light") -> Dictionary:
	var data := V1.duplicate(true)
	data.merge(
		{"current_faction": side, "talent_ranks": ranks, "story_seen": [], "version": 2}, true
	)
	return data


func test_migrate_not_a_dictionary_returns_defaults() -> void:
	for input: Variant in [null, [], "save", 12, 1.5, true]:
		assert_eq(SaveMigration.migrate(input), SaveMigration.defaults(), str(input))


func test_defaults_are_a_fresh_version_2_save() -> void:
	var defaults := SaveMigration.defaults()

	assert_eq(defaults.version, 2)
	assert_eq(defaults.unlocked_levels, ["ch1_lv1"])
	assert_eq(defaults.completed_levels, {})
	assert_eq(defaults.current_faction, "")
	assert_eq(defaults.talent_ranks, {})
	assert_eq(defaults.story_seen, [])


func test_defaults_returns_a_copy_each_time() -> void:
	SaveMigration.defaults().unlocked_levels.append("ch3_lv3")

	assert_eq(SaveMigration.defaults().unlocked_levels, ["ch1_lv1"])


func test_migrate_missing_version_is_treated_as_version_1() -> void:
	var unversioned := V1.duplicate(true)
	unversioned.erase("version")

	assert_eq(SaveMigration.migrate(unversioned), SaveMigration.migrate(V1))
	assert_eq(SaveMigration.migrate(unversioned).version, 2)


func test_migrate_version_1_adds_talents_and_story_and_keeps_the_rest() -> void:
	var migrated := SaveMigration.migrate(V1)

	assert_eq(migrated.talent_ranks, {})
	assert_eq(migrated.story_seen, [])
	assert_eq(migrated.version, 2)
	for key: String in V1:
		if key != "version":
			assert_eq(migrated[key], V1[key], key)


func test_migrate_version_1_keeps_stored_stars() -> void:
	var old := V1.duplicate(true)
	old.completed_levels = {"ch1_lv1": {"easy": 1, "normal": 3}, "ch1_lv2": {"hard": 2}}

	assert_eq(SaveMigration.migrate(old).completed_levels, old.completed_levels)


func test_migrate_does_not_change_its_input() -> void:
	var input := V1.duplicate(true)

	SaveMigration.migrate(input)

	assert_eq(input, V1)


func test_migrate_version_2_is_unchanged() -> void:
	var saved := _v2({"purity_radiance": 2, "righteousness_smite": 5})
	saved.story_seen = ["intro"]

	assert_eq(SaveMigration.migrate(saved), saved)


func test_migrate_twice_equals_migrating_once() -> void:
	var messy := _v2({"purity_radiance": 9.0, "nightmare_dread": 1, "nope": 2})
	var inputs: Array = [null, V1, messy, {"version": 7, "total_gold": 3}]

	for input: Variant in inputs:
		var once := SaveMigration.migrate(input)
		assert_eq(SaveMigration.migrate(once), once, str(input))


func test_migrate_ranks_follow_the_rank_rules() -> void:
	# [name, saved ranks, side, expected ranks]
	var rows: Array = [
		["float ranks become ints", {"purity_radiance": 3.0}, "light", {"purity_radiance": 3}],
		["a fraction is cut off", {"purity_radiance": 2.9}, "light", {"purity_radiance": 2}],
		["above the top rank", {"purity_radiance": 9}, "light", {"purity_radiance": 5}],
		["below zero", {"purity_radiance": -2}, "light", {}],
		["rank zero is not stored", {"purity_radiance": 0}, "light", {}],
		["unknown talent", {"purity_rainbows": 2}, "light", {}],
		["not a number", {"purity_radiance": "3"}, "light", {}],
		["id is not text", {7: 3}, "light", {}],
		["dark talent on a light save", {"nightmare_dread": 2}, "light", {}],
		["light talent on a dark save", {"purity_radiance": 2}, "dark", {}],
		["no side chosen", {"purity_radiance": 2}, "", {}],
		["side is not a known side", {"purity_radiance": 2}, "grey", {}],
		[
			"valid ranks survive beside bad ones",
			{"infernal_brand": 4.0, "purity_radiance": 1, "junk": 1},
			"dark",
			{"infernal_brand": 4}
		],
	]
	for row: Array in rows:
		var migrated := SaveMigration.migrate(_v2(row[1], row[2]))

		assert_eq(migrated.talent_ranks, row[3], row[0])
		for rank: Variant in migrated.talent_ranks.values():
			assert_typeof(rank, TYPE_INT, row[0])


func test_migrate_wrong_types_fall_back_to_defaults() -> void:
	var broken := {
		"unlocked_levels": "all",
		"completed_levels": [],
		"unlocked_chapters": ["chapter_1", 4],
		"total_gold": 120.0,
		"current_faction": "grey",
		"codex": null,
		"talent_ranks": [],
		"story_seen": ["intro", 3, "intro"],
		"version": "two",
	}

	var migrated := SaveMigration.migrate(broken)

	assert_eq(migrated.unlocked_levels, ["ch1_lv1"])
	assert_eq(migrated.completed_levels, {})
	assert_eq(migrated.unlocked_chapters, ["chapter_1"])
	assert_typeof(migrated.total_gold, TYPE_INT)
	assert_eq(migrated.total_gold, 120)
	assert_eq(migrated.current_faction, "")
	assert_eq(migrated.codex, {})
	assert_eq(migrated.talent_ranks, {})
	assert_eq(migrated.story_seen, ["intro"])
	assert_eq(migrated.version, 2)


func test_migrate_newer_version_is_left_untouched() -> void:
	var future := {
		"version": 3,
		"current_faction": "light",
		"talent_ranks": {"purity_radiance": 9, "from_the_future": 2},
		"loadouts": [{"name": "frost"}],
	}

	assert_eq(SaveMigration.migrate(future), future)


func test_needs_backup_only_for_files_this_build_cannot_rewrite_safely() -> void:
	# [name, parsed file, expected]
	var rows: Array = [
		["version 1", V1, false],
		["version 2", _v2({}), false],
		["no version", {}, false],
		["newer version", {"version": 3}, true],
		["newer version as JSON loads it", {"version": 3.0}, true],
		["not a save at all", null, true],
	]
	for row: Array in rows:
		assert_eq(SaveMigration.needs_backup(row[1]), row[2], row[0])


func test_backup_copies_the_file_beside_itself() -> void:
	var text := JSON.stringify({"version": 3, "loadouts": [1, 2]})
	FileAccess.open(BACKUP_SOURCE, FileAccess.WRITE).store_string(text)

	assert_true(SaveMigration.backup(BACKUP_SOURCE))

	var copy := BACKUP_SOURCE + ".bak"
	assert_eq(FileAccess.get_file_as_string(copy), text)
	assert_eq(FileAccess.get_file_as_string(BACKUP_SOURCE), text, "The original stays")


func test_backup_missing_file_returns_false() -> void:
	assert_false(SaveMigration.backup(BACKUP_SOURCE))
	assert_false(FileAccess.file_exists(BACKUP_SOURCE + ".bak"))


func test_version_of_missing_or_unreadable_version_is_1() -> void:
	for data: Dictionary in [{}, {"version": "2"}, {"version": 0}, {"version": -3}]:
		assert_eq(SaveMigration.version_of(data), 1, str(data))
	assert_eq(SaveMigration.version_of({"version": 2.0}), 2)


func test_known_fields_leaves_out_the_version() -> void:
	var fields := SaveMigration.known_fields({"version": 7, "total_gold": 3})

	assert_false(fields.has("version"))
	assert_eq(fields.total_gold, 3)


func test_migrate_result_shares_no_nested_data_with_its_input() -> void:
	var input := V1.duplicate(true)
	input["mod_data"] = {"flags": {"seen": true}}

	var migrated := SaveMigration.migrate(input)
	migrated.completed_levels.ch1_lv1.normal = 1
	migrated.mod_data.flags.seen = false

	assert_eq(input.completed_levels.ch1_lv1.normal, 3)
	assert_eq(input.mod_data.flags.seen, true)
