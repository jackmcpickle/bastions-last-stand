extends GutTest

## The comic player: finishing and advancing beats, Skip, reduced motion and both layouts.

const PLAYER := preload("res://ui/comics/comic_player.tscn")
const COMIC := "comic_light_ch1_lv3"

var _sandbox := ProgressionSandbox.new("user://test_comic_player.save")
var _reduced: bool
var _muted: bool
var _volume: float
var _visited: Array[String] = []


func before_each() -> void:
	_sandbox.enter()
	ProgressionManager.choose_side("light")
	_reduced = SceneManager.reduced_motion
	_muted = SceneManager.sfx_muted
	_volume = SceneManager.sfx_volume
	SceneManager.reduced_motion = false
	SceneManager.sfx_muted = false
	SceneManager.sfx_volume = 1.0
	ComicPlayer.fast = false
	_visited = []


func after_each() -> void:
	SceneManager.reduced_motion = _reduced
	SceneManager.sfx_muted = _muted
	SceneManager.sfx_volume = _volume
	ComicPlayer.fast = false
	_sandbox.leave()


func _open(id := COMIC) -> ComicPlayer:
	var player: ComicPlayer = PLAYER.instantiate()
	player.id = id
	player.onward = "res://next.tscn"
	player.navigate = func(target: String) -> void: _visited.append(target)
	player.input_grace.duration_ms = 0
	add_child_autofree(player)
	player.set_process(false)
	return player


func _run(player: ComicPlayer, seconds: float) -> void:
	for i in ceili(seconds / 0.05):
		player._process(0.05)


func _click(button := MOUSE_BUTTON_LEFT, at := Vector2(300, 300)) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = at
	return event


func _key(echo := false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.pressed = true
	event.echo = echo
	return event


func test_first_panel_slides_in_then_types_its_line() -> void:
	var player := _open()

	player._process(0.05)

	assert_ne(player.panels[0].position, Vector2.ZERO, "still sliding")
	assert_false(player.bubbles[0].visible)

	_run(player, 0.6)

	assert_eq(player.panels[0].position, Vector2.ZERO)
	assert_true(player.bubbles[0].visible)
	assert_string_starts_with(player.bubbles[0].text(), player.bubbles[0].shown_text())
	assert_false(player.is_settled())

	_run(player, 10)

	assert_true(player.is_settled())
	assert_eq(player.beat, 0, "waits for the reader")


func test_tap_finishes_the_beat_then_the_next_tap_advances() -> void:
	var player := _open()

	player._input(_click())

	assert_eq(player.beat, 0)
	assert_eq(player.panels[0].position, Vector2.ZERO)
	assert_eq(player.bubbles[0].shown_text(), player.bubbles[0].text())
	assert_true(player.bubbles[0].visible)

	player._input(_key())

	assert_eq(player.beat, 1)
	assert_eq(player.panels.size(), 2)
	assert_false(player.is_settled())


func test_scroll_wheel_right_click_and_key_repeats_do_nothing() -> void:
	var player := _open()

	for button: MouseButton in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_RIGHT]:
		player._input(_click(button))
	player._input(_key(true))

	assert_false(player.is_settled())
	assert_eq(player.beat, 0)


func test_a_quick_second_tap_from_the_last_screen_is_ignored() -> void:
	var player := _open()
	player.input_grace.duration_ms = 100000

	player._input(_click())

	assert_false(player.is_settled())


func test_reading_to_the_end_leaves_once_and_marks_the_comic_seen() -> void:
	var player := _open()
	var pages := {}
	for i in player.beats.size() * 2:
		assert_eq(_visited, [] as Array[String])
		assert_false(ProgressionManager.has_seen_story(COMIC))
		pages[player.beats[player.beat].page] = true
		player.advance()
	player.advance()

	assert_eq(pages.size(), 2)
	assert_eq(_visited, ["res://next.tscn"] as Array[String])
	assert_eq(_sandbox.saved_campaign().story_seen, [COMIC])


func test_button_reads_continue_only_after_the_last_line() -> void:
	var player := _open()
	var button: Button = player.get_node("Skip")
	while player.beat + 1 < player.beats.size():
		assert_eq(button.text, "Skip")
		player.advance()
	assert_eq(button.text, "Skip")

	player.advance()

	assert_eq(button.text, "Continue")


