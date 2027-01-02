class_name Purchases
extends RefCounted

## What a defense costs, whether the player may buy it, and why not.
##
## The battle screen, board input and selection panel ask here instead of repeating the
## rules. A refusal carries a reason and, for gold, the shortfall; ui/ turns it into text
## (RefusalText). GameState still applies the purchase and enforces the same rules.

enum Reason { NONE, GOLD, OCCUPIED, BLOCKED, TIER_LOCKED, FULL_HP }


## Why a purchase is refused. `shortfall` is the gold missing when the reason is GOLD.
class Refusal:
	extends RefCounted
	var reason: Reason
	var shortfall: int

	func _init(p_reason: Reason = Reason.NONE, p_shortfall := 0) -> void:
		reason = p_reason
		shortfall = p_shortfall

	func refused() -> bool:
		return reason != Reason.NONE


## Gold a new wall or tower of `key` costs.
static func price(state: GameState, key: String) -> int:
	if key == "wall":
		return state.balance_config.wall_cost
	return state.get_tower_data(key).base_cost


static func can_build(state: GameState, cell: Vector2i, key: String) -> bool:
	if key == "wall":
		return state.can_place_wall(cell)
	return state.can_place_tower(cell, key)


## Builds `key` on `cell`. Returns the new structure, or null when it is refused.
static func build(state: GameState, cell: Vector2i, key: String) -> RefCounted:
	if key == "wall":
		return state.place_wall(cell)
	return state.place_tower(cell, key)


## Checked in this order: gold, then an occupied tile, then anything else about the tile.
static func build_refusal(state: GameState, cell: Vector2i, key: String) -> Refusal:
	if can_build(state, cell, key):
		return Refusal.new()
	var cost := price(state, key)
	if cost > state.gold:
		return Refusal.new(Reason.GOLD, cost - state.gold)
	if state.structure_at(cell):
		return Refusal.new(Reason.OCCUPIED)
	return Refusal.new(Reason.BLOCKED)


## Why the next tier of `structure` cannot be bought: locked by the level, or short of gold.
static func upgrade_refusal(state: GameState, structure: RefCounted) -> Refusal:
	var tier: int = structure.tier + 1
	if not state.kit.allows_tier(tier):
		return Refusal.new(Reason.TIER_LOCKED)
	var cost := Economy.upgrade_price(structure.data, tier, state.talents)
	if cost > state.gold:
		return Refusal.new(Reason.GOLD, cost - state.gold)
	return Refusal.new()


## Why `structure` cannot be repaired: short of gold, or already at full health.
static func repair_refusal(state: GameState, structure: RefCounted) -> Refusal:
	if Economy.can_repair(structure, state):
		return Refusal.new()
	var short := Economy.repair_price(structure) - state.gold
	if short > 0:
		return Refusal.new(Reason.GOLD, short)
	return Refusal.new(Reason.FULL_HP)


## Selling is allowed at any time until the battle is lost.
static func can_sell(state: GameState) -> bool:
	return not state.is_game_over()
