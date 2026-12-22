class_name ComicPanel
extends Control

## One slanted panel of a comic page. It slides in, then zooms slowly over its layers.

const ENTER := 0.38
const ZOOM_TIME := 9.0
const FLASH := 0.22
const LINE_FPS := 12.0
const BLINK := 0.13
const EDGE := 6.0
const SMOOTH := preload("res://ui/comics/pixel_smooth.gdshader")

## Seconds since the panel appeared
var age := 0.0
var corners := PackedVector2Array()

var _info: Dictionary
var _edge: Color
var _canvas := Vector2.ZERO
var _art: Array[Texture2D] = []


func _init(info: Dictionary, edge: Color) -> void:
	_info = info.merged(ComicLibrary.SLOTS.get(info.get("slot", ""), {}))
	_edge = edge
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var smooth := ShaderMaterial.new()
	smooth.shader = SMOOTH
	material = smooth
	for layer: Dictionary in info.layers:
		_art.append(load("res://assets/comic/%s.png" % layer.art))


func place(tall: bool) -> void:
	corners = PackedVector2Array(_info.tall if tall else _info.wide)
	_canvas = Vector2(PortraitLayout.TALL if tall else PortraitLayout.WIDE)
	# The engine skips a Control whose own box is off the screen. Without a size the panel
	# would vanish as soon as it slides or shakes past the left or top edge.
	size = _canvas
	_show()


func tick(delta: float) -> void:
	age += delta
	_show()


func entered() -> bool:
	return age >= ENTER


## Jumps past the entrance.
func settle() -> void:
	age = maxf(age, ENTER)
	_show()


## Where a point of the art is on the page.
func to_page(point: Vector2) -> Vector2:
	return _transform_of(1.0) * point


func _show() -> void:
	position = Vector2.ZERO
	if not SceneManager.reduced_motion:
		# Overshoots a touch, then sits back.
		var t := clampf(age / ENTER, 0, 1) - 1
		var left := 1 - (t * t * (2.2 * t + 1.2) + 1)
		position = _info.from * _canvas * left
	queue_redraw()


## Art pixels to the page. Zooming about the focus never uncovers an edge.
func _transform_of(depth: float) -> Transform2D:
	var box := _box()
	var art := _art[0].get_size()
	var cover := maxf(box.size.x / art.x, box.size.y / art.y)
	var focus: Vector2 = _info.focus
	var origin := box.get_center() - focus * cover
	origin = origin.clamp(box.end - art * cover, box.position)
	var pivot := origin + focus * cover
	var t := 1.0 if SceneManager.reduced_motion else minf(age / ZOOM_TIME, 1)
	var zoom := lerpf(_info.zoom.x, _info.zoom.y, 1 - (1 - t) * (1 - t))
	var grown := cover * (1 + (zoom - 1) * depth)
	return Transform2D(0, Vector2(grown, grown), 0, pivot - focus * grown)


func _box() -> Rect2:
	var box := Rect2(corners[0], Vector2.ZERO)
	for corner in corners:
		box = box.expand(corner)
	return box


func _draw() -> void:
	draw_colored_polygon(corners, Color("0b0818"))
	for i in _art.size():
		_draw_layer(_info.layers[i], _art[i])
	if _info.get("impact", false) and not SceneManager.reduced_motion:
		var flash := 1 - (age - ENTER) / FLASH
		if entered() and flash > 0:
			draw_colored_polygon(corners, Color(1, 0.96, 0.86, flash * 0.7))
	var ring := corners.duplicate()
	ring.append(corners[0])
	ring.append(corners[1])
	draw_polyline(ring, _edge, EDGE, true)


func _draw_layer(layer: Dictionary, art: Texture2D) -> void:
	var still := SceneManager.reduced_motion
	if not still and age < ENTER + layer.get("after", -ENTER):
		return
	if layer.has("blink") and (still or fposmod(age, layer.blink) < layer.blink - BLINK):
		return
	var frames: int = layer.get("frames", 1)
	var frame := 0 if still else int(age * layer.get("fps", LINE_FPS)) % frames
	var span := art.get_size() / Vector2(1, frames)
	var spot := _transform_of(layer.get("depth", 1.0))
	var box := Rect2(spot * layer.get("at", Vector2.ZERO), span * spot.get_scale())
	if layer.get("fit", false):
		box = _box()
	elif layer.has("speed"):
		# A strip as tall as the panel that streams past and repeats.
		box = _box()
		var long := span.x * box.size.y / span.y
		var gone := 0.0 if still else fposmod(age * layer.speed, 1.0) * long
		var end := box.end.x
		box = Rect2(box.position.x - gone, box.position.y, long, box.size.y)
		while box.position.x < end:
			_draw_art(layer, art, box, frame)
			box.position.x += long
		return
	_draw_art(layer, art, box, frame)


func _draw_art(layer: Dictionary, art: Texture2D, box: Rect2, frame: int) -> void:
	var frames: int = layer.get("frames", 1)
	var outline := PackedVector2Array(
		[
			box.position,
			Vector2(box.end.x, box.position.y),
			box.end,
			Vector2(box.position.x, box.end.y)
		]
	)
	for piece in Geometry2D.intersect_polygons(corners, outline):
		var uvs := PackedVector2Array()
		for point in piece:
			var share := (point - box.position) / box.size
			uvs.append(Vector2(share.x, (share.y + frame) / frames))
		draw_colored_polygon(piece, layer.get("tint", Color.WHITE), uvs, art)
