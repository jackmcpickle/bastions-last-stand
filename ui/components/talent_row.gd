class_name TalentRow
extends Control

## One talent on the Talents screen: name, rank pips, what it does now and at the next
## rank, and the control that buys that rank. It only asks ProgressionManager.

const ROW_SIZE := Vector2(608, 96)
const WHITE := Color("fff4de")
const MUTED := Color("a5adc5")
const GOLD := Color("ffd585")
const TEXT_WIDTH := 372
const TEXT_PX := 13
## Rows are laid out for two lines of text for each of "Now" and "Next".
const TEXT_LINES := 2
## Width and font size of that text on tall screens
const TALL_TEXT := Vector2(374, 15)

var talent_id := ""
var rank := 0
var accent := GOLD
var _rank: Label
var _now: Label
var _next: Label
var _buy: Button
var _reason: Label


## A hub-coloured button with a faded disabled state.
static func button(caption: String, rect: Rect2, edge: Color, px := 17) -> Button:
	var made := FactionCard.action_button(caption, rect, edge)
	made.add_theme_font_size_override("font_size", px)
	made.add_theme_color_override("font_disabled_color", MUTED.darkened(0.25))
	var off := RuneBox.button(Color("1f2540"), Color("3a4160"), 0)
	made.add_theme_stylebox_override("disabled", off)
	return made


static func label(node_name: String, rect: Rect2, px: int, color: Color) -> Label:
	var made := Label.new()
	made.name = node_name
	made.position = rect.position
	made.size = rect.size
	made.add_theme_font_size_override("font_size", px)
	made.add_theme_color_override("font_color", color)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


func setup(new_talent_id: String, edge: Color) -> void:
	talent_id = new_talent_id
	name = new_talent_id
	accent = edge
	size = ROW_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := _add(label("Name", Rect2(16, 4, 230, 24), 17, WHITE))
	title.text = TalentTable.TALENTS[talent_id].name
	_rank = _add(label("Rank", Rect2(346, 6, 60, 20), 14, MUTED))
	_add(label("NowTag", Rect2(16, 27, 40, 18), TEXT_PX, MUTED)).text = "Now"
	_add(label("NextTag", Rect2(16, 60, 40, 18), TEXT_PX, GOLD)).text = "Next"
	_now = _text("Now", 27, MUTED)
	_next = _text("Next", 60, WHITE)
	_buy = button("", Rect2(444, 12, 148, 48), accent, 16)
	_buy.name = "Buy"
	_buy.pressed.connect(_on_buy_pressed)
	add_child(_buy)
	_reason = _add(label("Reason", Rect2(444, 64, 148, 20), TEXT_PX, MUTED))
	_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	refresh()


func layout(tall: bool) -> void:
	var wide := PortraitLayout.wide_rect(self)
	position.y = 34 + (wide.position.y - 34) * 1.375 if tall else wide.position.y
	size.y = 132 if tall else 96
	for child: Control in get_children():
		var box := PortraitLayout.wide_rect(child)
		if not child.has_meta("px"):
			child.set_meta("px", child.get_theme_font_size("font_size"))
		var px: int = child.get_meta("px")
		child.add_theme_font_size_override("font_size", maxi(px, 16) if tall else px)
		if tall and child in [_now, _next]:
			child.add_theme_font_size_override("font_size", int(TALL_TEXT.y))
		if tall:
			if child == _buy:
				box.size.y = 70
			elif child == _reason:
				box.position.y = 88
			elif child in [_now, _next] or child.name in ["NowTag", "NextTag"]:
				box.position.y = 32 if box.position.y == 27 else 80
				box.size.y = 48
				if child in [_now, _next]:
					box.position.x = 66
					box.size.x = TALL_TEXT.x
		child.position = box.position
		child.size = box.size


func refresh() -> void:
	var top := TalentTable.COSTS.size()
	rank = ProgressionManager.talent_rank(talent_id)
	_rank.text = "%d / %d" % [rank, top]
	_now.text = TalentText.describe(talent_id, rank) if rank > 0 else "No effect yet"
	_reason.text = ""
	if rank >= top:
		_next.text = "Highest rank reached"
		_buy.text = "Maxed"
		_buy.disabled = true
		_reason.text = "No ranks left"
	else:
		var cost := Talents.rank_cost(rank + 1)
		var short := cost - ProgressionManager.talent_points_available()
		_next.text = TalentText.describe(talent_id, rank + 1)
		_buy.text = "Buy for %s" % TalentText.points(cost)
		_buy.disabled = not ProgressionManager.can_buy_talent(talent_id, rank + 1)
		if _buy.disabled:
			_reason.text = "Not available"
			if short > 0:
				_reason.text = "Need %d more %s" % [short, "point" if short == 1 else "points"]
	_buy.tooltip_text = _reason.text
	queue_redraw()


func _add(made: Label) -> Label:
	add_child(made)
	return made


func _text(node_name: String, y: int, color: Color) -> Label:
	var made := _add(label(node_name, Rect2(58, y, TEXT_WIDTH, 34), TEXT_PX, color))
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.add_theme_constant_override("line_spacing", -2)
	return made


func _on_buy_pressed() -> void:
	# The screen redraws every row when ProgressionManager reports the change
	ProgressionManager.buy_talent(talent_id, ProgressionManager.talent_rank(talent_id) + 1)


func _draw() -> void:
	draw_rect(Rect2(16, 0, size.x - 32, 1), Color(MUTED, 0.25))
	for i in TalentTable.COSTS.size():
		var pip := Rect2(254 + i * 17, 10, 12, 12)
		if i < rank:
			draw_rect(pip, accent)
		else:
			draw_rect(pip.grow(-1), Color(MUTED, 0.7), false, 2)
