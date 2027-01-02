class_name CampaignPlans
extends RefCounted

## The Planner's build order for each campaign level: what a player who spends well buys.
##
## A step is [tower id, x, y] to build, ["wall", x, y] or [upgrade id, x, y] for the tower
## at that tile. The Planner buys steps in order and saves for the first one it cannot
## afford. The orders are written for the 10x10 test board, whose shrine stands at HOME, and
## for_level() moves them to the shrine of the level's own map (CampaignMaps). The core six
## tiles (3..5, 3) and (3..5, 5) ring the shrine that every road ends at.

const HOME := Vector2i(4, 4)
## Named build orders. Each was the strongest of several sensible mixes on its levels, and
## each uses only the defenses and tiers its level offers (CampaignBalance.UNLOCKS); the
## Planner skips any step the kit refuses.
const ORDERS := {
	# Level 1 offers only archers: fill the junction, then alternate the tier-2 paths.
	"archers":
	[
		["archer", 4, 3],
		["archer", 3, 3],
		["archer", 5, 3],
		["archer", 4, 5],
		["archer", 3, 5],
		["archer", 5, 5],
		["archer", 6, 3],
		["archer", 6, 5],
		["archer", 2, 5],
		["archer_marksman", 4, 3],
		["archer_marksman", 3, 3],
		["archer_marksman", 5, 3],
		["archer_marksman", 4, 5],
		["archer_marksman", 3, 5],
		["archer_marksman", 5, 5],
	],
	# Level 2 adds frost: slow the runners into rapid-fire archers.
	"archer_frost":
	[
		["archer", 4, 3],
		["archer", 3, 3],
		["archer", 5, 3],
		["frost", 4, 5],
		["archer", 3, 5],
		["archer", 5, 5],
		["archer", 6, 3],
		["archer", 6, 5],
		["archer", 2, 5],
		["frost_blizzard", 4, 5],
		["archer_rapid_fire", 4, 3],
		["archer_rapid_fire", 3, 3],
		["archer_rapid_fire", 5, 3],
		["archer_rapid_fire", 3, 5],
		["archer_rapid_fire", 5, 5],
	],
	# Level 3 adds cannons: archers along the roads, with a frost and a cannon for the rush.
	"rush":
	[
		["archer", 4, 3],
		["archer", 3, 3],
		["archer", 5, 3],
		["frost", 4, 5],
		["archer", 3, 5],
		["archer", 5, 5],
		["cannon", 6, 3],
		["archer", 6, 5],
		["archer", 2, 5],
		["frost_blizzard", 4, 5],
		["cannon_mortar", 6, 3],
		["archer_rapid_fire", 4, 3],
		["archer_rapid_fire", 3, 3],
		["archer_rapid_fire", 5, 3],
		["archer_rapid_fire", 3, 5],
		["archer_rapid_fire", 5, 5],
	],
	# Level 5 adds Support, which reveals the stealth enemies.
	"mixed":
	[
		["cannon", 4, 3],
		["archer", 3, 3],
		["frost", 4, 5],
		["cannon_mortar", 4, 3],
		["frost_blizzard", 4, 5],
		["support", 5, 5],
		["lightning", 3, 5],
		["lightning_tesla", 3, 5],
		["archer_marksman", 3, 3],
		["cannon", 5, 3],
		["cannon_mortar", 5, 3],
		["support_war_banner", 5, 5],
	],
	# Level 4 adds lightning: marksmen and cannons for tanks, chains for the swarm.
	"heavy":
	[
		["archer", 3, 3],
		["cannon", 4, 3],
		["frost", 5, 3],
		["archer_marksman", 3, 3],
		["cannon_mortar", 4, 3],
		["lightning", 4, 5],
		["frost_blizzard", 5, 3],
		["lightning_tesla", 4, 5],
		["archer", 3, 5],
		["archer_marksman", 3, 5],
		["cannon", 5, 5],
		["cannon_mortar", 5, 5],
	],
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
	"archers",  # 1 First Steps: grunts. Archers and walls only.
	"archer_frost",  # 2 Speed Threat: runners. Frost opens.
	"rush",  # 3 Rush Defense: a runner rush. Cannons open.
	"heavy",  # 4 Heavy Units: tanks, flyers and the swarm queen. Lightning opens.
	"mixed",  # 5 Mixed Army: stealth from round 5. Support opens.
	"support_first",  # 6 Air Raid: flyers and stealth throughout. Flame and tier 3 open.
	"chain",  # 7 Swarm Onslaught: swarms and a rush.
	"support_focus",  # 8 Shadow Strike: stealth, regenerators and rams.
	"siege",  # 9 Siege: breakers, shielded and siege golems.
	"focus_fire",  # 10 Boss Battle: tanks, golems and the Iron Colossus.
]

