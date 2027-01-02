class_name CampaignGuidePlayer
extends CampaignStrategies.Strategy

## Plays by the habits that winning setups share (docs/winning-setups), not by a list of tiles.
## It works out every purchase from the level's own map, roads, waves, kit and tower stats, so
## it keeps up when those change:
##
## 1. Stay close: build beside the castle, where every road ends, on the tile that reaches the
##    most road. Never build on a road or seal one, nor in the way of wall breakers.
## 2. Mix: spread the gold evenly over the kinds the level offers. One frost and one Support
##    are enough, and Support comes early when stealth enemies are on the way.
## 3. Core first: upgrade a few towers before adding more, to whatever TowerBench measures as
##    strongest today. While a level offers few kinds, more towers come first.
## 4. Keep it standing: between rounds rebuild what fell and repair what is worn.
## 5. Walls are a choice. With `walled`, a ring with a door (CampaignWallBuilder.spiral) goes up
##    once the towers are worth it, and later towers may take the place of its walls.
##
## The seed draws the order of the kinds, so many players share the habits and not a build.

## Towers to have before the first upgrade. Each upgrade then makes room for one more, up to
## CORE. A level that offers up to FEW_KINDS defenses fills the core first.
const FIRST := 3
const CORE := 6
const FEW_KINDS := 4
const SINGLE: Array[String] = ["frost", "support"]
## Towers that go up before the walls
const WALLS_AFTER := 3
## The towers must have cost this many times the ring before it goes up
const WALL_PATIENCE := 2
## How many steps of road one tile closer to the castle is worth
const CLOSENESS := 5.0
## How far from the castle it builds
const REACH := 6

static var _strength := {}  # tower and upgrade ids -> what TowerBench measures

var walled := false
var _rng := RandomNumberGenerator.new()
var _kinds: Array[String] = []
var _standing := {}  # tile -> tower id, as the last round began


func _init(player_seed: int, p_walled := false) -> void:
	_rng.seed = player_seed
	walled = p_walled
	label = "guide, walled" if walled else "guide, open"


func build(state: GameState, round_number: int) -> void:
	if round_number == 1:
		_kinds = _draw_kinds(state)
	_keep_standing(state)
	while _buy_next(state):
		pass
	for tower in state.towers:
		_standing[tower.position] = tower.id


## The kinds the level offers, in a drawn order that starts with a tower that does damage.
func _draw_kinds(state: GameState) -> Array[String]:
	var kinds: Array[String] = []
	for id: String in state.tower_registry:
		if state.kit.allows(id) and id not in SINGLE:
			kinds.insert(_rng.randi_range(0, kinds.size()), id)
	for id in SINGLE:
		if state.kit.allows(id):
			var early := id == "support" and _stealth_ahead(state)
			kinds.insert(1 if early else mini(2, kinds.size()), id)
	return kinds


func _stealth_ahead(state: GameState) -> bool:
	for wave in state.wave_data.waves:
		for id in wave.get_enemy_types():
			if state.get_enemy_data(id).special.get("stealth", false):
				return true
	return false


func _keep_standing(state: GameState) -> void:
	for tile: Vector2i in _standing:
		if state.structure_at(tile) == null:
			place(state, _standing[tile], tile)
	for structure: RefCounted in state.towers + state.walls:
		if structure.hp * 2 < structure.max_hp:
			Economy.repair(structure, state)


## Buys the next thing the habits ask for. False when it must save up, or is done.
func _buy_next(state: GameState) -> bool:
	if walled and _ready_for_walls(state):
		for offset in CampaignWallBuilder.spiral():
			var tile := state.shrine.position + offset
			if state.can_place_wall(tile) and _stays_open(state, tile):
				return wall(state, tile) != null
	var pending := _next_upgrade(state)
	if not pending.is_empty():
		return upgrade(state, pending.tower, pending.id)
	var kind := _next_kind(state)
	if state.gold < state.get_tower_data(kind).base_cost:
		return false
	var spot := _best_tile(state, kind)
	if spot == BoardGeometry.NO_TILE:
		return false
	if state.structure_at(spot) is SimWall:
		state.sell(state.structure_at(spot))
	return place(state, kind, spot) != null


## A tower may take the place of a wall: it blocks the road as well, and shoots.
func _is_free(state: GameState, tile: Vector2i) -> bool:
	if tile == state.shrine.position or not state.map_data.can_build_tower(tile):
		return false
	var standing := state.structure_at(tile)
	return standing == null or standing is SimWall


