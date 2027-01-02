extends Node

## Keeps the progress in an online save, for players who sign in. Progress always lives in
## ProgressionManager's file first, so the game plays the same offline or signed out.
##
## The online save has a revision. A device sends the revision its progress grew from, and
## the server refuses it when another device has saved since. Then whichever side has not
## changed gives way, and when both have, the player picks one. The server is in `server/`.

## The state, the message or the logins on offer changed.
signal changed

enum State {
	SIGNED_OUT,
	## Progress is stored online
	SAVED,
	## A request is on its way
	BUSY,
	## The last request failed; `message` says why and the next change or Sync tries again
	FAILED,
	## Both saves changed. `online` holds the other one until the player picks.
	CHOICE
}

const URL_SETTING := "bastion/cloud/api_url"
## Debug builds read the server's address here, to try one on this computer
const URL_VARIABLE := "BASTION_API_URL"
const ACCOUNT_PATH := "user://account.cfg"
## Logins that open a browser page, on every platform
const BROWSER_LOGINS: Array[String] = ["apple", "google"]
## The login an iPhone does by itself, without a page or a code
const GAME_CENTER := "game_center"
## Seconds from a change to its upload, so a run of changes is sent once
const SAVE_DELAY := 5.0
## Seconds between looks at the online save when a player keeps switching windows
const LOOK_GAP := 30.0
## Scenes where swapping the progress interrupts nothing
const MENUS: Array[String] = [
	SceneManager.TITLE_SCENE, SceneManager.HUB_SCENE, "res://ui/screens/settings.tscn"
]
const GAME_CENTER_OFF := "Game Center is signed out. Sign in under Settings > Game Center first."
const GAME_CENTER_FAILED := "Game Center did not answer. Check it in Settings and try again."
const UNREACHABLE := "The online save cannot be reached. Your progress is safe on this device."

var url := ""
var state := State.SIGNED_OUT
## What to tell the player about `state`, or ""
var message := ""
## The logins the server offers that work on this device
var offered: Array[String] = []
## The logins that open this account
var linked: Array[String] = []
## The login the player is in the middle of, or ""
var waiting_for := ""
## The online save that clashes with this device's: {"code", "revision", "saved_at"}
var online := {}
## The session ended by itself, which the player has not seen yet
var expired := false
## Tests replace these: the request, opening a page, Game Center, the file and whether a
## menu is open
var send: Callable = _send
var open_page: Callable = OS.shell_open
var game_center := GameCenter.new()
var account_path := ACCOUNT_PATH
var at_a_menu: Callable = _at_a_menu

var _token := ""
## The online revision this device's progress grew from, or "" before the first upload
var _revision := ""
var _saved_at := 0
## Checksum of the progress that revision holds
var _synced := ""
## Checksums of uploads whose answers have not arrived, as the server may hold any of them
var _unanswered: Array[String] = []
var _looked_at := 0.0
var _verifier := ""
var _busy := false
var _timer := Timer.new()


func _ready() -> void:
	# Only exported games have the address, so tests and the editor never reach the server
	url = ProjectSettings.get_setting_with_override(URL_SETTING)
	if OS.is_debug_build() and OS.has_environment(URL_VARIABLE):
		url = OS.get_environment(URL_VARIABLE)
	_timer.one_shot = true
	_timer.timeout.connect(sync)
	add_child(_timer)
	ProgressionManager.progress_saved.connect(_on_progress_saved)
	if enabled():
		load_account()
		sync()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			# A phone may close a game in the background, so do not wait for the timer
			if has_changes():
				sync()
		NOTIFICATION_APPLICATION_RESUMED:
			_catch_up()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			# Another device may have moved on. Catch up before the player makes new progress.
			if absf(Time.get_unix_time_from_system() - _looked_at) >= LOOK_GAP:
				_catch_up()


## False in a build without a server, which then shows nothing about accounts.
func enabled() -> bool:
	return url != ""


func signed_in() -> bool:
	return _token != ""


## True when online saving has stopped until the player does something in Settings.
func needs_player() -> bool:
	return expired or state == State.CHOICE


## True when this device holds progress the online save does not have.
func has_changes() -> bool:
	return signed_in() and _synced != _checksum()


## Asks the server which logins it offers.
func refresh_logins() -> void:
	expired = false
	var reply: Dictionary = await send.call(HTTPClient.METHOD_GET, "/v1/login", {}, "")
	var usable := BROWSER_LOGINS.duplicate()
	if game_center.available():
		usable.push_front(GAME_CENTER)
	offered.assign(
		usable.filter(func(each: String) -> bool: return each in _list(reply, "providers"))
	)
	if not signed_in():
		if reply.status != 200:
			message = UNREACHABLE
		elif offered.is_empty():
			message = "No logins are set up yet."
		elif message == UNREACHABLE:
			message = ""
	changed.emit()


