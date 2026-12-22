class_name ComicPlayer
extends Control

## Plays a story comic from ComicLibrary, one beat at a time. A beat is a panel sliding in
## with its first line, or the next line in the same panel. A tap or key first finishes the
## beat, then starts the next one. Comics can be queued: Next part jumps to the following
## one and Skip leaves them all. Fast shows every beat whole, without the slides and typing.
## Then the scene the player was on the way to opens.

const TEXT_SPEED := 36.0
const SHAKE := 0.4
const PAGE_TURN := 0.3
## Letters per voice blip
const BLIP_EVERY := 3
const HINT := "Tap or press any key"

## Stays as the player left it until the game closes
static var fast := false

## Tests set this to see where the comic goes without changing scene.
var navigate := Callable()
var input_grace := InputGrace.new()
## The comic now playing. "" takes the ones ComicLibrary queued.
var id := ""
## The comics still to come after this one
var coming: Array[String] = []
var onward := ""
var beats: Array[Dictionary] = []
var beat := -1
var panels: Array[ComicPanel] = []
var bubbles: Array[ComicBubble] = []
## The sounds played, for tests
var cues: Array[String] = []

var _comic: Dictionary
## Opened straight from the editor or command line, so nothing is saved
var _preview := false
var _tall := false
var _leaving := false
var _clock := 0.0
var _letters := 0
var _shake := 0.0
var _landed := true
var _sheet: Control
var _old_sheet: Control
var _paper := Color.BLACK
var _button: Button
var _next_button: Button
var _fast_button: Button
var _parts := 1
var _voice := AudioStreamPlayer.new()
## A slide, a horn and an impact may all ring at once
var _effects: Array[AudioStreamPlayer] = []
var _next_effect := 0


func _ready() -> void:
	if id == "" and ComicLibrary.queued:
		coming = ComicLibrary.queued.duplicate()
		id = coming.pop_front()
		onward = ComicLibrary.onward
		ComicLibrary.queued.clear()
	if id == "":
		_preview = true
		id = ComicLibrary.COMICS.keys()[0]
	if onward == "":
		onward = SceneManager.HUB_SCENE
	_parts = 1 + coming.size()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_voice)
	for i in 3:
		_effects.append(AudioStreamPlayer.new())
		add_child(_effects[i])
	_button = _add_button("Skip", finish)
	_next_button = _add_button("NextPart", next_part)
	_next_button.text = "Next part"
	_next_button.tooltip_text = "Skip to the next part of the story"
	_fast_button = _add_button("Fast", toggle_fast)
	_fast_button.tooltip_text = "Show each panel and its words at once, without animation"
	_label_fast()
	_start(id)
	_layout(false)
	PortraitLayout.bind(self, _layout)


func _exit_tree() -> void:
	MusicPlayer.play_calm(ProgressionManager.side())


func _add_button(key: String, action: Callable) -> Button:
	var button := FactionCard.action_button("", Rect2(), Color("ffd585"))
	button.name = key
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	add_child(button)
	return button


func _start(comic_id: String) -> void:
	id = comic_id
	_comic = ComicLibrary.COMICS[id]
	beats.clear()
	beat = -1
	for page: Dictionary in _comic.pages:
		for panel: Dictionary in page.panels:
			for line in maxi(panel.lines.size(), 1):
				beats.append({"page": page, "panel": panel, "line": line})
	_next_button.visible = not coming.is_empty()
	_next()


## True once the beat's panel has landed and its line is typed out.
func is_settled() -> bool:
	return panels[-1].entered() and (bubbles.is_empty() or bubbles[-1].complete())


## A tap or key: finish the beat first, then go on.
func advance() -> void:
	if _leaving:
		return
	if not is_settled():
		_settle()
	elif beat + 1 < beats.size():
		_next()
	else:
		next_part()


## Remembers this comic and starts the one queued after it, or leaves after the last.
func next_part() -> void:
	if _leaving:
		return
	if coming.is_empty():
		finish()
		return
	_remember()
	_start(coming.pop_front())
	_layout(_tall)


