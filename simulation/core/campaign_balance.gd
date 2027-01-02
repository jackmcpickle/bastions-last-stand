extends RefCounted

## A stage starts with no previous towers, walls or earned gold.
## Interpolate the spawn interval (ms) from round 1 to 10, and the enemy health multiplier
## and each enemy count along ramp(), which climbs hardest over the last rounds. Round
## counts down so a 0-to-1 boss appears only in the finale. The level's own "boss" takes
## "boss_health" instead of the round's health; every other enemy, boss or not, follows
## the round. "leak" is the base shrine damage of every enemy that
## reaches the shrine (1 when absent); stronger enemies add their health / 50 on top.
## The enemy gates stand on the level's map (CampaignMaps): one on levels 1 and 2, two on 3 to
## 6 and three from level 7.
## Tuned for a skilled player with tests/helpers/campaign_montecarlo_cli.gd: with the
## talents earned on the way, skilled players win about 75% to 100% of runs on each level;
## without talents they can win levels 1 and 2, often 3 and rarely a later one. Each
## level is tuned with only the defenses its kit offers (UNLOCKS).
## The same players with a wall spiral (player=walls) should not win the later levels without
## talents either. On level 7 they still win about half of the runs.
## "bounty" replaces BOUNTY_SHARE on a stage. It runs evenly from round 1 to 10, and falls
## where a player would otherwise reach the last rounds with gold and nothing to buy.
const ROUNDS := 10
## Share of each enemy's gold a wave pays (x1000), in round 1 and round 10. The waves have a
## quarter more enemies than the gold was tuned for, so rounds last longer and earn about the
## same.
const BOUNTY_SHARE := Vector2i(800, 800)
## Wall breakers march from this round on, so round 1 is always safe for walls.
const BREAKER_FIRST_ROUND := 2
const STAGES := [
	# First Steps
	{
		"damage": 1.0,
		"shrine": 20,
		"bounty": Vector2i(1000, 1000),
		"health": Vector2(0.81, 0.87),
		"interval": Vector2i(800, 350),
		"enemies": {"grunt": Vector2i(5, 28), "breaker": Vector2i(0, 1)}
	},
	# Speed Threat
	{
		"damage": 1.0,
		"shrine": 45,
		"health": Vector2(1.2, 1.65),
		"interval": Vector2i(760, 310),
		"enemies": {"grunt": Vector2i(9, 29), "runner": Vector2i(1, 18), "breaker": Vector2i(1, 2)}
	},
	# Rush Defense
	{
		"damage": 1.0,
		"shrine": 60,
		"health": Vector2(1.69, 3.75),
		"rush": true,
		"interval": Vector2i(650, 300),
		"enemies": {"runner": Vector2i(6, 39), "grunt": Vector2i(8, 28), "breaker": Vector2i(1, 3)}
	},
	{
		"damage": 1.25,
		"shrine": 130,
		"bounty": Vector2i(800, 500),
		"health": Vector2(1.77, 4.34),
		"boss": "swarm_queen",
		"boss_health": 2.56,
		"interval": Vector2i(670, 380),
		"enemies":
		{
			# Heavy Units
			"swarm_queen": Vector2i(0, 1),
			"grunt": Vector2i(13, 43),
			"runner": Vector2i(4, 24),
			"tank": Vector2i(1, 11),
			"flyer": Vector2i(0, 11),
			"breaker": Vector2i(1, 3)
		}
	},
	{
		"damage": 1.5,
		"shrine": 200,
		"bounty": Vector2i(800, 350),
		"health": Vector2(3.2, 8.7),
		"boss": "frost_wyrm",
		"boss_health": 3.34,
		"interval": Vector2i(600, 350),
		"enemies":
		{
			# Mixed Army
			"frost_wyrm": Vector2i(0, 1),
			"grunt": Vector2i(14, 46),
			"runner": Vector2i(6, 33),
			"tank": Vector2i(1, 9),
			"flyer": Vector2i(3, 15),
			"healer": Vector2i(0, 5),
			"stealth": Vector2i(0, 13),
			"breaker": Vector2i(1, 3)
		}
	},
	{
		"damage": 2.0,
		"shrine": 250,
		"leak": 4,
		"health": Vector2(4.53, 13.34),
		"interval": Vector2i(600, 340),
		"enemies":
		{
			# Air Raid
			"flyer": Vector2i(6, 30),
			"tank": Vector2i(3, 11),
			"stealth": Vector2i(3, 13),
			"shielded": Vector2i(1, 9),
			"grunt": Vector2i(11, 44),
			"breaker": Vector2i(1, 5),
			"battering_ram": Vector2i(0, 2),
			"siege_golem": Vector2i(0, 1)
		}
	},
	{
		"damage": 2.5,
		"shrine": 350,
		"leak": 2,
		"health": Vector2(7.12, 25.6),
		"boss": "phase_phantom",
		"boss_health": 4.38,
		"rush": true,
		"interval": Vector2i(520, 300),
		"enemies":
		{
			# Swarm Onslaught
			"phase_phantom": Vector2i(0, 1),
			"swarm": Vector2i(15, 78),
			"grunt": Vector2i(13, 46),
			"runner": Vector2i(8, 43),
			"flyer": Vector2i(3, 16),
			"splitter": Vector2i(0, 10),
			"tank": Vector2i(1, 13),
			"breaker": Vector2i(1, 4)
		}
	},
	{
		"damage": 3.0,
		"shrine": 470,
		"leak": 5,
		"health": Vector2(11.5, 26.9),
		"interval": Vector2i(540, 330),
		"enemies":
		{
			# Shadow Strike
			"stealth": Vector2i(5, 29),
			"grunt": Vector2i(15, 58),
			"tank": Vector2i(3, 19),
			"regen": Vector2i(1, 10),
			"healer": Vector2i(0, 8),
			"breaker": Vector2i(1, 6),
			"battering_ram": Vector2i(0, 3)
		}
	},
	{
		"damage": 4.0,
		"shrine": 520,
		"leak": 3,
		"bounty": Vector2i(740, 460),
		"health": Vector2(10.0, 32.2),
		"boss": "necromancer",
		"boss_health": 6.0,
		"interval": Vector2i(560, 390),
		"enemies":
		{
			# Siege
			"necromancer": Vector2i(0, 1),
			"breaker": Vector2i(3, 13),
			"grunt": Vector2i(16, 60),
			"tank": Vector2i(3, 20),
			"splitter": Vector2i(1, 14),
			"shielded": Vector2i(3, 16),
			"siege_golem": Vector2i(0, 3)
		}
	},
	{
		"damage": 4.0,
		"shrine": 400,
		"leak": 8,
		"bounty": Vector2i(860, 380),
		"health": Vector2(7.6, 15.5),
		"boss": "iron_colossus",
		"boss_health": 7.8,
		"interval": Vector2i(480, 310),
		"enemies":
		{
			# Boss Battle
			"iron_colossus": Vector2i(0, 1),
			"boss_golem": Vector2i(0, 4),
			"battering_ram": Vector2i(0, 4),
			"siege_golem": Vector2i(0, 4),
			"tank": Vector2i(4, 31),
			"breaker": Vector2i(3, 12),
			"grunt": Vector2i(19, 69),
			"runner": Vector2i(9, 49)
		}
	},
]