## Opens the login page. It ends with a code for the player to give `finish_login`. Game
## Center has neither and finishes by itself.
func begin_login(provider: String) -> void:
	if provider == GAME_CENTER:
		await _login_with_game_center()
		return
	if _verifier == "" or waiting_for != provider:
		_verifier = Crypto.new().generate_random_bytes(32).hex_encode()
	waiting_for = provider
	message = ""
	var digest := Marshalls.raw_to_base64(_verifier.sha256_buffer())
	var challenge := digest.replace("+", "-").replace("/", "_").trim_suffix("=")
	open_page.call("%s/v1/login/%s/start?challenge=%s" % [url, provider, challenge])
	changed.emit()


func cancel_login() -> void:
	if waiting_for == GAME_CENTER:
		game_center.cancel()
	waiting_for = ""
	_verifier = ""
	message = ""
	changed.emit()


## Trades the code from the login page for an account. While signed in, this adds the login
## to the same account.
func finish_login(code: String) -> void:
	if _busy or waiting_for not in BROWSER_LOGINS:
		return
	var body := {"verifier": _verifier, "code": code}
	await _log_in("/v1/login/redeem", body)


func _login_with_game_center() -> void:
	if waiting_for == GAME_CENTER:
		return
	cancel_login()
	waiting_for = GAME_CENTER
	changed.emit()
	game_center.sign_in()
	var answer := {}
	# An upload may still be on its way when the phone answers
	while answer.is_empty() or _busy:
		await get_tree().process_frame
		if waiting_for != GAME_CENTER:
			return
		if answer.is_empty():
			answer = game_center.answer()
	if answer.has("error"):
		cancel_login()
		message = GAME_CENTER_OFF if answer.error == "signed_out" else GAME_CENTER_FAILED
		changed.emit()
		return
	await _log_in("/v1/login/game-center", answer)


## Trades proof of a login for an account.
func _log_in(path: String, proof: Dictionary) -> void:
	var reply := await _ask(HTTPClient.METHOD_POST, path, proof)
	if reply.status != 200:
		if waiting_for == GAME_CENTER:
			# There is no code to correct, so go back to the buttons
			waiting_for = ""
		_fail(reply)
		return
	waiting_for = ""
	_verifier = ""
	_token = reply.data.token
	linked.assign(_list(reply, "providers"))
	_save_account()
	await sync()


## Syncs after the request on its way, whose answer may be as old as the player's break.
func _catch_up() -> void:
	while _busy:
		await get_tree().process_frame
	sync()


## Forgets the account on this device. The progress and the online save both stay.
func sign_out(reason := "") -> void:
	_token = ""
	_revision = ""
	_saved_at = 0
	_synced = ""
	_unanswered.clear()
	online = {}
	expired = false
	linked.clear()
	_timer.stop()
	_save_account()
	_become(State.SIGNED_OUT, reason)


## Deletes the account and its online save. The progress on this device stays.
func delete_account() -> void:
	if _busy or not signed_in():
		return
	var reply := await _ask(HTTPClient.METHOD_DELETE, "/v1/account")
	if reply.status == 204:
		sign_out("Your account and online save were deleted.")
	else:
		_fail(reply)


## Brings this device and the online save together.
func sync() -> void:
	if _busy or not signed_in() or state == State.CHOICE:
		return
	_looked_at = Time.get_unix_time_from_system()
	if _revision != "" and has_changes():
		await _upload()
		return
	var reply := await _ask(HTTPClient.METHOD_GET, "/v1/account/save")
	match reply.status:
		200:
			await _settle(reply.data)
		404:
			await _upload()
		_:
			_fail(reply)


## The player's answer to CHOICE: this device's progress replaces the online save.
func keep_this_device() -> void:
	if state != State.CHOICE:
		return
	_revision = online.revision
	_saved_at = online.saved_at
	online = {}
	await _upload()


## The player's answer to CHOICE: the online save replaces this device's progress.
func use_online() -> void:
	if state == State.CHOICE:
		_apply(online)


func load_account() -> void:
	var file := ConfigFile.new()
	if file.load(account_path) != OK or file.get_value("account", "url", "") != url:
		return
	_token = file.get_value("account", "token", "")
	linked.assign(file.get_value("account", "linked", []))
	_revision = file.get_value("save", "revision", "")
	_saved_at = file.get_value("save", "saved_at", 0)
	_synced = file.get_value("save", "checksum", "")
	_unanswered.assign(file.get_value("save", "unanswered", []))


func _save_account() -> void:
	var file := ConfigFile.new()
	file.set_value("account", "url", url)
	file.set_value("account", "token", _token)
	file.set_value("account", "linked", linked)
	file.set_value("save", "revision", _revision)
	file.set_value("save", "saved_at", _saved_at)
	file.set_value("save", "checksum", _synced)
	file.set_value("save", "unanswered", _unanswered)
	file.save(account_path)


func _upload() -> void:
	var sent := _checksum()
	if sent not in _unanswered:
		_unanswered.append(sent)
		_save_account()
	var body := {
		"code": ProgressionManager.export_save_code(),
		"base_revision": _revision if _revision != "" else null,
	}
	var reply := await _ask(HTTPClient.METHOD_PUT, "/v1/account/save", body)
	if reply.status == 200:
		_mark_synced(reply.data, sent)
	elif _error(reply) == "conflict" and reply.data.error.get("current") is Dictionary:
		await _settle(reply.data.error.current)
	elif _error(reply) == "conflict" and _revision != "":
		# The online save is gone, so there is nothing left to clash with
		_revision = ""
		await _upload()
	else:
		_fail(reply)


