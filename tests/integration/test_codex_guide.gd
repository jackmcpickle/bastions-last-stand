extends GutTest

## The Guide tab of the codex: rules in words, open to everyone, that follow the numbers the
## battles use.

const CODEX := preload("res://ui/screens/codex.tscn")
const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")
const TOUCHED: Array[String] = [
	"roads", "wreckers", "selling", "waves", "leaving", "omens", "talents", "endless"
]

var _sandbox := ProgressionSandbox.new("user://test_codex_guide.save")
var _codex: Control


func before_each() -> void:
	_sandbox.enter()
	_codex = add_child_autofree(CODEX.instantiate())
	_codex.open_tab("guide")


func after_each() -> void:
	_sandbox.leave()


func _words(id: String) -> String:
	for page in GuidePage.all():
		if page.id == id:
			return page.words
	return ""


func test_a_new_player_can_read_every_page() -> void:
	assert_eq(GuidePage.all().map(func(page: GuidePage) -> String: return page.id), TOUCHED)
	for i in TOUCHED.size():
		var lines: Array[String] = _codex.detail_lines()
		assert_eq(lines[0], GuidePage.all()[i].title)
		assert_gt(lines[2].length(), 80, lines[0])
		assert_not_null(_codex.shown_art(), lines[0])
		assert_false(_codex.progress_text().begins_with("Recorded"), "nothing to unlock")
		_codex.turn_page(1)
	assert_eq(_codex.index, 0, "the last page turns to the first")


func test_every_page_fits_above_its_number() -> void:
	var font := ThemeDB.fallback_font
	for page in GuidePage.all():
		var tall := font.get_multiline_string_size(page.words, 0, 504, 17).y
		var lines := roundi(tall / font.get_height(17))
		assert_lte(lines, _codex.GUIDE_LINES, page.id)
		assert_lt(248 + tall, 626.0, page.id)
		assert_lte(font.get_string_size(page.title, 0, -1, 30).x, 380.0, page.id)


func test_the_pages_follow_the_rules() -> void:
	var sell := BalanceConfig.new().sell_rate_percent
	assert_string_contains(_words("selling"), "%d%%" % sell)
	assert_string_contains(_words("waves"), "%d seconds" % (RoundBreak.LENGTH_MS / 1000))
	assert_string_contains(_words("talents"), "every %d waves" % CAMPAIGN.TALENT_EVERY)
	assert_string_contains(_words("omens"), "3 and 6, from level %d" % CAMPAIGN.OMEN_FIRST_LEVEL)
	assert_string_contains(_words("omens"), "3, 6 and 9 of every 10")
	assert_string_contains(_words("endless"), "every %dth" % EndlessWaves.BOSS_EVERY)
	for page in GuidePage.all():
		assert_false("%" in page.words.replace("%d%%" % sell, ""), page.id)


func test_the_pages_name_no_defense_that_only_one_side_knows() -> void:
	for side: String in TalentTable.SIDES:
		for key: String in BattleScreen.KIT:
			var title := DefenseSkin.title(key, side)
			for page in GuidePage.all():
				assert_false(title in page.words, "%s names %s" % [page.id, title])


func test_three_ribbons_and_close_stand_apart_both_ways_up() -> void:
	for tall: bool in [false, true]:
		_codex._layout(tall)
		var used: Array[Rect2] = []
		var buttons: Array = _codex._ribbons.values()
		buttons.append(_codex._index_layer.get_node("Close"))
		for button: Button in buttons:
			for other in used:
				assert_false(
					button.get_rect().intersects(other), "%s tall %s" % [button.text, tall]
				)
			used.append(button.get_rect())


func test_tab_goes_round_all_three() -> void:
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	var seen: Array[String] = []
	for i in 3:
		_codex._unhandled_input(tab)
		seen.append(_codex.tab)
	assert_eq(seen, ["defenses", "bestiary", "guide"] as Array[String])


func test_wreckers_show_their_blow_and_their_trail() -> void:
	for id: String in ["breaker", "battering_ram", "siege_golem"]:
		ProgressionManager.codex.record("enemies", id)
		_codex.open_tab("bestiary")
		_codex.index = _codex.ENEMIES.find(id)
		var lines: Array[String] = _codex.detail_lines()
		var blow: int = load("res://resources/enemies/%s.tres" % id).special.structure_damage
		assert_has(lines, "Blow  %d to a wall or tower" % blow)
		assert_string_contains(lines[-1], "red trail")
