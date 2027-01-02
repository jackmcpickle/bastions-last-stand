extends Control

## Learn to play: the list of lessons. Every one is open from the start, in any order.

const GOLD := Color("ffd585")
const WHITE := Color("fff4de")
const PANEL := Color("14182ff2")
const TITLE := "Learn to play"
const ABOUT := "Three short battles of three waves each. They never change your campaign."

## Tests set this to see where the screen goes without changing scene.
var navigate := Callable()
var cards: Array[LessonCard] = []
var _back: Button
var _portrait := false


func _ready() -> void:
	ValleyBackdrop.behind(self, ProgressionManager.side())
	_back = FactionCard.action_button("‹  Levels", Rect2(), GOLD)
	_back.name = "Back"
	_back.tooltip_text = "Return to the level list (Esc)"
	_back.pressed.connect(back)
	add_child(_back)
	var next: LessonCard
	for number in range(1, Lessons.count() + 1):
		var done: bool = Lessons.lesson(number).id in ProgressionManager.lessons_done
		var card := LessonCard.new()
		card.setup(number, done, not done and not next)
		card.pressed.connect(play.bind(number))
		add_child(card)
		cards.append(card)
		if card.recommended:
			next = card
	_layout(false)
	(next if next else cards[0]).grab_focus()
	PortraitLayout.bind(self, _layout)


func _layout(tall: bool) -> void:
	_portrait = tall
	_back.position = Vector2(44, 44) if tall else Vector2(64, 42)
	_back.size = Vector2(160, 72) if tall else Vector2(150, 56)
	for i in cards.size():
		cards[i].size = LessonCard.TALL if tall else LessonCard.WIDE
		cards[i].position = Vector2(36, 230 + 324 * i) if tall else Vector2(64 + 384 * i, 176)
		cards[i].queue_redraw()
	queue_redraw()


func play(number: int) -> void:
	ProgressionManager.current_level = null
	ProgressionManager.current_lesson = number
	SceneManager.go_to(BattleScreen.SCENE, navigate)


func back() -> void:
	SceneManager.go_to(SceneManager.HUB_SCENE, navigate)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var box := Rect2(24, 24, 712, 182) if _portrait else Rect2(40, 24, 1200, 92)
	RuneBox.paint(self, box, PANEL, GOLD)
	draw_string(font, Vector2(236, 90 if _portrait else 64), TITLE, 0, -1, 34, GOLD)
	var at := Vector2(48, 152) if _portrait else Vector2(236, 96)
	draw_multiline_string(font, at, ABOUT, 0, 664 if _portrait else 960, 20, -1, WHITE)