## Quick play sends some of everything from three sides, with every defense open.
const QUICK_ORDER := "support_focus"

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

## Distances from the shrine that every plan fills after TAIL
const RINGS: Array[int] = [5, 6, 7]
const RING_TOWERS := [
	["cannon", "cannon_mortar", "cannon_siege"],
	["archer", "archer_marksman", "archer_sniper"],
	["lightning", "lightning_tesla", "lightning_storm_spire"],
	["flame", "flame_inferno", "flame_hellfire"],
]


static func for_level(number: int, off_breaker_roads := true) -> Array:
	## `number` counts from 1, and 0 is quick play
	var map := CampaignMaps.create(number) if number else CampaignMaps.quick_play()
	var order := LEVEL_ORDERS[number - 1] if number else QUICK_ORDER
	var move := map.shrine_zone_start - HOME
	var steps := []
	for step: Array in ORDERS[order] + TAIL:
		steps.append([step[0], step[1] + move.x, step[2] + move.y])
	if off_breaker_roads:
		_clear_breaker_roads(map, steps)
	steps.append_array(_outer_rings(map))
	return steps


## Moves each tower that would stand in a wall breaker's way to the nearest tile off every
## road, as a player who sees the road drawn on the map does.
static func _clear_breaker_roads(map: MapData, steps: Array) -> void:
	var shrine := map.shrine_zone_start
	var pathfinding := SimPathfinding.new(map.width, map.height)
	for tile in map.blocked_tiles:
		pathfinding.set_air(tile)
	pathfinding.set_shrine_position(shrine)
	var roads := {shrine: true}
	for gate in map.spawn_points:
		for tile in pathfinding.get_breaker_path(gate) + pathfinding.get_path(gate):
			roads[tile] = true
	var taken := {}
	for step: Array in steps:
		taken[Vector2i(step[1], step[2])] = true
	var moved := {}
	for step: Array in steps:
		var tile := Vector2i(step[1], step[2])
		if roads.has(tile) and not moved.has(tile):
			moved[tile] = _nearest_free(map, shrine, tile, roads, taken)
			taken[moved[tile]] = true
		tile = moved.get(tile, tile)
		step[1] = tile.x
		step[2] = tile.y


static func _nearest_free(
	map: MapData, shrine: Vector2i, from: Vector2i, roads: Dictionary, taken: Dictionary
) -> Vector2i:
	var best := from
	var least := INF
	for x in range(-4, 5):
		for y in range(-4, 5):
			var tile := shrine + Vector2i(x, y)
			if roads.has(tile) or taken.has(tile) or not map.can_build_tower(tile):
				continue
			var cost := Vector2(tile).distance_to(shrine) + Vector2(tile).distance_to(from) / 10.0
			if cost < least:
				least = cost
				best = tile
	return best


## After TAIL, so no player is left with gold and nothing to buy: a tower on every other tile
## of the rings around it, each taken to tier 3 before the next.
static func _outer_rings(map: MapData) -> Array:
	var shrine := map.shrine_zone_start
	var steps := []
	for radius: int in RINGS:
		for x in range(-radius, radius + 1):
			for y in range(-radius, radius + 1):
				if maxi(absi(x), absi(y)) != radius or (x + y) % 2 != 0:
					continue
				if not map.can_build_tower(shrine + Vector2i(x, y)):
					continue
				for id: String in RING_TOWERS[steps.size() / 3 % RING_TOWERS.size()]:
					steps.append([id, shrine.x + x, shrine.y + y])
	return steps
