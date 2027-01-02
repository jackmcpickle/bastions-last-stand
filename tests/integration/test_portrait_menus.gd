extends GutTest

## Menu screens fit phone, tablet and desktop windows. Each screen is laid out for the
## orientation PortraitLayout picks for a window size, then every visible control must
## stay inside the canvas width, buttons must be large enough to tap on the device, and
## long lists must scroll vertically instead of running off the screen.

const SAVE := "user://test_portrait_menus.save"
const HUB := "res://ui/screens/main_hub.tscn"
const TALENTS := "res://ui/screens/talents.tscn"
const CODEX := "res://ui/screens/codex.tscn"
const SETTINGS := "res://ui/screens/settings.tscn"
const CREDITS := "res://ui/screens/credits.tscn"
const PICKER := "res://ui/screens/team_select.tscn"
const LESSONS := "res://ui/screens/lessons.tscn"
const BATTLE := "res://ui/screens/battle_screen.tscn"
const COMIC := "res://ui/comics/comic_player.tscn"
## Phones, a tablet held both ways, a desktop window, then a phone again after rotating
const WINDOWS: Array[Vector2i] = [
	Vector2i(390, 844),
	Vector2i(360, 800),
	Vector2i(768, 1024),
	Vector2i(1024, 768),
	Vector2i(1280, 720),
	Vector2i(390, 844),
]
## WCAG 2.2 target size minimum, in CSS pixels
const MIN_CSS_TARGET := 24.0

var _original_path: String


func before_each() -> void:
	_original_path = ProgressionManager.save_path
	ProgressionManager.save_path = SAVE
	_reset()


func after_each() -> void:
	_reset()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	ProgressionManager.save_path = _original_path


func _reset() -> void:
	ProgressionManager.unlocked_levels.assign(["ch1_lv1"])
	ProgressionManager.completed_levels = {}
	ProgressionManager.unlocked_chapters.assign(["chapter_1"])
	ProgressionManager.total_gold = 0
	ProgressionManager.talents = TalentProgress.new()
	ProgressionManager.inactive_campaigns = {}
	ProgressionManager.codex = CodexProgress.new()


func _open(path: String) -> Control:
	var screen: Control = load(path).instantiate()
	screen.set("navigate", func(_target: String) -> void: pass)
	add_child_autofree(screen)
	return screen


## Lays the screen out for a window and lets containers sort their children.
func _fit(screen: Control, window: Vector2i, layout := "_layout") -> bool:
	var tall := PortraitLayout.tall_for(window)
	screen.call(layout, tall)
	await wait_process_frames(2)
	return tall


func _canvas(tall: bool) -> Vector2:
	return Vector2(PortraitLayout.TALL if tall else PortraitLayout.WIDE)


## How many CSS or device pixels one canvas pixel covers with the window's letterboxing.
func _scale(window: Vector2i, tall: bool) -> float:
	var canvas := _canvas(tall)
	return minf(window.x / canvas.x, window.y / canvas.y)


func _scroll_parent(control: Control) -> ScrollContainer:
	var node := control.get_parent()
	while node:
		if node is ScrollContainer:
			return node
		node = node.get_parent()
	return null


## Every visible control inside the canvas width, and inside its height unless it sits in
## a scrolling list. Taller-than-canvas dimmers are skipped; their contents are checked.
## The backdrop fills the real window, which these tests do not resize, so it is skipped.
func _assert_fits(root: Control, tall: bool, window: Vector2i) -> void:
	var canvas := Rect2(Vector2.ZERO, _canvas(tall))
	var where := "%s at %s" % [root.name, window]
	for control: Control in root.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or control is ColorRect or control is ValleyBackdrop:
			continue
		if control.size == Vector2.ZERO:
			continue  # Layers that only move or scale their children
		var box := control.get_global_rect()
		var label := "%s %s in %s" % [control.get_path(), box, where]
		assert_true(box.position.x >= -0.5 and box.end.x <= canvas.end.x + 0.5, label)
		var scroll := _scroll_parent(control)
		if scroll:
			var list := scroll.get_global_rect()
			assert_true(box.position.x >= list.position.x - 0.5, label)
			assert_true(box.end.x <= list.end.x + 0.5, label)
		else:
			assert_true(box.position.y >= -0.5 and box.end.y <= canvas.end.y + 0.5, label)


