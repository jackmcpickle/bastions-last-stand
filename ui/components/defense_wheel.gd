extends Control

## A press-and-hold marking menu for building and upgrading defenses.
##
## The battle forwards pointer presses, moves and releases. Holding blooms small round
## options around the tile; sliding highlights one and releasing on it chooses it. A
## quick tap emits `tapped` instead. A wheel the battle opens after a tap stays open
## until the next press: on an option it chooses that option on release, elsewhere it
## closes. Animation is feedback only: hit tests use the final
## layout. The node sits at the screen origin, so every point here is in screen space.

signal tapped(point: Vector2)
signal held(point: Vector2)
signal chosen(option: Button, keep_tool: bool)
signal refused(option: Button)
signal dismissed
## A press slid away before the hold time while `yields` is on
signal slid(point: Vector2)

## Seconds a press must last before the wheel opens
const HOLD_TIME := 0.2
## The most one frame adds to a press. A slow frame also spans time before the press, so
## counting all of it would turn a quick tap into a hold that cancels on release.
const HOLD_FRAME := 0.05
## Pointer travel that opens the wheel before the hold time, so a quick flick still aims
const SLIDE := 16.0
const OPEN_TIME := 0.16
const GROW_TIME := 0.1
const CLOSE_TIME := 0.1
const OPTION := 64.0
const SMALL := 56.0
const GAP := 12.0
const MIN_RADIUS := 72.0
const LIFT := 1.15
const REACH := 6.0
## The most of the board's shorter side a grown wheel may take, which leaves room for its tip
const SHARE := 0.8
const NOTE_TIME := 1.4
const TIP_WIDTH := 300.0
## Tooltips and notices stay left of the battle sidebar, on screen
const VIEW := Rect2(4, 4, 844, 712)
const TILE := preload("res://visuals/effects/battle_effects.gd").TILE
const BUILD_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7]
const PAD_KEYS: Array[Key] = [KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4, KEY_KP_5, KEY_KP_6, KEY_KP_7]
const GOLD := Color("ffd585")
const MINT := Color("82ecd3")
const CORAL := Color("ff897c")
const INK := Color("0f1328")

## Build options by defense id, in wheel and hotkey order
var view_bounds := VIEW
## Enlarges the tooltip on the tall canvas, which a phone shows at under half size
var tip_scale := 1.0
var items := {}
## Tooltip heading and hotkey label for each option
var titles := {}
var badges := {}
## Short name drawn just outside an option, for options whose icon alone is ambiguous
var labels := {}
## Returns why a disabled option cannot be chosen
var explain: Callable
var options: Array[Button] = []
var slots := {}
var center := Vector2.ZERO
var target := Vector2.ZERO
var radius := MIN_RADIUS
var building := false
## A slide before the hold time moves the board instead of opening the wheel
var yields := false
## The side of the pressed tile on screen, which grows as the camera comes closer
var tile := float(TILE)
var opened := false
var holding := false
var highlighted: Button
## How much larger than usual the open wheel is, so it keeps pace with the tiles
var grown := 1.0
## Open progress from 0 to 1, eased per option
var bloom := 0.0
## The short message shown near a tile, such as "Need 5 more gold"
var notice := ""

var _pending := false
var _press := Vector2.ZERO
## The press moved, or began on an option. A finger held still chooses nothing, even when
## an option of the wheel opened under it.
var _aimed := false
var _held := 0.0
var _notice_at := Vector2.ZERO
var _notice_left := 0.0
var _ring := Control.new()
var _top := Control.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The tall layout moves the battle left. An empty Control whose corner is off screen is
	# not drawn at all, so give each layer the size of the board.
	size = VIEW.end
	for layer: Control in [_ring, _top]:
		layer.size = VIEW.end
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
	_ring.hide()
	_top.draw.connect(_draw_top)


## Draw on more of the screen than the standard board, up to `corner`.
func cover(corner: Vector2) -> void:
	size = corner
	_ring.size = corner
	_top.size = corner


func _process(delta: float) -> void:
	advance(delta, minf(delta, HOLD_FRAME))


