class_name CampaignPlans
extends RefCounted

## The Planner's build order for each campaign level: what a player who spends well buys.
##
## A step is [tower id, x, y] to build, ["wall", x, y] or [upgrade id, x, y] for the tower
## at that tile. The Planner buys steps in order and saves for the first one it cannot
## afford. Ground roads run down columns 2 and 7 and along row 4 into the shrine at (4, 4);
## every tile used here sits beside them and leaves both roads open. The core six tiles are
## (3..5, 3) and (3..5, 5), where the two roads meet.

## Named build orders. Each was the strongest of several sensible mixes on its levels.
const ORDERS := {
	# Focused flames and marksmen pierce armor; a cannon and a frost handle the crowd.
	"focus_fire":
	[
		["archer", 3, 3],
		["flame", 4, 3],
		["cannon", 4, 5],
		["flame_focused", 4, 3],
		["archer_marksman", 3, 3],
		["frost", 5, 5],
		["flame", 5, 3],
		["frost_blizzard", 5, 5],
		["flame_dragon", 4, 3],
		["flame_focused", 5, 3],
		["archer_sniper", 3, 3],
		["cannon_mortar", 4, 5],
		["flame_dragon", 5, 3],
		["cannon_siege", 4, 5],
		["lightning", 3, 5],
		["lightning_tesla", 3, 5],
		["frost_frostbite", 5, 5],
		["lightning_storm_spire", 3, 5],
	],
	# Slow the runners first, then burn and blast them in the slow.
	"frost_first":
	[
		["frost", 4, 3],
		["archer", 3, 3],
		["flame", 5, 3],
		["frost_blizzard", 4, 3],
		["cannon", 4, 5],
		["flame", 3, 5],
		["cannon_mortar", 4, 5],
		["flame_inferno", 5, 3],
		["archer_marksman", 3, 3],
		["frost_frostbite", 4, 3],
		["flame_inferno", 3, 5],
		["cannon_siege", 4, 5],
		["flame_hellfire", 5, 3],
		["archer_hunter", 3, 3],
	],
	# Area slow and burning for crowds of fast enemies and rushes.
	"frost_flame":
	[
		["flame", 4, 3],
		["frost", 4, 5],
		["flame", 3, 3],
		["frost_blizzard", 4, 5],
		["flame", 5, 3],
		["flame_inferno", 4, 3],
		["archer", 3, 5],
		["cannon", 5, 5],
		["flame_inferno", 3, 3],
		["flame_inferno", 5, 3],
		["cannon_mortar", 5, 5],
		["frost_frostbite", 4, 5],
		["archer_marksman", 3, 5],
		["flame_hellfire", 4, 3],
		["cannon_siege", 5, 5],
		["flame_hellfire", 3, 3],
		["flame_hellfire", 5, 3],
		["archer_hunter", 3, 5],
	],
	# A Support tower before round 6 so the stealth enemies of the second half are seen.
	"support_mid":
	[
		["cannon", 4, 3],
		["archer", 3, 3],
		["flame", 5, 3],
		["cannon_mortar", 4, 3],
		["frost", 4, 5],
		["frost_blizzard", 4, 5],
		["support", 5, 5],
		["archer_marksman", 3, 3],
		["flame_focused", 5, 3],
		["cannon_siege", 4, 3],
		["lightning", 3, 5],
		["lightning_tesla", 3, 5],
		["flame_dragon", 5, 3],
		["archer_sniper", 3, 3],
		["frost_frostbite", 4, 5],
		["lightning_storm_spire", 3, 5],
		["support_war_banner", 5, 5],
	],
	# A Support tower first: stealth and flyers from the opening round.
	"support_first":
	[
		["archer", 3, 3],
		["support", 4, 3],
		["flame", 5, 3],
		["cannon", 4, 5],
		["archer_marksman", 3, 3],
		["frost", 5, 5],
		["cannon_mortar", 4, 5],
		["frost_blizzard", 5, 5],
		["flame_focused", 5, 3],
		["lightning", 3, 5],
		["lightning_tesla", 3, 5],
		["archer_hunter", 3, 3],
		["flame_dragon", 5, 3],
		["cannon_siege", 4, 5],
		["lightning_storm_spire", 3, 5],
		["support_war_banner", 4, 3],
		["frost_frostbite", 5, 5],
		["archer", 6, 3],
		["archer_marksman", 6, 3],
	],
	# Chain lightning and splash for swarms.
	"chain":
	[
		["flame", 4, 3],
		["lightning", 4, 5],
		["flame", 3, 3],
		["lightning_tesla", 4, 5],
		["frost", 5, 3],
		["frost_blizzard", 5, 3],
		["flame_inferno", 4, 3],
		["flame_inferno", 3, 3],
		["cannon", 3, 5],
		["cannon_mortar", 3, 5],
		["lightning_storm_spire", 4, 5],
		["flame_hellfire", 4, 3],
		["cannon_siege", 3, 5],
		["flame_hellfire", 3, 3],
		["frost_frostbite", 5, 3],
		["lightning", 5, 5],
		["lightning_tesla", 5, 5],
		["lightning_storm_spire", 5, 5],
	],
	# A Support tower early, then the focus_fire armor answers.
	"support_focus":
	[
		["flame", 4, 3],
		["support", 4, 5],
		["archer", 3, 3],
		["flame_focused", 4, 3],
		["archer_marksman", 3, 3],
		["flame", 5, 3],
		["frost", 5, 5],
		["frost_blizzard", 5, 5],
		["flame_dragon", 4, 3],
		["flame_focused", 5, 3],
		["cannon", 3, 5],
		["cannon_mortar", 3, 5],
		["archer_sniper", 3, 3],
		["flame_dragon", 5, 3],
		["support_war_banner", 4, 5],
		["cannon_siege", 3, 5],
		["frost_frostbite", 5, 5],
		["support_command_post", 4, 5],
	],
	# Heavy hitters for breakers, shielded enemies and golems.
	"siege":
	[
		["cannon", 4, 3],
		["archer", 3, 3],
		["flame", 5, 3],
		["cannon_mortar", 4, 3],
		["archer_marksman", 3, 3],
		["frost", 4, 5],
		["flame_focused", 5, 3],
		["frost_blizzard", 4, 5],
		["cannon_siege", 4, 3],
		["lightning", 3, 5],
		["lightning_tesla", 3, 5],
		["flame_dragon", 5, 3],
		["archer_sniper", 3, 3],
		["lightning_storm_spire", 3, 5],
		["archer", 5, 5],
		["archer_marksman", 5, 5],
		["frost_frostbite", 4, 5],
		["archer_hunter", 5, 5],
	],
}
## The order each level uses, by level number from 1.
const LEVEL_ORDERS: Array[String] = [
	"focus_fire",  # 1 First Steps: grunts.
	"frost_first",  # 2 Speed Threat: runners.
	"frost_flame",  # 3 Rush Defense: a runner rush.
	"focus_fire",  # 4 Heavy Units: tanks, flyers and the swarm queen.
	"support_mid",  # 5 Mixed Army: stealth from round 5.
	"support_first",  # 6 Air Raid: flyers and stealth throughout.
	"chain",  # 7 Swarm Onslaught: swarms and a rush.
	"support_focus",  # 8 Shadow Strike: stealth, regenerators and rams.
	"siege",  # 9 Siege: breakers, shielded and siege golems.
	"focus_fire",  # 10 Boss Battle: tanks, golems and the Iron Colossus.
]

