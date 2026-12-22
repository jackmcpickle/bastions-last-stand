extends RefCounted

## Dark, before level 1: the exile, the Soul Crucible, and what has come to its gate.
## ComicLibrary explains the format.

const Cast := preload("res://ui/comics/comic_cast.gd")

const COMIC := {
	"title": "The Exiles",
	"side": "dark",
	"chapter": 0,
	"after": "",
	"pages":
	[
		{
			"paper": Cast.LILAC,
			"edge": Cast.INK,
			"panels":
			[
				{
					"slot": "three_a",
					"focus": Vector2(150, 90),
					"layers": [{"art": "bg_exile"}],
					"lines":
					[
						{
							"kind": "caption",
							"say": "They called us heretics\nand drove us into the ash.",
							"broad": 440.0,
							"wide": Vector2(252, 72),
							"tall": Vector2(296, 88),
						},
					],
				},
				{
					"slot": "three_b",
					"focus": Vector2(128, 70),
					"layers": [{"art": "bg_crucible"}],
					"lines":
					[
						{
							"kind": "caption",
							"say": "There we lit the Soul Crucible,\nwith souls freely given.",
							"broad": 480.0,
							"wide": Vector2(1010, 62),
							"tall": Vector2(310, 500),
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
							"say": "Keeper. Something's at the gate.",
							"broad": 230.0,
							"mouth": Cast.SABLE_SHOCK_MOUTH,
							"wide": Vector2(190, 560),
							"tall": Vector2(196, 1190),
						},
						{
							"who": "Sable",
							"say": "It isn't the Order. I almost miss the Order.",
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
							"say": "It flies no banner.\nIt only wants the fire out.",
							"broad": 440.0,
							"wide": Vector2(290, 66),
							"tall": Vector2(270, 82),
						},
					],
				},
				{
					"slot": "two_b",
					"focus": Vector2(132, 86),
					"layers": Cast.SABLE,
					"lines":
					[
						{
							"who": "Sable",
							"say": "I'm Sable. I stoke the fire and count the dead.",
							"broad": 190.0,
							"mouth": Cast.SABLE_MOUTH,
							"wide": Vector2(706, 452),
							"tall": Vector2(168, 1060),
						},
						{
							"kind": "shout",
							"who": "Sable",
							"say": "Keep my count low, Keeper. Raise the engines!",
							"broad": 190.0,
							"mouth": Cast.SABLE_MOUTH,
							"wide": Vector2(1112, 464),
							"tall": Vector2(588, 1070),
						},
					],
				},
			],
		},
	],
}
