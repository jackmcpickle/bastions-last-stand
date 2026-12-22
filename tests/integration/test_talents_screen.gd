extends GutTest

## The Talents screen and the points line after a campaign win.
## Screens report where they want to go through `navigate`, so no scene changes here.

const SAVE := "user://test_talents_screen.save"
const HUB := "res://ui/screens/main_hub.tscn"
const TALENTS := "res://ui/screens/talents.tscn"
const BATTLE := "res://ui/screens/battle_screen.tscn"
const SCHOOLS := {"light": ["purity", "righteousness"], "dark": ["nightmare", "infernal"]}

var _original_path: String
var _original_level: LevelData
var _visited: Array[String] = []


func before_each() -> void:
	_original_path = ProgressionManager.save_path
	_original_level = ProgressionManager.current_level
	ProgressionManager.save_path = SAVE
	_remove_save()
	_reset()
	_visited = []


func after_each() -> void:
	_remove_save()
	ProgressionManager.save_path = _original_path
	ProgressionManager.current_level = _original_level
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


func _remove_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


## Picks a side and clears `flawless` levels, each worth three points.
func _start(side: String, flawless := 0, gold := 0) -> void:
	ProgressionManager.choose_side(side)
	var levels := ProgressionManager.campaign_levels()
	for i in flawless:
		ProgressionManager.completed_levels[levels[i].id] = {"normal": 3}
	ProgressionManager.total_gold = gold


func _open(path := TALENTS) -> Control:
	var screen: Control = load(path).instantiate()
	screen.navigate = func(target: String) -> void: _visited.append(target)
	add_child_autofree(screen)
	return screen


func _row(screen: Control, talent_id: String) -> TalentRow:
	var school: String = TalentTable.TALENTS[talent_id].school
	return screen.get_node("%s/%s" % [school, talent_id])


func _escape() -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	return event


## Ends a battle on campaign level `number` (0 is quick play) with the shrine at `hp_pct`.
func _finish_battle(number: int, hp_pct: int) -> Control:
	var levels := ProgressionManager.campaign_levels()
	ProgressionManager.current_level = levels[number - 1] if number > 0 else null
	ProgressionManager.current_difficulty = "normal"
	var battle: Control = load(BATTLE).instantiate()
	add_child_autofree(battle)
	var shrine: SimShrine = battle.game_state.shrine
	shrine.hp = shrine.max_hp * hp_pct / 100
	battle._finish()
	return battle


func test_save_path_is_not_the_player_save() -> void:
	assert_ne(ProgressionManager.save_path, ProgressionManager.SAVE_PATH)


func test_hub_talents_button_opens_the_screen() -> void:
	_start("light")
	var hub := _open(HUB)

	hub.get_node("Talents").pressed.emit()

	assert_eq(_visited, [TALENTS] as Array[String])


func test_hub_buttons_do_not_overlap_and_are_tall_enough_to_tap() -> void:
	_start("dark", 1)
	var hub := _open(HUB)
	var rects: Array[Rect2] = []

	for key: String in ["Story", "Talents", "Codex"]:
		var button: Button = hub.get_node(key)
		rects.append(Rect2(button.position, button.size))
		assert_gte(button.size.y, 44.0, key)

	rects.append(Rect2(hub.sound.position, hub.sound.size))
	for i in rects.size() - 1:
		assert_lt(rects[i].end.x, rects[i + 1].position.x, "button %d" % i)
	assert_lte(rects[-1].end.x, 1280.0)
	assert_string_contains(hub.get_node("Talents").text, "3", "Unspent points are shown")


