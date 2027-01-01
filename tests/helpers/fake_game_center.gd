class_name FakeGameCenter
extends GameCenter

## An iPhone's Game Center that answers when a test says so.

var on_this_device := false
var asked := 0
var cancelled := 0
var _answer := {}


func available() -> bool:
	return on_this_device


func sign_in() -> void:
	asked += 1
	_answer = {}


func cancel() -> void:
	cancelled += 1


func answer() -> Dictionary:
	return _answer


func reply(signature := "good") -> void:
	_answer = {"team_player_id": "T:_1", "signature": signature, "timestamp": 1767300000123}


func refuse(reason: String) -> void:
	_answer = {"error": reason}
