extends Control

## Settings opened from the hub, in two tabs. Account signs in to keep the progress online;
## a build without a server has no tabs and shows only the other one. Manual save exports
## the progress as a save code to copy, keep in a file or download, and imports a code after
## a confirmation.
## Reset game wipes all progress after a second, red confirmation and returns to the title.
## The rules live in SaveTransfer and ProgressionManager; this screen only asks and shows.

const MAIN_HUB_SCENE := "res://ui/screens/main_hub.tscn"
const CREDITS := preload("res://ui/screens/credits.tscn")
const GOLD := Color("ffd585")
const WHITE := Color("fff4de")
const MUTED := FactionCard.MUTED
const WARN := Color("ff9b85")
## Edge and fills of the buttons that wipe progress
const DANGER := Color("ff5a4a")
const DANGER_FILL := Color("5a1f22")
const DANGER_HOVER := Color("7c2a2a")
const FILE_NAME := "bastions-last-stand-save.txt"
const LEFT := 48
const RIGHT := 652
const COLUMN_WIDTH := 580
## Portrait places of the controls that move, in the 760 x 1360 tall canvas
const TALL_RECTS := {
	"Header": Rect2(24, 12, 712, 120),
	"Back": Rect2(44, 34, 148, 76),
	"Title": Rect2(212, 30, 300, 44),
	"Version": Rect2(212, 80, 320, 30),
	"Credits": Rect2(540, 34, 176, 76),
	"Form": Rect2(24, 144, 712, 1204),
	"Heading": Rect2(48, 156, 400, 36),
	"AccountTab": Rect2(48, 156, 324, 64),
	"ManualTab": Rect2(388, 156, 324, 64),
	"About": Rect2(48, 226, 664, 56),
	"ExportHeading": Rect2(48, 286, 300, 32),
	"Export": Rect2(48, 320, 300, 76),
	"ExportBox": Rect2(48, 404, 664, 180),
	"Copy": Rect2(48, 594, 200, 76),
	"SaveFile": Rect2(260, 594, 240, 76),
	"Download": Rect2(260, 594, 240, 76),
	"ExportStatus": Rect2(48, 678, 664, 60),
	"ImportHeading": Rect2(48, 754, 300, 32),
	"ImportNote": Rect2(48, 790, 664, 44),
	"ImportBox": Rect2(48, 842, 664, 200),
	"Import": Rect2(48, 1052, 200, 76),
	"LoadFile": Rect2(260, 1052, 260, 76),
	"ImportStatus": Rect2(48, 1136, 664, 84),
	"ResetHeading": Rect2(48, 1232, 400, 32),
	"ResetNote": Rect2(48, 1268, 420, 64),
	"ResetGame": Rect2(488, 1244, 224, 76),
}

## Tests set this to see where the screen goes without changing scene.
var navigate := Callable()
## Tests set this to catch copied text; otherwise the system clipboard is used.
var clipboard := Callable()
## The code waiting for the player's confirmation, or "".
var pending := ""
var _export_box: TextEdit
var _import_box: TextEdit
var _export_status: Label
var _import_status: Label
var _copy: Button
var _keep_export: Button
var _confirm: ColorRect
var _summary: Label
var _reset_game: Button
var _reset_note: Label
var _reset_confirm: ColorRect
## The Account tab, or null in a build without a server
var _account: AccountPanel
## Tab button -> whether it shows the Account tab
var _tabs := {}
## The controls of the Manual save tab
var _manual: Array[Node] = []
var _portrait := false
var _leaving := false


func _ready() -> void:
	ValleyBackdrop.behind(self, ProgressionManager.side(), 0.5)
	_build_header()
	var panel := Panel.new()
	panel.name = "Form"
	panel.position = Vector2(24, 104)
	panel.size = Vector2(1232, 604)
	panel.add_theme_stylebox_override("panel", FactionCard.panel_style(GOLD))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var about := _label("About", Rect2(LEFT, 162, 1180, 24), 16, MUTED)
	# Wraps only in the narrow portrait column
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.text = (
		"Your progress fits in one save code. Copy it, email it or keep it in a file, "
		+ "then import it here on any device."
	)
	_build_export()
	_build_import()
	_build_reset()
	_build_tabs()
	_build_confirmation()
	_build_reset_confirmation()
	PortraitLayout.bind(self, _layout)


