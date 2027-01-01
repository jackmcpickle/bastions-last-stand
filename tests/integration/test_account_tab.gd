extends GutTest

## The Account and Manual save tabs of Settings, with a fake server.

const SETTINGS := "res://ui/screens/settings.tscn"
const MANUAL: Array[String] = ["Export", "ExportBox", "ImportBox", "Import", "ResetGame"]

var _box := ProgressionSandbox.new("user://test_account_tab.save")
var _cloud: FakeCloud


func before_each() -> void:
	_box.enter()
	_cloud = FakeCloud.new()
	_cloud.enter()


func after_each() -> void:
	_cloud.leave()
	_box.leave()


func _open() -> Control:
	var screen: Control = load(SETTINGS).instantiate()
	screen.navigate = func(_target: String) -> void: pass
	add_child_autofree(screen)
	return screen


func _press(screen: Control, path: String) -> void:
	(screen.get_node(path) as Button).pressed.emit()
	await wait_process_frames(1)


func _assert_manual(screen: Control, shown: bool) -> void:
	for each in MANUAL:
		assert_eq((screen.get_node(each) as Control).visible, shown, each)


func test_without_a_server_settings_has_only_the_save_codes() -> void:
	CloudSave.url = ""
	var screen := _open()

	assert_false(screen.has_node("AccountTab"))
	assert_false(screen.has_node("Account"))
	_assert_manual(screen, true)


func test_tabs_switch_between_the_account_and_save_codes() -> void:
	var screen := _open()
	_assert_manual(screen, false)
	assert_true((screen.get_node("Account") as Control).visible)

	await _press(screen, "ManualTab")
	_assert_manual(screen, true)
	assert_false((screen.get_node("Account") as Control).visible)

	await _press(screen, "AccountTab")
	_assert_manual(screen, false)


func test_credits_come_back_to_the_open_tab() -> void:
	var screen := _open()
	var credits: Control = screen.credits()
	credits.closed.emit()
	_assert_manual(screen, false)
	assert_true((screen.get_node("Account") as Control).visible)


func test_sign_in_buttons_follow_what_the_server_offers() -> void:
	_cloud.logins = ["google", "game_center"]
	var screen := _open()

	assert_true(screen.has_node("Account/SignIn_google"))
	assert_false(screen.has_node("Account/SignIn_apple"))
	assert_false(screen.has_node("Account/SignIn_game_center"), "Needs a phone plugin")


func test_game_center_signs_in_without_a_code() -> void:
	_cloud.phone.on_this_device = true
	_cloud.logins = ["google", "game_center"]
	_cloud.linked = ["game_center"]
	var screen := _open()
	await _press(screen, "Account/SignIn_game_center")

	assert_eq((screen.get_node("Account/Title") as Label).text, "Signing in with Game Center")
	assert_false(screen.has_node("Account/Code"))
	_cloud.phone.reply()
	await wait_process_frames(3)

	assert_eq((screen.get_node("Account/Title") as Label).text, "Signed in with Game Center")
	assert_eq(_cloud.pages, [] as Array[String])
	assert_true(screen.has_node("Account/Elsewhere"), "Points to a login that works elsewhere")
	assert_true(screen.has_node("Account/Link_google"))


func test_signing_in_by_code_then_linking_and_out() -> void:
	var screen := _open()
	await _press(screen, "Account/SignIn_apple")
	assert_eq(_cloud.pages.size(), 1)

	(screen.get_node("Account/Code") as LineEdit).text = _cloud.code
	await _press(screen, "Account/Finish")
	assert_eq((screen.get_node("Account/Title") as Label).text, "Signed in with Apple")
	assert_string_contains((screen.get_node("Account/About") as Label).text, "saved online")
	assert_false(screen.has_node("Account/Link_apple"))
	assert_true(screen.has_node("Account/Link_google"))

	await _press(screen, "Account/SignOut")
	assert_true(screen.has_node("Account/SignIn_apple"))


func test_a_wrong_code_says_so_and_stays_in_the_box() -> void:
	var screen := _open()
	await _press(screen, "Account/SignIn_apple")
	(screen.get_node("Account/Code") as LineEdit).text = "WRONG"
	(screen.get_node("Account/Code") as LineEdit).grab_focus()

	await _press(screen, "Account/Finish")

	assert_eq((screen.get_node("Account/Code") as LineEdit).text, "WRONG")
	assert_true((screen.get_node("Account/Code") as LineEdit).has_focus())
	assert_string_contains((screen.get_node("Account/Status") as Label).text, "Said no")


func test_deleting_the_account_takes_two_presses() -> void:
	await _cloud.sign_in()
	var screen := _open()

	await _press(screen, "Account/Delete")
	assert_true(CloudSave.signed_in())
	await _press(screen, "Account/Delete")
	assert_false(CloudSave.signed_in())


func test_a_clash_shows_both_saves_and_applies_the_pick() -> void:
	ProgressionManager.choose_side("dark")
	ProgressionSandbox.win("ch1_lv1", "normal", 100)
	ProgressionSandbox.win("ch1_lv2", "normal", 100)
	_cloud.store(ProgressionManager.export_save_code())
	_box.reset()
	ProgressionManager.choose_side("light")
	ProgressionSandbox.win("ch1_lv1", "normal", 100)
	await _cloud.sign_in()
	var screen := _open()

	assert_string_contains((screen.get_node("Account/Here") as Label).text, "1 level cleared")
	assert_string_contains((screen.get_node("Account/There") as Label).text, "2 levels cleared")
	await _press(screen, "Account/UseOnline")

	assert_eq(ProgressionManager.levels_cleared("dark"), 2)
	assert_true(screen.has_node("Account/SignOut"))


func test_reset_warns_about_the_online_save_only_when_signed_in() -> void:
	var screen := _open()
	screen.ask_reset()
	assert_false((screen.get_node("ResetConfirm/Online") as Control).visible)
	screen.cancel_reset()
	await _cloud.sign_in()
	screen.ask_reset()
	assert_true((screen.get_node("ResetConfirm/Online") as Control).visible)
