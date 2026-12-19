extends GutTest

## Save files of every known shape load into the version 3 layout, which keeps one
## campaign per side.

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


# The campaign of `side` in a migrated save
func _campaign(migrated: Dictionary, side: String) -> Dictionary:
	return migrated.campaigns[side]


func test_migrate_not_a_dictionary_returns_defaults() -> void:
	for input: Variant in [null, [], "save", 12, 1.5, true]:
		assert_eq(SaveMigration.migrate(input), SaveMigration.defaults(), str(input))


func test_defaults_are_a_fresh_version_3_save_with_no_side() -> void:
	var defaults := SaveMigration.defaults()

	assert_eq(defaults.version, 3)
	assert_eq(defaults.active_side, "")
	assert_eq(defaults.campaigns.keys(), [""])
	assert_eq(defaults.codex, {})
	var campaign := _campaign(defaults, "")
	assert_eq(campaign.unlocked_levels, ["ch1_lv1"])
	assert_eq(campaign.completed_levels, {})
	assert_eq(campaign.talent_ranks, {})
	assert_eq(campaign.story_seen, [])


func test_defaults_returns_a_copy_each_time() -> void:
	SaveMigration.defaults().campaigns[""].unlocked_levels.append("ch3_lv3")

	assert_eq(_campaign(SaveMigration.defaults(), "").unlocked_levels, ["ch1_lv1"])


func test_migrate_missing_version_is_treated_as_version_1() -> void:
	var unversioned := V1.duplicate(true)
	unversioned.erase("version")

	assert_eq(SaveMigration.migrate(unversioned), SaveMigration.migrate(V1))
	assert_eq(SaveMigration.migrate(unversioned).version, 3)


func test_migrate_version_1_becomes_its_sides_campaign_with_talents_and_story() -> void:
	var migrated := SaveMigration.migrate(V1)

	assert_eq(migrated.version, 3)
	assert_eq(migrated.active_side, "dark")
	assert_eq(migrated.campaigns.keys(), ["dark"], "The other side has not started")
	assert_eq(migrated.codex, V1.codex)
	var dark := _campaign(migrated, "dark")
	assert_eq(dark.talent_ranks, {})
	assert_eq(dark.story_seen, [])
	for key: String in ["unlocked_levels", "completed_levels", "unlocked_chapters", "total_gold"]:
		assert_eq(dark[key], V1[key], key)


func test_migrate_version_2_moves_its_progress_under_its_side_and_makes_it_active() -> void:
	for side: String in ["light", "dark"]:
		var saved := _v2({}, side)
		saved.story_seen = ["intro_" + side]

		var migrated := SaveMigration.migrate(saved)

		assert_eq(migrated.active_side, side)
		assert_eq(migrated.campaigns.keys(), [side], side)
		var campaign := _campaign(migrated, side)
		assert_eq(campaign.completed_levels, V1.completed_levels, side)
		assert_eq(campaign.total_gold, 180, side)
		assert_eq(campaign.story_seen, ["intro_" + side], side)
		assert_false(migrated.has("current_faction"), side)
		assert_false(migrated.has("total_gold"), "Campaign fields leave the top level")


func test_migrate_version_2_without_a_side_keeps_its_progress_unsided() -> void:
	var migrated := SaveMigration.migrate(_v2({}, ""))

	assert_eq(migrated.active_side, "")
	assert_eq(_campaign(migrated, "").completed_levels, V1.completed_levels)


func test_migrate_version_1_keeps_stored_stars() -> void:
	var old := V1.duplicate(true)
	old.completed_levels = {"ch1_lv1": {"easy": 1, "normal": 3}, "ch1_lv2": {"hard": 2}}

	assert_eq(_campaign(SaveMigration.migrate(old), "dark").completed_levels, old.completed_levels)


func test_migrate_does_not_change_its_input() -> void:
	var input := V1.duplicate(true)

	SaveMigration.migrate(input)

	assert_eq(input, V1)


func test_migrate_version_3_is_unchanged() -> void:
	var saved := SaveMigration.migrate(_v2({"purity_radiance": 2, "righteousness_smite": 5}))
	saved.campaigns.dark = SaveMigration.campaign_defaults()
	saved.campaigns.dark.talent_ranks = {"nightmare_dread": 1}
	saved.campaigns.light.story_seen = ["intro_light"]

	assert_eq(SaveMigration.migrate(saved), saved)


func test_migrate_version_3_keeps_both_campaigns_apart() -> void:
	var saved := SaveMigration.migrate(_v2({"purity_radiance": 2}))
	saved.campaigns.dark = {"completed_levels": {"ch1_lv1": {"hard": 1}}, "total_gold": 9}

	var migrated := SaveMigration.migrate(saved)

	assert_eq(_campaign(migrated, "light").completed_levels, V1.completed_levels)
	assert_eq(_campaign(migrated, "light").talent_ranks, {"purity_radiance": 2})
	assert_eq(_campaign(migrated, "dark").completed_levels, {"ch1_lv1": {"hard": 1}})
	assert_eq(_campaign(migrated, "dark").total_gold, 9)
	assert_eq(_campaign(migrated, "dark").unlocked_levels, ["ch1_lv1"], "Missing fields fill in")


