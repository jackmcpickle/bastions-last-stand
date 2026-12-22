extends RefCounted

## Light, after level 3: the enemy commander steps out of the retreating army.
## ComicLibrary explains the format.

const CREAM := Color("efe2c4")
const NIGHT := Color("0b0818")

const COMIC := {
	"title": "The Hollow Warden",
	"side": "light",
	"chapter": 1,
	"after": "ch1_lv3",
	"pages":
	[
		{
			"paper": CREAM,
			"edge": Color("150f2b"),
			"panels":
			[
				{
					"wide":
					[Vector2(24, 20), Vector2(772, 20), Vector2(716, 344), Vector2(24, 368)],
					"tall":
					[Vector2(24, 24), Vector2(736, 24), Vector2(736, 396), Vector2(24, 422)],
					"from": Vector2.LEFT,
					"focus": Vector2(176, 74),
					"zoom": Vector2(1.0, 1.06),
					"layers": [{"art": "bg_dusk"}],
					"lines":
					[
						{
							"kind": "caption",
							"say": "Dusk. The third assault\nbreaks against the walls.",
							"broad": 340.0,
							"wide": Vector2(212, 66),
							"tall": Vector2(236, 82),
						}
					],
				},
				{
					"wide":
					[Vector2(790, 20), Vector2(1256, 20), Vector2(1256, 326), Vector2(734, 344)],
					"tall":
					[Vector2(24, 440), Vector2(736, 414), Vector2(736, 836), Vector2(24, 862)],
					"from": Vector2.RIGHT,
					"focus": Vector2(132, 82),
					"zoom": Vector2(1.0, 1.04),
					"layers":
					[
						{"art": "bg_shafts", "depth": 0.4},
						{"art": "wren_halo", "frames": 4, "fps": 5.0},
						{"art": "wren_relief"},
						{"art": "wren_relief_blink", "blink": 3.7},
					],
					"lines":
					[
						{
							"kind": "shout",
							"who": "Wren",
							"say": "They're running! Warden, we held!",
							"mouth": Vector2(134, 116),
							"wide": Vector2(830, 306),
							"tall": Vector2(190, 812),
						}
					],
				},
				{
					"wide":
					[Vector2(24, 386), Vector2(1256, 344), Vector2(1256, 644), Vector2(24, 644)],
					"tall":
					[Vector2(24, 880), Vector2(736, 854), Vector2(736, 1262), Vector2(24, 1262)],
					"from": Vector2.LEFT,
					"focus": Vector2(166, 79),
					"zoom": Vector2(1.0, 1.06),
					"sound": "comic_horn",
					"layers":
					[
						{"art": "bg_dread"},
						{"art": "wren_dread"},
						{"art": "wren_dread_blink", "blink": 4.3},
						{"art": "speed_lines", "frames": 3, "speed": 1.6, "tint": Color("a9d4ff")},
					],
					"lines":
					[
						{
							"who": "Wren",
							"say": "Wait... they're not running.",
							"mouth": Vector2(162, 148),
							"wide": Vector2(180, 560),
							"tall": Vector2(190, 1190),
						},
						{
							"who": "Wren",
							"say": "They're making room.",
							"broad": 190.0,
							"mouth": Vector2(172, 148),
							"wide": Vector2(1090, 582),
							"tall": Vector2(592, 1196),
						},
					],
				},
			],
		},
		{
			"paper": NIGHT,
			"edge": Color("ffb04a"),
			"action": true,
			"panels":
			[
				{
					"wide":
					[Vector2(24, 20), Vector2(612, 20), Vector2(540, 644), Vector2(24, 644)],
					"tall":
					[Vector2(24, 24), Vector2(736, 24), Vector2(736, 560), Vector2(24, 600)],
					"from": Vector2.UP,
					"focus": Vector2(128, 96),
					"zoom": Vector2(1.0, 1.05),
					"impact": true,
					"layers":
					[
						{"art": "bg_ridge", "depth": 0.5},
						{"art": "vesper_stand"},
						{"art": "vesper_stand_heat", "frames": 4, "fps": 4.0},
						{"art": "sfx_doom", "at": Vector2(34, 146), "after": 0.45},
					],
					"lines":
					[
						{
							"kind": "dread",
							"voice": "vesper",
							"who": "???",
							"say": "Fine walls.\nI built them.",
							"mouth": Vector2(122, 54),
							"wide": Vector2(138, 366),
							"tall": Vector2(150, 372),
						}
					],
				},
				{
					"wide":
					[Vector2(630, 20), Vector2(1256, 20), Vector2(1256, 644), Vector2(558, 644)],
					"tall":
					[Vector2(24, 618), Vector2(736, 578), Vector2(736, 1262), Vector2(24, 1262)],
					"from": Vector2.RIGHT,
					"focus": Vector2(128, 92),
					"zoom": Vector2(1.0, 1.05),
					"impact": true,
					"layers":
					[
						{"art": "bg_void", "depth": 0.4},
						{"art": "focus_lines", "frames": 3, "fit": true, "tint": Color("ffd9a0")},
						{"art": "vesper_halo", "frames": 2, "fps": 1.6},
						{"art": "vesper_close"},
						{"art": "vesper_heat", "frames": 4, "fps": 4.0},
						{"art": "vesper_blink", "blink": 4.9},
					],
					"lines":
					[
						{
							"kind": "caption",
							"say": "Vesper, the Hollow Warden\nCommander of the corruption",
							"broad": 420.0,
							"wide": Vector2(904, 604),
							"tall": Vector2(380, 1220),
						},
						{
							"kind": "dread",
							"who": "Vesper",
							"say": "I held this post before you, Warden.",
							"broad": 190.0,
							"mouth": Vector2(132, 154),
							"wide": Vector2(700, 452),
							"tall": Vector2(168, 1060),
						},
						{
							"kind": "dread",
							"who": "Vesper",
							"say": "I know how the Lightwell shines. And how it dies.",
							"broad": 215.0,
							"mouth": Vector2(140, 154),
							"wide": Vector2(1118, 464),
							"tall": Vector2(588, 1070),
						},
					],
				},
			],
		},
	],
}