func adopt(button: Button, extent: float) -> void:
	## Make a battle button a round wheel option. The wheel handles its input.
	button.reparent(_ring, false)
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Clipping keeps the minimum width small so a long caption cannot stretch the circle.
	button.clip_text = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 30)
	button.add_theme_constant_override("h_separation", 0)
	button.add_theme_constant_override("line_spacing", -2)
	button.add_theme_font_size_override("font_size", 13 if extent >= OPTION else 11)
	button.add_theme_color_override("font_disabled_color", Color("8d91a8"))
	button.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.35))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("181e3aeb") if state != "disabled" else Color("12162ad6")
		box.set_corner_radius_all(int(extent / 2))
		box.set_border_width_all(2)
		box.border_color = Color("7f89b8") if state != "disabled" else Color("3a4062")
		box.set_content_margin_all(2)
		box.content_margin_top = 6 if extent >= OPTION else 4
		button.add_theme_stylebox_override(state, box)
	button.size = Vector2.ONE * extent
	button.pivot_offset = button.size / 2


func add_item(key: String, button: Button) -> void:
	items[key] = button
	badges[button] = str(items.size())
	adopt(button, OPTION)


func build_key(keycode: Key) -> String:
	## The defense bound to a number key, or "" when the key is not a build hotkey
	var index := BUILD_KEYS.find(keycode)
	if index < 0:
		index = PAD_KEYS.find(keycode)
	return items.keys()[index] if index >= 0 and index < items.size() else ""


func open(point: Vector2, bounds: Rect2, choices: Array, build: bool) -> void:
	## Bloom the visible choices around `point`, shifted to stay inside `bounds`
	# The build options belong to the wheel alone. Show them before filtering, because
	# an upgrade wheel hides them and nothing else would show them again.
	for key in items:
		items[key].visible = build
	var shown: Array[Button] = []
	for button: Button in choices:
		if button.visible:
			shown.append(button)
	if shown.is_empty():
		return
	options = shown
	building = build
	_layout(point, bounds)
	opened = true
	highlighted = null
	if SceneManager.reduced_motion:
		bloom = 1.0
	_place()


func close() -> void:
	if not opened:
		return
	opened = false
	highlighted = null
	if SceneManager.reduced_motion:
		bloom = 0.0
	_place()
	dismissed.emit()


func cancel() -> void:
	## Forget any press in progress and close without choosing
	_pending = false
	holding = false
	close()


func press(point: Vector2) -> void:
	if holding:
		return
	if opened:
		# A wheel left open by a tap: a press on an option picks it on release, and a
		# press anywhere else only closes the wheel.
		var option := option_at(point)
		if option:
			holding = true
			_aimed = true
			_highlight(option)
		else:
			close()
		return
	holding = true
	_pending = true
	_press = point
	_aimed = false
	_held = 0.0


func drag(point: Vector2) -> void:
	_aim(point)
	if _pending and point.distance_to(_press) > SLIDE:
		_pending = false
		if yields:
			holding = false
			slid.emit(_press)
			return
		held.emit(_press)
	if opened and (_aimed or not holding):
		_highlight(option_at(point))


func release(point: Vector2, keep_tool := false) -> void:
	if not holding:
		return
	holding = false
	if _pending:
		_pending = false
		tapped.emit(_press)
		return
	_aim(point)
	var option := option_at(point) if _aimed else null
	if option and option.disabled:
		refused.emit(option)
	elif option:
		chosen.emit(option, keep_tool)
	close()


func _aim(point: Vector2) -> void:
	_aimed = _aimed or point.distance_to(_press) > SLIDE


func advance(delta: float, hold_delta := delta) -> void:
	## Step the hold timer, the bloom and the notice. Tests call this as their clock.
	var goal := 1.0 if opened else 0.0
	if bloom != goal:
		var span := OPEN_TIME if opened else CLOSE_TIME
		bloom = goal if SceneManager.reduced_motion else move_toward(bloom, goal, delta / span)
		_place()
	if _pending:
		_held += hold_delta
		if _held >= HOLD_TIME:
			_pending = false
			held.emit(_press)
	if _notice_left > 0:
		_notice_left = maxf(0, _notice_left - delta)
		if _notice_left == 0:
			notice = ""
		_top.queue_redraw()


func note(point: Vector2, text: String) -> void:
	## Show a short message above a tile for a moment
	notice = text
	_notice_at = point
	_notice_left = NOTE_TIME if text else 0.0
	_top.queue_redraw()


func option_at(point: Vector2) -> Button:
	## The open option under `point` in its final place, ignoring the animation
	if not opened:
		return null
	var best: Button
	var nearest := INF
	for button in options:
		var distance := point.distance_to(center + slots[button])
		if button.visible and distance <= button.size.x / 2 * grown + REACH and distance < nearest:
			best = button
			nearest = distance
	return best


