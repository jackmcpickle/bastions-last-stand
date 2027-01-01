class_name FakeCloud
extends RefCounted

## Stands in for the server in `server/`, with one account and the same revision rules, and
## points CloudSave at itself. Nothing leaves the computer.

const ACCOUNT := "user://test_account.cfg"

var logins: Array = ["apple", "google"]
var linked: Array = ["apple"]
## The code the login page would show
var code := "ABCD-2345"
## The stored save, or {} for none
var save := {}
## When set, every request gets this reply
var broken := {}
## The next upload is stored, but its answer never arrives
var lose_answer := false
var pages: Array[String] = []
var requests: Array[String] = []
var menu := true
var phone := FakeGameCenter.new()
var _next := 1


## Call from before_each.
func enter() -> void:
	_remove_file()
	_reset()
	CloudSave.url = "https://api.test"
	CloudSave.account_path = ACCOUNT
	CloudSave.send = answer
	CloudSave.open_page = func(page: String) -> void: pages.append(page)
	CloudSave.game_center = phone
	CloudSave.at_a_menu = func() -> bool: return menu


## Call from after_each.
func leave() -> void:
	_reset()
	_remove_file()
	CloudSave.url = ""
	CloudSave.account_path = CloudSave.ACCOUNT_PATH
	CloudSave.send = CloudSave._send
	CloudSave.open_page = OS.shell_open
	CloudSave.game_center = GameCenter.new()
	CloudSave.at_a_menu = CloudSave._at_a_menu


func sign_in() -> void:
	CloudSave.begin_login("apple")
	await CloudSave.finish_login(code)


## Another device stores progress.
func store(save_code: String) -> void:
	save = {"code": save_code, "revision": "r%d" % _next, "saved_at": 1000 + _next}
	_next += 1


func answer(method: HTTPClient.Method, path: String, body: Dictionary, token: String) -> Dictionary:
	requests.append("%d %s" % [method, path])
	if not broken.is_empty():
		return broken
	if path.begins_with("/v1/login"):
		return _answer_login(path, body)
	if token != "session":
		return _refuse(401, "signed_out")
	match method:
		HTTPClient.METHOD_GET:
			return _reply(200, save) if not save.is_empty() else _refuse(404, "no_save")
		HTTPClient.METHOD_DELETE:
			save = {}
			return _reply(204, {})
	return _answer_save(body)


func _answer_login(path: String, body: Dictionary) -> Dictionary:
	if path == "/v1/login":
		return _reply(200, {"providers": logins})
	if path == "/v1/login/game-center":
		if body.signature != "good":
			return _refuse(401, "login_failed")
		return _reply(200, {"token": "session", "providers": linked})
	if body.code != code:
		return _refuse(401, "login_failed")
	return _reply(200, {"token": "session", "providers": linked})


func _answer_save(body: Dictionary) -> Dictionary:
	if save.get("revision") != body.base_revision:
		var refused := _refuse(409, "conflict")
		refused.data.error.current = null if save.is_empty() else save.duplicate()
		return refused
	store(body.code)
	if lose_answer:
		lose_answer = false
		return _reply(0, {})
	return _reply(200, save)


func _reply(status: int, data: Dictionary) -> Dictionary:
	return {"status": status, "data": data.duplicate(true)}


func _refuse(status: int, reason: String) -> Dictionary:
	return {"status": status, "data": {"error": {"code": reason, "message": "Said no: " + reason}}}


func _reset() -> void:
	CloudSave.cancel_login()
	CloudSave.account_path = ACCOUNT
	CloudSave.sign_out()
	CloudSave.offered.clear()


func _remove_file() -> void:
	if FileAccess.file_exists(ACCOUNT):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ACCOUNT))