## Every level continues with this ring of extra towers outside the core six tiles, so the
## Planner keeps spending once its level's order is bought. Steps on a tile the level
## already used are skipped.
const TAIL := [
	["cannon", 6, 3],
	["cannon_mortar", 6, 3],
	["flame", 6, 5],
	["flame_inferno", 6, 5],
	["archer", 2, 5],
	["archer_marksman", 2, 5],
	["lightning", 7, 5],
	["lightning_tesla", 7, 5],
	["cannon_siege", 6, 3],
	["flame_hellfire", 6, 5],
	["archer_sniper", 2, 5],
	["lightning_storm_spire", 7, 5],
	["frost", 3, 2],
	["frost_blizzard", 3, 2],
	["cannon", 6, 2],
	["cannon_mortar", 6, 2],
	["frost_frostbite", 3, 2],
	["cannon_siege", 6, 2],
	["archer", 1, 3],
	["archer_marksman", 1, 3],
	["archer", 8, 3],
	["archer_marksman", 8, 3],
	["archer_hunter", 1, 3],
	["archer_hunter", 8, 3],
	["flame", 1, 4],
	["flame_focused", 1, 4],
	["flame", 8, 4],
	["flame_focused", 8, 4],
	["flame_dragon", 1, 4],
	["flame_dragon", 8, 4],
]


static func for_level(number: int) -> Array:
	return ORDERS[LEVEL_ORDERS[number - 1]] + TAIL