func test_screen_lists_only_the_sides_twelve_talents_in_their_schools() -> void:
	for side: String in SCHOOLS:
		_reset()
		_start(side)
		var screen := _open()
		var listed := 0

		for school: String in SCHOOLS[side]:
			var column := screen.get_node(school)
			var rows := column.get_children().filter(
				func(node: Node) -> bool: return node is TalentRow
			)
			assert_eq(rows.size(), 6, school)
			for row: TalentRow in rows:
				assert_eq(TalentTable.TALENTS[row.talent_id].school, school)
				listed += 1
			assert_eq(column.get_node("Title").text, school.capitalize())

		assert_eq(listed, 12, side)
		for other: String in TalentTable.SCHOOLS:
			if other not in SCHOOLS[side]:
				assert_null(screen.get_node_or_null(other), other)


func test_header_shows_the_side_points_and_gold() -> void:
	_start("dark", 2, 340)
	ProgressionManager.buy_talent("infernal_brand", 1)
	var screen := _open()

	assert_eq(screen.get_node("Side").text, "The Shadow Covenant")
	assert_eq(screen.get_node("Emblem").side, "dark")
	assert_eq(screen.get_node("Points").text, "Talent points: 5 available")
	assert_eq(screen.get_node("Earned").text, "6 earned in the campaign")
	assert_eq(screen.get_node("Gold").text, "Gold: 340")
	assert_eq(screen.get_node("infernal/Spent").text, "1 point spent")
	assert_eq(screen.get_node("nightmare/Spent").text, "0 points spent")


func test_row_shows_name_rank_and_the_current_and_next_effect() -> void:
	_start("light", 2)
	ProgressionManager.buy_talent("purity_clarity", 1)
	var screen := _open()
	var bought := _row(screen, "purity_clarity")
	var fresh := _row(screen, "purity_hallowed_stone")

	assert_eq(bought.get_node("Name").text, "Clarity")
	assert_eq(bought.get_node("Rank").text, "1 / 5")
	assert_eq(bought.get_node("Now").text, TalentText.describe("purity_clarity", 1))
	assert_eq(bought.get_node("Next").text, TalentText.describe("purity_clarity", 2))
	assert_eq(bought.get_node("Buy").text, "Buy for 2 points")
	assert_eq(fresh.get_node("Rank").text, "0 / 5")
	assert_eq(fresh.get_node("Now").text, "No effect yet")
	assert_eq(fresh.get_node("Next").text, "Bulwarks: +10% health")
	assert_eq(fresh.get_node("Buy").text, "Buy for 1 point")


func test_buy_spends_points_raises_the_rank_and_survives_a_save_and_load() -> void:
	_start("light", 1)
	var screen := _open()
	var row := _row(screen, "righteousness_smite")

	row.get_node("Buy").pressed.emit()
	row.get_node("Buy").pressed.emit()

	assert_eq(ProgressionManager.talent_rank("righteousness_smite"), 2)
	assert_eq(ProgressionManager.talent_points_available(), 0)
	assert_eq(row.get_node("Rank").text, "2 / 5")
	assert_eq(screen.get_node("Points").text, "Talent points: 0 available")
	assert_eq(screen.get_node("righteousness/Spent").text, "3 points spent")

	_reset()
	ProgressionManager.load_progression()

	assert_eq(ProgressionManager.talent_rank("righteousness_smite"), 2)
	assert_eq(ProgressionManager.talent_points_available(), 0)


func test_buy_is_disabled_with_a_reason_when_points_are_short() -> void:
	_start("dark", 1)
	ProgressionManager.buy_talent("nightmare_hex", 1)
	ProgressionManager.buy_talent("nightmare_hex", 2)
	var screen := _open()
	var row := _row(screen, "nightmare_hex")
	var buy: Button = row.get_node("Buy")

	assert_true(buy.disabled)
	assert_eq(buy.text, "Buy for 3 points")
	assert_eq(row.get_node("Reason").text, "Need 3 more points")
	assert_eq(_row(screen, "nightmare_dread").get_node("Reason").text, "Need 1 more point")

	buy.pressed.emit()

	assert_eq(ProgressionManager.talent_rank("nightmare_hex"), 2)


