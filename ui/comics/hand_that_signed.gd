extends RefCounted

## Dark, after level 3: the exiles know the commander of the corruption.
## ComicLibrary explains the format.

const Cast := preload("res://ui/comics/comic_cast.gd")

const COMIC := {
	"title": "The Hand That Signed",
	"side": "dark",
	"chapter": 1,
	"after": "ch1_lv3",
	"pages":
	[
		{
			"paper": Cast.LILAC,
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
							"say": "Midnight. The third assault\nburns out against the iron.",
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
							"say": "That's the last of them. Bank the fires.",
							"mouth": Cast.SABLE_MOUTH,
							"wide": Vector2(808, 306),
							"tall": Vector2(236, 800),
						},
					],
				},
				{
					"slot": "three_c",
					"focus": Vector2(166, 82),
					"sound": "comic_horn",
					"layers": Cast.SABLE_SHOCK,
					"lines":
					[
						{
							"who": "Sable",
							"say": "No. Wait. I know that halo.",
							"broad": 230.0,
							"mouth": Cast.SABLE_SHOCK_MOUTH,
							"wide": Vector2(190, 560),
							"tall": Vector2(196, 1190),
						},
						{
							"who": "Sable",
							"say": "Every exile knows that halo.",
							"broad": 210.0,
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
							"voice": "vesper",
							"who": "???",
							"say": "You were meant to die out here.",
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
							"kind": "caption",
							"say":
							"Vesper, once the Order's Warden\nThe hand that signed the exile",
							"broad": 520.0,
							"wide": Vector2(904, 604),
							"tall": Vector2(380, 1220),
						},
						{
							"kind": "dread",
							"who": "Vesper",
							"say": "I gave you ash. You built a wall of it.",
							"broad": 190.0,
							"mouth": Cast.VESPER_MOUTH,
							"wide": Vector2(706, 452),
							"tall": Vector2(168, 1060),
						},
						{
							"kind": "dread",
							"who": "Vesper",
							"say": "I will not be so kind again.",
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
