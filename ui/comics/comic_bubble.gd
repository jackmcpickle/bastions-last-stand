class_name ComicBubble
extends Control

## A speech bubble or caption drawn in chunky pixels, with its speaker's name.

## One bubble pixel, close to the art's own grain
const GRAIN := 3
const TAIL := 40.0
const BREAKS := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
const POP := 0.12
## Per kind: fill, outline and text
const TONES := {
	"speech": [Color("fffaf0"), Color("150f2b"), Color("1c1433")],
	"shout": [Color("fffaf0"), Color("150f2b"), Color("1c1433")],
	"dread": [Color("1b0f2e"), Color("ff7a3a"), Color("ffe9cf")],
	"caption": [Color("241a45"), Color("ffcf7a"), Color("fff4de")],
}
const TAGS := {
	"Wren": Color("2f7fa6"),
	"Sable": Color("6a3fb0"),
	"Vesper": Color("a02a3e"),
	"???": Color("5a1640"),
}

var age := 0.0
var kind := "speech"
var who := ""

var _info: Dictionary
var _shown := 0.0
var _label := Label.new()
var _face: Texture2D
var _reach := Vector2.ZERO


func _init(info: Dictionary) -> void:
	_info = info
	kind = info.get("kind", "speech")
	who = info.get("who", "")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bold := FontVariation.new()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.5
	_label.add_theme_font_override("font", bold)
	_label.add_theme_color_override("font_color", TONES[kind][2])
	_label.add_theme_constant_override("line_spacing", 0)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.text = info.say
	_label.visible_characters = 0
	add_child(_label)


## Sizes the bubble to its text and points its tail at `mouth` on the page.
func place(tall: bool, mouth: Vector2) -> void:
	var px := 30 if tall else 25
	var widest: float = _info.get("broad", 270.0) * (px / 25.0)
	_label.add_theme_font_size_override("font_size", px)
	var font := _label.get_theme_font("font")
	var text := font.get_multiline_string_size(
		_info.say, HORIZONTAL_ALIGNMENT_CENTER, widest, px, -1, BREAKS
	)
	var margin := Vector2(18, 10) if kind == "caption" else Vector2(28, 20)
	if kind in ["shout", "dread"]:
		margin += Vector2(8, 8)
	size = ((text + Vector2(4, 0) + margin * 2) / GRAIN).ceil() * GRAIN
	position = ((_info.tall if tall else _info.wide) - size / 2).round()
	_label.position = margin - Vector2(4, 0)
	_label.size = size - margin * 2 + Vector2(8, 0)
	pivot_offset = size / 2
	_reach = Vector2.ZERO if kind == "caption" else mouth - position - size / 2
	_face = ImageTexture.create_from_image(_paint())
	queue_redraw()


func text() -> String:
	return _info.say


func shown_text() -> String:
	return text().left(int(_shown))


func complete() -> bool:
	return _shown >= text().length()


## Types on and returns the letters that appeared.
func tick(delta: float, per_second: float) -> String:
	age += delta
	scale = Vector2.ONE
	if not SceneManager.reduced_motion:
		scale *= lerpf(0.7, 1.0, clampf(age / POP, 0, 1))
	var before := int(_shown)
	_shown = minf(_shown + delta * per_second, text().length())
	_label.visible_characters = -1 if complete() else int(_shown)
	return text().substr(before, int(_shown) - before)


func reveal() -> void:
	tick(POP, INF)


## The outline of the bubble and its tail as an image, one pixel per GRAIN.
func _paint() -> Image:
	var pad := int(TAIL / GRAIN) + 2
	var cells := Vector2i(size / GRAIN)
	var image := Image.create_empty(cells.x + pad * 2, cells.y + pad * 2, false, Image.FORMAT_RGBA8)
	var half := Vector2(cells) / 2
	var inside := {}
	var tail := _tail(half)
	for y in range(-pad, cells.y + pad):
		for x in range(-pad, cells.x + pad):
			var at := Vector2(x + 0.5, y + 0.5) - half
			if _in_body(at, half) or (tail and Geometry2D.is_point_in_polygon(at, tail)):
				inside[Vector2i(x + pad, y + pad)] = true
	var tones: Array = TONES[kind]
	for cell: Vector2i in inside:
		var inner := true
		for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			inner = inner and inside.has(cell + step)
		image.set_pixelv(cell, tones[0] if inner else tones[1])
	return image


func _in_body(at: Vector2, half: Vector2) -> bool:
	if kind == "caption":
		var over := at.abs() - half + Vector2(2, 2)
		return maxf(over.x, over.y) <= 2 and over.x + over.y <= 2
	var edge := 1.0
	if kind in ["shout", "dread"]:
		var teeth := 26.0 if kind == "shout" else 40.0
		var tooth := absf(fposmod(at.angle() / TAU * teeth, 1.0) - 0.5) * 2
		edge = lerpf(0.9, 1.0, tooth)
	var share := at.abs() / half / edge
	return pow(share.x, 3.2) + pow(share.y, 3.2) <= 1


func _tail(half: Vector2) -> PackedVector2Array:
	if _reach == Vector2.ZERO:
		return PackedVector2Array()
	var out := _reach.normalized()
	var across := out.orthogonal() * 5
	# From inside the body, past its edge, and no further than the speaker's mouth.
	var rim := minf(half.x / maxf(absf(out.x), 0.01), half.y / maxf(absf(out.y), 0.01))
	var tip := out * minf(rim + TAIL / GRAIN, maxf(_reach.length() / GRAIN, rim))
	var root := out * rim * 0.5
	return PackedVector2Array([root + across, tip, root - across])


func _draw() -> void:
	var pad := (int(TAIL / GRAIN) + 2) * GRAIN
	draw_texture_rect(_face, Rect2(-Vector2(pad, pad), _face.get_size() * GRAIN), false)
	if who == "":
		return
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 28
	var tag := Rect2(14, -16, width, 32)
	RuneBox.button(TAGS.get(who, Color("303655")), TONES[kind][1], 0)._draw(get_canvas_item(), tag)
	draw_string(
		font, tag.position + Vector2(14, 23), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color.WHITE
	)
