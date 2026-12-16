extends Control

## All coordinates are relative to the wheel centre. Keep the target cell separate
## from the centre so edge tiles can use the same layout as interior tiles.
const RADIUS := 236
const GOLD := Color("ffd585")
const MINT := Color("82ecd3")

var items := {}
var target := Vector2.ZERO
var building := false
var badge: Texture2D


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func attach(button: Button, offset: Vector2, extent: Vector2, roundness: int) -> void:
	button.reparent(self, false)
	button.size = extent
	button.position = (offset - extent / 2).round()
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_disabled_color", Color("adafc6"))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := button.get_theme_stylebox(state) as StyleBoxFlat
		box.set_corner_radius_all(roundness)
		box.set_border_width_all(2)
		box.border_color = Color("535b79") if state == "normal" else MINT
		if state == "disabled":
			box.border_color = Color("393e59")
		box.content_margin_left = 4
		box.content_margin_right = 4


func add_item(key: String, button: Button, index: int, count: int) -> void:
	items[key] = button
	var offset := Vector2.UP.rotated(TAU * index / count) * 174
	attach(button, offset, Vector2(114, 114), 57)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 36)
	button.get_theme_stylebox("disabled").bg_color = Color("212539")
	button.add_theme_color_override("font_disabled_color", Color("acafbf"))


func open_at(point: Vector2, bounds: Rect2, icon: Texture2D) -> void:
	building = icon == null
	badge = icon
	var safe := bounds.grow(-RADIUS)
	position = point.clamp(safe.position, safe.end)
	target = point - position
	for button in items.values():
		button.visible = building
	show()
	queue_redraw()


func covers(point: Vector2) -> bool:
	return point.distance_to(position) <= RADIUS


func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS, Color("111429ee"), true, -1, true)
	if target.length() > 85:
		draw_circle(target, 22, MINT, false, 3, true)
	draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 128, GOLD, 3, true)
	if building:
		draw_arc(Vector2.ZERO, 105, 0, TAU, 96, Color("495174"), 2, true)
		draw_string(
			ThemeDB.fallback_font,
			Vector2(-90, -45),
			"BUILD",
			HORIZONTAL_ALIGNMENT_CENTER,
			180,
			20,
			GOLD
		)
	else:
		draw_texture_rect(badge, Rect2(-24, -52, 48, 48), false)
