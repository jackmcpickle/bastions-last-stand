extends Control

## Talents: spend the points earned in the campaign on the two schools of the player's
## side. Every rule lives in ProgressionManager; this screen only asks and shows.

const MAIN_HUB_SCENE := "res://ui/screens/main_hub.tscn"
const BATTLE_SCENE := "res://ui/screens/battle_screen.tscn"
const GOLD := Color("ffd585")
const WHITE := Color("fff4de")
const MUTED := FactionCard.MUTED
const HEADER := Rect2(24, 12, 1232, 84)
const COLUMN_TOP := 104
const ROWS_TOP := 34

## Tests set this to see where the screen goes without changing scene.
var navigate := Callable()
var _rows: Array[TalentRow] = []
var _spent := {}
var _points: Label
var _earned: Label
var _gold: Label
var _reset: Button
var _reset_reason: Label
var _confirm: ColorRect
var _detail: Label
var _school_tabs: Array[Button] = []
var _selected := 0
var _portrait := false
var _leaving := false


func _ready() -> void:
	ValleyBackdrop.behind(self, ProgressionManager.side(), 0.5)
	var side := ProgressionManager.side()
	var accent: Color = FactionCard.SIDES[side].accent if side != "" else GOLD
	var panel := Panel.new()
	panel.name = "Header"
	panel.position = HEADER.position
	panel.size = HEADER.size
	panel.add_theme_stylebox_override("panel", FactionCard.panel_style(accent))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var leave := TalentRow.button("Back", Rect2(40, 30, 116, 48), GOLD)
	leave.name = "Back"
	leave.tooltip_text = (
		"Return to the battle (Esc)" if _returns_to_battle() else "Return to the level list (Esc)"
	)
	leave.pressed.connect(back)
	add_child(leave)
	leave.grab_focus()
	if side == "":
		var message := _label("NoSide", Rect2(180, 40, 900, 30), 20, WHITE)
		message.text = "Choose a side on the title screen to unlock talents."
		message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		PortraitLayout.bind(self, _layout)
		return
	_build_header(side, accent)
	var x := 24
	for school: String in TalentTable.SCHOOLS:
		if TalentTable.SCHOOLS[school] == side:
			_build_school(school, x, accent)
			x += 624
	for school: String in _spent:
		var i := _school_tabs.size()
		var tab := TalentRow.button(
			school.capitalize(), Rect2(24 + 360 * i, 268, 352, 80), accent, 26
		)
		tab.toggle_mode = true
		# The open tab stays pressed, so gold is left for hover and focus.
		tab.get_theme_stylebox("pressed").border_color = (
			tab.get_theme_stylebox("normal").border_color
		)
		tab.pressed.connect(_select_school.bind(i))
		tab.hide()
		add_child(tab)
		_school_tabs.append(tab)
	_build_confirmation()
	PortraitLayout.bind(self, _layout)
	ProgressionManager.talents_changed.connect(refresh)
	refresh()


func _select_school(index: int) -> void:
	_selected = index
	for i in _school_tabs.size():
		_school_tabs[i].button_pressed = index == i
		get_node(_spent.keys()[i]).visible = not _portrait or index == i


## Tall shows one school at a time, chosen with a tab, under a taller header.
func _layout(tall: bool) -> void:
	_portrait = tall
	var header := {
		"NoSide": Rect2(212, 30, 504, 90),
		"Header": Rect2(24, 16, 712, 234),
		"Back": Rect2(44, 36, 144, 72),
		"Emblem": Rect2(214, 44, 44, 44),
		"Side": Rect2(280, 32, 400, 42),
		"Heading": Rect2(280, 74, 240, 30),
		"Points": Rect2(44, 122, 340, 36),
		"Earned": Rect2(44, 164, 340, 30),
		"Gold": Rect2(44, 202, 340, 32),
		"Reset": Rect2(410, 124, 304, 70),
		"ResetReason": Rect2(410, 200, 304, 32)
	}
	for key: String in header:
		var child: Control = get_node_or_null(key)
		if not child:
			continue
		var box := PortraitLayout.wide_rect(child)
		if not child.has_meta("px"):
			child.set_meta("px", child.get_theme_font_size("font_size"))
		var px: int = child.get_meta("px")
		child.add_theme_font_size_override("font_size", maxi(px, 20) if tall else px)
		if tall:
			box = header[key]
		child.position = box.position
		child.size = box.size
	for school: String in _spent:
		var panel: Panel = get_node(school)
		var wide := PortraitLayout.wide_rect(panel)
		panel.position = Vector2(24, 368) if tall else wide.position
		panel.scale = Vector2.ONE * (1.17 if tall else 1.0)
		panel.size.y = 826 if tall else wide.size.y
	for tab in _school_tabs:
		tab.visible = tall
	for row in _rows:
		row.layout(tall)
	_select_school(_selected)
	if _confirm:
		PortraitLayout.modal(_confirm, tall)
	queue_redraw()


## Redraws every number from ProgressionManager.
func refresh() -> void:
	var ranks := ProgressionManager.talent_ranks()
	var gold := ProgressionManager.total_gold
	var cost := TalentProgress.RESPEC_GOLD_COST
	_points.text = "Talent points: %d available" % ProgressionManager.talent_points_available()
	_earned.text = "%d earned in the campaign" % ProgressionManager.talent_points_earned()
	_gold.text = "Gold: %d" % gold
	for school: String in _spent:
		var spent := Talents.spent_in_school(ranks, school)
		_spent[school].text = "%s spent" % TalentText.points(spent)
	for row in _rows:
		row.refresh()
	_reset.disabled = ranks.is_empty() or gold < cost
	_reset_reason.text = ""
	if ranks.is_empty():
		_reset_reason.text = "No talents to reset"
	elif gold < cost:
		_reset_reason.text = "Need %d more gold" % (cost - gold)
	_reset.tooltip_text = _reset_reason.text
	_detail.text = (
		"You get %s back and pay %d gold." % [TalentText.points(Talents.spent(ranks)), cost]
	)


