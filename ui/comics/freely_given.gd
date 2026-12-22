extends RefCounted

## Dark, after level 10: Vesper comes to the Crucible, and a light answers.
## ComicLibrary explains the format.

const Cast := preload("res://ui/comics/comic_cast.gd")

const COMIC := {
	"title": "Freely Given",
	"side": "dark",
	"chapter": 3,
	"after": "ch3_lv3",
	"pages":
	[
		{
			"paper": Cast.LILAC,
			"edge": Cast.INK,
			"panels":
			[
				{
					"slot": "three_a",
					"focus": Vector2(128, 140),
					"layers": [{"art": "bg_ridge"}],
					"lines":
					[
						{
							"kind": "caption",
							"say": "The last wave breaks.\nOne figure keeps walking.",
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
							"say": "I signed your exile. I was wrong.",
							"mouth": Cast.VESPER_MOUTH,
							"wide": Vector2(808, 306),
							"tall": Vector2(236, 800),
						},
					],
				},
				{
					"slot": "three_c",
					"focus": Vector2(166, 82),
					"layers": Cast.SABLE_SHOCK,
					"lines":
					[
						{
							"who": "Sable",
							"say": "You want mercy? Here?",
							"broad": 210.0,
							"mouth": Cast.SABLE_SHOCK_MOUTH,
							"wide": Vector2(190, 560),
							"tall": Vector2(196, 1190),
						},
						{
							"who": "Sable",
							"say": "The Crucible only takes what's freely given.",
							"broad": 230.0,
							"mouth": Cast.SABLE_SHOCK_MOUTH,
							"wide": Vector2(1080, 580),
							"tall": Vector2(566, 1190),
						},
					],
				},
			],
		},
		{
			"paper": Cast.NIGHT,
			"edge": Cast.SOUL,
			"panels":
			[
				{
					"slot": "two_a",
					"focus": Vector2(128, 92),
					"impact": true,
					"layers": [{"art": "bg_soul_fire", "depth": 0.5}, {"art": "vesper_cold"}],
					"lines":
					[
						{
							"kind": "dread",
							"who": "Vesper",
							"say": "Then take it.",
							"broad": 190.0,
							"mouth": Cast.VESPER_MOUTH,
							"wide": Vector2(150, 366),
							"tall": Vector2(158, 372),
						},
					],
				},
				{
					"slot": "two_b",
					"focus": Vector2(100, 110),
					"layers": [{"art": "bg_beacons"}],
					"lines":
					[
						{
							"kind": "caption",
							"say": "The fire burns violet, then gold.",
							"broad": 520.0,
							"wide": Vector2(904, 62),
							"tall": Vector2(380, 680),
						},
						{
							"kind": "caption",
							"say": "Across the valley, a light answers.\nThey held too.",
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