## Tall stacks Import under Export in one column with larger text and buttons.
func _layout(tall: bool) -> void:
	_portrait = tall
	for child in get_children():
		if not child is Control or child in [_confirm, _reset_confirm]:
			continue
		if child.name == "CreditsScreen" or child == _account:
			continue
		var box := PortraitLayout.wide_rect(child)
		if tall and TALL_RECTS.has(child.name):
			box = TALL_RECTS[child.name]
		child.position = box.position
		child.size = box.size
		if child is Button or child is Label or child is TextEdit:
			if not child.has_meta("base_px"):
				child.set_meta("base_px", child.get_theme_font_size("font_size"))
			var px: int = child.get_meta("base_px")
			child.add_theme_font_size_override("font_size", maxi(px, 20) if tall else px)
	if _account:
		_account.layout(tall)
	PortraitLayout.modal(_confirm, tall, 0.92)
	PortraitLayout.modal(_reset_confirm, tall, 0.92)
	if has_node("CreditsScreen"):
		get_node("CreditsScreen").layout(tall)
	queue_redraw()


## Shows the current progress as a save code.
func export_code() -> void:
	_export_box.text = ProgressionManager.export_save_code()
	_copy.disabled = false
	_keep_export.disabled = false
	_export_status.text = "Copy this code and keep it somewhere safe."


func copy_code() -> void:
	if _export_box.text == "":
		return
	if clipboard.is_valid():
		clipboard.call(_export_box.text)
	else:
		DisplayServer.clipboard_set(_export_box.text)
	_export_status.text = "Copied to the clipboard."


## Checks the pasted code and asks before anything is replaced.
func ask_import() -> void:
	if _leaving:
		return
	var code := _import_box.text
	var result := SaveTransfer.import_code(code)
	if not result.ok():
		_show_import_status(result.message(), true)
		return
	pending = code
	_summary.text = SaveSummary.of(result)
	_confirm.get_node("Warning").text = import_warning(result)
	_import_status.text = ""
	_confirm.show()
	_confirm.get_node("Keep").grab_focus()


func cancel_import() -> void:
	pending = ""
	if _confirm.visible:
		_confirm.hide()
		_import_box.grab_focus()


## Replaces the progress with the confirmed code, then follows its side.
func confirm_import() -> void:
	if not _confirm.visible or pending == "":
		return
	_confirm.hide()
	var result := ProgressionManager.import_save_code(pending)
	pending = ""
	if not result.ok():
		_show_import_status(result.message(), true)
		return
	SceneManager.apply_side(ProgressionManager.side())
	queue_redraw()
	_import_box.text = ""
	_export_box.text = ""
	_copy.disabled = true
	_keep_export.disabled = true
	_show_import_status("Progress imported. Your previous save was kept as a backup.", false)


## Asks before anything is wiped. Cancel has the focus, so Enter does not reset.
func ask_reset() -> void:
	if _leaving:
		return
	_reset_confirm.get_node("Online").visible = CloudSave.signed_in()
	_reset_confirm.show()
	_reset_confirm.get_node("Cancel").grab_focus()


func cancel_reset() -> void:
	if _reset_confirm.visible:
		_reset_confirm.hide()
		_reset_game.grab_focus()


## Wipes the progress and returns to the title, where the player picks a side again.
func confirm_reset() -> void:
	if _leaving or not _reset_confirm.visible:
		return
	_reset_confirm.hide()
	if not ProgressionManager.reset_progress():
		_reset_note.text = "The reset could not be saved, so nothing was changed."
		_reset_note.add_theme_color_override("font_color", WARN)
		_reset_game.grab_focus()
		return
	_leaving = true
	SceneManager.apply_side(ProgressionManager.side())
	SceneManager.go_to(SceneManager.TITLE_SCENE, navigate)


## What importing `result` replaces. A code from before both campaigns holds one side.
static func import_warning(result: SaveImportResult) -> String:
	var side := result.side() if result.side() != "" else ProgressionManager.side()
	if result.whole_save or side == "":
		return "This replaces your progress on both sides. A backup copy is kept."
	var title: String = FactionCard.SIDES[side].title
	return "This replaces only %s's progress. A backup copy is kept." % title


## Shows the Account tab or the Manual save tab. The header and the form belong to both.
func show_tab(account: bool) -> void:
	for child: Node in _manual:
		child.visible = not account
	_account.visible = account
	for tab: Button in _tabs:
		var edge := GOLD if _tabs[tab] == account else Color("3a4160")
		tab.add_theme_stylebox_override("normal", RuneBox.button(Color("303655"), edge))