func option_rects() -> Array[Rect2]:
	## Screen rectangles of the open options at their largest
	var rects: Array[Rect2] = []
	for button in options:
		if button.visible:
			var side := button.size * LIFT * grown
			rects.append(Rect2(center + slots[button] - side / 2, side))
	return rects


func tooltip_rect() -> Rect2:
	## Outside the ring, away from the highlighted option, and on screen
	if not highlighted:
		return Rect2()
	var extent := _tip_size()
	var away: Vector2 = -slots[highlighted].normalized()
	var sides := [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]
	# Prefer above or below, which leaves the board's columns and the sidebar clear.
	var lean := away * Vector2(0.8, 1)
	sides.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.dot(lean) > b.dot(lean))
	var rects := option_rects()
	var fallback := Rect2()
	for side: Vector2 in sides:
		var depth := absf(side.dot(extent)) / 2 + _reach() + 8
		var rect := Rect2(center + side * depth - extent / 2, extent)
		rect.position = rect.position.clamp(view_bounds.position, view_bounds.end - extent)
		if fallback == Rect2():
			fallback = rect
		if rects.all(func(other: Rect2) -> bool: return not other.intersects(rect)):
			return rect
	return fallback


func _reach() -> float:
	return radius + _widest() * LIFT / 2


func _widest() -> float:
	var widest := 0.0
	for button in options:
		widest = maxf(widest, button.size.x)
	return widest * grown


func _layout(point: Vector2, bounds: Rect2) -> void:
	var step := TAU / options.size()
	var around := 0.0
	for button in options:
		around += button.size.x + GAP
	grown = 1.0
	radius = maxf(MIN_RADIUS, around / TAU)
	var room := minf(bounds.size.x, bounds.size.y) * SHARE / (_reach() * 2)
	grown = clampf(tile / TILE, 1.0, maxf(1.0, room))
	radius *= grown
	var safe := bounds.grow(-_reach())
	center = point.clamp(safe.position, safe.end)
	target = point
	# Upgrades straddle the top. A shifted wheel turns so the press sits in a gap,
	# which keeps a release without moving a cancel.
	var start := 0.0 if building else -step / 2
	var offset := point - center
	if offset.length() > radius - OPTION / 2 * grown - REACH:
		var turn := wrapf(Vector2.UP.angle_to(offset) - step / 2 - start, -PI, PI)
		start += turn - roundf(turn / step) * step
	slots.clear()
	for i in options.size():
		slots[options[i]] = Vector2.UP.rotated(start + i * step) * radius


func _place() -> void:
	var count := options.size()
	var stagger := (OPEN_TIME - GROW_TIME) / maxi(count - 1, 1)
	for i in count:
		var button := options[i]
		var grow := _ease(clampf((bloom * OPEN_TIME - i * stagger) / GROW_TIME, 0, 1))
		var lift := LIFT if button == highlighted else 1.0
		button.scale = Vector2.ONE * maxf(grow * lift * grown, 0.01)
		button.position = center + slots[button] * grow - button.size / 2
	_ring.visible = opened or bloom > 0
	queue_redraw()
	_top.queue_redraw()


func _highlight(option: Button) -> void:
	if option != highlighted:
		highlighted = option
		_place()


func _ease(t: float) -> float:
	return 1.0 - pow(1.0 - t, 3)


func _tip_lines() -> Array[String]:
	var title: String = titles.get(highlighted, highlighted.text)
	if badges.has(highlighted):
		title += "     Key  %s" % badges[highlighted]
	var reason := ""
	if highlighted.disabled and explain.is_valid():
		reason = explain.call(highlighted)
	return [title, highlighted.tooltip_text.strip_edges(), reason]


func _tip_size() -> Vector2:
	var lines := _tip_lines()
	var font := ThemeDB.fallback_font
	var width := (TIP_WIDTH - 20) * tip_scale
	var body := font.get_multiline_string_size(
		lines[1], HORIZONTAL_ALIGNMENT_LEFT, width, int(13 * tip_scale)
	)
	return Vector2(width + 20, 36 * tip_scale + body.y + (18 * tip_scale if lines[2] else 0.0))


