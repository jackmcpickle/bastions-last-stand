extends Node

## Scene transition and faction state management

signal faction_selected(faction: Faction)
signal transition_started
signal transition_finished

enum Faction { NONE, LIGHT, DARK }

const LIGHT_THEME = preload("res://ui/themes/light_theme.tres")
const DARK_THEME = preload("res://ui/themes/dark_theme.tres")
const TITLE_SCENE := "res://ui/screens/splash_screen.tscn"
const HUB_SCENE := "res://ui/screens/main_hub.tscn"
const SETTINGS_PATH := "user://settings.cfg"
## Music starts below full volume. Older settings files saved 1.0 before music existed,
## so the music preferences use their own section and those values are ignored.
const DEFAULT_MUSIC_VOLUME := 0.6
const FOCUS_GOLD := Color("ffe08a")
const STICK_PUSH := 0.5

## Unsaved side for the title and picker artwork, music and initial card focus.
var preview_side := "light"
var current_faction: Faction = Faction.NONE
var current_theme: Theme = null

## Audio settings
var music_volume: float = DEFAULT_MUSIC_VOLUME
var sfx_volume: float = 1.0
var music_muted: bool = false
var sfx_muted: bool = false

var health_bars := true
var reduced_motion := false
var game_speed := 1
var settings_path := SETTINGS_PATH  # Tests point this at a throwaway file

## Edge of the focused button. Clear until the player uses keys, so it never marks a
## button for touch or mouse players.
var focus_ring := RuneBox.button(Color.TRANSPARENT, Color.TRANSPARENT, 0)

## Transition state
var _transition_rect: ColorRect
var _is_transitioning: bool = false


func _ready() -> void:
	_setup_transition_overlay()
	_load_settings()
	focus_ring.draw_center = false
	focus_ring.bold = true


func _input(event: InputEvent) -> void:
	# Menus count too, so a battle opens with the controls for the last press. An open battle
	# sees each press first and refits its own controls.
	TouchMode.follow(event)
	var edge := focus_ring.border_color
	if event is InputEventKey or event is InputEventJoypadButton:
		edge = FOCUS_GOLD
	elif event is InputEventJoypadMotion:
		# A resting stick drifts a little, so only a real push counts.
		if absf(event.axis_value) >= STICK_PUSH:
			edge = FOCUS_GOLD
	elif event is InputEventMouse or event is InputEventScreenTouch:
		edge = Color.TRANSPARENT
	if edge != focus_ring.border_color:
		focus_ring.border_color = edge


func _setup_transition_overlay() -> void:
	_transition_rect = ColorRect.new()
	_transition_rect.color = Color.BLACK
	_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_transition_rect.modulate.a = 0.0

	var canvas := CanvasLayer.new()
	canvas.layer = 100
	canvas.add_child(_transition_rect)
	add_child(canvas)


func select_faction(faction: Faction) -> void:
	current_faction = faction
	match faction:
		Faction.LIGHT:
			current_theme = LIGHT_THEME
		Faction.DARK:
			current_theme = DARK_THEME
		_:
			current_theme = null
	faction_selected.emit(faction)


func get_faction_name() -> String:
	match current_faction:
		Faction.LIGHT:
			return "The Radiant Order"
		Faction.DARK:
			return "The Shadow Covenant"
		_:
			return ""


func get_shrine_name() -> String:
	match current_faction:
		Faction.LIGHT:
			return "The Lightwell"
		Faction.DARK:
			return "The Soul Crucible"
		_:
			return ""


## The first scene to show. A player without a side starts at the title and picks one.
## This autoload is ready before ProgressionManager has read the save, so the saved side
## is applied here, when the game asks where to start, and not in `_ready`.
func launch_scene() -> String:
	apply_side(ProgressionManager.side())
	return TITLE_SCENE if ProgressionManager.side() == "" else HUB_SCENE


## Sets the faction and theme from a saved side: "light", "dark" or "" for none.
func apply_side(side: String) -> void:
	match side:
		"light":
			select_faction(Faction.LIGHT)
		"dark":
			select_faction(Faction.DARK)
		_:
			select_faction(Faction.NONE)


## Opens a menu scene. Tests pass `navigate` to record where a screen goes instead.
func go_to(scene_path: String, navigate := Callable()) -> void:
	if navigate.is_valid():
		navigate.call(scene_path)
	else:
		get_tree().change_scene_to_file(scene_path)


func change_scene(scene_path: String, with_fade: bool = true) -> void:
	if _is_transitioning:
		return

	if with_fade:
		await _fade_out()

	get_tree().change_scene_to_file(scene_path)

	if with_fade:
		await _fade_in()


func change_scene_packed(scene: PackedScene, with_fade: bool = true) -> void:
	if _is_transitioning:
		return

	if with_fade:
		await _fade_out()

	get_tree().change_scene_to_packed(scene)

	if with_fade:
		await _fade_in()


func _fade_out(duration: float = 0.3) -> void:
	_is_transitioning = true
	transition_started.emit()

	var tween := create_tween()
	tween.tween_property(_transition_rect, "modulate:a", 1.0, duration)
	await tween.finished


func _fade_in(duration: float = 0.3) -> void:
	var tween := create_tween()
	tween.tween_property(_transition_rect, "modulate:a", 0.0, duration)
	await tween.finished

	_is_transitioning = false
	transition_finished.emit()


## Settings persistence


func _load_settings() -> void:
	var config := ConfigFile.new()
	music_volume = DEFAULT_MUSIC_VOLUME
	music_muted = false
	if config.load(settings_path) == OK:
		health_bars = config.get_value("display", "health_bars", true)
		game_speed = clampi(int(config.get_value("game", "speed", 1)), 1, 4)
		reduced_motion = config.get_value("display", "reduced_motion", false)
		music_volume = config.get_value("music", "volume", DEFAULT_MUSIC_VOLUME)
		sfx_volume = config.get_value("audio", "sfx_volume", 1.0)
		music_muted = config.get_value("music", "muted", false)
		sfx_muted = config.get_value("audio", "sfx_muted", false)
	_apply_audio_settings()


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("display", "health_bars", health_bars)
	config.set_value("game", "speed", game_speed)
	config.set_value("display", "reduced_motion", reduced_motion)
	config.set_value("music", "volume", music_volume)
	config.set_value("audio", "sfx_volume", sfx_volume)
	config.set_value("music", "muted", music_muted)
	config.set_value("audio", "sfx_muted", sfx_muted)
	config.save(settings_path)


func _apply_audio_settings() -> void:
	var music_db := linear_to_db(music_volume if not music_muted else 0.0)
	var sfx_db := linear_to_db(sfx_volume if not sfx_muted else 0.0)

	if AudioServer.get_bus_index("Music") >= 0:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), music_db)
	if AudioServer.get_bus_index("SFX") >= 0:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), sfx_db)


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply_audio_settings()
	save_settings()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply_audio_settings()
	save_settings()


func toggle_music_mute() -> void:
	music_muted = not music_muted
	_apply_audio_settings()
	save_settings()


func toggle_sfx_mute() -> void:
	sfx_muted = not sfx_muted
	_apply_audio_settings()
	save_settings()