func test_migrate_version_3_drops_ranks_of_the_other_side_in_each_campaign() -> void:
	var saved := SaveMigration.defaults()
	saved.active_side = "dark"
	saved.campaigns = {
		"light": {"talent_ranks": {"purity_radiance": 1, "nightmare_dread": 1}},
		"dark": {"talent_ranks": {"purity_radiance": 1, "nightmare_dread": 2}},
	}

	var migrated := SaveMigration.migrate(saved)

	assert_eq(_campaign(migrated, "light").talent_ranks, {"purity_radiance": 1})
	assert_eq(_campaign(migrated, "dark").talent_ranks, {"nightmare_dread": 2})


func test_migrate_version_3_always_has_the_active_campaign_and_drops_unknown_ones() -> void:
	var saved := {
		"version": 3,
		"active_side": "dark",
		"campaigns": {"light": {}, "": {"total_gold": 5}, "grey": {}, "dark": "lost"},
	}

	var migrated := SaveMigration.migrate(saved)

	assert_eq(migrated.active_side, "dark")
	assert_eq(migrated.campaigns.keys(), ["light", "dark"])
	assert_eq(_campaign(migrated, "dark"), SaveMigration.campaign_defaults())


func test_migrate_version_3_with_an_unknown_active_side_has_no_side() -> void:
	var saved := {"version": 3, "active_side": "grey", "campaigns": {"light": {}}}

	var migrated := SaveMigration.migrate(saved)

	assert_eq(migrated.active_side, "")
	assert_eq(migrated.campaigns.keys(), ["light", ""])


func test_migrate_twice_equals_migrating_once() -> void:
	var messy := _v2({"purity_radiance": 9.0, "nightmare_dread": 1, "nope": 2})
	var inputs: Array = [null, V1, messy, {"version": 7, "total_gold": 3}, {"version": 3}]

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
		var ranks: Dictionary = _campaign(migrated, migrated.active_side).talent_ranks

		assert_eq(ranks, row[3], row[0])
		for rank: Variant in ranks.values():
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
	var campaign := _campaign(migrated, "")

	assert_eq(campaign.unlocked_levels, ["ch1_lv1"])
	assert_eq(campaign.completed_levels, {})
	assert_eq(campaign.unlocked_chapters, ["chapter_1"])
	assert_typeof(campaign.total_gold, TYPE_INT)
	assert_eq(campaign.total_gold, 120)
	assert_eq(migrated.active_side, "")
	assert_eq(migrated.codex, {})
	assert_eq(campaign.talent_ranks, {})
	assert_eq(campaign.story_seen, ["intro"])
	assert_eq(migrated.version, 3)


func test_migrate_newer_version_is_left_untouched() -> void:
	var future := {
		"version": 4,
		"active_side": "light",
		"talent_ranks": {"purity_radiance": 9, "from_the_future": 2},
		"loadouts": [{"name": "frost"}],
	}

	assert_eq(SaveMigration.migrate(future), future)


func test_needs_backup_only_for_files_this_build_cannot_rewrite_safely() -> void:
	# [name, parsed file, expected]
	var rows: Array = [
		["version 1", V1, false],
		["version 2", _v2({}), false],
		["version 3", SaveMigration.defaults(), false],
		["no version", {}, false],
		["newer version", {"version": 4}, true],
		["newer version as JSON loads it", {"version": 4.0}, true],
		["not a save at all", null, true],
	]
	for row: Array in rows:
		assert_eq(SaveMigration.needs_backup(row[1]), row[2], row[0])


func test_backup_copies_the_file_beside_itself() -> void:
	var text := JSON.stringify({"version": 4, "loadouts": [1, 2]})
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
	var newer := {"version": 7, "active_side": "dark", "campaigns": {"dark": {"total_gold": 3}}}

	var fields := SaveMigration.known_fields(newer)

	assert_false(fields.has("version"))
	assert_eq(fields.active_side, "dark")
	assert_eq(_campaign(fields, "dark").total_gold, 3)


func test_migrate_result_shares_no_nested_data_with_its_input() -> void:
	var input := V1.duplicate(true)
	input["mod_data"] = {"flags": {"seen": true}}

	var migrated := SaveMigration.migrate(input)
	_campaign(migrated, "dark").completed_levels.ch1_lv1.normal = 1
	migrated.mod_data.flags.seen = false

	assert_eq(input.completed_levels.ch1_lv1.normal, 3)
	assert_eq(input.mod_data.flags.seen, true)
