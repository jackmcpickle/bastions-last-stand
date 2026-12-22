class_name RuneBox
extends StyleBox

## The game's panel and button shape: stepped pixel corners, a lit top edge and, on
## large panels, gold brackets with a rune set in the top edge. It takes the same colour
## names as StyleBoxFlat, so a screen can recolour a button in place.

## One step of a corner, matching the two-pixel grain of the battlefield
const STEP := 2.0
const INK := Color("0a0e22")

var bg_color := Color("303655"):
	set(value):
		bg_color = value
		emit_changed()
var border_color := Color.TRANSPARENT:
	set(value):
		border_color = value
		emit_changed()
var draw_center := true
## A darker band along the bottom that makes a button look raised
var lip := 0.0
## Corner brackets and a rune, for large panels
var ornate := false
## A second line outside the edge, so focus shows on a button whose edge is already gold
var bold := false


## A raised button face with an edge.
static func button(fill: Color, edge: Color, raised := 4.0) -> RuneBox:
	var made := RuneBox.new()
	made.bg_color = fill
	made.border_color = edge
	made.lip = raised
	made.set_content_margin_all(4)
	return made


## A large panel with brackets in `edge`.
static func panel(fill: Color, edge: Color) -> RuneBox:
	var made := RuneBox.new()
	made.bg_color = fill
	made.border_color = edge
	made.ornate = true
	return made


## Draws a panel straight onto `canvas`, for screens that paint their own.
static func paint(canvas: CanvasItem, rect: Rect2, fill: Color, edge: Color) -> void:
	panel(fill, edge)._draw(canvas.get_canvas_item(), rect)


## A dark plaque behind a centred line of text, so scenery never hides the words.
static func plaque(canvas: CanvasItem, middle: Vector2, caption: String, px: int) -> void:
	var width := ThemeDB.fallback_font.get_string_size(caption, 0, -1, px).x + 44
	var box := Rect2(middle.x - width / 2, middle.y - px - 8, width, px + 24)
	button(Color("14182fd8"), Color("6d76a0"), 0)._draw(canvas.get_canvas_item(), box)


func _draw(canvas: RID, rect: Rect2) -> void:
	if rect.size.x < STEP * 6 or rect.size.y < STEP * 6:
		if draw_center:
			_fill(canvas, rect, bg_color)
		return
	if draw_center:
		_body(canvas, rect, bg_color)
		if lip > 0:
			var low := Vector2(rect.position.x + STEP * 2, rect.end.y - STEP - lip)
			var width := rect.size.x - STEP * 4
			_fill(canvas, Rect2(low, Vector2(width, lip)), bg_color.darkened(0.42))
		var top := rect.position + Vector2(STEP * 3, STEP)
		var shine := Color(1, 1, 1, 0.16 * bg_color.a)
		_fill(canvas, Rect2(top, Vector2(rect.size.x - STEP * 6, STEP)), shine)
	if ornate:
		_outline(canvas, rect, Color(border_color, border_color.a * 0.32))
		_brackets(canvas, rect)
	elif border_color.a > 0:
		_outline(canvas, rect, border_color)
		if bold:
			_outline(canvas, rect.grow(STEP), border_color)


func _fill(canvas: RID, rect: Rect2, color: Color) -> void:
	RenderingServer.canvas_item_add_rect(canvas, rect, color)


## Three slabs that overlap nowhere, so a translucent panel keeps one even shade.
func _body(canvas: RID, rect: Rect2, color: Color) -> void:
	var at := rect.position
	var span := rect.size
	var twice := STEP * 2
	_fill(canvas, Rect2(at + Vector2(0, twice), span - Vector2(0, twice * 2)), color)
	for y: float in [at.y + STEP, rect.end.y - twice]:
		_fill(canvas, Rect2(at.x + STEP, y, span.x - twice, STEP), color)
	for y: float in [at.y, rect.end.y - STEP]:
		_fill(canvas, Rect2(at.x + twice, y, span.x - twice * 2, STEP), color)


func _outline(canvas: RID, rect: Rect2, color: Color) -> void:
	var twice := STEP * 2
	for y: float in [rect.position.y, rect.end.y - STEP]:
		_fill(canvas, Rect2(rect.position.x + twice, y, rect.size.x - twice * 2, STEP), color)
	for x: float in [rect.position.x, rect.end.x - STEP]:
		_fill(canvas, Rect2(x, rect.position.y + twice, STEP, rect.size.y - twice * 2), color)
	for x: float in [rect.position.x + STEP, rect.end.x - twice]:
		for y: float in [rect.position.y + STEP, rect.end.y - twice]:
			_fill(canvas, Rect2(x, y, STEP, STEP), color)


func _brackets(canvas: RID, rect: Rect2) -> void:
	var arm := minf(26.0, minf(rect.size.x, rect.size.y) / 3)
	for right: bool in [false, true]:
		for low: bool in [false, true]:
			var corner := Vector2(
				rect.end.x if right else rect.position.x, rect.end.y if low else rect.position.y
			)
			var turn := Vector2(-1 if right else 1, -1 if low else 1)
			for piece: Rect2 in [
				Rect2(STEP * 2, 0, arm, STEP * 1.5),
				Rect2(0, STEP * 2, STEP * 1.5, arm),
				Rect2(STEP, STEP, STEP * 1.5, STEP * 1.5),
				Rect2(STEP * 4, STEP * 4, STEP, STEP)
			]:
				var made := Rect2(corner + piece.position * turn, piece.size * turn).abs()
				_fill(canvas, made, border_color)
	if rect.size.x < 200 or rect.size.y < 72:
		return
	var middle := Vector2(roundf(rect.get_center().x), rect.position.y + STEP / 2)
	for ring: Array in [[4, INK], [3, border_color], [1, Color.WHITE]]:
		for row in range(-ring[0], ring[0] + 1):
			var reach: float = (ring[0] - absi(row)) * STEP
			_fill(
				canvas,
				Rect2(middle + Vector2(-reach - 1, row * STEP), Vector2(reach * 2 + STEP, STEP)),
				ring[1]
			)