func _draw() -> void:
	if bloom <= 0 or options.is_empty():
		return
	var grow := _ease(bloom)
	draw_rect(
		Rect2(target - Vector2.ONE * tile / 2, Vector2.ONE * tile).grow(-1),
		Color(MINT, 0.85 * grow),
		false,
		2
	)
	draw_arc(
		center, radius * grow, 0, TAU, 96, Color(INK, 0.34 * grow), _widest() + 14 * grown, true
	)
	draw_arc(center, radius * grow, 0, TAU, 96, Color(GOLD, 0.4 * grow), 1.5, true)


func _draw_top() -> void:
	var font := ThemeDB.fallback_font
	if opened and highlighted:
		var spot: Vector2 = highlighted.position + highlighted.size / 2
		_top.draw_arc(spot, highlighted.size.x * LIFT * grown / 2 + 2, 0, TAU, 48, MINT, 2.5, true)
	if bloom > 0:
		for button in options:
			if button.visible and badges.has(button) and button.scale.x > 0.6 * grown:
				var corner := Vector2(0.72, -0.72) * button.size.x / 2 * button.scale.x
				var spot := button.position + button.size / 2 + corner
				_top.draw_circle(spot, 9 * grown, INK)
				_top.draw_arc(spot, 9 * grown, 0, TAU, 24, Color(GOLD, 0.8), 1.2, true)
				_top.draw_string(
					font,
					spot + Vector2(-9, 4.5) * grown,
					badges[button],
					HORIZONTAL_ALIGNMENT_CENTER,
					18 * grown,
					int(12 * grown),
					GOLD
				)
	if bloom > 0:
		_draw_labels(font)
	if opened and highlighted:
		_draw_tip(font)
	if _notice_left > 0 and notice:
		var alpha := clampf(_notice_left / 0.3, 0, 1)
		var extent := (
			font.get_string_size(notice, HORIZONTAL_ALIGNMENT_LEFT, -1, 15) + Vector2(22, 12)
		)
		var box := Rect2(_notice_at - Vector2(extent.x / 2, tile / 2.0 + extent.y + 4), extent)
		box.position = box.position.clamp(view_bounds.position, view_bounds.end - extent)
		_top.draw_rect(box, Color(INK, 0.9 * alpha))
		_top.draw_rect(box, Color(MINT, 0.7 * alpha), false, 1)
		_top.draw_string(
			font,
			box.position + Vector2(11, 21),
			notice,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			15,
			Color(MINT, alpha)
		)


func _draw_tip(font: Font) -> void:
	var lines := _tip_lines()
	var box := tooltip_rect()
	_top.draw_rect(box, Color(INK, 0.94))
	_top.draw_rect(box, Color(MINT, 0.55), false, 1)
	var width := box.size.x - 20
	var at := box.position + Vector2(10, 22 * tip_scale)
	var title_px := int(15 * tip_scale)
	_top.draw_string(font, at, lines[0], HORIZONTAL_ALIGNMENT_LEFT, width, title_px, GOLD)
	_top.draw_multiline_string(
		font,
		at + Vector2(0, 20 * tip_scale),
		lines[1],
		HORIZONTAL_ALIGNMENT_LEFT,
		width,
		int(13 * tip_scale),
		-1,
		Color("fff1d8")
	)
	if lines[2]:
		var foot := Vector2(at.x, box.end.y - 10)
		var px := int(13 * tip_scale)
		_top.draw_string(font, foot, lines[2], HORIZONTAL_ALIGNMENT_LEFT, -1, px, CORAL)


func _draw_labels(font: Font) -> void:
	## Each label sits on the outer side of its option, clear of the tile in the middle
	## and of the hotkey badge on the option's upper right.
	for button in options:
		if not button.visible or not labels.has(button) or button.scale.x <= 0.6 * grown:
			continue
		var spot := button.position + button.size / 2
		var text: String = labels[button]
		var px := int(12 * grown)
		var extent := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		extent += Vector2(10, 6)
		# Above an option in the top half of the ring, below one in the bottom half
		var up := -1.0 if spot.y <= center.y else 1.0
		var reach := button.size.y * button.scale.y / 2 + extent.y / 2 + 4
		var middle := spot + Vector2(0, up * reach)
		var box := Rect2(middle - extent / 2, extent)
		box.position = box.position.clamp(view_bounds.position, view_bounds.end - extent)
		_top.draw_rect(box, Color(INK, 0.88 * bloom))
		_top.draw_string(
			font,
			box.position + Vector2(5, extent.y - 6),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			px,
			Color(Color.WHITE, bloom)
		)
