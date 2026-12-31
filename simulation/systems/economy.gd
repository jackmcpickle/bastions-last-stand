class_name Economy
extends RefCounted

## Economy system - gold tracking, bonuses, interest

const SELL_RATE := 90  # 90% return
const INTEREST_RATE := 50  # 5% (x1000)
const INTEREST_CAP := 50  # Max 50 gold per wave
const EARLY_START_BONUS_PER_5S := 100  # 10% (x1000)
const EARLY_START_BONUS_MAX := 500  # 50% (x1000)
const PERFECT_WAVE_BONUS := 250  # 25% (x1000)


static func calculate_kill_reward(enemy: SimEnemy, game_state: GameState) -> int:
	## Gold earned from killing an enemy, after the wave's bounty_share and the bounty_pct
	## talent stat. Pays whole gold and keeps the fraction in game_state.bounty_carry for
	## later kills.
	var base_reward := enemy.gold_value
	var bounty_pct: int = game_state.talents.mods("team").get("bounty_pct", 0)
	var share := bounty_share(game_state)
	if bounty_pct == 0 and share == 1000:
		return base_reward
	var thousandths := base_reward * (1000 + bounty_pct) * share / 1000
	var reward := maxi(0, thousandths + game_state.bounty_carry)
	game_state.bounty_carry = reward % 1000
	return reward / 1000


static func bounty_share(game_state: GameState) -> int:
	## The share of each enemy's gold the current wave pays (x1000)
	var waves := game_state.wave_data
	var wave := waves.get_wave(game_state.current_wave) if waves else null
	return wave.bounty_share if wave else 1000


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


## What a full repair costs. A wall costs its whole price. A tower costs the share of its
## price that matches its missing health, rounded up, because upgraded towers cost far more.
static func repair_price(structure: RefCounted) -> int:
	if structure is SimWall:
		return structure.total_cost
	var missing: int = structure.max_hp - structure.hp
	return ceili(float(structure.total_cost * missing) / structure.max_hp)


static func can_repair(structure: RefCounted, state: GameState) -> bool:
	# A typed array only takes its own type, so ask the list that can hold this structure.
	var standing: Array = state.walls if structure is SimWall else state.towers
	return (
		structure in standing
		and not structure.is_destroyed()
		and structure.hp < structure.max_hp
		and state.gold >= repair_price(structure)
	)


## Repairs never increase the refund.
static func repair(structure: RefCounted, state: GameState) -> bool:
	if not can_repair(structure, state):
		return false
	var price := repair_price(structure)
	state.gold -= price
	state.total_gold_spent += price
	structure.restore_health()
	return true
