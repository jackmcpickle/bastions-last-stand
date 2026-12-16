class_name Economy
extends RefCounted

## Economy system - gold tracking, bonuses, interest

const WALL_COST := 10
const SELL_RATE := 90  # 90% return
const INTEREST_RATE := 50  # 5% (x1000)
const INTEREST_CAP := 50  # Max 50 gold per wave
const EARLY_START_BONUS_PER_5S := 100  # 10% (x1000)
const EARLY_START_BONUS_MAX := 500  # 50% (x1000)
const PERFECT_WAVE_BONUS := 250  # 25% (x1000)


static func calculate_kill_reward(enemy: SimEnemy, game_state: GameState) -> int:
	## Gold earned from killing an enemy. The bounty_pct talent stat pays whole gold and
	## keeps the fraction in game_state.bounty_carry for later kills.
	var base_reward := enemy.gold_value
	var bounty_pct: int = game_state.talents.mods("team").get("bounty_pct", 0)
	if bounty_pct == 0:
		return base_reward
	var reward := maxi(0, base_reward * (1000 + bounty_pct) + game_state.bounty_carry)
	game_state.bounty_carry = reward % 1000
	return reward / 1000


static func calculate_wave_bonus(
	wave_gold_earned: int,
	shrine_took_damage: bool,
	seconds_early: float = 0.0,
	is_rush: bool = false
) -> int:
	## Calculate end-of-wave bonus gold
	var bonus := 0

	# Perfect wave bonus (no damage) — not doubled on Rush
	if not shrine_took_damage:
		bonus += wave_gold_earned * PERFECT_WAVE_BONUS / 1000

	# Early start bonus (Rush doubles this portion after the 50% cap)
	if seconds_early > 0:
		var early_bonus_mult := mini(
			int(seconds_early / 5.0) * EARLY_START_BONUS_PER_5S, EARLY_START_BONUS_MAX
		)
		if is_rush:
			early_bonus_mult *= 2
		bonus += wave_gold_earned * early_bonus_mult / 1000

	return bonus


static func calculate_interest(current_gold: int, has_interest_unlocked: bool) -> int:
	## Calculate interest earned on banked gold
	if not has_interest_unlocked:
		return 0

	var interest := current_gold * INTEREST_RATE / 1000
	return mini(interest, INTEREST_CAP)


static func get_tower_cost(tower_id: String, game_state: GameState) -> int:
	var data := game_state.get_tower_data(tower_id)
	if data:
		return data.base_cost
	return 0


static func get_upgrade_cost(tower: SimTower, _branch: String) -> int:
	## Get cost for upgrading tower to specified branch, before talents
	return upgrade_price(tower.data, tower.tier + 1, null)


static func upgrade_price(data: Resource, tier: int, talents: BattleTalents) -> int:
	## What a tower's or wall's upgrade to `tier` costs in a battle with these talents
	var price := 0
	if tier == 2:
		price = data.upgrade_cost_t2
	elif tier == 3:
		price = data.upgrade_cost_t3
	return talents.team_scaled(price, "upgrade_cost_pct") if talents else price


static func get_sell_value(structure: RefCounted, sell_rate_percent: int = SELL_RATE) -> int:
	## Gold spent since the last wave started comes back in full, so a purchase
	## can be undone before the wave. Older spending returns the sell rate.
	var fresh: int = structure.build_phase_cost
	var settled: int = structure.total_cost - fresh
	return fresh + settled * sell_rate_percent / 100


static func can_afford_tower(tower_id: String, game_state: GameState) -> bool:
	return game_state.gold >= get_tower_cost(tower_id, game_state)


static func can_afford_wall(game_state: GameState) -> bool:
	return game_state.gold >= WALL_COST


static func can_afford_upgrade(tower: SimTower, _branch: String, game_state: GameState) -> bool:
	## Prices with the battle's talents, as GameState.can_upgrade_tower does
	return game_state.gold >= upgrade_price(tower.data, tower.tier + 1, game_state.talents)


## Repairs cost the full purchase price but never increase the refund.
static func can_repair_wall(wall: SimWall, state: GameState) -> bool:
	return (
		wall in state.walls
		and not wall.is_destroyed()
		and wall.hp < wall.max_hp
		and state.gold >= wall.total_cost
	)


static func repair_wall(wall: SimWall, state: GameState) -> bool:
	if not can_repair_wall(wall, state):
		return false
	state.gold -= wall.total_cost
	state.total_gold_spent += wall.total_cost
	wall.restore_health()
	return true
