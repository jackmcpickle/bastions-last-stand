class_name CampaignHarness
extends RefCounted

## Plays whole campaign levels headless with a scripted strategy and reports the economy.
##
## A run builds the level exactly as the battle screen does (campaign waves, shrine,
## starting gold and tower damage), asks the strategy to build before each round and runs
## the round through the real tick processor. Nothing is random beyond the seed.
##
## Print the strategy-by-level tables with:
##   godot --headless -s tests/helpers/campaign_harness_cli.gd

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")
const SEED := 12345
const SEEDS: Array[int] = [12345, 1, 7, 99, 2024]
const LEVELS := 10
## Omen policies for play(): take none, take a random card at each offer, or, with an omen
## id, put that omen in force after the first offer round and take no second one.
const NO_OMENS := ""
const RANDOM_OMENS := "random"
const STRATEGIES: Array[String] = ["idle", "hoarder", "spammer", "upgrader", "mazer", "planner"]
## Talent purchases in order of preference, one rank at a time, for a player who spreads
## points over the useful talents of their side. No talent goes past MAX_TALENT_RANK.
const TALENT_ORDER := {
	"light":
	[
		"righteousness_smite",
		"purity_lightwells_grace",
		"purity_radiance",
		"righteousness_judgment",
		"purity_cleansing",
		"righteousness_tithe",
	],
	"dark":
	[
		"infernal_brand",
		"infernal_blood_price",
		"nightmare_dread",
		"nightmare_hex",
		"nightmare_soul_siphon",
		"infernal_furnace",
	],
}
const MAX_TALENT_RANK := 4
## Talent points a level earns when the player keeps at least half the shrine
## (TalentProgress.band), the pace assumed for a skilled player.
const SKILLED_BAND := 2


## A campaign level, counted from 1, as ProgressionManager numbers its rounds. 0 is quick
## play, which has no level.
static func level(number: int) -> LevelData:
	if number == 0:
		return null
	var data := LevelData.new()
	data.id = "level_%d" % number
	data.wave_start = (number - 1) * CAMPAIGN.ROUNDS + 1
	data.wave_end = data.wave_start + CAMPAIGN.ROUNDS - 1
	return data


static func strategy(strategy_id: String, number: int) -> CampaignStrategies.Strategy:
	match strategy_id:
		"hoarder":
			return CampaignStrategies.Hoarder.new()
		"spammer":
			return CampaignStrategies.Spammer.new()
		"upgrader":
			return CampaignStrategies.Upgrader.new()
		"mazer":
			return CampaignStrategies.Mazer.new()
		"planner", "planner_lag":
			return CampaignStrategies.Planner.new(
				CampaignPlans.for_level(number), strategy_id == "planner_lag"
			)
	return CampaignStrategies.Strategy.new()


## Talents bought with `points` along TALENT_ORDER for `side`, one rank at a time, among
## those TalentTree has opened for a player who has reached level `number`.
static func realistic_talents(side: String, points: int, number: int) -> BattleTalents:
	var ranks := {}
	var bought := true
	while bought:
		bought = false
		for talent_id: String in TALENT_ORDER[side]:
			var rank: int = ranks.get(talent_id, 0)
			if TalentTree.lock(talent_id, ranks, number) != TalentTree.Lock.NONE:
				continue
			if rank < MAX_TALENT_RANK and TalentTable.COSTS[rank] <= points:
				points -= TalentTable.COSTS[rank]
				ranks[talent_id] = rank + 1
				bought = true
	return BattleTalents.of(side, ranks)


## Talents of a skilled player on `side` arriving at level `number`: SKILLED_BAND points for
## each earlier level, spent by realistic_talents.
static func skilled_talents(side: String, number: int) -> BattleTalents:
	return realistic_talents(side, SKILLED_BAND * (number - 1), number)


## The Planner through the whole campaign on one side, as a player earns talents: level 1
## with none, then each level with the points from the bands (TalentProgress.band) the
## earlier levels earned, spent by realistic_talents. Each run also records `points`.
static func play_campaign_with_talents(side: String, run_seed := SEED) -> Array[Dictionary]:
	var runs: Array[Dictionary] = []
	var points := 0
	for number in range(1, LEVELS + 1):
		var run := play_id("planner", number, run_seed, realistic_talents(side, points, number))
		run.points = points
		runs.append(run)
		if run.won:
			points += TalentProgress.band(run.shrine, run.shrine_max)
	return runs


static func new_state(
	number: int, run_seed: int, talents: BattleTalents = null, omens := NO_OMENS
) -> GameState:
	var data := level(number)
	var state := GameState.new()
	if talents:
		state.talents = talents
	state.kit = CAMPAIGN.kit_for(number)
	if omens == RANDOM_OMENS:
		state.omens = CAMPAIGN.omens_for(data, run_seed)
	if number == 0 and talents:
		state.draft = CAMPAIGN.draft_for(data, run_seed)
	ContentRegistry.register(state)
	state.initialize_with_config(
		CAMPAIGN.map_for(data), CAMPAIGN.waves_for_level(data), CAMPAIGN.for_level(data), run_seed
	)
	return state


