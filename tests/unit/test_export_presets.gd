extends GutTest

## The export settings every build starts from.


func test_a_free_apple_team_can_sign_the_iphone_build() -> void:
	var presets := ConfigFile.new()
	assert_eq(presets.load("res://export_presets.cfg"), OK)
	for section in presets.get_sections():
		if presets.get_value(section, "platform", "") != "iOS":
			continue
		assert_false(
			presets.get_value(section + ".options", "entitlements/game_center", false),
			"Apple gives Game Center only to paid teams, so GAME_CENTER=1 turns it on"
		)
		return
	fail_test("No iOS preset")


func test_exported_games_use_the_servers_own_address() -> void:
	var address: String = ProjectSettings.get_setting(CloudSave.URL_SETTING + ".template")
	var server := FileAccess.get_file_as_string("res://server/wrangler.jsonc")
	assert_string_starts_with(address, "https://")
	assert_string_contains(server, '"PUBLIC_URL": "%s"' % address)


func test_phone_browsers_open_a_keyboard_for_the_sign_in_code() -> void:
	var presets := ConfigFile.new()
	assert_eq(presets.load("res://export_presets.cfg"), OK)
	for section in presets.get_sections():
		if presets.get_value(section, "platform", "") == "Web":
			assert_true(
				presets.get_value(section + ".options", "html/experimental_virtual_keyboard", false)
			)
			return
	fail_test("No web preset")