## Opens the credits over this screen, so save codes and status text are still here
## when they close.
func credits() -> Control:
	# Hidden controls cannot take keyboard focus, so Tab stays inside the credits
	var hidden: Array[CanvasItem] = []
	for child in get_children():
		if child is CanvasItem and child.visible:
			child.hide()
			hidden.append(child)
	var screen: Control = CREDITS.instantiate()
	screen.name = "CreditsScreen"
	screen.closed.connect(_on_credits_closed.bind(screen, hidden))
	add_child(screen)
	screen.layout(_portrait)
	return screen


func back() -> void:
	if _leaving:
		return
	_leaving = true
	SceneManager.go_to(MAIN_HUB_SCENE, navigate)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or has_node("CreditsScreen"):
		return
	if _reset_confirm.visible:
		cancel_reset()
	elif _confirm.visible:
		cancel_import()
	else:
		back()


func _build_header() -> void:
	var panel := Panel.new()
	panel.name = "Header"
	panel.position = Vector2(24, 12)
	panel.size = Vector2(1232, 84)
	panel.add_theme_stylebox_override("panel", FactionCard.panel_style(GOLD))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var leave := _button("Back", Rect2(40, 30, 116, 48), _on_back_pressed)
	leave.tooltip_text = "Return to the level list (Esc)"
	leave.grab_focus()
	_label("Title", Rect2(180, 34, 400, 40), 30, GOLD).text = "Settings"
	var credits_button := _button("Credits", Rect2(640, 30, 150, 48), _on_credits_pressed)
	credits_button.tooltip_text = "Version, engine and licences"
	var version := _label("Version", Rect2(820, 44, 412, 24), 15, MUTED)
	version.text = (
		"Save version %d  •  Game %s" % [SaveMigration.VERSION, SaveTransfer.game_version()]
	)
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _build_export() -> void:
	_label("ExportHeading", Rect2(LEFT, 192, 300, 30), 20, WHITE).text = "Export"
	_button("Show save code", Rect2(LEFT, 228, 260, 48), _on_export_pressed).name = "Export"
	_export_box = _text_box("ExportBox", LEFT, "Press Show save code to see your code.")
	_export_box.editable = false
	_copy = _button("Copy", Rect2(LEFT, 494, 180, 48), _on_copy_pressed)
	_copy.disabled = true
	if OS.has_feature("web"):
		_keep_export = _button("Download", Rect2(LEFT + 192, 494, 200, 48), _on_download_pressed)
	else:
		_keep_export = _button("Save to file", Rect2(LEFT + 192, 494, 200, 48), _on_save_pressed)
		_keep_export.name = "SaveFile"
	_keep_export.disabled = true
	_export_status = _status("ExportStatus", LEFT)


func _build_import() -> void:
	_label("ImportHeading", Rect2(RIGHT, 192, 300, 30), 20, WHITE).text = "Import"
	var note := _label("ImportNote", Rect2(RIGHT, 228, COLUMN_WIDTH, 48), 15, MUTED)
	note.text = "Importing replaces your current progress. You confirm first."
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_import_box = _text_box("ImportBox", RIGHT, "Paste a save code here.")
	_button("Import", Rect2(RIGHT, 494, 180, 48), _on_import_pressed).name = "Import"
	if not OS.has_feature("web"):
		var load_button := _button(
			"Load from file", Rect2(RIGHT + 192, 494, 220, 48), _on_load_pressed
		)
		load_button.name = "LoadFile"
	_import_status = _status("ImportStatus", RIGHT)


func _build_reset() -> void:
	_label("ResetHeading", Rect2(LEFT, 624, 300, 30), 20, WARN).text = "Reset game"
	_reset_note = _label("ResetNote", Rect2(LEFT, 656, 900, 44), 15, MUTED)
	_reset_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reset_note.text = "Wipes all progress, your side, talents and stars. Settings are kept."
	_reset_game = _danger(_button("Reset game", Rect2(1012, 632, 220, 60), _on_reset_game_pressed))
	_reset_game.name = "ResetGame"
	_reset_game.tooltip_text = "Start over from the title. You confirm first."


