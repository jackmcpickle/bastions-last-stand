extends GutTest

## Each side's calm theme plays on menus and between waves; its action theme plays
## during a wave. Quick play uses the saved side; players without a side hear Light.

const BATTLE := preload("res://ui/screens/battle_screen.tscn")
const PAUSE_MENU := preload("res://ui/screens/pause_menu.gd")
const HUB := "res://ui/screens/main_hub.tscn"
const TALENTS := "res://ui/screens/talents.tscn"
const CODEX := "res://ui/screens/codex.tscn"

var _original_level: LevelData
var _original_talents: TalentProgress
var _original_faction: SceneManager.Faction
var _volume: float
var _muted: bool


func before_each() -> void:
	_original_level = ProgressionManager.current_level
	_original_talents = ProgressionManager.talents
	_original_faction = SceneManager.current_faction
	_volume = SceneManager.music_volume
	_muted = SceneManager.music_muted
	SceneManager.music_muted = false
	ProgressionManager.current_level = null
	ProgressionManager.talents = TalentProgress.new()
	ProgressionManager.inactive_campaigns = {}
	MusicPlayer.play_calm("")
	MusicPlayer.advance(MusicPlayer.FADE_SECONDS)


func after_each() -> void:
	ProgressionManager.current_level = _original_level
	ProgressionManager.talents = _original_talents
	SceneManager.select_faction(_original_faction)
	SceneManager.music_volume = _volume
	SceneManager.music_muted = _muted
	_remove_settings()


func _remove_settings() -> void:
	if FileAccess.file_exists(SceneManager.settings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SceneManager.settings_path))


func _pick(side: String) -> void:
	ProgressionManager.talents = TalentProgress.from_dict({"current_faction": side})
	SceneManager.apply_side(side)


func _battle(level_number: int) -> Control:
	var levels := ProgressionManager.campaign_levels()
	ProgressionManager.current_level = levels[level_number - 1] if level_number > 0 else null
	var battle: Control = BATTLE.instantiate()
	add_child_autofree(battle)
	return battle


func _finish_wave(battle: Control) -> void:
	for tick in 3000:
		battle._tick()
		if battle.ended or not battle.game_state.wave_in_progress:
			return
	fail_test("Wave timed out")


func test_settings_path_is_not_the_player_settings() -> void:
	assert_ne(SceneManager.settings_path, SceneManager.SETTINGS_PATH)


func test_track_for_each_side_and_phase() -> void:
	assert_eq(MusicPlayer.track_for("light", false), "light_calm")
	assert_eq(MusicPlayer.track_for("light", true), "light_action")
	assert_eq(MusicPlayer.track_for("dark", false), "dark_calm")
	assert_eq(MusicPlayer.track_for("dark", true), "dark_action")
	assert_eq(MusicPlayer.track_for("", false), "light_calm", "No side uses the Light pair")
	assert_eq(MusicPlayer.track_for("", true), "light_action")


func test_every_track_loops_over_all_its_samples() -> void:
	assert_eq(MusicPlayer.tracks.keys(), MusicPlayer.TRACK_NAMES)
	for key: String in MusicPlayer.tracks:
		var stream: AudioStreamWAV = MusicPlayer.tracks[key]
		assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_FORWARD, key)
		assert_eq(stream.loop_begin, 0, key)
		assert_eq(stream.loop_end, roundi(stream.get_length() * stream.mix_rate), key)
		assert_between(stream.get_length(), 30.0, 60.0, key)
		assert_eq(stream.mix_rate, 22050, key)
		assert_false(stream.stereo, key)


func test_choosing_a_side_switches_the_menu_theme() -> void:
	_pick("dark")
	assert_eq(MusicPlayer.current, "dark_calm")

	SceneManager.apply_side("light")
	assert_eq(MusicPlayer.current, "light_calm")


