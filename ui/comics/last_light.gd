extends RefCounted

## Light, before level 1: what the Lightwell is, and who keeps it now.
## ComicLibrary explains the format.

const Cast := preload("res://ui/comics/comic_cast.gd")

const COMIC := {
	"title": "The Last Light",
	"side": "light",
	"chapter": 0,
	"after": "",
	"pages":
	[
		{
			"paper": Cast.CREAM,
			"edge": Cast.INK,
			"panels":
			[
				{
					"slot": "three_a",
					"focus": Vector2(128, 90),
					"layers": [{"art": "bg_well"}],
					"lines":
					[
						{
							"kind": "caption",
							"say": "For centuries the Lightwell\nkept the dark from these lands.",
							"broad": 440.0,
							"wide": Vector2(252, 72),
							"tall": Vector2(296, 88),
						},
					],
				},
				{
					"slot": "three_b",
					"focus": Vector2(132, 82),
					"layers": Cast.WREN,
					"lines":
					[
						{
							"who": "Wren",
							"say": "You're the new Warden? Good. We're short one.",
							"mouth": Cast.WREN_MOUTH,
							"wide": Vector2(808, 306),
							"tall": Vector2(236, 800),
						},
					],
				},
				{
					"slot": "three_c",
					"focus": Vector2(166, 79),
					"sound": "comic_horn",
					"layers": Cast.WREN_DREAD,
					"lines":
					[
						{
							"who": "Wren",
							"say": "The last Warden walked out to fight the dark.",
							"broad": 250.0,
							"mouth": Cast.WREN_DREAD_MOUTH,
							"wide": Vector2(190, 560),
							"tall": Vector2(196, 1190),
						},
						{
							"who": "Wren",
							"say": "Only the dark came back.",
							"broad": 190.0,
							"mouth": Cast.WREN_DREAD_MOUTH,
							"wide": Vector2(1080, 580),
							"tall": Vector2(566, 1190),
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
					"layers": [{"art": "bg_ridge"}],
					"lines":
					[
						{
							"kind": "caption",
							"say": "Now it comes for the Well.",
							"broad": 440.0,
							"wide": Vector2(290, 66),
							"tall": Vector2(270, 82),
						},
					],
				},
				{
					"slot": "two_b",
					"focus": Vector2(132, 82),
					"layers": Cast.WREN,
					"lines":
					[
						{
							"who": "Wren",
							"say": "I'm Wren. I fly out, I look, I tell you what's coming.",
							"broad": 190.0,
							"mouth": Cast.WREN_MOUTH,
							"wide": Vector2(706, 452),
							"tall": Vector2(168, 1060),
						},
						{
							"kind": "shout",
							"who": "Wren",
							"say": "What's coming is everything. Raise the towers!",
							"broad": 190.0,
							"mouth": Cast.WREN_MOUTH,
							"wide": Vector2(1112, 464),
							"tall": Vector2(588, 1070),
						},
					],
				},
			],
		},
	],
}