func test_buy_is_disabled_with_a_reason_when_the_talent_is_maxed() -> void:
	_start("light", 6)
	for rank in range(1, 6):
		ProgressionManager.buy_talent("purity_radiance", rank)
	var screen := _open()
	var row := _row(screen, "purity_radiance")

	assert_true(row.get_node("Buy").disabled)
	assert_eq(row.get_node("Buy").text, "Maxed")
	assert_eq(row.get_node("Reason").text, "No ranks left")
	assert_eq(row.get_node("Rank").text, "5 / 5")
	assert_eq(row.get_node("Next").text, "Highest rank reached")
	assert_false(_row(screen, "purity_clarity").get_node("Buy").disabled)
	assert_eq(_row(screen, "purity_clarity").get_node("Reason").text, "")


func test_reset_asks_first_and_cancel_changes_nothing() -> void:
	_start("light", 1, 250)
	ProgressionManager.buy_talent("purity_radiance", 1)
	var screen := _open()
	var reset: Button = screen.get_node("Reset")

	assert_eq(reset.text, "Reset talents (200 gold)")
	assert_false(reset.disabled)
	reset.pressed.emit()

	assert_true(screen.get_node("Confirm").visible)
	assert_eq(screen.get_node("Confirm/Detail").text, "You get 1 point back and pay 200 gold.")
	assert_eq(ProgressionManager.talent_rank("purity_radiance"), 1)

	screen.get_node("Confirm/Keep").pressed.emit()

	assert_false(screen.get_node("Confirm").visible)
	assert_eq(ProgressionManager.talent_rank("purity_radiance"), 1)
	assert_eq(ProgressionManager.total_gold, 250)


func test_reset_question_keeps_keyboard_focus_on_its_two_buttons() -> void:
	_start("light", 1, 250)
	ProgressionManager.buy_talent("purity_radiance", 1)
	var screen := _open()
	screen.ask_reset()
	var keep: Button = screen.get_node("Confirm/Keep")
	var reset: Button = screen.get_node("Confirm/Reset")

	for pair: Array in [[keep, reset], [reset, keep]]:
		var from: Button = pair[0]
		var ways := [from.focus_next, from.focus_previous]
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			ways.append(from.get_focus_neighbor(side))
		for way: NodePath in ways:
			assert_eq(from.get_node(way), pair[1], from.name)
		assert_eq(from.find_next_valid_focus(), pair[1], from.name)
		assert_eq(from.find_prev_valid_focus(), pair[1], from.name)


func test_reset_confirm_refunds_the_points_and_charges_200_gold() -> void:
	_start("light", 1, 250)
	ProgressionManager.buy_talent("purity_radiance", 1)
	ProgressionManager.buy_talent("purity_radiance", 2)
	var screen := _open()

	screen.get_node("Reset").pressed.emit()
	screen.get_node("Confirm/Reset").pressed.emit()

	assert_eq(ProgressionManager.talent_ranks(), {})
	assert_eq(ProgressionManager.talent_points_available(), 3)
	assert_eq(ProgressionManager.total_gold, 50)
	assert_false(screen.get_node("Confirm").visible)
	assert_eq(screen.get_node("Gold").text, "Gold: 50")
	assert_eq(_row(screen, "purity_radiance").get_node("Rank").text, "0 / 5")
	assert_true(screen.get_node("Reset").disabled)
	assert_eq(screen.get_node("ResetReason").text, "No talents to reset")


func test_reset_is_disabled_with_a_reason_when_gold_is_short() -> void:
	_start("dark", 1, 199)
	ProgressionManager.buy_talent("infernal_brand", 1)
	var screen := _open()

	assert_true(screen.get_node("Reset").disabled)
	assert_eq(screen.get_node("ResetReason").text, "Need 1 more gold")

	screen.ask_reset()
	screen.confirm_reset()

	assert_false(screen.get_node("Confirm").visible)
	assert_eq(ProgressionManager.talent_rank("infernal_brand"), 1)
	assert_eq(ProgressionManager.total_gold, 199)


