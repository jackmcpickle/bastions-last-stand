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
