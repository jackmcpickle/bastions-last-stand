extends Control

## Settings opened from the hub. Holds the Save data section: export the progress as a
## save code to copy, keep in a file or download, and import a code after a confirmation.
## The rules live in SaveTransfer and ProgressionManager; this screen only asks and shows.

const MAIN_HUB_SCENE := "res://ui/screens/main_hub.tscn"
const CREDITS := preload("res://ui/screens/credits.tscn")
const GOLD := Color("ffd585")
const WHITE := Color("fff4de")
const SHADOW := Color("14182f")
const MUTED := FactionCard.MUTED
const WARN := Color("ff9b85")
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
	"About": Rect2(48, 194, 664, 60),
	"ExportHeading": Rect2(48, 262, 300, 32),
	"Export": Rect2(48, 298, 300, 76),
	"ExportBox": Rect2(48, 384, 664, 200),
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
var _portrait := false
var _leaving := false


func _ready() -> void:
	_build_header()
	var panel := Panel.new()
	panel.name = "Form"
	panel.position = Vector2(24, 104)
	panel.size = Vector2(1232, 604)
	panel.add_theme_stylebox_override("panel", FactionCard.panel_style(GOLD))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	_label("Heading", Rect2(LEFT, 118, 400, 32), 24, GOLD).text = "Save data"
	var about := _label("About", Rect2(LEFT, 152, 1180, 24), 16, MUTED)
	# Wraps only in the narrow portrait column
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.text = (
		"Your progress fits in one save code. Copy it, email it or keep it in a file, "
		+ "then import it here on any device."
	)
	_build_export()
	_build_import()
	_build_confirmation()
	PortraitLayout.bind(self, _layout)


## Tall stacks Import under Export in one column with larger text and buttons.
func _layout(tall: bool) -> void:
	_portrait = tall
	for child in get_children():
		if not child is Control or child == _confirm or child.name == "CreditsScreen":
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
	PortraitLayout.modal(_confirm, tall, 0.92)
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
	_summary.text = summary(result)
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


## "The Shadow Covenant  •  2 levels cleared  •  5 talent points" for a checked code.
static func summary(result: SaveImportResult) -> String:
	var side := result.side()
	var side_name: String = FactionCard.SIDES[side].title if side != "" else "No side chosen"
	var levels := result.levels_cleared()
	var points := result.talent_points()
	return (
		"%s  •  %d level%s cleared  •  %d talent point%s"
		% [side_name, levels, "" if levels == 1 else "s", points, "" if points == 1 else "s"]
	)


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
	if navigate.is_valid():
		navigate.call(MAIN_HUB_SCENE)
	else:
		get_tree().change_scene_to_file(MAIN_HUB_SCENE)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or has_node("CreditsScreen"):
		return
	if _confirm.visible:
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
	_copy = _button("Copy", Rect2(LEFT, 554, 180, 48), _on_copy_pressed)
	_copy.disabled = true
	if OS.has_feature("web"):
		_keep_export = _button("Download", Rect2(LEFT + 192, 554, 200, 48), _on_download_pressed)
	else:
		_keep_export = _button("Save to file", Rect2(LEFT + 192, 554, 200, 48), _on_save_pressed)
		_keep_export.name = "SaveFile"
	_keep_export.disabled = true
	_export_status = _status("ExportStatus", LEFT)


func _build_import() -> void:
	_label("ImportHeading", Rect2(RIGHT, 192, 300, 30), 20, WHITE).text = "Import"
	var note := _label("ImportNote", Rect2(RIGHT, 228, COLUMN_WIDTH, 48), 15, MUTED)
	note.text = "Importing replaces your current progress. You confirm first."
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_import_box = _text_box("ImportBox", RIGHT, "Paste a save code here.")
	_button("Import", Rect2(RIGHT, 554, 180, 48), _on_import_pressed).name = "Import"
	if not OS.has_feature("web"):
		var load_button := _button(
			"Load from file", Rect2(RIGHT + 192, 554, 220, 48), _on_load_pressed
		)
		load_button.name = "LoadFile"
	_import_status = _status("ImportStatus", RIGHT)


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
	_summary = TalentRow.label("Summary", Rect2(250, 316, 780, 32), 21, GOLD)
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
	# The dim blocks clicks but not focus, so keys may only move between these two
	for pair: Array in [[keep, replace], [replace, keep]]:
		var other: NodePath = pair[0].get_path_to(pair[1])
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			pair[0].set_focus_neighbor(side, other)
		pair[0].focus_next = other
		pair[0].focus_previous = other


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
	var made := _label(node_name, Rect2(x, 612, COLUMN_WIDTH, 84), 16, GOLD)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return made


func _text_box(node_name: String, x: int, hint: String) -> TextEdit:
	var box := TextEdit.new()
	box.name = node_name
	box.position = Vector2(x, 288)
	box.size = Vector2(COLUMN_WIDTH, 254)
	box.placeholder_text = hint
	box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	box.add_theme_font_size_override("font_size", 15)
	for color_name: String in ["font_color", "font_readonly_color"]:
		box.add_theme_color_override(color_name, WHITE)
	box.add_theme_color_override("font_placeholder_color", MUTED)
	for state: String in ["normal", "focus", "read_only"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("0e1226")
		style.set_border_width_all(2)
		style.border_color = GOLD if state == "focus" else Color("3a4160")
		style.set_content_margin_all(10)
		box.add_theme_stylebox_override(state, style)
	add_child(box)
	return box


func _draw() -> void:
	draw_texture_rect(ValleyArt.sky(ProgressionManager.side()), Rect2(Vector2.ZERO, size), false)
	draw_rect(Rect2(Vector2.ZERO, size), Color(SHADOW, 0.6))