func test_screen_without_a_side_shows_a_message_and_a_way_back() -> void:
	var screen := _open()

	assert_string_contains(screen.get_node("NoSide").text, "Choose a side")
	assert_null(screen.get_node_or_null("Reset"))
	assert_null(screen.get_node_or_null("purity"))

	screen.get_node("Back").pressed.emit()

	assert_eq(_visited, [HUB] as Array[String])


func test_back_button_returns_to_the_hub_once() -> void:
	_start("light")
	var screen := _open()

	screen.get_node("Back").pressed.emit()
	screen.get_node("Back").pressed.emit()

	assert_eq(_visited, [HUB] as Array[String])


func test_escape_closes_the_reset_question_first_then_goes_back() -> void:
	_start("light", 1, 200)
	ProgressionManager.buy_talent("purity_radiance", 1)
	var screen := _open()
	screen.ask_reset()

	screen._unhandled_key_input(_escape())

	assert_false(screen.get_node("Confirm").visible)
	assert_eq(_visited, [] as Array[String])

	screen._unhandled_key_input(_escape())

	assert_eq(_visited, [HUB] as Array[String])


func test_every_control_is_at_least_44_px_tall_and_inside_the_canvas() -> void:
	_start("dark", 1, 200)
	var screen := _open()
	var canvas := Rect2(0, 0, 1280, 720)
	var buttons := screen.find_children("*", "Button", true, false)

	assert_eq(buttons.size(), 18, "Back, Reset, two tabs, two confirm buttons and twelve Buy")
	for button: Button in buttons:
		assert_gte(button.size.y, 44.0, str(button.get_path()))
		assert_true(canvas.encloses(button.get_global_rect()), str(button.get_path()))


func test_every_description_fits_its_two_lines_at_every_rank() -> void:
	for side: String in SCHOOLS:
		_reset()
		_start(side)
		var screen := _open()
		for talent_id: String in TalentTable.TALENTS:
			if Talents.side_of(talent_id) != side:
				continue
			var text: Label = _row(screen, talent_id).get_node("Next")
			for rank in range(1, 6):
				text.text = TalentText.describe(talent_id, rank)
				assert_lte(text.get_line_count(), TalentRow.TEXT_LINES, "%s %d" % [talent_id, rank])


func test_rows_do_not_overlap_and_stay_inside_their_school() -> void:
	_start("light")
	var screen := _open()

	for school: String in SCHOOLS.light:
		var column: Control = screen.get_node(school)
		var previous_end := 0.0
		for node in column.get_children():
			if not node is TalentRow:
				continue
			assert_gte(node.position.y, previous_end)
			previous_end = node.position.y + node.size.y
		assert_lte(previous_end, column.size.y)
		assert_true(Rect2(0, 0, 1280, 720).encloses(column.get_global_rect()))


func test_describe_matches_the_table_numbers() -> void:
	var rows := [
		["purity_hallowed_stone", 3, "Bulwarks: +30% health"],
		["purity_lightwells_grace", 2, "+20% shrine health"],
		[
			"purity_radiance",
			1,
			(
				"Censer and Choir: +10% bonus Light damage; "
				+ "Ballista, Cannon, Sunforge and Coil: +5%"
			)
		],
		["righteousness_conviction", 5, "Ballista: +25% critical hit chance; Coil: +50%"],
		["nightmare_dread", 2, "Condenser and Engine: +20% bonus Dark damage"],
		["nightmare_paralysis", 1, "Dynamo: +5% chance to stun; Walls: +10% stun duration"],
		[
			"infernal_conflagration",
			2,
			"Boiler: +20% burn damage; Mortar: +2 burn damage per second"
		],
		["infernal_cinders", 1, "Mortar and Boiler: 4% of a killed enemy's max health"],
		["infernal_pact", 3, "-15% upgrade prices; -15% shrine health"],
		["purity_benediction", 4, "Bulwarks: +4 health repaired per second"],
	]
	for row: Array in rows:
		assert_string_contains(TalentText.describe(row[0], row[1]), row[2])
	assert_eq(TalentText.describe("purity_radiance", 0), "")
	assert_eq(TalentText.describe("no_such_talent", 1), "")


