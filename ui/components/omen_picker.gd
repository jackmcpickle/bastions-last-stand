class_name OmenPicker
extends Control

## The choice of omens between two rounds. It covers the board, so nothing can be built
## meanwhile, and leaves the wave roster and settings in reach.
##
## Picking takes two steps, choosing a card and then accepting it: a wave can end while the
## player is tapping the board, and an omen cannot be taken back. Keys: arrows or 1 to 3
## choose, Enter or Space accepts. Escape still opens the pause menu, which lies on top.

const WHEEL := preload("res://ui/components/defense_wheel.gd")
const CREAM := Color("fff4de")
const CARD := Rect2(14, 92, 652, 160)
const CARD_STEP := 168
const ACCEPT := Rect2(14, 600, 652, 64)
## Its size, and its corner over the board of a tall screen, under up to three warnings
const SIZE := Vector2(680, 680)
const TALL_CORNER := Vector2(100, 250)
## Its corner and scale on a wide screen: under the bar and beside the roster
const WIDE_CORNER := Vector2(640, 88)
const WIDE_SCALE := 0.9

var cards: Array[OmenCard] = []
var accept := Button.new()
## The highlighted card, or -1 while the player has not chosen one
var chosen := -1
## Ignores the taps and keys that were meant for the wave that just ended
var grace := InputGrace.new()
var _battle: BattleScreen
var _offer: Array[String] = []


func _init(battle: BattleScreen) -> void:
	_battle = battle
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	accept.focus_mode = Control.FOCUS_NONE
	accept.position = ACCEPT.position
	accept.size = ACCEPT.size
	for state in ["normal", "hover", "pressed", "disabled"]:
		var fill := Color("197368")
		if state == "disabled":
			fill = Color("14182f")
		elif state != "normal":
			fill = fill.lightened(0.12)
		accept.add_theme_stylebox_override(state, RuneBox.button(fill, fill.lightened(0.25)))
	accept.add_theme_color_override("font_disabled_color", Color("b4bad6"))
	accept.add_theme_font_size_override("font_size", 23)
	accept.pressed.connect(take)
	add_child(accept)
	hide()


## Opens when the battle offers omens and closes when it no longer does. Call it before
## the rest of the screen refreshes.
func refresh() -> void:
	var offer := _battle.game_state.omens.offer(_battle.game_state)
	if offer != _offer:
		_deal(offer)
	position = TALL_CORNER if _battle.portrait else WIDE_CORNER
	scale = Vector2.ONE * (1.0 if _battle.portrait else WIDE_SCALE)
	for card in cards:
		card.large = _battle.portrait


## While a choice is due, the launch button says so and the build list is out of reach.
func hold_controls() -> void:
	_battle.launch.disabled = visible
	if not visible:
		return
	_battle.add_button.hide()
	_battle.launch.text = "Choose an omen"
	_battle.launch.icon = null


func choose(index: int) -> void:
	chosen = index
	for i in cards.size():
		cards[i].chosen = i == chosen
	accept.disabled = chosen < 0
	accept.text = "Choose a card"
	if chosen >= 0:
		accept.text = "Accept %s" % OmenText.title(cards[chosen].id)


func take() -> void:
	if not visible or chosen < 0 or _held():
		return
	if OmenEffects.take(_battle.game_state, cards[chosen].id):
		_battle.describe_builds()
		_battle._cue("build")
		_battle._refresh()


func _deal(offer: Array[String]) -> void:
	_offer = offer
	for card in cards:
		card.queue_free()
	cards.clear()
	visible = not offer.is_empty()
	for i in offer.size():
		var card := OmenCard.new(offer[i])
		card.position = CARD.position + Vector2(0, i * CARD_STEP)
		card.size = CARD.size
		card.pressed.connect(choose.bind(i))
		add_child(card)
		cards.append(card)
	choose(-1)
	if not visible:
		return
	grace = InputGrace.new()
	# Put the tool, selection and wheel down; the board sees no input until a card is taken
	_battle.focus.start_wave()
	_battle.wheel.cancel()
	_battle.board.forget()


## A menu or dialog on top has the player's attention.
func _held() -> bool:
	return _battle.paused or _battle.leave_dialog.visible


func _input(event: InputEvent) -> void:
	if not visible or _held():
		return
	if grace.blocks(event):
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.keycode == KEY_ESCAPE:
		return
	# Every other key stops here, so no hotkey builds or starts a wave behind the cards.
	get_viewport().set_input_as_handled()
	if event.echo:
		return
	match event.keycode:
		KEY_DOWN, KEY_RIGHT:
			choose((chosen + 1) % cards.size())
		KEY_UP, KEY_LEFT:
			choose((maxi(chosen, 0) + cards.size() - 1) % cards.size())
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			take()
		_:
			var digit := WHEEL.BUILD_KEYS.find(event.physical_keycode)
			if digit < 0:
				digit = WHEEL.PAD_KEYS.find(event.physical_keycode)
			if digit >= 0 and digit < cards.size():
				choose(digit)


func _draw() -> void:
	RuneBox.paint(self, Rect2(Vector2.ZERO, size), Color("10142bf5"), OmenCard.GOLD)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(0, 46), "An omen stirs", 1, size.x, 30, OmenCard.GOLD)
	var rule := "Take one. Its power and its threat last until this battle ends."
	draw_string(font, Vector2(0, 76), rule, 1, size.x, 19, CREAM)
