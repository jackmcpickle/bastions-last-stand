class_name UiGlyphs
extends RefCounted

## Symbols drawn as shapes. The default font has no stars, arrows or media
## symbols, so typing them shows hex boxes in the browser build.

static var _icons: Dictionary = {}


static func star_points(center: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		var angle := -PI / 2 + i * PI / 5
		var reach := radius if i % 2 == 0 else radius * 0.45
		points.append(center + Vector2(cos(angle), sin(angle)) * reach)
	return points


static func draw_star(
	canvas: CanvasItem, center: Vector2, radius: float, color: Color, filled: bool
) -> void:
	var points := star_points(center, radius)
	if filled:
		canvas.draw_colored_polygon(points, color)
		return
	points.append(points[0])
	canvas.draw_polyline(points, color, maxf(radius / 6, 1.5), true)


static func draw_stars(
	canvas: CanvasItem, origin: Vector2, filled: int, radius: float, color: Color, total := 3
) -> void:
	## origin is the centre of the first star
	for i in total:
		draw_star(canvas, origin + Vector2(i * radius * 2.5, 0), radius, color, i < filled)


## A filled triangle pointing along `direction`.
static func draw_arrow(
	canvas: CanvasItem, center: Vector2, size: float, color: Color, direction: Vector2
) -> void:
	canvas.draw_colored_polygon(arrow_points(center, size, direction), color)


## The corners of an arrow of `size` at `center` pointing along `direction`.
static func arrow_points(center: Vector2, size: float, direction: Vector2) -> PackedVector2Array:
	var half := size / 2
	var turn := Vector2.DOWN.angle_to(direction)
	var points := PackedVector2Array()
	for corner in [Vector2(-half, -half * 0.6), Vector2(half, -half * 0.6), Vector2(0, half * 0.6)]:
		points.append(center + corner.rotated(turn))
	return points


static func icon(kind: String, size := 16) -> Texture2D:
	## White "play", "pause" or "cog" icon for buttons; tint it with icon colour overrides.
	var key := "%s@%d" % [kind, size]
	if not _icons.has(key):
		var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
		for y in size:
			for x in size:
				if _covers(kind, x + 0.5, y + 0.5, size):
					image.set_pixel(x, y, Color.WHITE)
		_icons[key] = ImageTexture.create_from_image(image)
	return _icons[key]


static func _covers(kind: String, x: float, y: float, size: int) -> bool:
	var s := float(size)
	if kind == "pause":
		var in_bar := (x >= s * 0.15 and x <= s * 0.4) or (x >= s * 0.6 and x <= s * 0.85)
		return in_bar and y >= s * 0.1 and y <= s * 0.9
	if kind == "cog":
		var spoke := Vector2(x - s / 2, y - s / 2)
		var reach := spoke.length() / s
		var tooth := absf(wrapf(spoke.angle(), -PI / 8, PI / 8)) < PI / 14
		return reach >= 0.15 and reach <= (0.48 if tooth else 0.36)
	# Play: right-pointing triangle
	var left := s * 0.2
	var depth := (x - left) / (s * 0.65)
	return depth >= 0 and depth <= 1 and absf(y - s / 2) <= (1 - depth) * s * 0.42
