extends RefCounted

## Light, after level 7: Wren finds the Covenant under siege by the same army.
## ComicLibrary explains the format.

const Cast := preload("res://ui/comics/comic_cast.gd")

const COMIC := {
	"title": "What the Light Casts",
	"side": "light",
	"chapter": 2,
	"after": "ch2_lv4",
	"pages":
	[
		{
			"paper": Cast.CREAM,
			"edge": Cast.INK,
			"panels":
			[
				{
					"slot": "three_a",
					"focus": Vector2(128, 80),
					"layers": [{"art": "bg_crucible"}],
					"lines":
					[
						{
							"kind": "caption",
							"say": "Wren flies east, over the\nShadow Covenant's wall.",
							"broad": 440.0,
							"wide": Vector2(252, 72),
							"tall": Vector2(296, 88),
						},
					],
				},
				{
					"slot": "three_b",
					"focus": Vector2(166, 79),
					"layers": Cast.WREN_DREAD,
					"lines":
					[
						{
							"who": "Wren",
							"say": "Warden, the heretics are under siege too.",
							"mouth": Cast.WREN_DREAD_MOUTH,
							"wide": Vector2(808, 306),
							"tall": Vector2(236, 800),
						},
					],
				},
				{
					"slot": "three_c",
					"focus": Vector2(128, 150),
					"sound": "comic_horn",
					"layers": [{"art": "bg_ridge"}],
					"lines":
					[
						{
							"kind": "caption",
							"say": "The same army. The same horns.\nIt hates them as much as us.",
							"broad": 480.0,
							"wide": Vector2(276, 596),
							"tall": Vector2(300, 1206),
						},
					],
				},
			],
		},
		{
			"paper": Cast.NIGHT,
			"edge": Cast.EMBER,
			"action": true,
			"panels":
			[
				{
					"slot": "two_a",
					"focus": Vector2(128, 96),
					"impact": true,
					"layers": Cast.VESPER_FAR,
					"lines":
					[
						{
							"kind": "dread",
							"who": "Vesper",
							"say": "Did you think they sent it?",
							"broad": 190.0,
							"mouth": Cast.VESPER_FAR_MOUTH,
							"wide": Vector2(150, 366),
							"tall": Vector2(158, 372),
						},
					],
				},
				{
					"slot": "two_b",
					"focus": Vector2(128, 92),
					"impact": true,
					"layers": Cast.VESPER,
					"lines":
					[
						{
							"kind": "dread",
							"who": "Vesper",
							"say": "A light that bright throws a shadow, Warden.",
							"broad": 190.0,
							"mouth": Cast.VESPER_MOUTH,
							"wide": Vector2(706, 452),
							"tall": Vector2(168, 1060),
						},
						{
							"kind": "dread",
							"who": "Vesper",
							"say": "Go and look under your Well.",
							"broad": 190.0,
							"mouth": Cast.VESPER_MOUTH,
							"wide": Vector2(1112, 464),
							"tall": Vector2(588, 1070),
						},
					],
				},
			],
		},
	],
}
