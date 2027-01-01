class_name AccountPanel
extends VBoxContainer

## The Account tab of Settings: sign in with a browser page and a typed code, see whether
## the progress is stored online, and pick a save when two devices clash. It only asks and
## shows; CloudSave holds the rules.

const WIDE := Rect2(340, 176, 600, 520)
const TALL := Rect2(48, 250, 664, 1080)
const GOLD := Color("ffd585")
const WHITE := Color("fff4de")
const WARN := Color("ff9b85")
const NAMES := {
	"apple": "Apple", "google": "Google", "game_center": "Game Center", "play_games": "Play Games"
}

var _tall := false
var _deleting := false


func _ready() -> void:
	name = "Account"
	add_theme_constant_override("separation", 12)
	CloudSave.changed.connect(rebuild)
	layout(_tall)


func layout(tall: bool) -> void:
	_tall = tall
	rebuild()


func rebuild() -> void:
	var typed := _typed()
	var focused := ""
	for child: Control in get_children():
		if child.has_focus():
			focused = child.name
		remove_child(child)
		child.queue_free()
	if CloudSave.state == CloudSave.State.CHOICE:
		_build_choice()
	elif CloudSave.waiting_for == CloudSave.GAME_CENTER:
		_build_game_center()
	elif CloudSave.waiting_for != "":
		_build_code(typed)
	elif CloudSave.signed_in():
		_build_signed_in()
	else:
		_build_signed_out()
	if CloudSave.message != "":
		_text("Status", CloudSave.message, 17, WARN)
	if focused != "" and has_node(focused):
		(get_node(focused) as Control).grab_focus()
	# Wrapped text asks for too much height until it knows its width, and a container
	# never shrinks back by itself
	_fit.call_deferred()


func _fit() -> void:
	var box := TALL if _tall else WIDE
	position = box.position
	size = box.size


func _build_signed_out() -> void:
	_text("Title", "Keep your progress online", 26, GOLD)
	_text(
		"About",
		"Sign in to play on from any device. We only get an account number: no name or email.",
		17,
		WHITE
	)
	for provider in CloudSave.offered:
		_button("SignIn_" + provider, "Sign in with %s" % NAMES[provider], GOLD).pressed.connect(
			CloudSave.begin_login.bind(provider)
		)


func _build_code(typed: String) -> void:
	_text("Title", "Finish in your browser", 26, GOLD)
	_text(
		"About",
		(
			"Sign in with %s on the page that opened, then type the code it shows here."
			% NAMES[CloudSave.waiting_for]
		),
		17,
		WHITE
	)
	var code := LineEdit.new()
	code.name = "Code"
	code.text = typed
	code.caret_column = typed.length()
	code.placeholder_text = "ABCD-2345"
	code.max_length = 16
	code.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code.custom_minimum_size.y = _row_height()
	code.add_theme_font_size_override("font_size", 28)
	code.text_submitted.connect(CloudSave.finish_login)
	add_child(code)
	_button("Finish", "Finish signing in", GOLD).pressed.connect(
		func() -> void: CloudSave.finish_login(code.text)
	)
	_button("OpenAgain", "Open the page again", FactionCard.MUTED).pressed.connect(
		CloudSave.begin_login.bind(CloudSave.waiting_for)
	)
	_button("CancelLogin", "Cancel", FactionCard.MUTED).pressed.connect(CloudSave.cancel_login)


func _build_game_center() -> void:
	_text("Title", "Signing in with Game Center", 26, GOLD)
	_text("About", "If Apple asks you to sign in, follow the steps on your screen.", 17, WHITE)
	var cancel := _button("CancelLogin", "Cancel", FactionCard.MUTED)
	cancel.pressed.connect(CloudSave.cancel_login)


func _build_signed_in() -> void:
	var names: Array = CloudSave.linked.map(func(each: String) -> String: return NAMES[each])
	_text("Title", "Signed in with %s" % " and ".join(names), 26, GOLD)
	_text("About", _save_text(), 17, WHITE)
	if CloudSave.linked == [CloudSave.GAME_CENTER] and CloudSave.offered.size() > 1:
		_text("Elsewhere", "Add another sign-in to play on from a computer or the web.", 17, WHITE)
	_button("Sync", "Save online now", GOLD).pressed.connect(CloudSave.sync)
	for provider in CloudSave.offered:
		if provider not in CloudSave.linked:
			_button("Link_" + provider, "Add %s sign-in" % NAMES[provider], GOLD).pressed.connect(
				CloudSave.begin_login.bind(provider)
			)
	_button("SignOut", "Sign out", FactionCard.MUTED).pressed.connect(CloudSave.sign_out.bind(""))
	var caption := "Press again to delete it" if _deleting else "Delete account and online save"
	_button("Delete", caption, WARN).pressed.connect(_on_delete_pressed)


func _build_choice() -> void:
	_text("Title", "Which progress do you want?", 26, GOLD)
	_text(
		"About",
		"This device and another one both moved on. The one you do not pick is replaced.",
		17,
		WHITE
	)
	var here := SaveTransfer.import_code(ProgressionManager.export_save_code())
	_text("Here", "This device\n" + SaveSummary.of(here), 18, GOLD)
	_button("KeepHere", "Keep this device's progress", GOLD).pressed.connect(
		CloudSave.keep_this_device
	)
	var there := SaveTransfer.import_code(CloudSave.online.code)
	_text("There", "Online save\n" + SaveSummary.of(there), 18, GOLD)
	_button("UseOnline", "Use the online save", GOLD).pressed.connect(CloudSave.use_online)


func _save_text() -> String:
	if CloudSave.state == CloudSave.State.BUSY:
		return "Saving online..."
	if CloudSave.has_changes():
		return "Your latest progress is on this device and will be saved online soon."
	return "Your progress is saved online."


## What is in the code box, so a redraw does not lose it.
func _typed() -> String:
	return (get_node("Code") as LineEdit).text if has_node("Code") else ""


func _row_height() -> float:
	return 76.0 if _tall else 52.0


func _text(node_name: String, text: String, px: int, color: Color) -> void:
	var made := TalentRow.label(node_name, Rect2(), maxi(px, 20) if _tall else px, color)
	made.text = text
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.size.x = TALL.size.x if _tall else WIDE.size.x
	made.custom_minimum_size.x = made.size.x
	add_child(made)


func _button(node_name: String, caption: String, edge: Color) -> Button:
	var made := TalentRow.button(caption, Rect2(), edge, 20)
	made.name = node_name
	made.custom_minimum_size.y = _row_height()
	made.disabled = CloudSave.state == CloudSave.State.BUSY
	add_child(made)
	return made


## Deleting cannot be undone, so it takes a second press.
func _on_delete_pressed() -> void:
	if _deleting:
		_deleting = false
		CloudSave.delete_account()
		return
	_deleting = true
	rebuild()