## Remembers the comic and goes where the player was heading.
func finish() -> void:
	if _leaving:
		return
	_leaving = true
	_remember()
	SceneManager.go_to(onward, navigate)


func toggle_fast() -> void:
	fast = not fast
	_label_fast()
	if fast:
		_settle()


func _label_fast() -> void:
	_fast_button.text = "Fast on" if fast else "Fast off"


func _remember() -> void:
	if not _preview:
		ProgressionManager.mark_story_seen(id)


func _layout(tall: bool) -> void:
	_tall = tall
	# Next part is last, so nothing slides under a second tap when it goes away.
	var row: Array[Button] = [_button, _fast_button, _next_button]
	var right := 736.0 if tall else 1256.0
	for button: Button in row.filter(func(b: Button) -> bool: return b.visible):
		button.size = Vector2(136, 68) if tall else Vector2(150, 56)
		right -= button.size.x
		button.position = Vector2(right, 1278 if tall else 654)
		right -= 12
	for panel in panels:
		panel.place(tall)
	for bubble in bubbles:
		_place(bubble)
	queue_redraw()


func _next() -> void:
	beat += 1
	var now := beats[beat]
	if beat == 0 or beats[beat - 1].page != now.page:
		_turn_page(now.page)
	if now.line == 0:
		_add_panel(now)
	if now.line < now.panel.lines.size():
		_add_bubble(now)
	_button.text = "Skip" if coming.is_empty() else "Skip all"
	if fast:
		_settle()


func _turn_page(page: Dictionary) -> void:
	if _old_sheet:
		_old_sheet.queue_free()
	_old_sheet = _sheet
	_sheet = Control.new()
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet)
	for button: Button in [_button, _next_button, _fast_button]:
		move_child(button, -1)
	panels.clear()
	bubbles.clear()
	_paper = page.paper
	_clock = 0.0
	if SceneManager.reduced_motion:
		_drop_old_sheet()
	MusicPlayer.play(_comic.side, page.get("action", false))


func _drop_old_sheet() -> void:
	if _old_sheet:
		_old_sheet.queue_free()
		_old_sheet = null


func _add_panel(now: Dictionary) -> void:
	var panel := ComicPanel.new(now.panel, now.page.edge)
	panel.place(_tall)
	# Panels go under every bubble of the page, so a bubble may cross a gutter.
	_sheet.add_child(panel)
	_sheet.move_child(panel, panels.size())
	panels.append(panel)
	_landed = false
	_cue("comic_slide", 0.4)
	if now.panel.has("sound"):
		_cue(now.panel.sound, 0.5)


func _add_bubble(now: Dictionary) -> void:
	var bubble := ComicBubble.new(now.panel.lines[now.line])
	bubble.set_meta("panel", panels[-1])
	bubble.set_meta("line", now.panel.lines[now.line])
	bubble.hide()
	_sheet.add_child(bubble)
	bubbles.append(bubble)
	_letters = 0
	_place(bubble)


func _place(bubble: ComicBubble) -> void:
	var line: Dictionary = bubble.get_meta("line")
	bubble.place(_tall, bubble.get_meta("panel").to_page(line.get("mouth", Vector2.ZERO)))


func _settle() -> void:
	_drop_old_sheet()
	panels[-1].settle()
	_land()
	if bubbles:
		bubbles[-1].show()
		bubbles[-1].reveal()
	_after_beat()


## The moment a panel hits the page
func _land() -> void:
	if _landed:
		return
	_landed = true
	if beats[beat].panel.get("impact", false):
		_shake = SHAKE
		_cue("comic_impact", 0.7)