func test_calm_continues_across_menu_screens_without_restarting() -> void:
	_pick("dark")
	MusicPlayer.advance(MusicPlayer.FADE_SECONDS)
	var starts := MusicPlayer.starts

	for path: String in [HUB, TALENTS, CODEX, HUB]:
		var screen: Control = load(path).instantiate()
		add_child_autofree(screen)
		SceneManager.apply_side("dark")
		MusicPlayer.advance(0.5)

	assert_eq(MusicPlayer.current, "dark_calm")
	assert_eq(MusicPlayer.starts, starts, "The calm theme was not restarted")
	assert_eq(MusicPlayer.weight("dark_calm"), 1.0)


func test_campaign_battle_crossfades_on_wave_start_and_end() -> void:
	_pick("dark")
	var battle := _battle(1)
	MusicPlayer.advance(MusicPlayer.FADE_SECONDS)
	assert_eq(MusicPlayer.current, "dark_calm", "Build phase is calm")

	battle.press_launch()
	assert_eq(MusicPlayer.current, "dark_action")
	MusicPlayer.advance(MusicPlayer.FADE_SECONDS / 2)
	assert_almost_eq(MusicPlayer.weight("dark_action"), 0.5, 0.01, "Halfway through the fade")
	assert_almost_eq(MusicPlayer.weight("dark_calm"), 0.5, 0.01)
	MusicPlayer.advance(MusicPlayer.FADE_SECONDS / 2)
	assert_eq(MusicPlayer.weight("dark_action"), 1.0)
	assert_eq(MusicPlayer.weight("dark_calm"), 0.0, "The calm theme faded out")

	_finish_wave(battle)
	assert_false(battle.game_state.wave_in_progress)
	assert_eq(MusicPlayer.current, "dark_calm", "Calm returns after the wave")
	MusicPlayer.advance(MusicPlayer.FADE_SECONDS / 2)
	assert_almost_eq(MusicPlayer.weight("dark_calm"), 0.5, 0.01)
	MusicPlayer.advance(MusicPlayer.FADE_SECONDS / 2)
	assert_eq(MusicPlayer.weight("dark_calm"), 1.0)
	assert_eq(MusicPlayer.weight("dark_action"), 0.0)


func test_light_campaign_battle_plays_the_light_pair() -> void:
	_pick("light")
	var battle := _battle(1)
	assert_eq(MusicPlayer.current, "light_calm")

	battle.press_launch()
	assert_eq(MusicPlayer.current, "light_action")


func test_quick_play_uses_the_saved_sides_pair() -> void:
	_pick("dark")
	var battle := _battle(0)
	assert_eq(MusicPlayer.current, "dark_calm")

	battle.press_launch()
	assert_eq(MusicPlayer.current, "dark_action")


func test_quick_play_without_a_side_uses_the_light_pair() -> void:
	var battle := _battle(0)
	assert_eq(MusicPlayer.current, "light_calm")

	battle.press_launch()
	assert_eq(MusicPlayer.current, "light_action")


func test_pausing_keeps_the_action_theme_and_ducks_it() -> void:
	_pick("dark")
	var battle := _battle(1)
	battle.press_launch()
	var full := MusicPlayer.gain()
	battle._toggle_pause()

	assert_true(battle.paused)
	assert_eq(MusicPlayer.current, "dark_action")
	assert_almost_eq(MusicPlayer.gain(), full * MusicPlayer.DUCK, 0.0001)
	assert_gt(MusicPlayer.gain(), 0.0, "still audible for the volume slider")

	battle._toggle_pause()
	assert_almost_eq(MusicPlayer.gain(), full, 0.0001)


func test_leaving_a_paused_battle_restores_full_music_volume() -> void:
	_pick("light")
	var battle := _battle(1)
	var full := MusicPlayer.gain()
	battle._toggle_pause()

	remove_child(battle)
	battle.free()

	assert_almost_eq(MusicPlayer.gain(), full, 0.0001)


