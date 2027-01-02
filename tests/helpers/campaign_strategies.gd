class_name CampaignStrategies
extends RefCounted

## Scripted ways to play a campaign level, for CampaignHarness.
##
## Each strategy builds only between rounds: CampaignHarness calls build() before each
## round with the round number. Every placement comes from the plain tables below or from
## the board's default roads, so a run is the same every time.

## Tiles beside the two default roads, nearest the shrine first. With the 10x10
## test board's gates the roads run down columns 2 and 7 to row 4 and along row 4 to the
## shrine at (4, 4); campaign levels have their own gates (CampaignBalance.map_for), so there
## these are simply tiles around the shrine, moved there by Strategy.at().
const ROADSIDE: Array[Vector2i] = [
	Vector2i(3, 3),
	Vector2i(5, 3),
	Vector2i(4, 3),
	Vector2i(3, 5),
	Vector2i(5, 5),
	Vector2i(4, 5),
	Vector2i(6, 3),
	Vector2i(6, 5),
	Vector2i(1, 3),
	Vector2i(8, 3),
	Vector2i(2, 5),
	Vector2i(7, 5),
	Vector2i(3, 2),
	Vector2i(6, 2),
	Vector2i(1, 4),
	Vector2i(8, 4),
	Vector2i(1, 2),
	Vector2i(8, 2),
	Vector2i(3, 1),
	Vector2i(6, 1),
	Vector2i(1, 1),
	Vector2i(8, 1),
	Vector2i(1, 5),
	Vector2i(8, 5),
	Vector2i(3, 0),
	Vector2i(6, 0),
	Vector2i(1, 0),
	Vector2i(8, 0),
]
## Upgrader: few towers, each taken to tier 3 before the next is built.
const UPGRADER_TOWERS := [
	["cannon", Vector2i(4, 3), ["cannon_mortar", "cannon_siege"]],
	["flame", Vector2i(3, 3), ["flame_inferno", "flame_hellfire"]],
	["frost", Vector2i(5, 3), ["frost_blizzard", "frost_frostbite"]],
	["archer", Vector2i(4, 5), ["archer_marksman", "archer_sniper"]],
	["lightning", Vector2i(3, 5), ["lightning_tesla", "lightning_storm_spire"]],
	["flame", Vector2i(5, 5), ["flame_focused", "flame_dragon"]],
]
## Mazer: a wall ring around the shrine that opens at the bottom, and a row-7 barrier
## open only at the edges and under the ring. Ground roads grow from 7 and 8 tiles to
## 19 and 20: down the sides, along row 8 and up into the ring.
const MAZE_WALLS: Array[Vector2i] = [
	Vector2i(3, 3),
	Vector2i(4, 3),
	Vector2i(5, 3),
	Vector2i(6, 3),
	Vector2i(3, 4),
	Vector2i(6, 4),
	Vector2i(3, 5),
	Vector2i(6, 5),
	Vector2i(3, 6),
	Vector2i(6, 6),
	Vector2i(1, 7),
	Vector2i(2, 7),
	Vector2i(3, 7),
	Vector2i(6, 7),
	Vector2i(7, 7),
	Vector2i(8, 7),
]
## Mazer towers, bought after the walls and never upgraded past tier 2.
const MAZE_TOWERS := [
	["archer", Vector2i(5, 5)],
	["cannon", Vector2i(5, 4)],
	["frost", Vector2i(1, 5)],
	["archer", Vector2i(8, 5)],
	["lightning", Vector2i(3, 9)],
	["flame", Vector2i(6, 9)],
	["archer", Vector2i(1, 9)],
	["cannon", Vector2i(8, 9)],
]
const MAZE_UPGRADES := {
	"archer": "archer_rapid_fire",
	"cannon": "cannon_mortar",
	"frost": "frost_blizzard",
	"lightning": "lightning_tesla",
	"flame": "flame_inferno",
}


