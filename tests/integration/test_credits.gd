extends GutTest

## The credits screen shows the game version and the engine licence, and opens from Settings.

const CREDITS := preload("res://ui/screens/credits.tscn")
const SETTINGS := preload("res://ui/screens/settings.tscn")
const CREDITS_SCRIPT := preload("res://ui/screens/credits.gd")
const VERSION_SETTING := "application/config/version"

var _original_version: Variant
var _went := ""


func before_each() -> void:
	_original_version = ProjectSettings.get_setting(VERSION_SETTING, "")
	_went = ""


func after_each() -> void:
	ProjectSettings.set_setting(VERSION_SETTING, _original_version)


func _open(scene: PackedScene) -> Control:
	var screen: Control = scene.instantiate()
	screen.navigate = func(path: String) -> void: _went = path
	add_child_autofree(screen)
	return screen


func _text(screen: Control, node_name: String) -> String:
	return (screen.get_node(node_name) as Control).get("text")


func test_credits_show_the_release_version_when_the_build_has_one() -> void:
	ProjectSettings.set_setting(VERSION_SETTING, "0.24.2")

	var screen := _open(CREDITS)

	assert_eq(_text(screen, "Version"), "Version 0.24.2")


func test_credits_say_development_build_without_a_version() -> void:
	ProjectSettings.set_setting(VERSION_SETTING, "")

	var screen := _open(CREDITS)

	assert_eq(_text(screen, "Version"), "Development build")


func test_credits_show_the_godot_engine_licence() -> void:
	var screen := _open(CREDITS)

	var licence := _text(screen, "Licence")

	assert_string_contains(licence, "Copyright (c) 2014-present Godot Engine contributors")
	assert_string_contains(licence, "Permission is hereby granted")


func test_credits_licence_keeps_every_word_and_joins_each_paragraph() -> void:
	var original := Engine.get_license_text()

	var licence: String = CREDITS_SCRIPT.licence_text()

	var godot := licence.get_slice("Third-party components in Godot Engine", 0)
	godot = godot.trim_prefix("Godot Engine\n\n").strip_edges()
	assert_eq(_words(godot), _words(original))
	for paragraph in godot.split("\n\n"):
		assert_false(paragraph.contains("\n"), "each paragraph is one line")


func _words(text: String) -> PackedStringArray:
	return text.replace("\n", " ").split(" ", false)


func test_credits_name_the_engine_version() -> void:
	var info := Engine.get_version_info()

	var screen := _open(CREDITS)

	assert_eq(_text(screen, "Engine"), "Godot Engine %d.%d" % [info.major, info.minor])


func test_credits_licences_list_the_engines_third_party_components() -> void:
	var licence: String = CREDITS_SCRIPT.licence_text()

	for component: Dictionary in Engine.get_copyright_info():
		assert_string_contains(licence, component.name)
	for licence_name: String in Engine.get_license_info():
		assert_string_contains(licence, "Licence: " + licence_name)


func test_settings_credits_button_opens_the_credits_over_settings() -> void:
	var settings := _open(SETTINGS)

	(settings.get_node("Credits") as Button).pressed.emit()

	assert_true(settings.has_node("CreditsScreen"))
	assert_eq(_went, "", "Settings stays open underneath")


func test_credits_hide_the_settings_controls_so_keyboard_focus_stays_in_the_credits() -> void:
	var settings := _open(SETTINGS)

	var credits: Control = settings.credits()

	assert_false((settings.get_node("ImportBox") as Control).visible)
	assert_false((settings.get_node("Credits") as Control).visible)
	assert_true(credits.visible)
	(credits.get_node("Back") as Button).pressed.emit()
	assert_true((settings.get_node("ImportBox") as Control).visible, "shown again on close")


func test_closing_credits_keeps_the_settings_screen_as_it_was() -> void:
	var settings := _open(SETTINGS)
	(settings.get_node("ImportBox") as TextEdit).text = "BLS1:pasted"
	var credits: Control = settings.credits()

	(credits.get_node("Back") as Button).pressed.emit()
	await wait_process_frames(1)

	assert_false(settings.has_node("CreditsScreen"))
	assert_eq((settings.get_node("ImportBox") as TextEdit).text, "BLS1:pasted")
	assert_eq(_went, "")


func test_credits_on_their_own_go_back_to_settings() -> void:
	var screen := _open(CREDITS)

	(screen.get_node("Back") as Button).pressed.emit()

	assert_eq(_went, "res://ui/screens/settings.tscn")