## Decides what a different online save means for this device.
func _settle(found: Dictionary) -> void:
	var read := SaveTransfer.import_code(str(found.get("code", "")))
	if not read.ok():
		# Made by a newer game, for example. Never write over what cannot be read.
		_become(State.FAILED, read.message())
		return
	var mine := _checksum()
	var theirs := SaveTransfer.checksum(read.data)
	if theirs == mine or theirs in _unanswered:
		# The second is this device's own upload, when its answer got lost on the way
		_mark_synced(found, theirs)
	elif found.revision == _revision:
		# Only this device changed, and sync uploads that the next time it is asked
		_become(State.FAILED, "")
		_timer.start(SAVE_DELAY)
	elif _can_follow(found, mine):
		_apply(found)
	else:
		# Also when the online save was put back to an older one: never undo progress unasked
		online = found
		_become(State.CHOICE, "")


func _apply(found: Dictionary) -> void:
	if not at_a_menu.call():
		# Mid-battle: try again later rather than swap the progress under the player
		_become(State.FAILED, "A newer online save is waiting.")
		_timer.start(SAVE_DELAY)
		return
	var result := ProgressionManager.import_save_code(found.code)
	if not result.ok():
		_become(State.FAILED, result.message())
		return
	_mark_synced(found, _checksum())
	SceneManager.apply_side(ProgressionManager.side())
	var scene := get_tree().current_scene
	if scene and scene.scene_file_path in [SceneManager.TITLE_SCENE, SceneManager.HUB_SCENE]:
		get_tree().change_scene_to_file(SceneManager.launch_scene())


func _mark_synced(found: Dictionary, checksum: String) -> void:
	_revision = found.revision
	_saved_at = int(found.saved_at)
	_synced = checksum
	_unanswered.clear()
	online = {}
	_save_account()
	_become(State.SAVED, "")
	# Progress made while the request was on its way
	if has_changes():
		_timer.start(SAVE_DELAY)


## True when the online save replaces nothing of value here: this device has not changed
## since it last synced, or it is new to the account and nothing was won on it yet. After a
## reset there is nothing won either, but then the player meant to lose the online save.
func _can_follow(found: Dictionary, mine: String) -> bool:
	if _revision != "":
		return mine == _synced and int(found.saved_at) >= _saved_at
	return (
		ProgressionManager.best_wave == 0
		and ProgressionManager.lessons_done.is_empty()
		and ProgressionManager.levels_cleared("light") == 0
		and ProgressionManager.levels_cleared("dark") == 0
	)


func _ask(method: HTTPClient.Method, path: String, body := {}) -> Dictionary:
	_busy = true
	var before := state
	_become(State.BUSY, "")
	var reply: Dictionary = await send.call(method, path, body, _token)
	_busy = false
	state = before
	return reply


func _fail(reply: Dictionary) -> void:
	var error := _error(reply)
	if error == "signed_out":
		sign_out("You were signed out. Sign in again to keep saving online.")
		expired = true
		changed.emit()
		return
	var text := UNREACHABLE
	if error != "" and error != "server_error":
		text = reply.data.error.get("message", UNREACHABLE)
	_become(State.FAILED if signed_in() else State.SIGNED_OUT, text)


func _become(new_state: State, text: String) -> void:
	state = new_state
	message = text
	changed.emit()


func _error(reply: Dictionary) -> String:
	var error: Variant = reply.data.get("error")
	return str(error.get("code", "")) if error is Dictionary else ""


func _list(reply: Dictionary, key: String) -> Array:
	var value: Variant = reply.data.get(key)
	return value if value is Array else []


func _checksum() -> String:
	return SaveTransfer.checksum(ProgressionManager.save_data())


func _at_a_menu() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path in MENUS


func _on_progress_saved() -> void:
	if state != State.CHOICE and has_changes() and _timer.is_stopped():
		_timer.start(SAVE_DELAY)


## One request. Returns {"status", "data"}, with status 0 when there was no answer.
func _send(method: HTTPClient.Method, path: String, body: Dictionary, token: String) -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = 15.0
	# A paused phone draws no frames, and without a thread nothing is sent between frames.
	# The web build has no threads, so there the short SAVE_DELAY has to do.
	request.use_threads = OS.has_feature("threads")
	add_child(request)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if token != "":
		headers.append("Authorization: Bearer " + token)
	var text := "" if body.is_empty() else JSON.stringify(body)
	if request.request(url + path, headers, method, text) != OK:
		request.queue_free()
		return {"status": 0, "data": {}}
	var answer: Array = await request.request_completed
	request.queue_free()
	var json := JSON.new()
	var readable := json.parse((answer[3] as PackedByteArray).get_string_from_utf8()) == OK
	return {"status": answer[1], "data": json.data if readable and json.data is Dictionary else {}}
