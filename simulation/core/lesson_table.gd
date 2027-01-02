class_name LessonTable
extends RefCounted

## The lessons of Learn to play: three short battles of three rounds each that go through
## every defense, the ways to use them and the enemies they answer. Lessons reads this to set
## a battle up and LessonProgress to lead the player through it.
##
## A lesson has:
## - id, kept in the save once it is won, so never rename one that has shipped
## - title and about, for the list of lessons
## - map (LessonMaps) and stage, the campaign level whose plants and weather it borrows
## - shrine and damage, the same numbers as a campaign stage
## - kit, the defenses on offer, and tier_three
## - built, what already stands on the map: [defense id, tile]
## - words, for enemies whose own description names defenses the lesson has not reached. They
##   replace it on the enemy's card and when the player taps one.
## - rounds, each with the gold it brings, its interval between enemies in ms, the health
##   multiplier and number of enemies, the cards before it and one card for the fight
##
## A card has the words it `say`s. {archer} and the like become the side's own name for that
## defense. `meet` introduces an enemy in the words of its own resource instead. A card
## without a goal waits for the player to press Next. The goals are:
## - build: `what` stands on the board
## - detour: every gate's open road takes at least `what` steps
## - upgrade: a `what` is at tier 2 or above, or with "any" one more upgrade was bought
## - mend: nothing is damaged
## - inspect: the player tapped an enemy. Only for the card of a fight.
## `tiles` are good places for it, which the board marks.
const LESSONS: Array[Dictionary] = [
	{
		"id": "towers",
		"words":
		{
			"grunt":
			(
				"Basic foot soldier with no tricks. Any tower can stop one. The danger is numbers:"
				+ " a tower that hits one enemy at a time can fall behind."
			),
			"swarm":
			(
				"Tiny and quick, and comes in packs. Stopping them one by one is too slow, so hit"
				+ " many of them at once."
			),
			"runner":
			(
				"Very fast but frail. It dashes past your towers before they can fire many shots,"
				+ " so slow it down."
			),
		},
		"title": "First towers",
		"about": "Build and upgrade towers. Shoot, blast and slow what comes down the road.",
		"map": "road",
		"stage": 1,
		"shrine": 20,
		"damage": 1.0,
		"kit": ["archer", "cannon", "frost"],
		"tier_three": false,
		"built": [],
		"rounds":
		[
			{
				"gold": 160,
				"interval": 1800,
				"health": 0.7,
				"enemies": {"grunt": 6},
				"cards":
				[
					{
						"title": "Defend your castle",
						"say":
						(
							"Enemies come out of the gate and follow the gold arrows to your castle."
							+ " Each one that gets there hurts its shrine. When the shrine has no"
							+ " health left, you lose. Towers beside the road stop them."
						)
					},
					{"meet": "grunt"},
					{
						"title": "Build your first tower",
						"say":
						(
							"Tap a marked tile to open the build wheel, then tap the {archer}. It fires"
							+ " quickly at one enemy at a time and costs little. Towers near the"
							+ " middle of the road reach enemies for longest."
						),
						"goal": "build",
						"what": "archer",
						"tiles": [Vector2i(4, 2), Vector2i(6, 4)]
					},
				],
				"fight":
				{
					"title": "Know your enemy",
					"say":
					(
						"Tap an enemy to see its health and how to beat it. Every enemy you stop"
						+ " pays gold, and you can build while you fight."
					),
					"goal": "inspect"
				}
			},
			{
				"gold": 60,
				"interval": 300,
				"health": 1.0,
				"enemies": {"swarm": 14, "grunt": 4},
				"cards":
				[
					{"meet": "swarm"},
					{
						"title": "Blast the pack",
						"say":
						(
							"Build a {cannon} on a marked tile. Its shells hurt everyone around the"
							+ " target, so put it where enemies bunch up. It reloads slowly, so keep"
							+ " a {archer} beside it for the ones that are left."
						),
						"goal": "build",
						"what": "cannon",
						"tiles": [Vector2i(5, 2), Vector2i(7, 4)]
					},
				],
				"fight":
				{
					"title": "Change your mind",
					"say":
					(
						"A tower in the wrong place? Tap it and press Sell, even while you fight. One"
						+ " you just built pays back in full until it has fired, and most of its"
						+ " price after that."
					)
				}
			},
			{
				"gold": 200,
				"interval": 420,
				"health": 1.4,
				"enemies": {"runner": 14, "grunt": 8},
				"cards":
				[
					{"meet": "runner"},
					{
						"title": "Slow them down",
						"say":
						(
							"Build a {frost} on a marked tile. It does little damage, but everything it"
							+ " hits slows down, so the towers around it get more shots."
						),
						"goal": "build",
						"what": "frost",
						"tiles": [Vector2i(3, 4), Vector2i(4, 4)]
					},
					{
						"title": "Upgrade a tower",
						"say":
						(
							"Tap a {archer} and choose one of its two upgrades. One reaches further,"
							+ " the other shoots faster up close. A tower keeps the path you choose,"
							+ " and an upgrade also restores its health."
						),
						"goal": "upgrade",
						"what": "archer"
					},
				],
			},
		],
	},
	{
		"id": "walls",
		"words":
		{
			"grunt":
			(
				"Basic foot soldier with no tricks. Any tower can stop one. The danger is numbers,"
				+ " so use a cannon on a crowd."
			),
		},
		"title": "Walls and wreckers",
		"about": "Bend the road with walls, burn those who heal and mend what wreckers break.",
		"map": "garden",
		"stage": 4,
		"shrine": 30,
		"damage": 1.25,
		"kit": ["archer", "cannon", "frost", "flame", "wall"],
		"tier_three": false,
		"built":
		[["archer", Vector2i(4, 2)], ["archer", Vector2i(8, 2)], ["cannon", Vector2i(5, 2)]],
		"rounds":
		[
			{
				"gold": 130,
				"interval": 1800,
				"health": 1.15,
				"enemies": {"tank": 3, "regen": 4},
				"cards":
				[
					{"meet": "tank"},
					{
						"title": "Bend the road",
						"say":
						(
							"Some towers already stand here. Tap a marked tile on the bridge and"
							+ " build a {wall}. Watch the gold arrows: enemies now take the long way"
							+ " round, under fire for longer. If you close every way, they break"
							+ " through instead."
						),
						"goal": "detour",
						"what": 15,
						"tiles": [Vector2i(6, 4), Vector2i(7, 4)]
					},
					{"meet": "regen"},
					{
						"title": "Out-burn the healing",
						"say":
						(
							"Build a {flame} on a marked tile beside the new road. Its reach is short,"
							+ " but the burn goes on after an enemy has walked past, faster than a"
							+ " Regenerator can heal."
						),
						"goal": "build",
						"what": "flame",
						"tiles": [Vector2i(5, 0), Vector2i(8, 0)]
					},
				],
			},
			{
				"gold": 60,
				"interval": 1600,
				"health": 0.8,
				"enemies": {"breaker": 4, "battering_ram": 1, "grunt": 12},
				"cards":
				[
					{"meet": "breaker"},
					{"meet": "battering_ram"},
					{
						"title": "Mind the red trail",
						"say":
						(
							"Red beads show the straight way these wreckers take. They strike every wall"
							+ " and tower on the trail and harm nothing beside it. Keep your towers next"
							+ " to it, never on it."
						)
					},
					{
						"title": "Strengthen the wall",
						"say":
						(
							"Your {wall} on the bridge stands on the trail, and a Breaker fells a plain"
							+ " one with one blow. Tap it and upgrade it. The first path is much tougher"
							+ " and repairs itself. The second stuns whoever hits it, but one blow still"
							+ " fells it."
						),
						"goal": "upgrade",
						"what": "wall"
					},
				],
			},
			{
				"gold": 200,
				"interval": 800,
				"health": 1.7,
				"enemies": {"shielded": 6, "healer": 2, "splitter": 6, "grunt": 10},
				"cards":
				[
					{
						"title": "Close the bridge again",
						"say":
						(
							"Your wall fell, so the short way is open. Build a {wall} on the bridge again"
							+ " before the next wave."
						),
						"goal": "detour",
						"what": 15,
						"tiles": [Vector2i(6, 4), Vector2i(7, 4)]
					},
					{
						"title": "Mend the damage",
						"say":
						(
							"Wreckers leave their mark. Tap everything with a health bar and press"
							+ " Repair. Damaged towers still shoot, but a broken one is gone for good."
						),
						"goal": "mend"
					},
					{"meet": "healer"},
					{"meet": "shielded"},
					{"meet": "splitter"},
					{
						"title": "Spend it your way",
						"say":
						(
							"Upgrade any defense you like. A bigger {cannon} clears the pieces of a"
							+ " Splitter, a hotter {flame} outlasts healing, and a faster {archer}"
							+ " wears shields down."
						),
						"goal": "upgrade",
						"what": "any"
					},
				],
			},
		],
	},
	{
		"id": "skies",
		"title": "Skies and shadows",
		"about": "Stop flyers, reveal the hidden and bring down a boss with every tower open.",
		"map": "garden",
		"stage": 4,
		"shrine": 40,
		"damage": 1.5,
		"kit": ["archer", "cannon", "frost", "lightning", "flame", "support", "wall"],
		"tier_three": true,
		"built":
		[
			["wall", Vector2i(6, 4)],
			["archer", Vector2i(4, 2)],
			["cannon", Vector2i(5, 2)],
			["frost", Vector2i(8, 2)],
			["flame", Vector2i(8, 0)]
		],
		"rounds":
		[
			{
				"gold": 200,
				"interval": 300,
				"health": 2.8,
				"enemies": {"flyer": 18, "grunt": 4},
				"cards":
				[
					{"meet": "flyer"},
					{
						"title": "Guard the castle",
						"say":
						(
							"Your wall means nothing to flyers. Build a {lightning} on a marked tile"
							+ " near the castle, where every route ends. Each zap jumps from one enemy"
							+ " to the next."
						),
						"goal": "build",
						"what": "lightning",
						"tiles": [Vector2i(9, 3), Vector2i(9, 5)]
					},
				],
			},
			{
				"gold": 140,
				"interval": 600,
				"health": 1.5,
				"enemies": {"stealth": 12, "grunt": 6},
				"cards":
				[
					{"meet": "stealth"},
					{
						"title": "Bring them to light",
						"say":
						(
							"Build a {support} on a marked tile. It never shoots. It reveals every"
							+ " hidden enemy in its range and makes the towers there hit harder, so"
							+ " put it in the middle of them."
						),
						"goal": "build",
						"what": "support",
						"tiles": [Vector2i(8, 3), Vector2i(9, 2)]
					},
				],
			},
			{
				"gold": 500,
				"interval": 1500,
				"health": 0.9,
				"enemies": {"siege_golem": 1, "boss_golem": 1, "grunt": 8, "swarm": 10},
				"cards":
				[
					{"meet": "siege_golem"},
					{"meet": "boss_golem"},
					{
						"title": "Prepare for the boss",
						"say":
						(
							"Heavy armor shrugs off small hits. Spend your gold on upgrades: tier 3 is"
							+ " open here. Towers near a {support} gain the most."
						),
						"goal": "upgrade",
						"what": "any"
					},
					{
						"title": "Before you go",
						"say":
						(
							"In the campaign, each wave after the first starts by itself 20 seconds"
							+ " after the last, or sooner for extra gold if you call it. Winning earns"
							+ " talents. The Codex keeps every enemy and defense you have met."
						)
					},
					{
						"title": "When you want more",
						"say":
						(
							"Endless play has no last wave. It teaches you a talent every five waves, and"
							+ " omens offer a power for a price. The Guide in the Codex explains it all."
						)
					},
				],
			},
		],
	},
]
