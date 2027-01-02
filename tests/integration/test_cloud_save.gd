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
	assert_eq(ProjectSettings.get_setting_with_override(CloudSave.URL_SETTING), "")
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


func _forget_last_look() -> void:
	CloudSave._looked_at = 0.0


func test_coming_back_to_the_game_follows_the_other_device() -> void:
	for back: int in [
		Node.NOTIFICATION_APPLICATION_RESUMED, Node.NOTIFICATION_APPLICATION_FOCUS_IN
	]:
		ProgressionManager.choose_side("dark")
		_win("ch1_lv1")
		await _cloud.sign_in()
		var before := ProgressionManager.export_save_code()
		_win("ch1_lv2")
		_cloud.store(ProgressionManager.export_save_code())
		ProgressionManager.import_save_code(before)
		_forget_last_look()

		CloudSave.notification(back)
		await wait_process_frames(2)

		assert_eq(ProgressionManager.levels_cleared("dark"), 2)
		assert_eq(CloudSave.state, CloudSave.State.SAVED)
		CloudSave.sign_out()
		_cloud.save = {}
		_box.reset()


func test_coming_back_looks_again_when_the_last_upload_is_still_unanswered() -> void:
	ProgressionManager.choose_side("dark")
	await _cloud.sign_in()
	_win("ch1_lv1")
	var waiting := [true]
	CloudSave.send = func(method: int, path: String, body: Dictionary, token: String) -> Dictionary:
		var reply := _cloud.answer(method, path, body, token)
		while waiting[0]:
			await get_tree().process_frame
		return reply
	CloudSave.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var here := ProgressionManager.export_save_code()
	_win("ch1_lv2")
	_cloud.store(ProgressionManager.export_save_code())
	ProgressionManager.import_save_code(here)

	CloudSave.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	waiting[0] = false
	await wait_process_frames(4)

	assert_eq(ProgressionManager.levels_cleared("dark"), 2)
	assert_eq(CloudSave.state, CloudSave.State.SAVED)


func test_switching_windows_often_does_not_ask_every_time() -> void:
	await _cloud.sign_in()
	_cloud.requests.clear()
	_forget_last_look()
	for i in 5:
		CloudSave.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		await wait_process_frames(1)
	assert_eq(_cloud.requests.size(), 1)


func test_leaving_the_game_sends_progress_at_once() -> void:
	ProgressionManager.choose_side("light")
	await _cloud.sign_in()
	for away: int in [
		Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_APPLICATION_FOCUS_OUT
	]:
		_win("ch1_lv1" if away == Node.NOTIFICATION_APPLICATION_PAUSED else "ch1_lv2")
		CloudSave.notification(away)
		await wait_process_frames(1)
		assert_eq(_cloud.save.code, ProgressionManager.export_save_code())


func test_an_upload_leaves_while_the_game_draws_no_frames() -> void:
	var server := TCPServer.new()
	assert_eq(server.listen(0, "127.0.0.1"), OK)
	CloudSave.url = "http://127.0.0.1:%d" % server.get_local_port()
	CloudSave._send(HTTPClient.METHOD_PUT, "/v1/account/save", {"code": "sent"}, "t")

	# Nothing here lets a frame run, as on a paused phone
	var got := ""
	var peer: StreamPeerTCP
	var end := Time.get_ticks_msec() + 3000
	while not got.contains("sent") and Time.get_ticks_msec() < end:
		OS.delay_msec(5)
		if peer == null and server.is_connection_available():
			peer = server.take_connection()
		if peer:
			peer.poll()
			if peer.get_available_bytes() > 0:
				got += peer.get_utf8_string(peer.get_available_bytes())
	assert_string_contains(got, '"code":"sent"')

	var reply := "HTTP/1.1 204 No Content\r\nContent-Length: 0\r\n\r\n"
	if peer:
		peer.put_data(reply.to_utf8_buffer())
	await wait_until(func() -> bool: return CloudSave.get_child_count() == 1, 3.0)
	server.stop()


func test_a_reset_is_not_undone_by_another_device() -> void:
	ProgressionManager.choose_side("dark")
	_win("ch1_lv1")
	await _cloud.sign_in()
	_win("ch1_lv2")
	_cloud.store(ProgressionManager.export_save_code())
	ProgressionManager.reset_progress()

	await CloudSave.sync()

	assert_eq(CloudSave.state, CloudSave.State.CHOICE)
	assert_eq(ProgressionManager.levels_cleared("dark"), 0)


func test_a_lost_answer_does_not_make_a_device_clash_with_itself() -> void:
	ProgressionManager.choose_side("dark")
	await _cloud.sign_in()
	_win("ch1_lv1")
	_cloud.lose_answer = true
	await CloudSave.sync()
	assert_eq(CloudSave.state, CloudSave.State.FAILED)
	CloudSave.load_account()
	_win("ch1_lv2")

	await CloudSave.sync()
	assert_eq(CloudSave.state, CloudSave.State.SAVED)
	assert_true(CloudSave.has_changes())
	await CloudSave.sync()

	assert_eq(_cloud.save.code, ProgressionManager.export_save_code())


func test_the_hub_marks_settings_while_online_saving_waits_for_the_player() -> void:
	ProgressionManager.choose_side("light")
	var hub: Control = load(SceneManager.HUB_SCENE).instantiate()
	add_child_autofree(hub)
	var button: Button = hub.get_node("Settings")
	await _cloud.sign_in()
	assert_eq(button.text, "Settings")

	_cloud.broken = {"status": 401, "data": {"error": {"code": "signed_out"}}}
	_win("ch1_lv1")
	await CloudSave.sync()
	assert_eq(button.text, "Settings  !")

	_cloud.broken = {}
	await CloudSave.refresh_logins()
	assert_eq(button.text, "Settings", "Opening Settings shows the message, so the mark goes")


func test_the_unreachable_warning_goes_once_the_server_answers() -> void:
	_cloud.broken = {"status": 0, "data": {}}
	await CloudSave.refresh_logins()
	assert_eq(CloudSave.message, CloudSave.UNREACHABLE)
	_cloud.broken = {}
	await CloudSave.refresh_logins()
	assert_eq(CloudSave.message, "")
