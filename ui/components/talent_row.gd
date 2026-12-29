class_name TalentRow
extends Control

## The strip under the talent map: the chosen talent's name, rank, what it does now and at
## the next rank, and the control that buys that rank. It only asks ProgressionManager.

const WIDE := Rect2(24, 560, 1232, 148)
const TALL := Rect2(24, 1106, 712, 240)
const WHITE := Color("fff4de")
const MUTED := Color("a5adc5")
const GOLD := Color("ffd585")
## "Now" and "Next" each have room for this many lines
const TEXT_LINES := 2
## Width and font size of that text on wide and tall screens
const WIDE_TEXT := Vector2(520, 16)
const TALL_TEXT := Vector2(612, 18)
## Child -> its place on a wide and on a tall screen
const PLACES := {
	"Name": [Rect2(24, 18, 260, 34), Rect2(20, 12, 420, 36)],
	"Rank": [Rect2(24, 56, 260, 24), Rect2(500, 18, 192, 28)],
	"NowTag": [Rect2(306, 18, 52, 24), Rect2(20, 52, 52, 26)],
	"Now": [Rect2(364, 18, 520, 50), Rect2(80, 52, 612, 52)],
	"NextTag": [Rect2(306, 80, 52, 24), Rect2(20, 106, 52, 26)],
	"Next": [Rect2(364, 80, 520, 50), Rect2(80, 106, 612, 52)],
	"Buy": [Rect2(912, 22, 296, 60), Rect2(372, 162, 320, 66)],
	"Reason": [Rect2(912, 90, 296, 46), Rect2(20, 170, 336, 52)]
}

var talent_id := ""
var rank := 0
var accent := GOLD
var _name: Label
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


func _init(edge: Color) -> void:
	name = "Details"
	accent = edge
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name = _add(label("Name", Rect2(), 24, WHITE))
	_rank = _add(label("Rank", Rect2(), 17, MUTED))
	_add(label("NowTag", Rect2(), 16, MUTED)).text = "Now"
	_add(label("NextTag", Rect2(), 16, GOLD)).text = "Next"
	_now = _text("Now", MUTED)
	_next = _text("Next", WHITE)
	_buy = button("", Rect2(), accent, 20)
	_buy.name = "Buy"
	_buy.pressed.connect(_on_buy_pressed)
	add_child(_buy)
	_reason = _text("Reason", MUTED)
	layout(false)


func show_talent(new_talent_id: String) -> void:
	talent_id = new_talent_id
	refresh()


## Enter on a talent comes here, unless it cannot be bought.
func focus_buy() -> void:
	if not _buy.disabled:
		_buy.grab_focus()


## Up from Buy returns to the talent it buys.
func leads_back_to(node: Control) -> void:
	_buy.focus_neighbor_top = _buy.get_path_to(node)


func layout(tall: bool) -> void:
	var place := TALL if tall else WIDE
	position = place.position
	size = place.size
	var text := TALL_TEXT if tall else WIDE_TEXT
	for made: Label in [_now, _next, _reason]:
		made.add_theme_font_size_override("font_size", int(text.y))
	_rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if tall else HORIZONTAL_ALIGNMENT_LEFT
	_reason.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_LEFT if tall else HORIZONTAL_ALIGNMENT_CENTER
	)
	for key: String in PLACES:
		var child: Control = get_node(key)
		var box: Rect2 = PLACES[key][int(tall)]
		child.position = box.position
		child.size = box.size
	queue_redraw()


func refresh() -> void:
	var top := TalentTable.COSTS.size()
	rank = ProgressionManager.talent_rank(talent_id)
	_name.text = TalentTable.TALENTS[talent_id].name
	_rank.text = "Rank %d / %d" % [rank, top]
	_now.text = TalentText.describe(talent_id, rank) if rank > 0 else "No effect yet"
	_reason.text = ""
	if rank >= top:
		_next.text = "Highest rank reached"
		_buy.text = "Maxed"
		_buy.disabled = true
	else:
		var cost := Talents.rank_cost(rank + 1)
		var short := cost - ProgressionManager.talent_points_available()
		_next.text = TalentText.describe(talent_id, rank + 1)
		_buy.text = "Buy for %s" % TalentText.points(cost)
		_buy.disabled = not ProgressionManager.can_buy_talent(talent_id, rank + 1)
		_reason.text = TalentText.locked(talent_id, TalentNode.lock_of(talent_id))
		if _reason.text == "" and short > 0:
			_reason.text = "Need %d more %s" % [short, "point" if short == 1 else "points"]
	_buy.tooltip_text = _reason.text
	queue_redraw()


func _add(made: Label) -> Label:
	add_child(made)
	return made


func _text(node_name: String, color: Color) -> Label:
	var made := _add(label(node_name, Rect2(), 16, color))
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.add_theme_constant_override("line_spacing", -2)
	return made


func _on_buy_pressed() -> void:
	# The screen redraws when ProgressionManager reports the change
	ProgressionManager.buy_talent(talent_id, ProgressionManager.talent_rank(talent_id) + 1)


func _draw() -> void:
	RuneBox.paint(self, Rect2(Vector2.ZERO, size), Color("14182ff5"), accent)
