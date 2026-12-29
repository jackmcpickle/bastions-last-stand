extends Control

## Talents: spend the points earned in the campaign along the two paths of the player's
## side. A map shows the paths and a strip below it the chosen talent. Every rule lives in
## ProgressionManager; this screen only asks and shows.

const MAIN_HUB_SCENE := "res://ui/screens/main_hub.tscn"
const BATTLE_SCENE := "res://ui/screens/battle_screen.tscn"
const GOLD := Color("ffd585")
const WHITE := Color("fff4de")
const MUTED := FactionCard.MUTED
const HEADER := Rect2(24, 12, 1232, 84)

## Tests set this to see where the screen goes without changing scene.
var navigate := Callable()
var _map: TalentMap
var _details: TalentRow
var _points: Label
var _earned: Label
var _gold: Label
var _reset: Button
var _reset_reason: Label
var _confirm: ColorRect
var _detail: Label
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
	_map = TalentMap.new(side, accent)
	_map.picked.connect(choose)
	add_child(_map)
	_details = TalentRow.new(accent)
	add_child(_details)
	_map.entered.connect(_details.focus_buy)
	_build_confirmation()
	PortraitLayout.bind(self, _layout)
	ProgressionManager.talents_changed.connect(refresh)
	choose(_first_choice())
	refresh()


## Shows a talent in the strip below the map.
func choose(talent_id: String) -> void:
	_map.choose(talent_id)
	_details.show_talent(talent_id)
	_details.leads_back_to(_map.nodes[talent_id])


## A talent the player can buy now, or the start of the first path.
func _first_choice() -> String:
	var own := TalentTree.PATHS.keys().filter(func(id: String) -> bool: return id in _map.nodes)
	for id: String in own:
		if ProgressionManager.can_buy_talent(id, ProgressionManager.talent_rank(id) + 1):
			return id
	return own[0]


## Tall runs the paths up and down under a taller header.
func _layout(tall: bool) -> void:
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
	if _map:
		_map.layout(tall)
		_details.layout(tall)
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
	_map.refresh()
	_details.refresh()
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
