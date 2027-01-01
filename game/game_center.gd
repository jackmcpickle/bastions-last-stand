class_name GameCenter
extends RefCounted

## Game Center on an iPhone. The plugin in `ios/game_center.m` does the work and is only in
## iPhone builds made with GAME_CENTER=1, so `available` is false everywhere else.

const PLUGIN := &"BastionGameCenter"


func available() -> bool:
	return ClassDB.class_exists(PLUGIN)


## Starts signing in, which may show Apple's own login. `answer` has the result later.
func sign_in() -> void:
	ClassDB.class_call_static(PLUGIN, &"sign_in")


## Forgets the login, so Apple's page does not open after the player has moved on.
func cancel() -> void:
	ClassDB.class_call_static(PLUGIN, &"cancel")


## {} until the phone answers. Then the signed identity for the server, or {"error"} with
## "signed_out" or "failed".
func answer() -> Dictionary:
	return read(ClassDB.class_call_static(PLUGIN, &"answer"))


static func read(text: String) -> Dictionary:
	if text == "":
		return {}
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {"error": "failed"}
	var found: Dictionary = json.data
	if found.has("timestamp"):
		# JSON gives a float, and the server checks the signature against the exact number
		found.timestamp = int(found.timestamp)
	return found