## On touch-sized windows every visible button is at least the WCAG minimum on screen.
func _assert_tappable(root: Control, tall: bool, window: Vector2i) -> void:
	if not tall:
		return
	var scale := _scale(window, tall)
	for button: Button in root.find_children("*", "Button", true, false):
		if not button.is_visible_in_tree():
			continue
		var box := button.get_global_rect()
		var label := "%s %s at %s" % [button.get_path(), box, window]
		assert_gte(box.size.y, float(PortraitLayout.MIN_TOUCH) - 0.5, label)
		assert_gte(box.size.y * scale, MIN_CSS_TARGET, label)


func _assert_screen(root: Control, tall: bool, window: Vector2i) -> void:
	_assert_fits(root, tall, window)
	_assert_tappable(root, tall, window)


func test_tall_for_picks_portrait_for_phones_and_tablets_held_upright() -> void:
	assert_true(PortraitLayout.tall_for(Vector2i(390, 844)))
	assert_true(PortraitLayout.tall_for(Vector2i(360, 800)))
	assert_true(PortraitLayout.tall_for(Vector2i(768, 1024)))
	assert_false(PortraitLayout.tall_for(Vector2i(1024, 768)))
	assert_false(PortraitLayout.tall_for(Vector2i(1280, 720)))


func test_talent_paths_run_up_and_down_in_portrait() -> void:
	ProgressionManager.choose_side("light")
	var screen := _open(TALENTS)
	var purity: TalentNode = screen.get_node("Map/purity_lightwells_grace")
	var righteousness: TalentNode = screen.get_node("Map/righteousness_smite")
	for window in WINDOWS:
		var tall := await _fit(screen, window)
		_assert_screen(screen, tall, window)
		if tall:
			assert_eq(purity.position.x, righteousness.position.x, str(window))
			assert_lt(purity.position.y, righteousness.position.y, str(window))
		else:
			assert_eq(purity.position.y, righteousness.position.y, str(window))
			assert_lt(purity.position.x, righteousness.position.x, str(window))


func test_talents_reset_question_fits_portrait() -> void:
	ProgressionManager.choose_side("dark")
	ProgressionManager.total_gold = 500
	var screen := _open(TALENTS)
	var tall := await _fit(screen, WINDOWS[1])
	var confirm: Control = screen.get_node("Confirm")
	confirm.show()
	_assert_screen(confirm, tall, WINDOWS[1])


func test_talents_without_a_side_fit_portrait() -> void:
	var screen := _open(TALENTS)
	for window in WINDOWS:
		_assert_screen(screen, await _fit(screen, window), window)


func test_codex_lists_one_column_that_scrolls_in_portrait() -> void:
	var screen := _open(CODEX)
	var scroll: ScrollContainer = screen.find_child("IndexScroll", true, false)
	assert_not_null(scroll, "the index is a scroll container")
	assert_eq(scroll.horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED)
	for window in WINDOWS:
		var tall := await _fit(screen, window)
		assert_eq(screen._portrait, tall, str(window))
		for key in ["bestiary", "defenses"]:
			screen.open_tab(key)
			await wait_process_frames(2)
			var columns := {}
			for button: Button in screen._index_buttons:
				columns[button.position.x] = true
			var expected := 1 if tall or key == "defenses" else 2
			assert_eq(columns.size(), expected, "%s columns at %s" % [key, window])
			_assert_screen(screen, tall, window)
		var list: Control = scroll.get_child(0)
		var overflows := list.size.y > scroll.size.y
		assert_eq(overflows, tall, "only the tall bestiary scrolls at %s" % window)
		if tall:
			scroll.scroll_vertical = 10000
			await wait_process_frames(2)
			assert_gt(scroll.scroll_vertical, 0, "the bestiary scrolls vertically")
			var last: Button = screen._index_buttons[-1]
			assert_true(scroll.get_global_rect().encloses(last.get_global_rect()))