func test_leaving_a_battle_returns_to_the_saved_sides_calm_theme() -> void:
	_pick("dark")
	var battle := _battle(0)
	battle.press_launch()
	assert_eq(MusicPlayer.current, "dark_action")

	remove_child(battle)
	battle.free()

	assert_eq(MusicPlayer.current, "dark_calm")


func test_switching_back_mid_fade_does_not_restart_the_track() -> void:
	_pick("light")
	var starts := MusicPlayer.starts
	MusicPlayer.play("light", true)
	MusicPlayer.advance(0.3)
	MusicPlayer.play("light", false)

	assert_eq(MusicPlayer.starts, starts + 1, "Only the action theme started")
	assert_almost_eq(MusicPlayer.weight("light_calm"), 0.7, 0.01, "Calm fades back in")


func test_music_volume_defaults_to_sixty_percent() -> void:
	_remove_settings()
	SceneManager.music_volume = 1.0

	SceneManager._load_settings()

	assert_eq(SceneManager.music_volume, 0.6)
	assert_false(SceneManager.music_muted)


func test_music_volume_and_mute_persist() -> void:
	SceneManager.set_music_volume(0.25)
	SceneManager.toggle_music_mute()
	SceneManager.music_volume = 1.0
	SceneManager.music_muted = false

	SceneManager._load_settings()

	assert_eq(SceneManager.music_volume, 0.25)
	assert_true(SceneManager.music_muted)


func test_music_volume_scales_and_mute_silences_the_players() -> void:
	SceneManager.music_volume = 0.5
	MusicPlayer.advance(0.0)
	assert_almost_eq(MusicPlayer.gain(), 0.5 * MusicPlayer.LEVEL, 0.0001)
	assert_almost_eq(
		MusicPlayer.volume_db("light_calm"), linear_to_db(0.5 * MusicPlayer.LEVEL), 0.01
	)

	SceneManager.music_muted = true
	MusicPlayer.advance(0.0)

	assert_eq(MusicPlayer.gain(), 0.0)
	assert_eq(MusicPlayer.volume_db("light_calm"), MusicPlayer.SILENT_DB)


func test_sound_effect_settings_are_separate_from_music() -> void:
	var sfx_volume := SceneManager.sfx_volume
	var sfx_muted := SceneManager.sfx_muted

	SceneManager.set_music_volume(0.1)
	SceneManager.toggle_music_mute()

	assert_eq(SceneManager.sfx_volume, sfx_volume)
	assert_eq(SceneManager.sfx_muted, sfx_muted)


func test_pause_menu_sets_music_volume_and_mute() -> void:
	var menu: Control = add_child_autofree(PAUSE_MENU.new())

	menu.music_volume.value = 30
	menu.music.pressed.emit()

	assert_eq(SceneManager.music_volume, 0.3)
	assert_true(SceneManager.music_muted)
	assert_eq(menu.music.text, "Off")
	assert_eq(menu.music_percent.text, "30%")


func test_hub_music_button_toggles_mute() -> void:
	var hub: Control = add_child_autofree(load(HUB).instantiate())
	assert_eq(hub.music.text, "Music on")

	hub.music.pressed.emit()

	assert_true(SceneManager.music_muted)
	assert_eq(hub.music.text, "Music off")
	var sound := Rect2(hub.sound.position, hub.sound.size)
	assert_false(sound.intersects(Rect2(hub.music.position, hub.music.size)))


func test_every_track_plays_in_headless_mode() -> void:
	for key: String in ["dark_calm", "dark_action", "light_action", "light_calm"]:
		MusicPlayer.play(key.get_slice("_", 0), key.ends_with("action"))
		MusicPlayer.advance(MusicPlayer.FADE_SECONDS)
		assert_eq(MusicPlayer.current, key)
		assert_true(MusicPlayer.is_playing(key), key)
		assert_eq(MusicPlayer.weight(key), 1.0, key)
