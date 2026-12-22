extends Control

## Side picker, the only screen that chooses or switches the side. Each side keeps its
## own campaign, and each card shows how far that campaign has got. Focusing or hovering
## a card previews that side's sky and music. Tapping a side already played switches to
## it at once. Tapping a new side opens a confirmation with a short part of its story;
## the side is saved when the player confirms.

const MAIN_HUB_SCENE := "res://ui/screens/main_hub.tscn"
const GOLD := Color("ffd585")
const WHITE := Color("fff4de")
const WARN := Color("ff8a7a")
const SAVE_FAILED := "Your choice could not be saved, so nothing changed. Try again."

## The side on the open confirmation, or "" when none is open.
var pending := ""
## Tests set this to see where the screen goes without changing scene.
var navigate := Callable()
## Swallows the rest of a double tap from the title so it cannot pick a card.
var input_grace := InputGrace.new()
## Shown at the foot of the screen when a choice could not be saved, else "".
var problem := ""
var _cards: Array[FactionCard] = []
var _confirm: ColorRect
var _question: Label
var _tagline: Label
var _lore: Label
var _detail: Label
var _join: Button
var _leave_button: Button
var _portrait := false
var _leaving := false
var _valley: ValleyBackdrop


func _ready() -> void:
	_valley = ValleyBackdrop.behind(self, SceneManager.preview_side, 0.4)
	var x := 96
	for side: String in ["light", "dark"]:
		var card := FactionCard.new()
		card.setup(side)
		card.progress = progress_text(side)
		card.position = Vector2(x, 168)
		card.focus_entered.connect(_preview.bind(side))
		card.mouse_entered.connect(_preview.bind(side))
		card.pressed.connect(pick.bind(side))
		add_child(card)
		_cards.append(card)
		x += 568
	var playing := ProgressionManager.side() != ""
	_leave_button = FactionCard.action_button(
		"Back to levels" if playing else "Back to title", Rect2(24, 24, 170, 64), FactionCard.MUTED
	)
	_leave_button.name = "Leave"
	_leave_button.pressed.connect(back)
	add_child(_leave_button)
	_build_confirmation()
	PortraitLayout.bind(self, _layout)
	var focused := ProgressionManager.side() if playing else SceneManager.preview_side
	_cards[1 if focused == "dark" else 0].grab_focus()


## The line under a card: how far that side's campaign has got.
func progress_text(side: String) -> String:
	if not ProgressionManager.has_started(side):
		return "Start this campaign" if ProgressionManager.side() != "" else "Choose this side"
	var cleared := ProgressionManager.levels_cleared(side)
	var stars := ProgressionManager.stars_earned(side)
	return (
		"%s  •  %d / %d cleared  •  %d star%s"
		% [
			"Playing" if side == ProgressionManager.side() else "Continue",
			cleared,
			ProgressionManager.campaign_levels().size(),
			stars,
			"" if stars == 1 else "s",
		]
	)


func _layout(tall: bool) -> void:
	_portrait = tall
	for i in _cards.size():
		_cards[i].position = Vector2(68, 170 + 548 * i) if tall else Vector2(96 + 568 * i, 168)
		_cards[i].scale = Vector2.ONE * (1.2 if tall else 1.0)
	_confirm.position = Vector2(-260, 0) if tall else Vector2.ZERO
	_confirm.size.y = 1360 if tall else 720
	for child: Control in _confirm.get_children():
		if not child.has_meta("wide_y"):
			child.set_meta("wide_y", child.position.y)
		child.position.y = child.get_meta("wide_y") + (320 if tall else 0)
	queue_redraw()


func _preview(side: String) -> void:
	SceneManager.preview_side = side
	MusicPlayer.play_calm(side)
	_valley.show_side(side)
	queue_redraw()


func pick(side: String) -> void:
	if _leaving or not _confirm or not FactionCard.SIDES.has(side):
		return
	if ProgressionManager.has_started(side):
		# Each side keeps its own progress, so returning to one needs no warning
		_switch(side)
		return
	var info: Dictionary = FactionCard.SIDES[side]
	var short_name: String = info.title.trim_prefix("The ")
	pending = side
	_preview(side)
	_question.text = "Join the %s?" % short_name
	_tagline.text = info.tagline
	_tagline.add_theme_color_override("font_color", info.accent)
	_lore.text = info.lore
	_detail.text = info.schools
	_join.text = "Join the %s" % short_name
	_join.add_theme_stylebox_override("focus", FactionCard.panel_style(info.accent, "focus"))
	for card in _cards:
		card.disabled = true
	_leave_button.disabled = true
	_confirm.show()
	_confirm.get_node("Back").grab_focus()