func test_describe_reads_its_numbers_from_the_same_sums_as_battle() -> void:
	for talent_id: String in TalentTable.TALENTS:
		for effect: Dictionary in TalentTable.TALENTS[talent_id].effects:
			var unit: String = TalentText.PHRASES[effect.stat][1]
			for target: String in effect.towers:
				var value: int = Talents.modifiers_for(target, {talent_id: 3})[effect.stat]
				assert_string_contains(
					TalentText.describe(talent_id, 3), TalentText.amount_text(value, unit)
				)


func test_every_stat_has_a_phrase_without_em_dashes() -> void:
	for stat: String in TalentTable.STATS:
		assert_true(TalentText.PHRASES.has(stat), stat)
	for talent_id: String in TalentTable.TALENTS:
		for rank in range(1, 6):
			var text := TalentText.describe(talent_id, rank)
			assert_ne(text, "", talent_id)
			assert_false(text.contains("{"), text)
			assert_false(text.contains("—") or text.contains("–"), text)
			assert_false(text.contains("_"), text)


func test_amount_text_formats_each_unit() -> void:
	assert_eq(TalentText.amount_text(100, "pct"), "+10%")
	assert_eq(TalentText.amount_text(-25, "pct"), "-2.5%")
	assert_eq(TalentText.amount_text(40, "share"), "4%")
	assert_eq(TalentText.amount_text(3, "flat"), "+3")
	assert_eq(TalentText.amount_text(1500, "milli"), "+1.5")
	assert_eq(TalentText.amount_text(2000, "milli"), "+2")


func test_results_first_win_shows_the_points_earned() -> void:
	_start("light")

	assert_eq(_finish_battle(1, 100).talent_line, "+3 talent points")
	assert_eq(_finish_battle(2, 60).talent_line, "+2 talent points")
	assert_eq(_finish_battle(3, 10).talent_line, "+1 talent point")
	assert_eq(ProgressionManager.talent_points_earned(), 6)


func test_results_improved_band_shows_only_the_difference() -> void:
	_start("dark")
	_finish_battle(1, 10)

	var battle := _finish_battle(1, 100)

	assert_eq(battle.talent_line, "+2 talent points")
	assert_eq(ProgressionManager.talent_points_earned(), 3)


func test_results_repeat_without_improvement_shows_nothing() -> void:
	_start("light")
	_finish_battle(1, 60)

	assert_eq(_finish_battle(1, 60).talent_line, "", "same band")
	assert_eq(_finish_battle(1, 10).talent_line, "", "lower band")
	assert_eq(ProgressionManager.talent_points_earned(), 2)


func test_results_loss_shows_nothing() -> void:
	_start("light")

	var battle := _finish_battle(1, 0)

	assert_true(battle.game_state.is_game_over())
	assert_eq(battle.talent_line, "")
	assert_eq(ProgressionManager.talent_points_earned(), 0)


func test_results_quick_play_shows_nothing() -> void:
	_start("light")

	var battle := _finish_battle(0, 100)

	assert_true(battle.ended)
	assert_eq(battle.talent_line, "")
	assert_eq(ProgressionManager.talent_points_earned(), 0)


func test_portrait_school_tabs_and_rotation() -> void:
	_start("light")
	var screen := _open()
	var purity := screen.get_node("purity") as Panel
	var wide := purity.get_rect()
	screen._layout(true)
	assert_true(purity.visible)
	screen._school_tabs[1].pressed.emit()
	assert_false(purity.visible)
	var viewport := Rect2(Vector2.ZERO, Vector2(PortraitLayout.TALL))
	assert_true(viewport.encloses(screen.get_node("righteousness").get_global_rect()))
	screen._layout(false)
	assert_true(purity.visible)
	assert_eq(purity.get_rect(), wide)
