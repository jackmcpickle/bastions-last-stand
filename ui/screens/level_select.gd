extends Button

## Each row is a single large click target. Child labels share its hover state.
const GOLD := Color("ffd585")
const MINT := Color("83ead0")

var _status: Control


func setup(level: LevelData, number: int, recommended: bool) -> void:
	name = level.id
	size = Vector2(336, 62)
	disabled = not ProgressionManager.is_level_unlocked(level.id)
	var stars := ProgressionManager.best_stars(level)
	var status := "Play"
	if disabled:
		status = "Locked"
		tooltip_text = "Clear level %02d to unlock" % (number - 1)
	elif stars:
		status = ""
		var rating := StarRating.new(stars, 8.0, GOLD)
		rating.position = Vector2(251, 0)
		rating.size = Vector2(rating.custom_minimum_size.x, 59)
		add_child(rating)
		_status = rating
		tooltip_text = "Replay • Best score %d / 3" % stars
	else:
		tooltip_text = "Defend the shrine for ten waves"
	var normal := Color("1f2540") if disabled else Color("343d5b")
	if recommended:
		normal = Color("186960")
	for state in ["normal", "disabled", "pressed", "hover"]:
		var style := StyleBoxFlat.new()
		style.bg_color = normal.lightened(0.13) if state == "hover" else normal
		style.border_width_bottom = 3
		style.border_color = Color("0c1026")
		add_theme_stylebox_override(state, style)
	var muted := Color("a5adc5")
	_label("%02d" % number, 16, 17, muted if disabled else MINT)
	_label(level.display_name, 56, 18, muted if disabled else Color("fff4de"))
	if status:
		_status = _label(status, 251, 16, muted if disabled else GOLD)


func set_status_position(x: int) -> void:
	_status.position.x = x


func _label(caption: String, x: int, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.position = Vector2(x, 0)
	label.size.y = 59
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label