func test_codex_rotation_keeps_the_open_entry() -> void:
	var screen := _open(CODEX)
	screen.open_tab("bestiary")
	screen.turn_page(3)
	await _fit(screen, WINDOWS[0])
	assert_eq(screen.tab, "bestiary")
	assert_eq(screen.index, 3)
	await _fit(screen, WINDOWS[4])
	assert_eq(screen.index, 3)
	assert_eq(screen._detail_layer.scale, Vector2.ONE)


func test_settings_stack_export_above_import_in_portrait() -> void:
	var screen := _open(SETTINGS)
	var export_box: Control = screen.get_node("ExportBox")
	var import_box: Control = screen.get_node("ImportBox")
	var wide := import_box.get_rect()
	for window in WINDOWS:
		var tall := await _fit(screen, window)
		assert_eq(screen._portrait, tall, str(window))
		if tall:
			assert_eq(import_box.position.x, export_box.position.x, "one column")
			assert_gt(import_box.position.y, export_box.get_rect().end.y)
		else:
			assert_eq(import_box.get_rect(), wide)
			assert_gt(import_box.position.x, export_box.get_rect().end.x, "two columns")
		assert_true(export_box is TextEdit and export_box.wrap_mode != TextEdit.LINE_WRAPPING_NONE)
		_assert_screen(screen, tall, window)


func test_settings_import_question_fits_portrait() -> void:
	var screen := _open(SETTINGS)
	var tall := await _fit(screen, WINDOWS[1])
	var confirm: Control = screen.get_node("Confirm")
	confirm.show()
	_assert_screen(confirm, tall, WINDOWS[1])


## Every line of a wrapping label shows inside its box.
func _assert_text_fits(label: Label, window: Vector2i) -> void:
	var where := "%s at %s" % [label.name, window]
	assert_eq(label.get_visible_line_count(), label.get_line_count(), where)


func test_settings_reset_button_sits_on_the_form_clear_of_other_controls() -> void:
	var screen := _open(SETTINGS)
	var reset: Button = screen.get_node("ResetGame")
	# The longest status the import column shows
	var status: Label = screen.get_node("ImportStatus")
	status.text = "This save code was made by a newer version of the game. Update the game first."
	for window in WINDOWS:
		var tall := await _fit(screen, window)
		var box := reset.get_global_rect()
		var form: Control = screen.get_node("Form")
		assert_true(form.get_global_rect().encloses(box), "on the form at %s" % window)
		for other in screen.get_children():
			if not other is Control or not other.visible:
				continue
			if other in [reset, form, screen.get_node("Header")]:
				continue
			var where := "%s at %s" % [other.name, window]
			assert_false(box.intersects(other.get_global_rect()), where)
		_assert_text_fits(screen.get_node("ResetNote"), window)
		_assert_text_fits(status, window)
		_assert_screen(screen, tall, window)


func test_settings_reset_question_fits_portrait_and_landscape() -> void:
	var screen := _open(SETTINGS)
	var confirm: Control = screen.get_node("ResetConfirm")
	for window in [WINDOWS[1], WINDOWS[4], WINDOWS[0]]:
		var tall := await _fit(screen, window)
		screen.ask_reset()
		await wait_process_frames(2)
		_assert_screen(confirm, tall, window)
		for label_name in ["Question", "Wiped", "Kept"]:
			_assert_text_fits(confirm.get_node(label_name), window)
		var cancel: Rect2 = confirm.get_node("Cancel").get_global_rect()
		var wipe: Rect2 = confirm.get_node("ResetEverything").get_global_rect()
		assert_false(cancel.intersects(wipe), "the two answers apart at %s" % window)
		screen.cancel_reset()


func test_credits_stack_the_licence_and_let_it_scroll() -> void:
	var screen := _open(CREDITS)
	var licence: TextEdit = screen.get_node("Licence")
	for window in WINDOWS:
		var tall := await _fit(screen, window, "layout")
		var name_box: Control = screen.get_node("GameName")
		if tall:
			assert_eq(licence.position.x, name_box.position.x, "one column")
			assert_gt(licence.position.y, screen.get_node("Art").get_rect().end.y)
		else:
			assert_gt(licence.position.x, name_box.position.x, "two columns")
		assert_ne(licence.wrap_mode, TextEdit.LINE_WRAPPING_NONE, "no sideways scrolling")
		assert_gt(licence.get_v_scroll_bar().max_value, licence.size.y, "the licence scrolls")
		_assert_screen(screen, tall, window)