## Plays level `number` to the end. Returns won, lost_round (0 on a win), shrine,
## shrine_max, shrine_pct, leaks, kills, gold_earned, gold_spent, towers, walls, upgrades,
## and per round: unspent (gold left when the round starts), round_end_gold, hp_spawned
## hp_killed (enemy max health spawned and killed in that round) and shrine_lost.
## Quick play never ends, so there `rounds` is how many must be held to count as won.
static func play(
	number: int,
	player: CampaignStrategies.Strategy,
	run_seed := SEED,
	talents: BattleTalents = null,
	omens := NO_OMENS,
	rounds := CAMPAIGN.ROUNDS
) -> Dictionary:
	var state := new_state(number, run_seed, talents, omens)
	var picks := RandomManager.new(run_seed).create_child(-1)
	var tally := {"spawned": 0, "killed": 0}
	state.enemy_spawned.connect(
		func(enemy: SimEnemy) -> void: tally.spawned += enemy.max_hp + enemy.max_shield_hp
	)
	state.enemy_killed.connect(
		func(enemy: SimEnemy, _gold: int) -> void:
			tally.killed += enemy.max_hp + enemy.max_shield_hp
	)
	var result := {
		"strategy": player.label,
		"level": number,
		"seed": run_seed,
		"lost_round": 0,
		"unspent": [],
		"round_end_gold": [],
		"hp_spawned": [],
		"hp_killed": [],
		"shrine_lost": [],
	}
	var processor := TickProcessor.new(state)
	for round_number in range(1, rounds + 1):
		_pick_omen(state, omens, picks)
		_pick_talent(state, picks)
		player.build(state, round_number)
		result.unspent.append(state.gold)
		tally.spawned = 0
		tally.killed = 0
		var shrine_before := state.shrine.hp
		var outcome := processor.run_wave(round_number)
		result.round_end_gold.append(state.gold)
		result.hp_spawned.append(tally.spawned)
		result.hp_killed.append(tally.killed)
		result.shrine_lost.append(shrine_before - state.shrine.hp)
		if not outcome.success:
			result.lost_round = round_number
			break
	result.won = result.lost_round == 0
	result.omens = state.omens.taken.duplicate()
	result.shrine = state.shrine.hp
	result.shrine_max = state.shrine.max_hp
	result.shrine_pct = 100 * state.shrine.hp / state.shrine.max_hp
	result.leaks = state.enemies_leaked
	result.kills = state.enemies_killed
	result.gold_earned = state.total_gold_earned
	result.gold_spent = state.total_gold_spent
	result.towers = player.towers_built
	result.walls = player.walls_built
	result.upgrades = player.upgrades_bought
	return result


## Between rounds: answers an offer at random, or puts the forced omen in force. The pick
## has its own random stream, like the offer.
static func _pick_omen(state: GameState, omens: String, picks: RandomManager) -> void:
	if omens == RANDOM_OMENS:
		var cards := state.omens.offer(state)
		if not cards.is_empty():
			OmenEffects.take(state, picks.pick(cards))
	elif omens in OmenTable.OMENS and state.current_wave == CAMPAIGN.OMEN_ROUNDS[0]:
		if OmenEffects.matters(state, omens):
			OmenEffects.grant(state, omens)


## Answers an offer of talents with the card that comes first in TALENT_ORDER, or else any.
static func _pick_talent(state: GameState, picks: RandomManager) -> void:
	var cards := state.draft.offer(state)
	if cards.is_empty():
		return
	for id: String in TALENT_ORDER[state.talents.side]:
		if id in cards:
			state.draft.take(state, id)
			return
	state.draft.take(state, picks.pick(cards))


static func play_id(
	strategy_id: String,
	number: int,
	run_seed := SEED,
	talents: BattleTalents = null,
	omens := NO_OMENS
) -> Dictionary:
	return play(number, strategy(strategy_id, number), run_seed, talents, omens)


## Share of the enemy health spawned in rounds 1..last that was killed, in percent.
static func kill_share(run: Dictionary, last: int) -> int:
	var spawned := 0
	var killed := 0
	for i in mini(last, run.hp_spawned.size()):
		spawned += run.hp_spawned[i]
		killed += run.hp_killed[i]
	return 100 * killed / maxi(spawned, 1)


## Mean gold left unspent when a round starts, over the rounds played.
static func mean_unspent(run: Dictionary) -> int:
	var total := 0
	for gold: int in run.unspent:
		total += gold
	return total / maxi(run.unspent.size(), 1)


## "W 64% 120g" for a win with 64% shrine and 120 gold banked on average, "L7 0% 15g" for
## a loss in round 7.
static func cell(run: Dictionary) -> String:
	var outcome := "W" if run.won else "L%d" % run.lost_round
	return "%s %d%% %dg" % [outcome, run.shrine_pct, mean_unspent(run)]


static func format_row(label: String, runs: Array) -> String:
	var cells: Array[String] = []
	for run: Dictionary in runs:
		cells.append("%-14s" % cell(run))
	return "%-14s %s" % [label, " ".join(cells)]


static func header() -> String:
	var cells: Array[String] = []
	for number in range(1, LEVELS + 1):
		cells.append("%-14s" % ("L%d" % number))
	return "%-14s %s" % ["strategy", " ".join(cells)]
