extends RefCounted

## Light, after level 10: the truth under the Well, and an answer from across the valley.
## ComicLibrary explains the format.

const Cast := preload("res://ui/comics/comic_cast.gd")

const COMIC := {
	"title": "The Long Dawn",
	"side": "light",
	"chapter": 3,
	"after": "ch3_lv3",
	"pages":
	[
		{
			"paper": Cast.NIGHT,
			"edge": Cast.EMBER,
			"panels":
			[
				{
					"slot": "three_a",
					"focus": Vector2(128, 84),
					"layers": [{"art": "bg_under"}],
					"lines":
					[
						{
							"kind": "caption",
							"say": "Beneath the Well, what the\nlight casts off runs down.",
							"broad": 440.0,
							"wide": Vector2(252, 72),
							"tall": Vector2(296, 88),
						},
					],
				},
				{
					"slot": "three_b",
					"focus": Vector2(128, 92),
					"layers": Cast.VESPER_COLD,
					"lines":
					[
						{
							"kind": "dread",
							"who": "Vesper",
							"say": "I found it. It found me.",
							"mouth": Cast.VESPER_MOUTH,
							"wide": Vector2(808, 306),
							"tall": Vector2(236, 800),
						},
					],
				},
				{
					"slot": "three_c",
					"focus": Vector2(166, 79),
					"layers": Cast.WREN_DREAD,
					"lines":
					[
						{
							"who": "Wren",
							"say": "It was ours. All this time, it was ours.",
							"broad": 230.0,
							"mouth": Cast.WREN_DREAD_MOUTH,
							"wide": Vector2(190, 560),
							"tall": Vector2(196, 1190),
						},
						{
							"who": "Wren",
							"say": "Then who's been holding it back?",
							"broad": 210.0,
							"mouth": Cast.WREN_DREAD_MOUTH,
							"wide": Vector2(1080, 580),
							"tall": Vector2(566, 1190),
						},
					],
				},
			],
		},
		{
			"paper": Cast.CREAM,
			"edge": Cast.INK,
			"panels":
			[
				{
					"slot": "two_a",
					"focus": Vector2(128, 96),
					"layers": [{"art": "bg_beacons"}, {"art": "vesper_stand"}],
					"lines":
					[
						{
							"kind": "dread",
							"who": "Vesper",
							"say": "The ones I sent away. I owe them a debt.",
							"broad": 190.0,
							"mouth": Cast.VESPER_FAR_MOUTH,
							"wide": Vector2(150, 366),
							"tall": Vector2(158, 372),
						},
					],
				},
				{
					"slot": "two_b",
					"focus": Vector2(168, 110),
					"layers": [{"art": "bg_beacons"}],
					"lines":
					[
						{
							"kind": "caption",
							"say": "Vesper walks east, alone.",
							"broad": 440.0,
							"wide": Vector2(904, 62),
							"tall": Vector2(380, 680),
						},
						{
							"kind": "caption",
							"say":
							"At dawn, a violet fire answers\nfrom the far ridge. They held too.",
							"broad": 520.0,
							"wide": Vector2(904, 604),
							"tall": Vector2(380, 1220),
						},
					],
				},
			],
		},
	],
}