func _process(delta: float) -> void:
	_clock += delta
	_shake = maxf(_shake - delta, 0)
	for panel in panels:
		panel.tick(delta)
	if _old_sheet:
		_old_sheet.position.x = -size.x * pow(_clock / PAGE_TURN, 2)
		if _clock >= PAGE_TURN:
			_drop_old_sheet()
	if SceneManager.reduced_motion:
		panels[-1].settle()
	if panels[-1].entered():
		_land()
		_type(delta)
	_sheet.position = _jolt()
	_after_beat()
	queue_redraw()


func _type(delta: float) -> void:
	if bubbles.is_empty() or bubbles[-1].complete():
		return
	var bubble := bubbles[-1]
	bubble.show()
	var line: Dictionary = bubble.get_meta("line")
	var voice: String = line.get("voice", bubble.who.to_lower())
	for letter in bubble.tick(delta, TEXT_SPEED):
		if letter == " ":
			continue
		if _letters % BLIP_EVERY == 0:
			# The letter itself picks the pitch, so a line always sounds the same.
			_speak(voice if voice else "caption", 0.92 + letter.unicode_at(0) % 9 * 0.02)
		_letters += 1


func _after_beat() -> void:
	if beat + 1 == beats.size() and coming.is_empty() and is_settled():
		_button.text = "Continue"


## The page's jolt after an impact, in whole art pixels
func _jolt() -> Vector2:
	if SceneManager.reduced_motion or _shake <= 0:
		return Vector2.ZERO
	var strength := 5 * _shake / SHAKE
	return (Vector2(sin(_clock * 71), cos(_clock * 93)) * strength).round() * ComicBubble.GRAIN


func _speak(voice: String, pitch: float) -> void:
	_voice.pitch_scale = pitch
	_play(_voice, "voice_" + voice, 0.3)


func _cue(key: String, level: float) -> void:
	_next_effect = (_next_effect + 1) % _effects.size()
	_play(_effects[_next_effect], key, level)


func _play(player: AudioStreamPlayer, key: String, level: float) -> void:
	if SceneManager.sfx_muted or SceneManager.sfx_volume <= 0:
		return
	cues.append(key)
	if DisplayServer.get_name() == "headless":
		return
	player.volume_db = linear_to_db(SceneManager.sfx_volume * level)
	player.stream = load("res://assets/audio/%s.wav" % key)
	player.play()


func _input(event: InputEvent) -> void:
	if input_grace.blocks(event):
		get_viewport().set_input_as_handled()
		return
	# A touch also arrives as a left click. Wheel steps are button presses too, and one
	# scroll must not race through the story.
	var key: bool = event is InputEventKey and event.pressed and not event.echo
	var click: bool = (
		event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT
		and not _on_button(event.position)
	)
	if key or click:
		advance()


func _on_button(point: Vector2) -> bool:
	for button: Button in [_button, _next_button, _fast_button]:
		if button.visible and button.get_global_rect().has_point(point):
			return true
	return false


## Where the player is in the story, such as "Chapter 1  •  2 of 3".
func heading() -> String:
	var name := "Opening" if _comic.chapter == 0 else "Chapter %d" % _comic.chapter
	return name if _parts == 1 else "%s  •  %d of %d" % [name, _parts - coming.size(), _parts]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), _paper)
	var ink := Color("150f2b") if _paper.get_luminance() > 0.5 else Color("ffd585")
	var font := ThemeDB.fallback_font
	var top := Vector2(30, 1292) if _tall else Vector2(330, 676)
	draw_string(font, top, heading(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink)
	if not _tall:
		var under := top + Vector2(0, 24)
		draw_string(font, under, _comic.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ink)
	if not is_settled():
		return
	var at := Vector2(30, 1334) if _tall else Vector2(30, 690)
	var bob := 0.0
	if not SceneManager.reduced_motion:
		bob = roundf(sin(_clock * 5)) * 2
	var tip := at + Vector2(10, 2 + bob)
	draw_colored_polygon([tip, tip + Vector2(-10, -14), tip + Vector2(10, -14)], ink)
	draw_string(
		ThemeDB.fallback_font, at + Vector2(32, 0), HINT, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ink
	)