## Whether every gate keeps an open road once this tile is built on.
func _stays_open(state: GameState, tile: Vector2i) -> bool:
	state.pathfinding.set_blocked(tile, true)
	var open := state.map_data.spawn_points.all(state.pathfinding.has_valid_path)
	state.pathfinding.set_blocked(tile, false)
	return open


## Walls only buy time, so they wait for towers that can use it.
func _ready_for_walls(state: GameState) -> bool:
	var spent := 0
	for tower in state.towers:
		spent += tower.total_cost
	var ring := CampaignWallBuilder.spiral().size() * state.balance_config.wall_cost
	return state.towers.size() >= WALLS_AFTER and spent > ring * WALL_PATIENCE


## The kind with the least gold in it so far, in the drawn order.
func _next_kind(state: GameState) -> String:
	var spent := {}
	for tower in state.towers:
		spent[tower.id] = spent.get(tower.id, 0) + tower.total_cost
	var best := ""
	for kind in _kinds:
		if kind in SINGLE and spent.has(kind):
			continue
		if best == "" or spent.get(kind, 0) < spent.get(best, 0):
			best = kind
	return best


## The upgrade that is due, or nothing while new towers come first.
func _next_upgrade(state: GameState) -> Dictionary:
	var upgraded := state.towers.filter(func(tower: SimTower) -> bool: return tower.tier > 1)
	var first := FIRST if state.kit.defenses.size() > FEW_KINDS else CORE
	if state.towers.size() < mini(first + upgraded.size(), CORE):
		return {}
	for tier in [1, 2]:
		if state.kit.allows_tier(tier + 1):
			for tower in state.towers:
				if tower.tier == tier:
					return {"tower": tower, "id": _best_upgrade(tower)}
	return {}


## The path that does most against armor and crowds alike, as the bench measures it today.
static func _best_upgrade(tower: SimTower) -> String:
	var taken := []
	for upgrade_data in tower.data.upgrades:
		if tower.tier > 1 and upgrade_data.branch == tower.branch:
			taken.append(upgrade_data.id)
	var best := ""
	for option in tower.get_available_upgrades():
		if (
			best == ""
			or strength(tower.id, taken + [option.id]) > strength(tower.id, taken + [best])
		):
			best = option.id
	return best


static func strength(tower_id: String, upgrades: Array) -> float:
	var key := tower_id + "/".join(upgrades)
	if not _strength.has(key):
		var row := TowerBench.measure_tower(tower_id, upgrades)
		_strength[key] = float(row.armored.damage) * (row.pack.damage + row.swarm.damage)
	return _strength[key]


## Where a tower of this kind reaches the most road, or the most towers for Support.
func _best_tile(state: GameState, kind: String) -> Vector2i:
	var reach := state.get_tower_data(kind).range_tiles
	var road := _road(state)
	var breaker_road := {}
	for gate in state.map_data.spawn_points:
		for step in state.pathfinding.get_breaker_path(gate):
			breaker_road[step] = true
	var best := BoardGeometry.NO_TILE
	var best_score := 0.0
	var castle := state.shrine.position
	for x in range(castle.x - REACH, castle.x + REACH + 1):
		for y in range(castle.y - REACH, castle.y + REACH + 1):
			var tile := Vector2i(x, y)
			if road.has(tile) or breaker_road.has(tile) or not _is_free(state, tile):
				continue
			var score := -CLOSENESS * castle.distance_to(tile)
			if kind == "support":
				for tower in state.towers:
					score += 4.0 * float(tile.distance_to(tower.position) <= reach)
			for step: Vector2i in road:
				score += road[step] * float(tile.distance_to(step) <= reach)
			if best == BoardGeometry.NO_TILE or score > best_score:
				best = tile
				best_score = score
	return best


## Every step of the open roads, with how many roads share it
func _road(state: GameState) -> Dictionary:
	var steps := {}
	for gate in state.map_data.spawn_points:
		for step in Siege.route(state, gate):
			steps[step] = steps.get(step, 0) + 1
	return steps


## Wins on level `number`, until there are `needed` or `tries` players have played. Sides,
## omens and the order of the kinds differ between players, who have a skilled player's talents.
static func wins(number: int, p_walled: bool, needed: int, tries: int) -> int:
	var won := 0
	for i in tries:
		var player := CampaignGuidePlayer.new(7919 * i + number, p_walled)
		var talents := CampaignHarness.skilled_talents(TalentTable.SIDES[i % 2], number)
		var omens := CampaignHarness.RANDOM_OMENS
		won += int(CampaignHarness.play(number, player, 1000 * number + i, talents, omens).won)
		if won == needed:
			break
	return won
