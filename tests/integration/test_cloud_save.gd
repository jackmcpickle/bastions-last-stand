extends GutTest

## Signing in and keeping progress in step with an online save, against a fake server.

var _box := ProgressionSandbox.new("user://test_cloud_save.save")
var _cloud: FakeCloud


func before_each() -> void:
	_box.enter()
	_cloud = FakeCloud.new()
	_cloud.enter()


func after_each() -> void:
	_cloud.leave()
	_box.leave()


func _win(level: String, hp := 100) -> void:
	ProgressionSandbox.win(level, "normal", hp)


## The save code of a player who won `levels` on the dark side, made on another device.
func _other_device(levels: Array) -> String:
	_box.reset()
	ProgressionManager.choose_side("dark")
	for level: String in levels:
		_win(level)
	var code := ProgressionManager.export_save_code()
	_box.reset()
	ProgressionManager.save_progression()
	return code


func test_a_build_without_a_server_offers_no_accounts() -> void:
	assert_eq(ProjectSettings.get_setting(CloudSave.URL_SETTING), "")
	CloudSave.url = ""
	assert_false(CloudSave.enabled())


func test_progress_saves_send_nothing_while_signed_out() -> void:
	ProgressionManager.choose_side("light")
	_win("ch1_lv1")
	CloudSave.sync()

	assert_eq(_cloud.requests, [] as Array[String])
	assert_true(CloudSave._timer.is_stopped())


func test_login_page_gets_the_hash_of_a_secret_the_game_keeps() -> void:
	CloudSave.begin_login("apple")

	var page := _cloud.pages[0]
	assert_string_starts_with(page, "https://api.test/v1/login/apple/start?challenge=")
	assert_eq(page.get_slice("challenge=", 1).length(), 43)
	assert_false(CloudSave._verifier in page)
	CloudSave.begin_login("apple")
	assert_eq(_cloud.pages[1], page, "Opening the page again keeps the same login")
	CloudSave.begin_login("google")
	assert_ne(_cloud.pages[2].get_slice("=", 1), page.get_slice("=", 1))


func test_first_sign_in_uploads_the_progress() -> void:
	ProgressionManager.choose_side("light")
	_win("ch1_lv1")

	await _cloud.sign_in()

	assert_eq(CloudSave.state, CloudSave.State.SAVED)
	assert_eq(CloudSave.linked, ["apple"] as Array[String])
	assert_eq(_cloud.save.code, ProgressionManager.export_save_code())


func test_wrong_code_keeps_the_login_open() -> void:
	CloudSave.begin_login("apple")
	await CloudSave.finish_login("WRONG")

	assert_false(CloudSave.signed_in())
	assert_eq(CloudSave.waiting_for, "apple")
	assert_eq(CloudSave.message, "Said no: login_failed")
	await CloudSave.finish_login(_cloud.code)
	assert_true(CloudSave.signed_in())


func test_new_device_takes_the_online_save() -> void:
	_cloud.store(_other_device(["ch1_lv1", "ch1_lv2"]))
	ProgressionManager.choose_side("light")

	await _cloud.sign_in()

	assert_eq(CloudSave.state, CloudSave.State.SAVED)
	assert_eq(ProgressionManager.side(), "dark")
	assert_eq(ProgressionManager.levels_cleared("dark"), 2)
	assert_eq(SceneManager.current_faction, SceneManager.Faction.DARK)


func test_sign_in_with_progress_on_both_sides_asks_and_changes_nothing() -> void:
	_cloud.store(_other_device(["ch1_lv1", "ch1_lv2"]))
	ProgressionManager.choose_side("light")
	_win("ch1_lv1")
	var online := _cloud.save.duplicate()
	var mine := ProgressionManager.save_data()

	await _cloud.sign_in()

	assert_eq(CloudSave.state, CloudSave.State.CHOICE)
	assert_eq(_cloud.save, online)
	assert_eq(ProgressionManager.save_data(), mine)


func test_choosing_this_device_replaces_the_online_save() -> void:
	await test_sign_in_with_progress_on_both_sides_asks_and_changes_nothing()

	await CloudSave.keep_this_device()

	assert_eq(CloudSave.state, CloudSave.State.SAVED)
	assert_eq(_cloud.save.code, ProgressionManager.export_save_code())
	assert_eq(ProgressionManager.side(), "light")


func test_choosing_the_online_save_replaces_this_device_and_keeps_a_backup() -> void:
	await test_sign_in_with_progress_on_both_sides_asks_and_changes_nothing()

	CloudSave.use_online()

	assert_eq(CloudSave.state, CloudSave.State.SAVED)
	assert_eq(ProgressionManager.levels_cleared("dark"), 2)
	assert_true(FileAccess.file_exists(ProgressionManager.save_path + SaveTransfer.BACKUP_SUFFIX))


func test_progress_waits_a_moment_then_uploads_once() -> void:
	ProgressionManager.choose_side("light")
	await _cloud.sign_in()
	_cloud.requests.clear()

	_win("ch1_lv1")
	_win("ch1_lv2")
	assert_eq(_cloud.requests, [] as Array[String])
	assert_false(CloudSave._timer.is_stopped())
	await CloudSave.sync()

	assert_eq(_cloud.requests.size(), 1)
	assert_eq(_cloud.save.code, ProgressionManager.export_save_code())
	assert_false(CloudSave.has_changes())


