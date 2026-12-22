extends RefCounted

## Dark, after level 7: the souls say where the corruption comes from.
## ComicLibrary explains the format.

const Cast := preload("res://ui/comics/comic_cast.gd")

const COMIC := {
	"title": "Clean Fire",
	"side": "dark",
	"chapter": 2,
	"after": "ch2_lv4",
	"pages":
	[
		{
			"paper": Cast.LILAC,
			"edge": Cast.INK,
			"panels":
			[
				{
					"slot": "three_a",
					"focus": Vector2(128, 130),
					"layers": [{"art": "bg_soul_fire"}],
					"lines":
					[
						{
							"kind": "caption",
							"say": "In the Crucible, the souls\nbegin to whisper.",
							"broad": 440.0,
							"wide": Vector2(252, 72),
							"tall": Vector2(296, 88),
						},
					],
				},
				{
					"slot": "three_b",
					"focus": Vector2(132, 86),
					"layers": Cast.SABLE,
					"lines":
					[
						{
							"who": "Sable",
							"say": "They say the dark comes from under the Lightwell.",
							"mouth": Cast.SABLE_MOUTH,
							"wide": Vector2(808, 306),
							"tall": Vector2(236, 800),
						},
					],
				},
				{
					"slot": "three_c",
					"focus": Vector2(128, 78),
					"layers": [{"art": "bg_under"}],
					"lines":
					[
						{
							"kind": "caption",
							"say": "Every lamp the Order lights\nthrows its shadow on us.",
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
			"edge": Cast.SOUL,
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
							"say": "And your fire burns it clean.",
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
							"say": "You have kept the Order alive all these years.",
							"broad": 190.0,
							"mouth": Cast.VESPER_MOUTH,
							"wide": Vector2(706, 452),
							"tall": Vector2(168, 1060),
						},
						{
							"kind": "dread",
							"who": "Vesper",
							"say": "That is why your fire must go out.",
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
