class_name OmenArt
extends RefCounted

## One small pixel emblem per omen, drawn from the patterns below. "#" is the omen's
## colour, "+" a highlight and "o" ink.

const SIZE := 12
const HIGHLIGHT := Color("fff4de")
const INK := Color("0a0e22")
const COLORS := {
	"storm_pact": Color("ffd85a"),
	"glass_bastion": Color("8fe3ff"),
	"blood_moon": Color("e8465a"),
	"war_drums": Color("d98945"),
	"reapers_toll": Color("b7a6f2"),
	"black_frost": Color("6f9dff"),
}
const PATTERNS := {
	"storm_pact":
	[
		"......+###..",
		".....+###...",
		"....+###....",
		"...+###.....",
		"..+###......",
		".+########..",
		".....+###...",
		"....+##.....",
		"...+##......",
		"..+##.......",
		"..+#........",
		"..#.........",
	],
	"glass_bastion":
	[
		"............",
		".+#..+#..+#.",
		".+#..+#..+#.",
		".+########..",
		"..+###o##...",
		"..+##o###...",
		"..+###o##...",
		"..+####o#...",
		"..+###o##...",
		"..+##oo##...",
		".+########..",
		".+#########.",
	],
	"blood_moon":
	[
		"....####....",
		"..##++####..",
		".##+++#####.",
		".#+++###oo#.",
		"##++####oo##",
		"##+#########",
		"####oo######",
		"####oo######",
		".########o#.",
		".##########.",
		"..########..",
		"....####....",
	],
	"war_drums":
	[
		"+........+..",
		".+......+...",
		"..+....+....",
		"..++++++++..",
		".+++++++++#.",
		".#++++++++#.",
		".##o####o##.",
		".#o#o##o#o#.",
		".o###oo###o.",
		".#o#o##o#o#.",
		".##o####o##.",
		"..########..",
	],
	"reapers_toll":
	[
		"...++++++#..",
		"..+#######o.",
		".+##ooo..oo.",
		".##o.....oo.",
		".#o......oo.",
		".#......oo..",
		"........oo..",
		".......oo...",
		".......oo...",
		"......oo....",
		"......oo....",
		".....oo.....",
	],
	"black_frost":
	[
		".....+#.....",
		"..#..+#..#..",
		"...#.+#.#...",
		".#..#+##..#.",
		"..##.++.##..",
		"+++++oo+++++",
		"#####oo#####",
		"..##.##.##..",
		".#..#+##..#.",
		"...#.+#.#...",
		"..#..+#..#..",
		".....+#.....",
	],
}

static var _textures: Dictionary = {}


static func texture(id: String) -> Texture2D:
	if not _textures.has(id):
		var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		for y in SIZE:
			for x in SIZE:
				match PATTERNS[id][y][x]:
					"#":
						image.set_pixel(x, y, COLORS[id])
					"+":
						image.set_pixel(x, y, HIGHLIGHT.lerp(COLORS[id], 0.25))
					"o":
						image.set_pixel(x, y, INK.lerp(COLORS[id], 0.3))
		_textures[id] = ImageTexture.create_from_image(image)
	return _textures[id]


## The emblem on a dark tile, filling `box`.
static func paint(canvas: CanvasItem, id: String, box: Rect2) -> void:
	RuneBox.button(INK, COLORS[id].darkened(0.35), 0)._draw(canvas.get_canvas_item(), box)
	var inner := floorf((box.size.x - 8) / SIZE) * SIZE
	var at := (box.get_center() - Vector2.ONE * inner / 2).round()
	canvas.draw_texture_rect(texture(id), Rect2(at, Vector2.ONE * inner), false)
