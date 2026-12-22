class_name ValleyBackdrop
extends Control

## The living valley behind every menu and battle. Clouds drift, the island bobs, grass
## bends in the wind and motes rise.
##
## It sits behind its parent's own drawing and repaints alone, so a menu does not redraw
## when a cloud moves. All screens share one clock, so the sky carries on where it was
## when the player changes screen. Every offset is a whole art pixel.

const ART := Vector2(320, 180)
const FRAME := 1.0 / 15.0
const BLEND_TIME := 0.7
const VEIL := Color("14182f")
const GUST := preload("res://assets/pixel/gust.png")
## Seconds between gusts of wind, and how long one takes to draw itself and fade
const GUST_EVERY := 7.0
const GUST_TIME := 1.1

static var clock := 40.0
## The valley that last moved the clock, and in which frame
static var _driver := 0
static var _driven := -1

## How strongly a navy veil covers the picture, for screens with a lot of text
var veil := 0.0
var _side := "light"
var _last := "light"
## Progress from the last side's valley to this one's
var _blend := 1.0
var _wait := 0.0


## Adds a valley behind everything `screen` draws and holds.
static func behind(screen: Control, side: String, veil_strength := 0.0) -> ValleyBackdrop:
	var made := ValleyBackdrop.new()
	made.name = "Valley"
	made.veil = veil_strength
	made._side = "dark" if side == "dark" else "light"
	made._last = made._side
	made.show_behind_parent = true
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	made.clip_contents = true
	# Internal, so a screen that walks its children only meets its own controls.
	screen.add_child(made, false, Node.INTERNAL_MODE_FRONT)
	made.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return made


## Fades to another side's valley, or changes at once with reduced motion.
func show_side(side: String) -> void:
	side = "dark" if side == "dark" else "light"
	if side == _side:
		return
	_last = _side
	_side = side
	_blend = 1.0 if SceneManager.reduced_motion else 0.0
	queue_redraw()


func side() -> String:
	return _side


## Screen pixels per art pixel: the smallest whole number that covers the area.
func pixel() -> int:
	return maxi(1, ceili(maxf(size.x / ART.x, size.y / ART.y)))


func _process(delta: float) -> void:
	if SceneManager.reduced_motion or not is_visible_in_tree():
		return
	# One screen can open over another, as Credits does. Only one of them moves the clock.
	var now := Engine.get_process_frames()
	if now != _driven or _driver == get_instance_id():
		clock += delta
		_driven = now
		_driver = get_instance_id()
	_blend = minf(1.0, _blend + delta / BLEND_TIME)
	_wait += delta
	if _wait >= FRAME:
		_wait = fmod(_wait, FRAME)
		queue_redraw()


func _draw() -> void:
	var px := pixel()
	# Centre the picture and stand it on the bottom edge, then draw in art pixels.
	var origin := Vector2(roundf((size.x / px - ART.x) / 2), size.y / px - ART.y)
	draw_set_transform(origin * px, 0, Vector2.ONE * px)
	var view := Rect2(-origin, size / px)
	if _blend < 1.0:
		_paint(ValleyArt.layers(_last), view, 1.0)
	_paint(ValleyArt.layers(_side), view, _blend)
	draw_set_transform(Vector2.ZERO)
	if veil > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(VEIL, veil))


func _paint(art: Dictionary, view: Rect2, alpha: float) -> void:
	var tint := Color(1, 1, 1, alpha)
	draw_texture(art.sky, Vector2.ZERO, tint)
	_twinkle(alpha)
	_strip(art.clouds, Rect2(0, 0, 320, 80), 14, clock * 1.2, tint)
	# A tall view is narrow, so there the island hangs half out of sight below the title.
	var perch := Vector2(view.position.x + 8, 20)
	if view.size.y > view.size.x:
		perch = Vector2(view.end.x - 42, 76)
	_island(art, perch.floor(), tint)
	_strip(art.clouds, Rect2(0, 80, 320, 80), 34, clock * 2.6, tint)
	draw_texture(art.land, Vector2.ZERO, tint)
	_gust(view, alpha)
	_grass(art.grass, view, tint)
	_motes(art.mote, view, alpha)