func test_credits_over_settings_follow_the_settings_orientation() -> void:
	var screen := _open(SETTINGS)
	await _fit(screen, WINDOWS[0])
	var credits: Control = screen.credits()
	await wait_process_frames(2)
	assert_eq(credits.get_node("Licence").position, Vector2(48, 512))
	_assert_screen(credits, true, WINDOWS[0])
	await _fit(screen, WINDOWS[4])
	assert_eq(credits.get_node("Licence").position, Vector2(652, 160))
	_assert_screen(credits, false, WINDOWS[4])


func test_level_list_fits_every_window() -> void:
	ProgressionManager.choose_side("light")
	var screen := _open(HUB)
	for window in WINDOWS:
		var tall := await _fit(screen, window)
		assert_eq(screen._portrait, tall, str(window))
		_assert_screen(screen, tall, window)


func test_lesson_list_fits_every_window() -> void:
	var screen := _open(LESSONS)
	for window in WINDOWS:
		_assert_screen(screen, await _fit(screen, window), window)


func test_upright_level_list_keeps_each_chapter_in_its_own_panel() -> void:
	ProgressionManager.choose_side("light")
	var screen := _open(HUB)
	await _fit(screen, WINDOWS[0])
	var row := 0
	var above := Rect2()
	for i in ProgressionManager.all_chapters.size():
		var panel: Rect2 = screen._tall_panel(i)
		assert_gt(panel.position.y, above.end.y, "chapter %d stands apart" % (i + 1))
		assert_true(panel.encloses(screen._stories[i].get_rect()), "story %d" % (i + 1))
		for level in ProgressionManager.all_chapters[i].levels:
			var button: Button = screen._rows[row]
			var box := Rect2(button.position, button.size * button.scale)
			assert_eq(button.name, level.id)
			assert_true(panel.encloses(box), level.id)
			assert_false(box.intersects(screen._stories[i].get_rect()), level.id)
			row += 1
		above = panel
	assert_eq(row, screen._rows.size())
	assert_lt(above.end.y, screen.get_node("QuickPlay").position.y)


func test_codex_list_follows_the_open_entry_when_paging_and_rotating() -> void:
	var screen := _open(CODEX)
	var scroll: ScrollContainer = screen.find_child("IndexScroll", true, false)
	await _fit(screen, WINDOWS[0])
	screen.open_tab("bestiary")
	for step in [15, -14, 18]:
		screen.turn_page(step)
		await wait_process_frames(2)
		var row: Button = screen._index_buttons[screen.index]
		var shown := scroll.get_global_rect().encloses(row.get_global_rect())
		assert_true(
			shown,
			"entry %d %s in %s" % [screen.index, row.get_global_rect(), scroll.get_global_rect()]
		)
	await _fit(screen, WINDOWS[4])
	await _fit(screen, WINDOWS[1])
	var open_row: Button = screen._index_buttons[screen.index]
	assert_eq(screen.index, 19)
	assert_true(scroll.get_global_rect().encloses(open_row.get_global_rect()), "after rotating")


func test_codex_upgrade_tree_is_tappable_and_does_not_overlap_in_portrait() -> void:
	for id in ["archer", "cannon"]:
		ProgressionManager.codex.record("towers", id)
	var screen := _open(CODEX)
	for window in [WINDOWS[1], WINDOWS[4], WINDOWS[0]]:
		var tall := await _fit(screen, window)
		var nodes: Array = screen.tree_buttons.values()
		assert_eq(nodes.size(), 7, "base, two branches and four leaves")
		var page := Rect2(
			screen._detail_layer.get_global_transform() * screen.RIGHT_PAGE.position,
			screen.RIGHT_PAGE.size * screen._detail_layer.scale
		)
		for i in nodes.size():
			var box: Rect2 = nodes[i].get_global_rect()
			assert_true(page.encloses(box), "%s on the page at %s" % [nodes[i].text, window])
			if tall:
				assert_gte(box.size.y, float(PortraitLayout.MIN_TOUCH), nodes[i].text)
			for j in range(i + 1, nodes.size()):
				assert_false(box.intersects(nodes[j].get_global_rect()), nodes[i].text)
		_assert_screen(screen, tall, window)


