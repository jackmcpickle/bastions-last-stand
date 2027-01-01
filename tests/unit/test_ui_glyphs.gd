extends GutTest

## Every character the live screens can show must exist in the default font.
## Missing glyphs render as hex boxes, most visibly in the browser build.

const LIVE_SCREENS: Array[String] = [
	"res://ui/screens/main_hub.gd",
	"res://ui/screens/main_hub.tscn",
	"res://ui/screens/splash_screen.gd",
	"res://ui/screens/splash_screen.tscn",
	"res://ui/screens/team_select.gd",
	"res://ui/screens/team_select.tscn",
	"res://ui/comics/comic_bubble.gd",
	"res://ui/comics/comic_player.gd",
	"res://ui/comics/last_light.gd",
	"res://ui/comics/hollow_warden.gd",
	"res://ui/comics/what_the_light_casts.gd",
	"res://ui/comics/long_dawn.gd",
	"res://ui/comics/exiles.gd",
	"res://ui/comics/hand_that_signed.gd",
	"res://ui/comics/clean_fire.gd",
	"res://ui/comics/freely_given.gd",
	"res://ui/components/faction_card.gd",
	"res://ui/screens/level_select.gd",
	"res://ui/screens/battle_screen.gd",
	"res://ui/screens/battle_screen.tscn",
	"res://ui/screens/pause_menu.gd",
	"res://ui/screens/defense_selection.gd",
	"res://ui/screens/enemy_inspection.gd",
	"res://ui/screens/codex.gd",
	"res://ui/screens/talents.gd",
	"res://ui/screens/talents.tscn",
	"res://ui/screens/settings.gd",
	"res://ui/screens/settings.tscn",
	"res://ui/screens/credits.gd",
	"res://ui/screens/credits.tscn",
	"res://game/save_import_result.gd",
	"res://game/cloud_save.gd",
	"res://ui/components/account_panel.gd",
	"res://ui/components/save_summary.gd",
	"res://ui/components/talent_row.gd",
	"res://ui/components/talent_text.gd",
	"res://ui/components/talent_node.gd",
	"res://ui/components/talent_map.gd",
	"res://ui/components/wide_hud.gd",
	"res://ui/components/star_rating.gd",
	"res://ui/components/ui_glyphs.gd",
	"res://ui/components/affinity_text.gd",
]


func test_live_screen_strings_use_glyphs_in_the_default_font() -> void:
	var font := ThemeDB.fallback_font
	var literal := RegEx.create_from_string('"((?:[^"\\\\\\n]|\\\\.)*)"')
	var missing: Array[String] = []

	for path in LIVE_SCREENS:
		var source := FileAccess.get_file_as_string(path)
		for match in literal.search_all(source):
			for character in match.get_string(1):
				if not font.has_char(character.unicode_at(0)):
					missing.append("%s: %s" % [path.get_file(), character])

	assert_eq(missing, [] as Array[String])


func test_glyph_check_detects_a_star() -> void:
	assert_false(ThemeDB.fallback_font.has_char("★".unicode_at(0)))


func test_star_points_alternate_between_tip_and_inner_radius() -> void:
	var points := UiGlyphs.star_points(Vector2(10, 10), 8.0)

	assert_eq(points.size(), 10)
	assert_almost_eq(points[0], Vector2(10, 2), Vector2(0.001, 0.001))
	assert_almost_eq(points[1].distance_to(Vector2(10, 10)), 3.6, 0.001)


func test_play_and_pause_icons_differ_and_are_cached() -> void:
	var play := UiGlyphs.icon("play")

	assert_eq(UiGlyphs.icon("play"), play)
	assert_ne(UiGlyphs.icon("pause"), play)
	var image := play.get_image()
	assert_eq(image.get_pixel(5, 8).a, 1.0, "Triangle body is opaque")
	assert_eq(image.get_pixel(15, 1).a, 0.0, "Corner stays transparent")
