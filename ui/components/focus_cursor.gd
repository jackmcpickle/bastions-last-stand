class_name FocusCursor
extends Control

## Four gold corners that glide to the button under the mouse or, when the player uses
## keys, the focused one. They breathe gently so the eye finds them.

const GOLD := Color("ffe08a")
const INK := Color("0a0e22")
const ARM := 10.0

var _box := Rect2()
var _shown := 0.0
var _clock := 0.0
var _mouse := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _input(event: InputEvent) -> void:
	# A finger also arrives as an emulated mouse, but it leaves no pointer behind.
	if event is InputEventMouseMotion:
		_mouse = event.device != InputEvent.DEVICE_ID_EMULATION
	elif event is InputEventKey or event is InputEventScreenTouch:
		_mouse = false


## The button to mark, or null when nothing useful is hovered or focused.
func target() -> BaseButton:
	var view := get_viewport()
	var control: Control = view.gui_get_hovered_control() if _mouse else null
	if not control is BaseButton:
		control = view.gui_get_focus_owner()
	var button := control as BaseButton
	if button and button.is_visible_in_tree() and not button.disabled:
		return button
	return null


func _process(delta: float) -> void:
	var button := target()
	if not button:
		if _shown > 0:
			_shown = 0.0
			queue_redraw()
		return
	var goal := button.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, button.size)
	if _shown <= 0 or SceneManager.reduced_motion:
		if goal != _box or _shown <= 0:
			_box = goal
			_shown = 1.0
			queue_redraw()
		return
	_clock += delta
	var pull := 1.0 - exp(-delta * 22.0)
	_box.position = _box.position.lerp(goal.position, pull)
	_box.size = _box.size.lerp(goal.size, pull)
	queue_redraw()


func _draw() -> void:
	if _shown <= 0:
		return
	var box := _box.grow(4 + roundf(1.5 + 1.5 * sin(_clock * 4.0)))
	box = Rect2(box.position.round(), box.size.round())
	for layer: Array in [[INK, 1.0], [GOLD, 0.0]]:
		for corner in 4:
			var right := corner % 2 == 1
			var low := corner > 1
			var at := Vector2(
				box.end.x if right else box.position.x, box.end.y if low else box.position.y
			)
			var turn := Vector2(-1 if right else 1, -1 if low else 1)
			for size_of: Vector2 in [Vector2(ARM, 3), Vector2(3, ARM)]:
				draw_rect(Rect2(at, size_of * turn).abs().grow(layer[1]), layer[0])
