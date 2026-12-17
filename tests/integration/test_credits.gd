extends GutTest

## The credits screen shows the game version and the engine licence, and opens from Settings.

const CREDITS := preload("res://ui/screens/credits.tscn")
const SETTINGS := preload("res://ui/screens/settings.tscn")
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

	var joined: String = load("res://ui/screens/credits.gd").licence_text()

	assert_eq(_words(joined), _words(original))
	for paragraph in joined.split("\n\n"):
		assert_false(paragraph.contains("\n"), "each paragraph is one line")


func _words(text: String) -> PackedStringArray:
	return text.replace("\n", " ").split(" ", false)


func test_credits_name_the_engine_version() -> void:
	var info := Engine.get_version_info()

	var screen := _open(CREDITS)

	assert_eq(_text(screen, "Engine"), "Godot Engine %d.%d" % [info.major, info.minor])


func test_settings_credits_button_opens_the_credits() -> void:
	var settings := _open(SETTINGS)

	(settings.get_node("Credits") as Button).pressed.emit()

	assert_eq(_went, "res://ui/screens/credits.tscn")


func test_credits_back_returns_to_settings() -> void:
	var screen := _open(CREDITS)

	(screen.get_node("Back") as Button).pressed.emit()

	assert_eq(_went, "res://ui/screens/settings.tscn")
