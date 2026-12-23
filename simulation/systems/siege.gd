class_name Siege
extends RefCounted

## Routing for ground enemies when defenses seal every road to the shrine.
## They plan the cheapest route through walls and towers, walk up to the first
## structure in the way, stop beside it and attack it in melee
## (SiegeCombat.process_siege_attacks). Stronger structures cost more to break, so
## the horde aims for the weakest point within reach.

const HP_PER_STEP := 20  # Crossing a structure costs 1 + HP/20 steps
const REACH := 1.05  # Melee reach in tiles, from the attacker to the structure tile


static func route(game_state: GameState, from: Vector2i) -> Array[Vector2i]:
	## The open road if there is one, else the cheapest route through structures
	var path := game_state.pathfinding.get_path(from)
	if not path.is_empty():
		return path
	return game_state.pathfinding.get_siege_path(from, breach_costs(game_state))


static func breach_costs(game_state: GameState) -> Dictionary:
	## Extra steps per structure tile; the pathfinder adds the normal step
	var costs := {}
	for wall in game_state.walls:
		costs[wall.position] = maxi(wall.hp, 0) / HP_PER_STEP
	for tower in game_state.towers:
		costs[tower.position] = maxi(tower.hp, 0) / HP_PER_STEP
	return costs


static func assign_route(game_state: GameState, enemy: SimEnemy) -> void:
	## Give a ground enemy its road from where it stands, marking any
	## structure tiles on it as breaches to stop at and break.
	enemy.path = route(game_state, enemy.get_current_tile())
	enemy.breach_tiles = {}
	enemy.is_breaching = false
	for tile in enemy.path:
		if game_state.pathfinding.is_blocked(tile) and game_state.structure_at(tile):
			enemy.breach_tiles[tile] = true


static func breach_target(game_state: GameState, enemy: SimEnemy) -> RefCounted:
	## The structure a halted enemy is in reach of, or null
	if not enemy.is_breaching or enemy.path_index >= enemy.path.size():
		return null
	var tile := enemy.path[enemy.path_index]
	if enemy.grid_pos.distance_to(Vector2(tile)) > REACH:
		return null
	return game_state.structure_at(tile)