## Quick play: every defense, and no talents but those it teaches on the way (TalentDraft). It
## is tuned for a skilled player who takes a random card at each offer of omens. These are its
## first ten waves. EndlessWaves works out all the later ones from the tenth.
## "gold" is what the attempt starts with.
const QUICK := {
	"gold": 1100,
	"bounty": Vector2i(900, 500),
	"damage": 1.5,
	"shrine": 250,
	"leak": 3,
	"health": Vector2(2.4, 5.32),
	"boss": "swarm_queen",
	"boss_health": 4.0,
	"interval": Vector2i(600, 340),
	"enemies":
	{
		"swarm_queen": Vector2i(0, 1),
		"grunt": Vector2i(13, 48),
		"runner": Vector2i(5, 30),
		"flyer": Vector2i(3, 16),
		"tank": Vector2i(1, 13),
		"stealth": Vector2i(0, 13),
		"shielded": Vector2i(0, 9),
		"splitter": Vector2i(0, 9),
		"healer": Vector2i(0, 5),
		"breaker": Vector2i(1, 5),
		"battering_ram": Vector2i(0, 2),
		"siege_golem": Vector2i(0, 1)
	}
}

## Switch for the unlock schedule. While off, every battle allows everything. Support opens
## on level 5, where stealth enemies first appear, because Support towers reveal them.
const GATE_ON := true
## First campaign level, counted from 1, that offers each defense.
const UNLOCKS := {
	"archer": 1,
	"wall": 1,
	"frost": 2,
	"cannon": 3,
	"lightning": 4,
	"flame": 6,
	"support": 5,
}
## Provisional first level that offers tier-3 upgrades.
const TIER_THREE_LEVEL := 6
## Clearing one of these rounds offers the player a choice of omens.
const OMEN_ROUNDS: Array[int] = [3, 6]
## Endless play offers omens after these rounds of every ten, until all are taken, and a
## talent every TALENT_EVERY rounds, until all of the player's side are known. The two never
## fall on the same round.
const ENDLESS_OMEN_ROUNDS: Array[int] = [3, 6, 9]
const TALENT_EVERY := 5
## First campaign level, counted from 1, that offers omens. Earlier levels teach the basics.
## Quick play always offers them.
const OMEN_FIRST_LEVEL := 3