func test_skip_leaves_at_once_and_marks_the_comic_seen() -> void:
	var player := _open()
	var button: Button = player.get_node("Skip")

	player._input(_click(MOUSE_BUTTON_LEFT, button.get_global_rect().get_center()))
	assert_false(player.is_settled(), "a press on Skip is not a tap on the page")
	button.pressed.emit()
	button.pressed.emit()
	player.advance()

	assert_eq(_visited, ["res://next.tscn"] as Array[String])
	assert_true(ProgressionManager.has_seen_story(COMIC))


func test_reduced_motion_shows_panels_in_place_without_shake_or_zoom() -> void:
	SceneManager.reduced_motion = true
	var player := _open()
	for i in player.beats.size():
		player._process(0.02)
		var panel := player.panels[-1]
		var corner := panel.to_page(Vector2.ZERO)
		assert_eq(panel.position, Vector2.ZERO)
		for step in 8:
			player._process(0.05)
			assert_eq(player._sheet.position, Vector2.ZERO)
			assert_eq(player.bubbles[-1].scale, Vector2.ONE)
		assert_eq(panel.to_page(Vector2.ZERO), corner)
		player._settle()
		if i + 1 < player.beats.size():
			player.advance()


## A Control without a size is not drawn once it moves past the left or top edge.
func test_panels_cover_the_page_so_they_show_while_they_slide() -> void:
	var player := _open()
	for tall: bool in [false, true]:
		player._layout(tall)
		var page := Vector2(PortraitLayout.TALL if tall else PortraitLayout.WIDE)
		assert_eq(player.panels[0].size, page)


## Every frame of a layer must be whole, and a layer that lies over another must match it.
func test_animated_layers_have_whole_frames() -> void:
	for id: String in ComicLibrary.COMICS:
		for page: Dictionary in ComicLibrary.COMICS[id].pages:
			for panel: Dictionary in page.panels:
				for layer: Dictionary in panel.layers:
					var art: Texture2D = load("res://assets/comic/%s.png" % layer.art)
					var frames: int = layer.get("frames", 1)
					assert_eq(art.get_height() % frames, 0, layer.art)
					if layer.has("blink") or layer.art.ends_with("_heat"):
						var under: Texture2D = load(
							"res://assets/comic/%s.png" % panel.layers[0].art
						)
						assert_eq(
							Vector2i(art.get_size()) / Vector2i(1, frames),
							Vector2i(under.get_size())
						)


func test_impact_shakes_the_page_and_then_settles() -> void:
	var player := _open()
	while not player.beats[player.beat].panel.get("impact", false):
		player.advance()
	var jolted := false
	for i in 40:
		player._process(0.02)
		jolted = jolted or player._sheet.position != Vector2.ZERO

	assert_true(jolted)
	assert_has(player.cues, "comic_impact")
	assert_eq(player._sheet.position, Vector2.ZERO)


func test_page_turn_clears_the_page_and_starts_the_action_music() -> void:
	var player := _open()
	assert_eq(MusicPlayer.current, "light_calm")
	while player.beats[player.beat].page == player.beats[0].page:
		player.advance()

	assert_eq(player.panels.size(), 1)
	assert_eq(MusicPlayer.current, "light_action")

	player.get_parent().remove_child(player)

	assert_eq(MusicPlayer.current, "light_calm")
	add_child(player)


func test_each_speaker_has_a_voice_and_the_sound_setting_silences_it() -> void:
	var player := _open()
	for i in player.beats.size():
		_run(player, 4)
		player.advance()
	for voice in ["voice_caption", "voice_wren", "voice_vesper", "comic_slide", "comic_horn"]:
		assert_has(player.cues, voice)

	SceneManager.sfx_muted = true
	var quiet := _open()
	_run(quiet, 4)

	assert_eq(quiet.cues, [] as Array[String])


func test_turning_the_phone_keeps_the_place_in_the_story() -> void:
	var player := _open()
	for i in 4:
		player.advance()
	var beat := player.beat
	var shown := player.bubbles[0].shown_text()
	var wide := player.panels[0].corners

	player._layout(true)

	assert_eq(player.beat, beat)
	assert_eq(player.bubbles[0].shown_text(), shown)
	assert_ne(player.panels[0].corners, wide)

	player._layout(false)

	assert_eq(player.panels[0].corners, wide)