## The base strategy builds nothing. Subclasses count what they buy through its helpers.
class Strategy:
	extends RefCounted

	var label := "idle"
	var towers_built := 0
	var walls_built := 0
	var upgrades_bought := 0

	func build(_state: GameState, _round: int) -> void:
		pass

	## Where a tile of the 10x10 test board lies on this map, counted from the shrine
	func at(state: GameState, pos: Vector2i) -> Vector2i:
		return pos + state.shrine.position - CampaignPlans.HOME

	## Gold this strategy will spend now. The lagged Planner spends less.
	func spendable(state: GameState) -> int:
		return state.gold

	func place(state: GameState, tower_id: String, pos: Vector2i) -> SimTower:
		var tower := state.place_tower(pos, tower_id)
		towers_built += int(tower != null)
		return tower

	func wall(state: GameState, pos: Vector2i) -> SimWall:
		var built := state.place_wall(pos)
		walls_built += int(built != null)
		return built

	func upgrade(state: GameState, tower: SimTower, upgrade_id: String) -> bool:
		var done := state.upgrade_tower(tower, upgrade_id)
		upgrades_bought += int(done)
		return done

	## The next upgrade of `tower` along `path`, or "" when the path is done.
	func next_on_path(tower: SimTower, path: Array) -> String:
		return path[tower.tier - 1] if tower.tier - 1 < path.size() else ""


## Builds nothing.
class Idle:
	extends Strategy


## One archer beside the shrine, then saves everything.
class Hoarder:
	extends Strategy

	func _init() -> void:
		label = "hoarder"

	func build(state: GameState, _round: int) -> void:
		if state.towers.is_empty():
			place(state, "archer", at(state, ROADSIDE[0]))


## The cheapest tower on every free roadside tile it can afford; never upgrades.
class Spammer:
	extends Strategy

	func _init() -> void:
		label = "spammer"

	func build(state: GameState, _round: int) -> void:
		var cheapest := _cheapest(state)
		var spots: Array = ROADSIDE.map(func(spot: Vector2i) -> Vector2i: return at(state, spot))
		for x in range(-5, 6):  # Then wherever there is room
			for y: int in [-5, 5, -2, 2, -4, 4]:
				spots.append(state.shrine.position + Vector2i(x, y))
		for pos: Vector2i in spots:
			if state.gold < state.get_tower_data(cheapest).base_cost:
				return
			if state.can_place_tower(pos, cheapest) and not _on_road(state, pos):
				place(state, cheapest, pos)

	## Even this player sees the trails of walkers and breakers on the map.
	func _on_road(state: GameState, pos: Vector2i) -> bool:
		return state.map_data.spawn_points.any(
			func(gate: Vector2i) -> bool:
				return (
					pos in state.pathfinding.get_breaker_path(gate)
					or pos in state.pathfinding.get_path(gate)
				)
		)

	func _cheapest(state: GameState) -> String:
		var best := ""
		for id: String in state.tower_registry:
			if state.kit.allows(id) and (best == "" or _cost(state, id) < _cost(state, best)):
				best = id
		return best

	func _cost(state: GameState, tower_id: String) -> int:
		return state.get_tower_data(tower_id).base_cost


## Few towers, each taken to tier 3 as soon as it can be afforded.
class Upgrader:
	extends Strategy

	func _init() -> void:
		label = "upgrader"

	func build(state: GameState, _round: int) -> void:
		while true:
			var pending := _first_unfinished(state)
			if pending.is_empty():
				if not _build_next(state):
					return
			elif not upgrade(state, pending.tower, pending.upgrade):
				return

	func _first_unfinished(state: GameState) -> Dictionary:
		for entry: Array in UPGRADER_TOWERS:
			var tower := state.structure_at(at(state, entry[1])) as SimTower
			if tower:
				var next := next_on_path(tower, entry[2])
				if next != "":
					return {"tower": tower, "upgrade": next}
		return {}

	func _build_next(state: GameState) -> bool:
		for entry: Array in UPGRADER_TOWERS:
			if state.structure_at(at(state, entry[1])) == null:
				return place(state, entry[0], at(state, entry[1])) != null
		return false


