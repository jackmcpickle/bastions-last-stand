class_name IrisWipe
extends Control

## A pixel iris that opens on each new screen. The screen is already live underneath, so
## the wipe never delays a tap.

const TIME := 0.42
const BLOCK := 16.0
const NIGHT := Color("0a0c1e")

## 0 when shut and 1 when fully open
var opening := 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)
	hide()


func play() -> void:
	if SceneManager.reduced_motion:
		return
	opening = 0.0
	show()
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	# A slow first frame while a screen loads must not skip the whole wipe.
	opening = minf(1.0, opening + minf(delta, 0.05) / TIME)
	if opening >= 1.0:
		hide()
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var middle := (size / 2 / BLOCK).round() * BLOCK
	var radius := size.length() / 2 * pow(opening, 1.6)
	for row in ceili(size.y / BLOCK) + 1:
		var y := row * BLOCK
		var away := absf(y + BLOCK / 2 - middle.y)
		var half := 0.0
		if away < radius:
			half = floorf(sqrt(radius * radius - away * away) / BLOCK) * BLOCK
		if half <= 0:
			draw_rect(Rect2(0, y, size.x, BLOCK), NIGHT)
			continue
		draw_rect(Rect2(0, y, middle.x - half, BLOCK), NIGHT)
		draw_rect(Rect2(middle.x + half, y, size.x - middle.x - half, BLOCK), NIGHT)
