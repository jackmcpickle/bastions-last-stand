class_name PortraitLayout
extends Node

## Keep the game's landscape coordinate system on legacy screens. On supported
## scenes the window handles letterboxing and translates pointer input for us.
const WIDE := Vector2i(1280, 720)
const TALL := Vector2i(760, 1360)

var _layout: Callable
var _window: Window


static func bind(screen: Control, layout: Callable) -> void:
	if screen != screen.get_tree().current_scene:
		return
	var adapter := PortraitLayout.new()
	adapter._layout = layout
	screen.add_child(adapter)


func _ready() -> void:
	_window = get_window()
	# Finish the engine’s stretch calculation before changing the reference size.
	_window.size_changed.connect(_resize, CONNECT_DEFERRED)
	_resize()


func _resize() -> void:
	var tall := _window.size.y > _window.size.x
	var target := TALL if tall else WIDE
	if _window.content_scale_size == target:
		return
	_window.content_scale_size = target
	_layout.call(tall)


func _exit_tree() -> void:
	_window.size_changed.disconnect(_resize)
	_window.content_scale_size = WIDE


static func battle_controls(tall: bool, controls: Array, buttons: Array) -> void:
	var narrow := [
		Rect2(100, 728, 246, 82),
		Rect2(360, 728, 420, 82),
		Rect2(100, 824, 212, 74),
		Rect2(324, 824, 220, 74),
		Rect2(556, 824, 224, 74)
	]
	for i in controls.size():
		var button: Button = controls[i]
		if not button.has_meta("wide_rect"):
			button.set_meta("wide_rect", button.get_rect())
		var box: Rect2 = narrow[i] if tall else button.get_meta("wide_rect")
		button.add_theme_font_size_override("font_size", 24 if tall else (20 if i == 1 else 17))
		button.position = box.position
		button.size = box.size
	var row := 0
	for button: Button in buttons:
		button.position = (
			Vector2(100 + 346 * (row % 2), 943 + 70 * (row >> 1))
			if tall
			else Vector2(880, 226 + row * 51)
		)
		button.add_theme_font_size_override("font_size", 22 if tall else 17)
		button.size = Vector2(334, 62) if tall else Vector2(340, 46)
		row += 1