func cancel() -> void:
	if _leaving or pending == "":
		return
	var card: FactionCard = get_node(pending)
	pending = ""
	_confirm.hide()
	for each in _cards:
		each.disabled = false
	_leave_button.disabled = false
	card.grab_focus()


func confirm() -> void:
	if _leaving or pending == "":
		return
	_switch(pending)


## The story shown on the open confirmation.
func lore_text() -> String:
	return _lore.text if pending != "" else ""


## Joining goes straight to the level list. Its Story button replays the intro.
func next_scene() -> String:
	return MAIN_HUB_SCENE


## Leaves without changing side: to the level list while a side is active, else to the
## title, which offers the picker again.
func back() -> void:
	if pending == "":
		_go(MAIN_HUB_SCENE if ProgressionManager.side() != "" else SceneManager.TITLE_SCENE)


func _input(event: InputEvent) -> void:
	if input_grace.blocks(event):
		get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if pending != "":
		cancel()
	else:
		back()


func _go(scene: String) -> void:
	if _leaving:
		return
	_leaving = true
	SceneManager.go_to(scene, navigate)


func _switch(side: String) -> void:
	if not ProgressionManager.choose_side(side):
		# Nothing was saved, so stay here on the old side and say so
		if pending != "":
			cancel()
		problem = SAVE_FAILED
		queue_redraw()
		return
	problem = ""
	SceneManager.apply_side(ProgressionManager.side())
	_go(next_scene())


func _build_confirmation() -> void:
	_confirm = ColorRect.new()
	_confirm.name = "Confirm"
	_confirm.color = Color(0.03, 0.04, 0.1, 0.82)
	_confirm.size = Vector2(1280, 720)
	_confirm.hide()
	add_child(_confirm)
	var panel := Panel.new()
	panel.position = Vector2(270, 84)
	panel.size = Vector2(740, 556)
	panel.add_theme_stylebox_override("panel", FactionCard.panel_style(GOLD))
	_confirm.add_child(panel)
	_question = _label("Question", 110, 36, WHITE)
	_tagline = _label("Tagline", 162, 21, GOLD)
	_lore = _label("Lore", 210, 22, WHITE)
	_lore.size.y = 120
	_lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail = _label("Detail", 344, 20, FactionCard.MUTED)
	var warning := _label("Warning", 386, 24, GOLD)
	warning.text = "Each side keeps its own progress. You can switch any time."
	warning.size.y = 64
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var back := FactionCard.action_button("Go back", Rect2(322, 520, 270, 88), FactionCard.MUTED)
	back.name = "Back"
	back.pressed.connect(cancel)
	_confirm.add_child(back)
	_join = FactionCard.action_button("", Rect2(616, 520, 342, 88), GOLD)
	_join.name = "Join"
	_join.pressed.connect(confirm)
	_confirm.add_child(_join)


func _label(node_name: String, y: int, px: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.position = Vector2(290, y)
	label.size = Vector2(700, px + 12)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	_confirm.add_child(label)
	return label


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var centered := HORIZONTAL_ALIGNMENT_CENTER
	draw_string(font, Vector2(0, 86), "Choose your side", centered, size.x, 44, GOLD)
	var same := (
		"Your side sets your talents and story."
		if _portrait
		else "Both sides build the same towers. Your side sets your talents and your story."
	)
	RuneBox.plaque(self, Vector2(size.x / 2, 132), same, 21)
	draw_string(font, Vector2(0, 132), same, centered, size.x, 21, WHITE)
	var note := (
		"Each side keeps its own progress."
		if _portrait
		else "Each side keeps its own campaign. Switch any time from the level list."
	)
	var foot := problem if problem != "" else note
	RuneBox.plaque(self, Vector2(size.x / 2, size.y - 56), foot, 20)
	draw_string(
		font, Vector2(0, size.y - 56), foot, centered, size.x, 20, WARN if problem != "" else GOLD
	)
