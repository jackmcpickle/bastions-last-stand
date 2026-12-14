extends ColorRect

signal resume_requested
signal levels_requested
signal speed_requested(value: int)

var speeds: Array[Button] = []
var sound: Button
var health: Button
var motion: Button
var volume: HSlider
var percent: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color("080b20cf")
	mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := ColorRect.new()
	panel.color = Color("191e37")
	panel.position = Vector2(396, 88)
	panel.size = Vector2(488, 544)
	add_child(panel)
	_label("Paused", 432, 112, 31, Color("ffd585"))
	_label("Sound effects", 432, 209)
	sound = _button(700, 200, 148, _toggle_sound)
	volume = HSlider.new()
	volume.position = Vector2(432, 262)
	volume.size = Vector2(344, 32)
	volume.step = 1
	volume.value = round(SceneManager.sfx_volume * 100)
	volume.value_changed.connect(_change_volume)
	add_child(volume)
	percent = _label("", 792, 265)
	_label("Enemy health bars", 432, 321)
	health = _button(700, 310, 148, _toggle_health)
	_label("Reduced motion", 432, 380)
	motion = _button(700, 369, 148, _toggle_motion)
	_label("Game speed", 432, 441)
	for i in 4:
		var button := _button(580 + i * 68, 430, 64, speed_requested.emit.bind(i + 1))
		button.text = "%d×" % (i + 1)
		button.toggle_mode = true
		button.get_theme_stylebox("pressed").bg_color = Color("197368")
		speeds.append(button)
	_button(432, 498, 416, resume_requested.emit, true).text = "Resume   ·   Esc"
	_button(432, 554, 416, levels_requested.emit).text = "Back to levels"
	_sync()


func _label(caption: String, x: int, y: int, px := 18, tint := Color("fff4de")) -> Label:
	var label := Label.new()
	label.position = Vector2(x, y)
	label.text = caption
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", tint)
	add_child(label)
	return label


func _button(x: int, y: int, width: int, callback: Callable, primary := false) -> Button:
	var b := Button.new()
	b.position = Vector2(x, y)
	b.size = Vector2(width, 46)
	b.add_theme_font_size_override("font_size", 18)
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		var base := Color("197368") if primary else Color("323b5d")
		style.bg_color = base if state == "normal" else base.lightened(0.12)
		style.border_width_bottom = 3
		style.border_color = Color("0d1228")
		b.add_theme_stylebox_override(state, style)
	b.pressed.connect(callback)
	add_child(b)
	return b


func show_speed(value: int) -> void:
	for i in speeds.size():
		speeds[i].set_pressed_no_signal(i + 1 == value)


func _sync() -> void:
	sound.text = "Off" if SceneManager.sfx_muted else "On"
	percent.text = "%d%%" % int(volume.value)
	health.text = "On" if SceneManager.health_bars else "Off"
	motion.text = "On" if SceneManager.reduced_motion else "Off"


func _toggle_sound() -> void:
	SceneManager.toggle_sfx_mute()
	_sync()


func _change_volume(value: float) -> void:
	SceneManager.set_sfx_volume(value / 100.0)
	_sync()


func _toggle_health() -> void:
	SceneManager.health_bars = not SceneManager.health_bars
	SceneManager.save_settings()
	_sync()


func _toggle_motion() -> void:
	SceneManager.reduced_motion = not SceneManager.reduced_motion
	SceneManager.save_settings()
	_sync()