func test_an_unchanged_device_follows_the_other_one() -> void:
	ProgressionManager.choose_side("dark")
	_win("ch1_lv1")
	await _cloud.sign_in()
	var before := ProgressionManager.export_save_code()
	_win("ch1_lv2")
	_cloud.store(ProgressionManager.export_save_code())
	ProgressionManager.import_save_code(before)

	await CloudSave.sync()

	assert_eq(ProgressionManager.levels_cleared("dark"), 2)
	assert_eq(CloudSave.state, CloudSave.State.SAVED)


func test_both_devices_changing_asks_the_player() -> void:
	ProgressionManager.choose_side("dark")
	_win("ch1_lv1")
	await _cloud.sign_in()
	var before := ProgressionManager.export_save_code()
	_win("ch1_lv2")
	_cloud.store(ProgressionManager.export_save_code())
	ProgressionManager.import_save_code(before)
	ProgressionManager.choose_side("light")

	await CloudSave.sync()

	assert_eq(CloudSave.state, CloudSave.State.CHOICE)
	_cloud.requests.clear()
	await CloudSave.sync()
	assert_eq(_cloud.requests, [] as Array[String], "Nothing is sent until the player picks")


func test_an_online_save_put_back_to_an_older_one_is_asked_about() -> void:
	ProgressionManager.choose_side("dark")
	_win("ch1_lv1")
	await _cloud.sign_in()
	var older := _cloud.save.duplicate()
	_win("ch1_lv2")
	await CloudSave.sync()
	_cloud.save = older

	await CloudSave.sync()

	assert_eq(ProgressionManager.levels_cleared("dark"), 2)
	assert_eq(CloudSave.state, CloudSave.State.CHOICE)


func test_an_online_save_waits_for_the_battle_to_end() -> void:
	_cloud.store(_other_device(["ch1_lv1"]))
	_cloud.menu = false
	await _cloud.sign_in()
	assert_eq(ProgressionManager.levels_cleared("dark"), 0)
	assert_false(CloudSave._timer.is_stopped())

	_cloud.menu = true
	await CloudSave.sync()

	assert_eq(ProgressionManager.levels_cleared("dark"), 1)


func test_an_online_save_that_cannot_be_read_is_never_replaced() -> void:
	var newer := {"format": SaveTransfer.FORMAT, "version": 99, "data": {}}
	_cloud.store(SaveTransfer.PREFIX + Marshalls.utf8_to_base64(JSON.stringify(newer)))
	var online := _cloud.save.duplicate()
	ProgressionManager.choose_side("light")
	_win("ch1_lv1")

	await _cloud.sign_in()
	await CloudSave.sync()

	assert_eq(_cloud.save, online)
	assert_string_contains(CloudSave.message, "newer version")
	assert_eq(ProgressionManager.levels_cleared("light"), 1)


func test_a_lost_online_save_is_stored_again() -> void:
	ProgressionManager.choose_side("light")
	await _cloud.sign_in()
	_cloud.save = {}
	_win("ch1_lv1")

	await CloudSave.sync()

	assert_eq(_cloud.save.code, ProgressionManager.export_save_code())


func test_no_connection_keeps_the_progress_and_tries_again() -> void:
	ProgressionManager.choose_side("light")
	await _cloud.sign_in()
	_cloud.broken = {"status": 0, "data": {}}
	_win("ch1_lv1")
	await CloudSave.sync()

	assert_eq(CloudSave.state, CloudSave.State.FAILED)
	assert_true(CloudSave.signed_in())
	assert_true(CloudSave.has_changes())
	assert_string_contains(CloudSave.message, "safe on this device")
	_cloud.broken = {}
	await CloudSave.sync()
	assert_false(CloudSave.has_changes())


func test_an_ended_session_signs_out_and_keeps_the_progress() -> void:
	ProgressionManager.choose_side("light")
	_win("ch1_lv1")
	await _cloud.sign_in()
	CloudSave._token = "expired"

	await CloudSave.sync()

	assert_false(CloudSave.signed_in())
	assert_string_contains(CloudSave.message, "Sign in again")
	assert_eq(ProgressionManager.levels_cleared("light"), 1)


func test_the_account_is_remembered_for_the_server_it_belongs_to() -> void:
	await _cloud.sign_in()
	CloudSave._token = ""
	CloudSave._revision = ""

	CloudSave.url = "https://other.test"
	CloudSave.load_account()
	assert_false(CloudSave.signed_in(), "A session never goes to another server")

	CloudSave.url = "https://api.test"
	CloudSave.load_account()
	assert_true(CloudSave.signed_in())
	assert_eq(CloudSave._revision, _cloud.save.revision)


func test_deleting_the_account_keeps_the_progress_here() -> void:
	ProgressionManager.choose_side("light")
	_win("ch1_lv1")
	await _cloud.sign_in()

	await CloudSave.delete_account()

	assert_false(CloudSave.signed_in())
	assert_eq(_cloud.save, {})
	assert_eq(ProgressionManager.levels_cleared("light"), 1)


func test_a_reset_resets_the_online_save_too() -> void:
	ProgressionManager.choose_side("light")
	_win("ch1_lv1")
	await _cloud.sign_in()

	ProgressionManager.reset_progress()
	await CloudSave.sync()

	assert_eq(SaveTransfer.import_code(_cloud.save.code).levels_cleared("light"), 0)