## Everything built after the header and the form so far is the Manual save tab.
func _build_tabs() -> void:
	if not CloudSave.enabled():
		_label("Heading", Rect2(LEFT, 118, 400, 32), 24, GOLD).text = "Save data"
		return
	_manual = get_children().slice(get_node("Form").get_index() + 1)
	_account = AccountPanel.new()
	add_child(_account)
	var account := _button("Account", Rect2(LEFT, 112, 220, 46), show_tab.bind(true))
	account.name = "AccountTab"
	_tabs[account] = true
	var manual := _button("Manual save", Rect2(LEFT + 232, 112, 220, 46), show_tab.bind(false))
	manual.name = "ManualTab"
	_tabs[manual] = false
	show_tab(true)
	CloudSave.refresh_logins()


func _build_confirmation() -> void:
	_confirm = ColorRect.new()
	_confirm.name = "Confirm"
	_confirm.color = Color(0.03, 0.04, 0.1, 0.82)
	_confirm.size = Vector2(1280, 720)
	_confirm.hide()
	add_child(_confirm)
	var panel := Panel.new()
	panel.position = Vector2(250, 186)
	panel.size = Vector2(780, 348)
	panel.add_theme_stylebox_override("panel", FactionCard.panel_style(GOLD))
	_confirm.add_child(panel)
	var question := TalentRow.label("Question", Rect2(250, 214, 780, 44), 32, WHITE)
	question.text = "Import this save?"
	var warning := TalentRow.label("Warning", Rect2(250, 270, 780, 28), 19, WARN)
	warning.text = "This replaces your current progress. A backup copy is kept."
	_summary = TalentRow.label("Summary", Rect2(250, 310, 780, 64), 21, GOLD)
	for made: Label in [question, warning, _summary]:
		made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_confirm.add_child(made)
	var keep := TalentRow.button("Keep my progress", Rect2(290, 420, 330, 80), MUTED, 22)
	keep.name = "Keep"
	keep.pressed.connect(_on_keep_pressed)
	_confirm.add_child(keep)
	var replace := TalentRow.button("Replace progress", Rect2(660, 420, 330, 80), GOLD, 22)
	replace.name = "Replace"
	replace.pressed.connect(_on_replace_pressed)
	_confirm.add_child(replace)
	_trap_focus(keep, replace)


## The second step of Reset game: says what is wiped and what is kept. The red button sits
## away from where Reset game was, and Cancel is the default.
func _build_reset_confirmation() -> void:
	_reset_confirm = ColorRect.new()
	_reset_confirm.name = "ResetConfirm"
	_reset_confirm.color = Color(0.03, 0.04, 0.1, 0.86)
	_reset_confirm.size = Vector2(1280, 720)
	_reset_confirm.hide()
	add_child(_reset_confirm)
	var panel := Panel.new()
	panel.position = Vector2(250, 150)
	panel.size = Vector2(780, 420)
	panel.add_theme_stylebox_override("panel", FactionCard.panel_style(DANGER))
	_reset_confirm.add_child(panel)
	var question := TalentRow.label("Question", Rect2(290, 172, 700, 44), 32, WHITE)
	question.text = "Reset the game?"
	var wiped := TalentRow.label("Wiped", Rect2(290, 228, 700, 84), 19, WARN)
	wiped.text = (
		"This deletes the progress of both campaigns: cleared levels and stars, talents, "
		+ "gold, the codex, your best endless wave and your active side. "
		+ "You choose a side again at the title."
	)
	var kept := TalentRow.label("Kept", Rect2(290, 320, 700, 84), 19, GOLD)
	kept.text = (
		"Settings such as audio volume and game speed are kept. This cannot be undone, "
		+ "so export a save code first if you may want this progress back."
	)
	var also := TalentRow.label("Online", Rect2(290, 412, 700, 32), 19, WARN)
	also.text = "You are signed in, so your online save is reset too."
	for made: Label in [question, wiped, kept, also]:
		made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_reset_confirm.add_child(made)
	var cancel := TalentRow.button("Cancel", Rect2(290, 460, 330, 80), MUTED, 22)
	cancel.name = "Cancel"
	cancel.pressed.connect(_on_reset_cancel_pressed)
	_reset_confirm.add_child(cancel)
	var wipe := _danger(TalentRow.button("Reset everything", Rect2(660, 460, 330, 80), DANGER, 22))
	wipe.name = "ResetEverything"
	wipe.pressed.connect(_on_reset_everything_pressed)
	_reset_confirm.add_child(wipe)
	_trap_focus(cancel, wipe)