## Turning the phone and back must leave every button and list where it was. A control that
## is resized while it still holds the other layout's text or font stays too big.
func test_turning_the_phone_and_back_changes_no_button_or_list() -> void:
	ProgressionManager.choose_side("dark")
	for path: String in [HUB, LESSONS, TALENTS, CODEX, SETTINGS, PICKER, COMIC, BATTLE]:
		var screen := _open(path)
		if path == BATTLE:
			screen.game_state.gold = 5000
			screen.game_state.place_tower(Vector2i(3, 6), "archer")
			screen.selected = screen.game_state.towers[0]
		await _fit(screen, WINDOWS[4])
		var wide := _boxes(screen)
		assert_gt(wide.size(), 1, path)
		await _fit(screen, WINDOWS[0])
		var tall := _boxes(screen)
		for turn in 2:
			await _fit(screen, WINDOWS[4])
			_assert_same_boxes(_boxes(screen), wide, path + " wide")
			await _fit(screen, WINDOWS[0])
			_assert_same_boxes(_boxes(screen), tall, path + " tall")


func _boxes(screen: Control) -> Dictionary:
	var boxes := {}
	for kind in ["Button", "ScrollContainer"]:
		for control: Control in screen.find_children("*", kind, true, false):
			if control.is_visible_in_tree():
				boxes[screen.get_path_to(control)] = control.get_rect()
	return boxes


func _assert_same_boxes(now: Dictionary, before: Dictionary, label: String) -> void:
	# A rebuilt list has new nodes, so only those that are still there are compared.
	for path: NodePath in before:
		if now.has(path):
			assert_eq(now[path], before[path], "%s %s" % [label, path])


func test_settings_tabs_and_every_account_state_fit() -> void:
	var cloud := FakeCloud.new()
	cloud.logins = ["apple", "google", "game_center"]
	cloud.phone.on_this_device = true
	cloud.enter()
	var screen := _open(SETTINGS)
	for window in WINDOWS:
		var tall := await _fit(screen, window)
		for account: bool in [false, true]:
			screen.show_tab(account)
			await wait_process_frames(2)
			_assert_screen(screen, tall, window)
			_assert_tabs_clear(screen, window)
		CloudSave.begin_login("apple")
		await CloudSave.finish_login("WRONG")
		await _assert_account(screen, tall, window)
		CloudSave.begin_login("game_center")
		await _assert_account(screen, tall, window)
		CloudSave.begin_login("apple")
		cloud.linked = ["game_center"]
		await CloudSave.finish_login(cloud.code)
		CloudSave.message = CloudSave.UNREACHABLE
		await _assert_account(screen, tall, window)
		CloudSave.online = {"code": ProgressionManager.export_save_code()}
		CloudSave.state = CloudSave.State.CHOICE
		await _assert_account(screen, tall, window)
		CloudSave.sign_out()
	cloud.leave()


func _assert_account(screen: Control, tall: bool, window: Vector2i) -> void:
	var panel: AccountPanel = screen.get_node("Account")
	panel.rebuild()
	await wait_process_frames(2)
	_assert_screen(screen, tall, window)
	var form: Control = screen.get_node("Form")
	assert_true(form.get_global_rect().encloses(panel.get_global_rect()), str(window))


## The tab buttons overlap nothing but the form they sit on.
func _assert_tabs_clear(screen: Control, window: Vector2i) -> void:
	for tab: String in ["AccountTab", "ManualTab"]:
		var box: Rect2 = screen.get_node(tab).get_global_rect()
		for other in screen.get_children():
			if not other is Control or not other.visible or other.name in [tab, "Form"]:
				continue
			if other is ValleyBackdrop:
				continue
			var where := "%s over %s at %s" % [tab, other.name, window]
			assert_false(box.intersects(other.get_global_rect()), where)