static func _stage_index(level: LevelData) -> int:
	return (level.wave_start - 1) / ROUNDS


## The numbers a battle on `level` runs on, or quick play's without one.
static func _stage(level: LevelData) -> Dictionary:
	return STAGES[_stage_index(level)] if level else QUICK


static func map_for(level: LevelData) -> MapData:
	return CampaignMaps.create(level_number(level)) if level else CampaignMaps.quick_play()


static func level_number(level: LevelData) -> int:
	## Campaign levels count from 1. Quick play has no level and returns 0.
	return _stage_index(level) + 1 if level else 0


static func kit_for(number: int, gate_on := GATE_ON) -> DefenseKit:
	## The defenses and tiers a level offers. Quick play and a closed gate offer everything.
	var kit := DefenseKit.new()
	kit.limited = gate_on and number > 0
	for id in UNLOCKS:
		if not kit.limited or UNLOCKS[id] <= number:
			kit.defenses.append(id)
	kit.tier_three = not kit.limited or number >= TIER_THREE_LEVEL
	return kit


## Whether a level, or quick play as 0, offers omens.
static func offers_omens(number: int) -> bool:
	return number == 0 or number >= OMEN_FIRST_LEVEL


## The omens a level offers, drawn from `offer_seed`. The levels before OMEN_FIRST_LEVEL
## have none.
static func omens_for(level: LevelData, offer_seed: int) -> BattleOmens:
	if not level:
		return BattleOmens.after_rounds(ENDLESS_OMEN_ROUNDS, offer_seed, ROUNDS)
	if not offers_omens(level_number(level)):
		return BattleOmens.new()
	return BattleOmens.after_rounds(OMEN_ROUNDS, offer_seed)


## The talents a battle offers along the way: only Endless play has any.
static func draft_for(level: LevelData, offer_seed: int) -> TalentDraft:
	return TalentDraft.new() if level else TalentDraft.each(TALENT_EVERY, offer_seed)


static func for_level(level: LevelData) -> BalanceConfig:
	var config := BalanceConfig.new()
	var stage := _stage(level)
	config.starting_gold = 200 + _stage_index(level) * 255 if level else stage.gold
	config.shrine_hp = stage.shrine
	config.tower_damage_multiplier = stage.damage
	config.enemy_shrine_damage = stage.get("leak", config.enemy_shrine_damage)
	return config


## Share of a health or count range reached at `progress` (0 in round 1, 1 in round 10).
## It climbs slowly at first and fastest over the last rounds.
static func ramp(progress: float) -> float:
	return progress * (1.0 + progress) / 2.0


static func waves_for_level(level: LevelData) -> WaveData:
	var waves := WaveData.new()
	var stage := _stage(level)
	for i in ROUNDS:
		var progress := float(i) / (ROUNDS - 1)
		var wave := SingleWaveData.new()
		wave.wave_number = i + 1
		wave.hp_multiplier = lerpf(stage.health.x, stage.health.y, ramp(progress))
		wave.boss_id = stage.get("boss", "")
		wave.boss_hp_multiplier = stage.get("boss_health", 0.0)
		wave.spawn_interval_ms = roundi(lerpf(stage.interval.x, stage.interval.y, progress))
		var bounty: Vector2i = stage.get("bounty", BOUNTY_SHARE)
		wave.bounty_share = roundi(lerpf(bounty.x, bounty.y, progress))
		for id in stage.enemies:
			if id == "breaker" and i + 1 < BREAKER_FIRST_ROUND:
				continue
			var counts: Vector2i = stage.enemies[id]
			var count := floori(lerpf(counts.x, counts.y, ramp(progress)))
			if count > 0:
				var group := WaveSpawnData.new()
				group.enemy_id = id
				group.count = count
				wave.spawns.append(group)
		wave.is_rush = i == ROUNDS - 1 and stage.get("rush", false)
		wave.is_smash = "breaker" in wave.get_enemy_types()
		waves.waves.append(wave)
	return waves if level else EndlessWaves.new(waves.waves)
