class_name CampaignWallBuilder
extends CampaignSkilledPlayer

## The skilled player of CampaignSkilledPlayer, who also funnels enemies with walls.
##
## It draws the same build order from the same seed. After its first WALLS_AFTER towers it
## walls a spiral around the shrine: the core six towers and one wall close the ring beside
## the shrine but for a door, and a second ring at OUTER with one door and a radial wall
## sends walkers all the way round between the two. Towers the order puts further out
## replace walls of the outer ring instead, so they never block the lane. Between rounds it
## replaces broken walls and repairs worn ones.

const WALLS_AFTER := 3
const OUTER := 3
## Offsets from the shrine.
const INNER_WALL := Vector2i(-1, 0)
const OUTER_DOOR := Vector2i(3, -2)
const RADIAL_WALL := Vector2i(2, -1)
## Outer ring tiles that later towers take over from walls, in order.
const TOWER_SLOTS: Array[Vector2i] = [
	Vector2i(3, 0),
	Vector2i(-3, 0),
	Vector2i(0, -3),
	Vector2i(0, 3),
	Vector2i(-3, -2),
	Vector2i(-3, 2),
	Vector2i(3, 2),
	Vector2i(2, 3),
	Vector2i(-2, 3),
	Vector2i(-2, -3),
]


func _init(level_number: int, player_seed: int) -> void:
	super(level_number, player_seed)
	label = "walls"
	var map := CampaignMaps.create(level_number) if level_number else CampaignMaps.quick_play()
	var kit := CampaignHarness.CAMPAIGN.kit_for(level_number)
	plan = _with_walls(plan, map.shrine_zone_start, kit)


## The core towers are part of the inner ring, so they stay in it, breakers or not.
func _order_for(level_number: int) -> Array:
	return CampaignPlans.for_level(level_number, false)


## The tiles of the spiral, as offsets from the shrine.
static func spiral() -> Array[Vector2i]:
	var walls: Array[Vector2i] = [INNER_WALL]
	for x in range(-OUTER, OUTER + 1):
		for y in range(-OUTER, OUTER + 1):
			var tile := Vector2i(x, y)
			if maxi(absi(x), absi(y)) == OUTER and tile != OUTER_DOOR:
				walls.append(tile)
	walls.append(RADIAL_WALL)
	return walls


static func _with_walls(order: Array, shrine: Vector2i, kit: DefenseKit) -> Array:
	var steps := []
	var moved := {}  # offset in the order -> its slot in the outer ring
	var towers := 0
	for step: Array in order:
		var offset := Vector2i(step[1], step[2]) - shrine
		var distance := maxi(absi(offset.x), absi(offset.y))
		if distance > 1 and distance < CampaignPlans.RINGS[0]:
			if not moved.has(offset):
				if moved.size() == TOWER_SLOTS.size():
					continue
				moved[offset] = TOWER_SLOTS[moved.size()]
			offset = moved[offset]
		steps.append([step[0], shrine.x + offset.x, shrine.y + offset.y])
		if kit.allows(step[0]):
			towers += 1
			if towers == WALLS_AFTER:
				for tile in spiral():
					steps.append(["wall", shrine.x + tile.x, shrine.y + tile.y])
	return steps


func build(state: GameState, round_number: int) -> void:
	for wall in state.walls:
		if wall.hp * 2 < wall.max_hp and Economy.repair_price(wall) <= spendable(state):
			Economy.repair(wall, state)
	super(state, round_number)


## A tower may take the place of a wall, and a step the map has no room for is skipped.
func _cost(state: GameState, step: Array) -> int:
	var pos := Vector2i(step[1], step[2])
	if step[0] == "wall":
		return super(state, step) if state.map_data.can_build_wall(pos) else -1
	if state.tower_registry.has(step[0]):
		if not state.kit.allows(step[0]) or not state.map_data.can_build_tower(pos):
			return -1
		if state.structure_at(pos) is SimWall:
			return state.get_tower_data(step[0]).base_cost
	return super(state, step)


func _buy(state: GameState, step: Array) -> bool:
	var standing := state.structure_at(Vector2i(step[1], step[2]))
	if standing is SimWall and state.tower_registry.has(step[0]):
		state.sell(standing)
	return super(state, step)


## Wins out of RUNS on level `number` without talents.
static func untalented_wins(number: int) -> int:
	var won := 0
	for i in RUNS:
		var player := CampaignWallBuilder.new(number, 7919 * i + number)
		won += int(CampaignHarness.play(number, player, 1000 * number + i).won)
	return won