func test_fast_shows_each_beat_whole_and_one_tap_goes_on() -> void:
	var player := _open()

	player.get_node("Fast").pressed.emit()

	assert_true(player.is_settled())
	assert_eq(player.get_node("Fast").text, "Fast on")
	for i in range(1, player.beats.size()):
		player.advance()
		assert_eq(player.beat, i, "one tap a beat")
		assert_true(player.is_settled())
		assert_eq(player.bubbles[-1].shown_text(), player.bubbles[-1].text())
	assert_true(_open().is_settled(), "the next comic keeps the choice")

	player.get_node("Fast").pressed.emit()

	assert_false(ComicPlayer.fast)


func test_a_press_on_any_button_is_not_a_tap_on_the_page() -> void:
	var player := _open()
	player.coming = ["comic_light_ch2_lv4"]
	player._next_button.show()
	for tall: bool in [false, true]:
		player._layout(tall)
		for key in ["Skip", "NextPart", "Fast"]:
			var button: Button = player.get_node(key)
			player._input(_click(MOUSE_BUTTON_LEFT, button.get_global_rect().get_center()))
			assert_false(player.is_settled(), key)


func test_buttons_keep_apart_in_both_layouts() -> void:
	var player := _open()
	player._next_button.show()
	for tall: bool in [false, true]:
		player._layout(tall)
		var canvas := Rect2(Vector2.ZERO, PortraitLayout.TALL if tall else PortraitLayout.WIDE)
		var boxes := ["Skip", "NextPart", "Fast"].map(
			func(key: String) -> Rect2: return player.get_node(key).get_rect()
		)
		for i in 3:
			assert_true(canvas.encloses(boxes[i]))
			assert_false(boxes[i].intersects(boxes[(i + 1) % 3]))


## Checks every comic, so a new one with a stray bubble or a missing file fails here.
func test_every_comic_fits_both_layouts() -> void:
	for id: String in ComicLibrary.COMICS:
		for tall: bool in [false, true]:
			var player := _open(id)
			player._layout(tall)
			for i in player.beats.size():
				player._settle()
				_assert_page_fits(player, tall, "%s beat %d tall %s" % [id, i, tall])
				if i + 1 < player.beats.size():
					player.advance()


func _assert_page_fits(player: ComicPlayer, tall: bool, label: String) -> void:
	var canvas := Rect2(Vector2.ZERO, PortraitLayout.TALL if tall else PortraitLayout.WIDE)
	var button: Button = player.get_node("Skip")
	assert_true(canvas.encloses(button.get_rect()), label)
	assert_gte(button.size.y, float(PortraitLayout.MIN_TOUCH) if tall else 48.0)
	for panel in player.panels:
		for corner in panel.corners:
			assert_true(canvas.has_point(corner), label)
	for i in player.bubbles.size():
		var box := player.bubbles[i].get_rect()
		var words: Label = player.bubbles[i].get_child(0)
		assert_true(canvas.encloses(box), "%s: bubble %d is on the page %s" % [label, i, box])
		assert_lte(words.get_minimum_size().y, box.size.y, "%s: text fits" % label)
		for key in ["Skip", "NextPart", "Fast"]:
			var control: Button = player.get_node(key)
			var clear := not box.intersects(control.get_rect())
			assert_true(clear, "%s: bubble %d clears %s" % [label, i, key])
		for j in i:
			var other := player.bubbles[j].get_rect()
			assert_false(box.intersects(other), "%s: bubbles %d and %d" % [label, i, j])


func test_every_comic_has_its_sounds_and_a_real_level() -> void:
	var levels := ProgressionManager.campaign_levels().map(
		func(l: LevelData) -> String: return l.id
	)
	for id: String in ComicLibrary.COMICS:
		var comic: Dictionary = ComicLibrary.COMICS[id]
		if comic.chapter > 0:
			assert_has(levels, comic.after)
		assert_has(TalentTable.SIDES, comic.side)
		for page: Dictionary in comic.pages:
			for panel: Dictionary in page.panels:
				if panel.has("sound"):
					assert_true(ResourceLoader.exists("res://assets/audio/%s.wav" % panel.sound))
				for line: Dictionary in panel.lines:
					var voice: String = line.get("voice", line.get("who", "caption").to_lower())
					assert_true(ResourceLoader.exists("res://assets/audio/voice_%s.wav" % voice))
