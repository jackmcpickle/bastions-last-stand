extends ColorRect

signal resume_requested
signal levels_requested
signal speed_requested(value: int)

const HOTKEYS := (
	"Space  start or pause     N  call next wave     Esc  cancel or this menu\n"
	+ "Tap a tile to build, or hold, slide to an option and release\n"
	+ "1–7  build under the pointer     Shift  keep building\n"
	+ "Q / E  upgrade     S  sell     R  repair the selection"
)

const TOUCH_HELP := (
	"Tap a tile to build on it\n"
	+ "Tap a defense to upgrade, repair or sell it\n"
	+ "Pinch to zoom in and out of the map\n"
	+ "Drag to move the map"
)

var speeds: Array[Button] = []
var sound: Button
var health: Button
var motion: Button
var volume: HSlider
var percent: Label
var music: Button
var music_volume: HSlider
var music_percent: Label
var resume: Button
var help: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color("080b20cf")
	mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", RuneBox.panel(Color("191e37f8"), Color("ffd585")))
	panel.position = Vector2(396, 6)
	panel.size = Vector2(488, 710)
	add_child(panel)
	_label("Paused", 432, 52, 31, Color("ffd585"))
	_label("Sound effects", 432, 131)
	sound = _button(700, 122, 148, _toggle_sound)
	volume = _slider(178, SceneManager.sfx_volume, _change_volume)
	percent = _label("", 792, 181)
	_label("Music", 432, 237)
	music = _button(700, 228, 148, _toggle_music)
	music_volume = _slider(284, SceneManager.music_volume, _change_music_volume)
	music_percent = _label("", 792, 287)
	_label("Enemy health bars", 432, 343)
	health = _button(700, 334, 148, _toggle_health)
	_label("Reduced motion", 432, 402)
	motion = _button(700, 393, 148, _toggle_motion)
	_label("Game speed", 432, 463)
	for i in 4:
		var button := _button(580 + i * 68, 452, 64, speed_requested.emit.bind(i + 1))
		button.text = "%d×" % (i + 1)
		button.toggle_mode = true
		# The chosen speed stays pressed, so gold is left for hover and focus.
		var chosen: RuneBox = button.get_theme_stylebox("pressed")
		chosen.bg_color = Color("197368")
		chosen.border_color = Color("197368").lightened(0.25)
		speeds.append(button)
	resume = _button(432, 520, 416, resume_requested.emit, true)
	_button(432, 576, 416, levels_requested.emit).text = "Quit game"
	help = _label("", 432, 628, 13, Color("c9cde0"))
	show_help()
	_sync()


## What the keys do, or the fingers on a touchscreen
func show_help() -> void:
	resume.text = "Resume" + TouchMode.keys("   ·   Esc")
	help.text = TOUCH_HELP if TouchMode.on else HOTKEYS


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
		var base := Color("197368") if primary else Color("323b5d")
		var fill := base if state == "normal" else base.lightened(0.12)
		var edge := base.lightened(0.25) if state == "normal" else SceneManager.FOCUS_GOLD
		b.add_theme_stylebox_override(state, RuneBox.button(fill, edge))
	b.add_theme_stylebox_override("focus", SceneManager.focus_ring)
	b.pressed.connect(callback)
	add_child(b)
	return b


func _slider(y: int, value: float, callback: Callable) -> HSlider:
	var slider := HSlider.new()
	slider.position = Vector2(432, y)
	slider.size = Vector2(344, 32)
	slider.step = 1
	slider.value = round(value * 100)
	slider.value_changed.connect(callback)
	add_child(slider)
	return slider


func show_speed(value: int) -> void:
	for i in speeds.size():
		speeds[i].set_pressed_no_signal(i + 1 == value)


func _sync() -> void:
	sound.text = "Off" if SceneManager.sfx_muted else "On"
	percent.text = "%d%%" % int(volume.value)
	music.text = "Off" if SceneManager.music_muted else "On"
	music_percent.text = "%d%%" % int(music_volume.value)
	health.text = "On" if SceneManager.health_bars else "Off"
	motion.text = "On" if SceneManager.reduced_motion else "Off"


func _toggle_sound() -> void:
	SceneManager.toggle_sfx_mute()
	_sync()


func _change_volume(value: float) -> void:
	SceneManager.set_sfx_volume(value / 100.0)
	_sync()


func _toggle_music() -> void:
	SceneManager.toggle_music_mute()
	_sync()


func _change_music_volume(value: float) -> void:
	SceneManager.set_music_volume(value / 100.0)
	_sync()


func _toggle_health() -> void:
	SceneManager.health_bars = not SceneManager.health_bars
	SceneManager.save_settings()
	_sync()


func _toggle_motion() -> void:
	SceneManager.reduced_motion = not SceneManager.reduced_motion
	SceneManager.save_settings()
	_sync()


func set_portrait(tall: bool) -> void:
	# Keep the dimmer over the entire window while centering its 488px panel.
	var zoom := 1.4 if tall else 1.0
	var center := Vector2(380, 680) if tall else Vector2(640, 360)
	for child: Control in get_children():
		if not child.has_meta("wide_position"):
			child.set_meta("wide_position", child.position)
		var original: Vector2 = child.get_meta("wide_position")
		child.position = center + (original - Vector2(640, 360)) * zoom
		child.scale = Vector2.ONE * zoom
	offset_left = 60 if tall else 0
	offset_top = -120 if tall else 0
