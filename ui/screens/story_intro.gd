extends Control

## The chosen side's story, typed out after the pick. A tap or key shows all of the
## text, the next one continues; the button leaves at once. Then the hub. Below the text
## are the side's comics that the player has unlocked, to watch again: by button, or by
## the number key each one shows.

const WHEEL := preload("res://ui/components/defense_wheel.gd")
const MAIN_HUB_SCENE := "res://ui/screens/main_hub.tscn"
const SCENE := "res://ui/screens/story_intro.tscn"
const PAPER := Color("ead9b2")
const INK := Color("3b2a1a")
const PAGE := Rect2(150, 40, 980, 560)

const LIGHT_STORY := """For centuries, the Lightwell has protected these lands. \
Its holy radiance kept the darkness at bay, its waters healed the sick, \
its light guided the lost home.

Now the corruption spreads. Twisted creatures pour from the shadows, \
drawn to the Lightwell's power. They seek to extinguish its light forever.

You are the last defender. Marshal your towers. Hold the line. \
The Lightwell must not fall."""

const DARK_STORY := """They called us heretics. Exiled us to the wastes. Left us to die.

But in the darkness, we found power. The Soul Crucible burns with \
forbidden energy: souls freely given by those who chose survival over salvation.

Now the crusaders come. They call us evil. \
They would destroy everything we've built.

Let them come. We did not survive exile to fall now. \
Defend the Crucible. Show them the strength of the shadows."""

@export var chars_per_second: float = 40.0

## Tests set this to see where the screen goes without changing scene.
var navigate := Callable()
var _side := ""
var _text := ""
var _shown := 0
var _clock := 0.0
var _leaving := false
var _page := PAGE
var _emblem: Control
var _story: Label
var _button: Button
var _comics: Array[Button] = []


func _ready() -> void:
	_side = ProgressionManager.side()
	ValleyBackdrop.behind(self, _side, 0.25)
	_text = {"light": LIGHT_STORY, "dark": DARK_STORY}.get(_side, "")
	SceneManager.apply_side(_side)
	theme = SceneManager.current_theme
	var accent := Color.WHITE
	if _side != "":
		accent = FactionCard.SIDES[_side].accent
		var emblem := FactionCard.Emblem.new(_side, 44)
		emblem.position = PAGE.position + Vector2(40, 30)
		emblem.modulate = INK if _side == "light" else Color.WHITE
		add_child(emblem)
		_emblem = emblem
	_story = Label.new()
	_story.name = "Story"
	_story.position = PAGE.position + Vector2(40, 100)
	_story.size = PAGE.size - Vector2(80, 120)
	_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story.add_theme_font_size_override("font_size", 23)
	_story.add_theme_constant_override("line_spacing", 6)
	_story.text = _text
	_story.visible_characters = 0
	add_child(_story)
	_button = FactionCard.action_button("Skip", Rect2(490, 616, 300, 84), accent)
	_button.name = "Skip"
	_button.focus_mode = Control.FOCUS_NONE
	_button.pressed.connect(finish)
	add_child(_button)
	for id in ComicLibrary.unlocked():
		var caption := "%d  %s" % [_comics.size() + 1, ComicLibrary.COMICS[id].title]
		var comic := FactionCard.action_button(caption, Rect2(), accent)
		comic.name = id
		comic.add_theme_font_size_override("font_size", 20)
		comic.tooltip_text = "Watch this comic again"
		comic.focus_mode = Control.FOCUS_NONE
		comic.pressed.connect(_watch.bind(id))
		add_child(comic)
		_comics.append(comic)
	_layout(false)
	PortraitLayout.bind(self, _layout)
	if _text == "":
		reveal()


func _layout(tall: bool) -> void:
	_page = Rect2(32, 108, 696, 970) if tall else PAGE
	_story.position = _page.position + Vector2(40, 100)
	_story.size = _page.size - Vector2(80, 120)
	_story.add_theme_font_size_override("font_size", 27 if tall else 23)
	if _emblem:
		_emblem.position = _page.position + Vector2(40, 30)
	_button.position = Vector2(230, 1140) if tall else Vector2(490, 616)
	# Room for the four comics each side is planned to have.
	for i in _comics.size():
		var row := i >> 1 if tall else 0
		var column := i % 2 if tall else i
		var width := 300 if tall else 216
		var step := Vector2(column * (width + 16), -row * 80)
		_comics[i].size = Vector2(width, 68 if tall else 56)
		_comics[i].position = Vector2(_page.position.x + 40, _page.end.y - 96) + step
	queue_redraw()


func story_text() -> String:
	return _text


func shown_text() -> String:
	return _text.left(_shown)


func is_complete() -> bool:
	return _shown >= _text.length()


## Shows all of the text at once.
func reveal() -> void:
	_shown = _text.length()
	_story.visible_characters = -1
	_button.text = "Continue"


## A tap or key: finish the typing first, then leave.
func advance() -> void:
	if is_complete():
		finish()
	else:
		reveal()


## Marks this side's intro as seen and opens the hub.
func finish() -> void:
	if _leaving:
		return
	_leaving = true
	if _side != "":
		ProgressionManager.mark_story_seen("intro_" + _side)
	SceneManager.go_to(MAIN_HUB_SCENE, navigate)


func _watch(id: String) -> void:
	if _leaving:
		return
	_leaving = true
	SceneManager.go_to(ComicLibrary.route(id, SCENE), navigate)


func _process(delta: float) -> void:
	if is_complete():
		return
	_clock += delta
	_shown = mini(int(_clock * chars_per_second), _text.length())
	_story.visible_characters = _shown
	if is_complete():
		reveal()


func _input(event: InputEvent) -> void:
	# A touch also arrives as a left click, so touches need no case of their own.
	# Wheel steps are button presses too, and one scroll must not end the intro.
	var key: bool = event is InputEventKey and event.pressed and not event.echo
	var click: bool = (
		event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	)
	# A comic's number key opens it, whether or not the text is complete.
	if key:
		# By position, as the battle's hotkeys are: AZERTY types "&" on the 1 key.
		var code: int = event.physical_keycode if event.physical_keycode else event.keycode
		var number := maxi(WHEEL.BUILD_KEYS.find(code), WHEEL.PAD_KEYS.find(code))
		if number >= 0 and number < _comics.size():
			_watch(_comics[number].name)
			return
	# A press on a comic's button belongs to the button.
	for comic in _comics:
		click = click and not comic.get_global_rect().has_point(event.position)
	if key or click:
		advance()


func _draw() -> void:
	if _side == "":
		return
	var info: Dictionary = FactionCard.SIDES[_side]
	var light := _side == "light"
	var edge: Color = Color("a8794a") if light else info.accent
	RuneBox.paint(self, _page, PAPER if light else FactionCard.PANEL, edge)
	var heading: Color = INK if light else info.accent
	var at := _page.position + Vector2(100, 64)
	draw_string(ThemeDB.fallback_font, at, info.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, heading)
