extends Button

## Each row is a single large click target. Child labels share its hover state.
const GOLD := Color("ffd585")
const MINT := Color("83ead0")

var _status: Control
var _glint := false
var _clock := 0.0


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
		var fill := normal.lightened(0.13) if state == "hover" else normal
		var raised := 0.0 if disabled else 4.0
		var edge := normal.lightened(0.08 if disabled else 0.22)
		if state in ["pressed", "hover"] and not disabled:
			edge = SceneManager.FOCUS_GOLD
		add_theme_stylebox_override(state, RuneBox.button(fill, edge, raised))
	add_theme_stylebox_override("focus", SceneManager.focus_ring)
	_glint = recommended
	var muted := Color("a5adc5")
	_label("%02d" % number, 16, 17, muted if disabled else MINT)
	_label(level.display_name, 56, 18, muted if disabled else Color("fff4de"))
	if status:
		_status = _label(status, 251, 16, muted if disabled else GOLD)


## A battle on this level waits to be continued.
func mark_unfinished(wave: int) -> void:
	var x := _status.position.x
	_status.queue_free()
	_status = _label("Wave %d ›" % wave, int(x), 16, GOLD)
	tooltip_text = "Continue your battle at wave %d, or start again" % wave


## A band of light crosses the next level to play every few seconds.
func _process(delta: float) -> void:
	if not _glint or SceneManager.reduced_motion:
		return
	_clock += delta
	queue_redraw()


func _draw() -> void:
	var x := roundf(fmod(_clock, 3.6) / 0.9 * (size.x + 60)) - 50
	if not _glint or x < 6 or x > size.x - 38:
		return
	for i in 6:
		draw_rect(Rect2(x + (5 - i) * 4, 4 + i * 8, 14, 8), Color(1, 1, 1, 0.13))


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