## Opens the question; nothing is reset until the player confirms.
func ask_reset() -> void:
	if _leaving or not _confirm or _reset.disabled:
		return
	_confirm.show()
	_confirm.get_node("Keep").grab_focus()


func cancel_reset() -> void:
	if _confirm and _confirm.visible:
		_confirm.hide()
		_reset.grab_focus()


func confirm_reset() -> void:
	if not _confirm or not _confirm.visible:
		return
	_confirm.hide()
	ProgressionManager.respec_talents()


## Returns to the battle when the castle opened this screen, otherwise to the level list.
func back() -> void:
	if _leaving:
		return
	_leaving = true
	var scene := BATTLE_SCENE if _returns_to_battle() else MAIN_HUB_SCENE
	ProgressionManager.talents_from_battle = false
	SceneManager.go_to(scene, navigate)


func _returns_to_battle() -> bool:
	return ProgressionManager.talents_from_battle and ProgressionManager.current_level != null


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _confirm and _confirm.visible:
		cancel_reset()
	else:
		back()


func _build_header(side: String, accent: Color) -> void:
	var emblem := FactionCard.Emblem.new(side, 44)
	emblem.name = "Emblem"
	emblem.position = Vector2(172, 32)
	add_child(emblem)
	_label("Side", Rect2(228, 26, 270, 32), 23, accent).text = FactionCard.SIDES[side].title
	_label("Heading", Rect2(228, 58, 270, 22), 15, MUTED).text = "Talents"
	_points = _label("Points", Rect2(510, 26, 280, 30), 20, GOLD)
	_earned = _label("Earned", Rect2(510, 58, 280, 22), 15, MUTED)
	_gold = _label("Gold", Rect2(800, 26, 160, 30), 20, WHITE)
	var caption := "Reset talents (%d gold)" % TalentProgress.RESPEC_GOLD_COST
	_reset = TalentRow.button(caption, Rect2(972, 20, 268, 48), accent)
	_reset.name = "Reset"
	_reset.pressed.connect(ask_reset)
	add_child(_reset)
	_reset_reason = _label("ResetReason", Rect2(972, 70, 268, 20), 13, MUTED)
	_reset_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _build_school(school: String, x: int, accent: Color) -> void:
	var column := Panel.new()
	column.name = school
	column.position = Vector2(x, COLUMN_TOP)
	column.size = Vector2(TalentRow.ROW_SIZE.x, ROWS_TOP + TalentRow.ROW_SIZE.y * 6)
	column.add_theme_stylebox_override("panel", FactionCard.panel_style(accent))
	add_child(column)
	var title := TalentRow.label("Title", Rect2(16, 6, 300, 26), 19, accent)
	title.text = school.capitalize()
	column.add_child(title)
	var spent := TalentRow.label("Spent", Rect2(292, 9, 300, 22), 14, MUTED)
	spent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(spent)
	_spent[school] = spent
	var y := ROWS_TOP
	for talent_id: String in TalentTable.TALENTS:
		if TalentTable.TALENTS[talent_id].school != school:
			continue
		var row := TalentRow.new()
		row.position = Vector2(0, y)
		column.add_child(row)
		row.setup(talent_id, accent)
		_rows.append(row)
		y += int(TalentRow.ROW_SIZE.y)


func _build_confirmation() -> void:
	_confirm = ColorRect.new()
	_confirm.name = "Confirm"
	_confirm.color = Color(0.03, 0.04, 0.1, 0.82)
	_confirm.size = Vector2(1280, 720)
	_confirm.hide()
	add_child(_confirm)
	var panel := Panel.new()
	panel.position = Vector2(310, 206)
	panel.size = Vector2(660, 308)
	panel.add_theme_stylebox_override("panel", FactionCard.panel_style(GOLD))
	_confirm.add_child(panel)
	var question := TalentRow.label("Question", Rect2(310, 240, 660, 44), 32, WHITE)
	question.text = "Reset all talents?"
	_detail = TalentRow.label("Detail", Rect2(310, 306, 660, 32), 21, GOLD)
	for made: Label in [question, _detail]:
		made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_confirm.add_child(made)
	var keep := TalentRow.button("Keep talents", Rect2(342, 400, 270, 80), MUTED, 22)
	keep.name = "Keep"
	keep.pressed.connect(cancel_reset)
	_confirm.add_child(keep)
	var caption := "Reset for %d gold" % TalentProgress.RESPEC_GOLD_COST
	var reset := TalentRow.button(caption, Rect2(636, 400, 302, 80), GOLD, 22)
	reset.name = "Reset"
	reset.pressed.connect(confirm_reset)
	_confirm.add_child(reset)
	# The dim blocks clicks but not focus, so keys may only move between these two
	for pair: Array in [[keep, reset], [reset, keep]]:
		var other: NodePath = pair[0].get_path_to(pair[1])
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			pair[0].set_focus_neighbor(side, other)
		pair[0].focus_next = other
		pair[0].focus_previous = other


func _label(node_name: String, rect: Rect2, px: int, color: Color) -> Label:
	var made := TalentRow.label(node_name, rect, px, color)
	add_child(made)
	return made