## Two copies side by side, sliding left, make one endless band of clouds.
func _strip(sheet: Texture2D, region: Rect2, y: float, travel: float, tint: Color) -> void:
	var x := -floorf(fposmod(travel, ART.x))
	for copy in 2:
		draw_texture_rect_region(
			sheet, Rect2(Vector2(x + copy * ART.x, y), region.size), region, tint
		)


func _twinkle(alpha: float) -> void:
	for i in 14:
		var shine := sin(clock * (0.7 + i % 3 * 0.3) + i * 2.4)
		if shine < 0.55:
			continue
		var at := Vector2(posmod(i * 97 + 23, 320), posmod(i * 31, 44) + 3)
		var glow := Color(1, 1, 1, (shine - 0.4) * alpha)
		draw_rect(Rect2(at - Vector2(1, 0), Vector2(3, 1)), glow)
		draw_rect(Rect2(at - Vector2(0, 1), Vector2(1, 3)), glow)


func _island(art: Dictionary, at: Vector2, tint: Color) -> void:
	at.y += roundf(sin(clock * 0.55) * 2.5)
	# A thread of water slips off the edge and breaks up before it reaches the ground.
	for i in 18:
		var fall := fposmod(i * 2.6 + clock * 22.0, 46.0)
		var water: Color = art.water
		water.a = (1.0 - fall / 46.0) * 0.85 * tint.a
		draw_rect(Rect2(at + Vector2(9 + i % 2, 31 + floorf(fall)), Vector2(1, 3)), water)
	draw_texture(art.island, at, tint)


func _gust(view: Rect2, alpha: float) -> void:
	var turn := floori(clock / GUST_EVERY)
	var t := fmod(clock, GUST_EVERY) / GUST_TIME
	if t >= 1.0:
		return
	var x := view.position.x + fposmod(turn * 0.618, 1.0) * maxf(view.size.x - 64, 1)
	var at := Vector2(floorf(x + t * 10), 60 + posmod(turn * 37, 62))
	draw_texture_rect_region(
		GUST, Rect2(at, Vector2(64, 24)), Rect2(0, int(t * 8) * 24, 64, 24), Color(1, 1, 1, alpha)
	)


func _grass(sheet: Texture2D, view: Rect2, tint: Color) -> void:
	var first := floori(view.position.x / 5) - 2
	for i in range(first, first + ceili(view.size.x / 5) + 4):
		var x := i * 5 + posmod(i * 7, 3)
		var column := bend(x, clock) + 3
		draw_texture_rect_region(
			sheet,
			Rect2(x - 8, 161 + posmod(i * 5, 4), 16, 20),
			Rect2(column * 16, posmod(i * 11, 3) * 20, 16, 20),
			tint
		)


## How far, from -3 to 3, the wind bends the grass at `x`. Gusts roll left to right.
static func bend(x: float, time: float) -> int:
	var breeze := sin(x * 0.045 - time * 1.3) * 1.3 + sin(x * 0.21 + time * 2.1) * 0.5
	var gust := pow(maxf(0.0, sin(x * 0.012 - time * 0.45)), 6.0) * 2.4
	return clampi(roundi(breeze + gust), -3, 3)


func _motes(tint: Color, view: Rect2, alpha: float) -> void:
	for i in 20:
		var phase := fposmod(i * 0.38197 + clock * (0.05 + i % 4 * 0.012), 1.0)
		var spread := fposmod(i * 0.618, 1.0)
		var x := view.position.x + spread * view.size.x + sin(clock * 0.8 + i * 1.9) * 6
		var at := Vector2(x, 168 - phase * 104).floor()
		var glow := sin(phase * PI) * (0.6 + 0.4 * sin(clock * 3 + i)) * alpha
		draw_rect(Rect2(at - Vector2.ONE, Vector2(3, 3)), Color(tint, glow * 0.25))
		draw_rect(Rect2(at, Vector2.ONE), Color(tint, glow))
