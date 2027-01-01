extends GutTest

## Signing in with Game Center, with a fake iPhone and a fake server.

var _box := ProgressionSandbox.new("user://test_game_center.save")
var _cloud: FakeCloud


func before_each() -> void:
	_box.enter()
	_cloud = FakeCloud.new()
	_cloud.enter()


func after_each() -> void:
	_cloud.leave()
	_box.leave()


func test_game_center_is_offered_only_where_the_phone_has_it() -> void:
	_cloud.logins = ["apple", "game_center"]
	await CloudSave.refresh_logins()
	assert_eq(CloudSave.offered, ["apple"] as Array[String])

	_cloud.phone.on_this_device = true
	await CloudSave.refresh_logins()
	assert_eq(CloudSave.offered, ["game_center", "apple"] as Array[String])


func test_game_center_login_uploads_the_progress() -> void:
	ProgressionManager.choose_side("light")
	ProgressionSandbox.win("ch1_lv1", "normal", 100)
	CloudSave.begin_login("game_center")
	_cloud.phone.reply()
	await wait_process_frames(3)

	assert_eq(CloudSave.state, CloudSave.State.SAVED)
	assert_eq(CloudSave.waiting_for, "")
	assert_eq(_cloud.save.code, ProgressionManager.export_save_code())


func test_game_center_refusals_say_why_and_end_the_login() -> void:
	for reason: String in ["signed_out", "failed"]:
		CloudSave.begin_login("game_center")
		_cloud.phone.refuse(reason)
		await wait_process_frames(3)
		assert_eq(CloudSave.waiting_for, "", reason)
		assert_string_contains(CloudSave.message, "Game Center")
	CloudSave.begin_login("game_center")
	_cloud.phone.reply("forged")
	await wait_process_frames(3)
	assert_eq(CloudSave.waiting_for, "")
	assert_string_contains(CloudSave.message, "Said no")
	assert_false(CloudSave.signed_in())


func test_cancelled_game_center_login_ignores_a_late_answer() -> void:
	CloudSave.begin_login("game_center")
	CloudSave.begin_login("game_center")
	assert_eq(_cloud.phone.asked, 1, "A second press does not ask twice")
	CloudSave.cancel_login()
	assert_eq(_cloud.phone.cancelled, 1, "Or Apple's page could still open")
	_cloud.phone.reply()
	await wait_process_frames(3)

	assert_false(CloudSave.signed_in())
	assert_eq(_cloud.requests, [] as Array[String])


func test_game_center_answer_keeps_the_exact_timestamp() -> void:
	var answer := GameCenter.read('{"timestamp": 1767300000123, "salt": "c2FsdA=="}')
	assert_string_contains(JSON.stringify(answer), '"timestamp":1767300000123')
	assert_eq(GameCenter.read(""), {})
	assert_eq(GameCenter.read("nonsense"), {"error": "failed"})
	assert_false(GameCenter.new().available(), "Only the iPhone build has the plugin")