## Walls first to lengthen the road, then a modest mix of towers at tier 2.
class Mazer:
	extends Strategy

	func _init() -> void:
		label = "mazer"

	func build(state: GameState, _round: int) -> void:
		for spot in MAZE_WALLS:
			var pos := at(state, spot)
			if state.structure_at(pos) == null and wall(state, pos) == null:
				return
		var towers: Array[SimTower] = []
		for entry: Array in MAZE_TOWERS:
			if not state.map_data.is_ground(at(state, entry[1])):
				continue
			var tower := state.structure_at(at(state, entry[1])) as SimTower
			if tower == null:
				tower = place(state, entry[0], at(state, entry[1]))
			if tower == null:
				break
			towers.append(tower)
		for tower in towers:
			if tower.tier == 1:
				upgrade(state, tower, MAZE_UPGRADES[tower.id])


## Follows a per-level build order: each round it walks the order from the top, buys every
## step it can afford and saves for the first one it cannot. A step is [tower id, x, y] to
## build, ["wall", x, y], or [upgrade id, x, y] for the tower there. Steps already bought
## are skipped, and so are steps the level's kit does not offer yet. A tower that enemies
## destroyed is bought again with its upgrades.
## A lagged Planner spends its starting gold before round 1 like the Planner, but after
## that only what it had left after the previous round's purchases, so the gold each
## round earns is spent one round later than it could be.
class Planner:
	extends Strategy

	var plan: Array = []
	var lagged := false
	var _carried := 0
	var _started := false

	func _init(p_plan: Array, p_lagged := false) -> void:
		plan = p_plan
		lagged = p_lagged
		label = "planner_lag" if lagged else "planner"

	func spendable(state: GameState) -> int:
		if lagged and _started:
			return mini(state.gold, _carried)
		return state.gold

	func build(state: GameState, _round: int) -> void:
		var budget := spendable(state)
		budget -= _repair_worn_towers(state, budget)
		for step: Array in plan:
			var cost := _cost(state, step)
			if cost < 0:
				continue
			if cost > budget or not _buy(state, step):
				break
			budget -= cost
		_carried = state.gold
		_started = true

	## Repairs every tower below half health it can pay for from `budget`. Returns the gold spent.
	func _repair_worn_towers(state: GameState, budget: int) -> int:
		var spent := 0
		for tower in state.towers:
			var price := Economy.repair_price(tower)
			if tower.hp * 2 < tower.max_hp and price <= budget - spent:
				if Economy.repair(tower, state):
					spent += price
		return spent

	## Gold the step costs now, or -1 when it can no longer be bought.
	func _cost(state: GameState, step: Array) -> int:
		var pos := Vector2i(step[1], step[2])
		var kind: String = step[0]
		var standing := state.structure_at(pos)
		if kind == "wall":
			return -1 if standing else state.balance_config.wall_cost
		if state.tower_registry.has(kind):
			if standing or not state.kit.allows(kind):
				return -1
			return state.get_tower_data(kind).base_cost
		var tower := standing as SimTower
		if tower == null:
			return -1
		for option: TowerUpgradeData in tower.data.upgrades:
			var open := state.kit.allows_tier(option.tier)
			if option.id == kind and open and tower.can_upgrade_to(option):
				return Economy.upgrade_price(tower.data, option.tier, state.talents)
		return -1

	func _buy(state: GameState, step: Array) -> bool:
		var pos := Vector2i(step[1], step[2])
		var kind: String = step[0]
		if kind == "wall":
			return wall(state, pos) != null
		if state.tower_registry.has(kind):
			return place(state, kind, pos) != null
		return upgrade(state, state.structure_at(pos), kind)
