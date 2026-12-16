extends Control

## Talents: spend the points earned in the campaign on the two schools of the player's
## side. Every rule lives in ProgressionManager; this screen only asks and shows.

const MAIN_HUB_SCENE := "res://ui/screens/main_hub.tscn"
const SKY := preload("res://assets/pixel/valley.png")
const GOLD := Color("ffd585")
const WHITE := Color("fff4de")
const SHADOW := Color("14182f")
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
var _leaving := false


func _ready() -> void:
	var side := ProgressionManager.side()
	var accent: Color = FactionCard.SIDES[side].accent if side != "" else GOLD
	var panel := Panel.new()
	panel.position = HEADER.position
	panel.size = HEADER.size
	panel.add_theme_stylebox_override("panel", FactionCard.panel_style(accent))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var leave := TalentRow.button("Back", Rect2(40, 30, 116, 48), GOLD)
	leave.name = "Back"
	leave.tooltip_text = "Return to the level list (Esc)"
	leave.pressed.connect(back)
	add_child(leave)
	leave.grab_focus()
	if side == "":
		var message := _label("NoSide", Rect2(180, 40, 900, 30), 20, WHITE)
		message.text = "Choose a side on the title screen to unlock talents."
		return
	_build_header(side, accent)
	var x := 24
	for school: String in TalentTable.SCHOOLS:
		if TalentTable.SCHOOLS[school] == side:
			_build_school(school, x, accent)
			x += 624
	_build_confirmation()
	ProgressionManager.talents_changed.connect(refresh)
	refresh()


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


func back() -> void:
	if _leaving:
		return
	_leaving = true
	if navigate.is_valid():
		navigate.call(MAIN_HUB_SCENE)
	else:
		get_tree().change_scene_to_file(MAIN_HUB_SCENE)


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


func _draw() -> void:
	draw_texture_rect(SKY, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(SHADOW, 0.6))