## The dim blocks clicks but not focus, so keys may only move between these two buttons.
func _trap_focus(first: Button, second: Button) -> void:
	for pair: Array in [[first, second], [second, first]]:
		var other: NodePath = pair[0].get_path_to(pair[1])
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			pair[0].set_focus_neighbor(side, other)
		pair[0].focus_next = other
		pair[0].focus_previous = other


## Red fill and edge for a button that wipes progress.
func _danger(button: Button) -> Button:
	for state: String in ["normal", "hover", "pressed"]:
		var fill := DANGER_FILL if state == "normal" else DANGER_HOVER
		button.add_theme_stylebox_override(state, RuneBox.button(fill, DANGER))
	return button


func _show_import_status(text: String, is_error: bool) -> void:
	_import_status.text = text
	_import_status.add_theme_color_override("font_color", WARN if is_error else GOLD)


func _open_file_dialog(mode: FileDialog.FileMode, action: Callable) -> void:
	var dialog := FileDialog.new()
	dialog.file_mode = mode
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.use_native_dialog = true
	dialog.filters = PackedStringArray(["*.txt ; Save code"])
	dialog.current_file = FILE_NAME
	dialog.file_selected.connect(action)
	dialog.file_selected.connect(dialog.queue_free.unbind(1))
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered_clamped(Vector2i(900, 600))


func _save_file(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		_export_status.text = "Could not save the file. Copy the code instead."
		return
	file.store_string(_export_box.text + "\n")
	file.close()
	_export_status.text = "Saved to %s" % path.get_file()


func _load_file(path: String) -> void:
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		_show_import_status("Could not read that file.", true)
		return
	_import_box.text = text.strip_edges()
	ask_import()


func _on_credits_pressed() -> void:
	credits()


func _on_credits_closed(screen: Control, hidden: Array[CanvasItem]) -> void:
	screen.queue_free()
	for child in hidden:
		child.show()
	(get_node("Credits") as Button).grab_focus()


func _on_back_pressed() -> void:
	back()


func _on_export_pressed() -> void:
	export_code()


func _on_copy_pressed() -> void:
	copy_code()


func _on_save_pressed() -> void:
	if _export_box.text != "":
		_open_file_dialog(FileDialog.FILE_MODE_SAVE_FILE, _save_file)


func _on_download_pressed() -> void:
	if _export_box.text == "":
		return
	JavaScriptBridge.download_buffer(_export_box.text.to_utf8_buffer(), FILE_NAME, "text/plain")
	_export_status.text = "Downloaded %s" % FILE_NAME


func _on_import_pressed() -> void:
	ask_import()


func _on_load_pressed() -> void:
	_open_file_dialog(FileDialog.FILE_MODE_OPEN_FILE, _load_file)


func _on_keep_pressed() -> void:
	cancel_import()


func _on_replace_pressed() -> void:
	confirm_import()


func _on_reset_game_pressed() -> void:
	ask_reset()


func _on_reset_cancel_pressed() -> void:
	cancel_reset()


func _on_reset_everything_pressed() -> void:
	confirm_reset()


func _button(caption: String, rect: Rect2, action: Callable) -> Button:
	var made := TalentRow.button(caption, rect, GOLD)
	made.name = caption
	made.pressed.connect(action)
	add_child(made)
	return made


func _label(node_name: String, rect: Rect2, px: int, color: Color) -> Label:
	var made := TalentRow.label(node_name, rect, px, color)
	add_child(made)
	return made


func _status(node_name: String, x: int) -> Label:
	var made := _label(node_name, Rect2(x, 548, COLUMN_WIDTH, 68), 16, GOLD)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return made


func _text_box(node_name: String, x: int, hint: String) -> TextEdit:
	var box := TextEdit.new()
	box.name = node_name
	box.position = Vector2(x, 288)
	box.size = Vector2(COLUMN_WIDTH, 196)
	box.placeholder_text = hint
	box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	box.add_theme_font_size_override("font_size", 15)
	for color_name: String in ["font_color", "font_readonly_color"]:
		box.add_theme_color_override(color_name, WHITE)
	box.add_theme_color_override("font_placeholder_color", MUTED)
	for state: String in ["normal", "focus", "read_only"]:
		var edge := GOLD if state == "focus" else Color("3a4160")
		var style := RuneBox.button(Color("0e1226"), edge, 0)
		style.set_content_margin_all(10)
		box.add_theme_stylebox_override(state, style)
	add_child(box)
	return box
