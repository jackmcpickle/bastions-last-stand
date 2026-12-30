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
## talents earned on the way, 100 skilled players win about 80% to 100% of runs on each
## level; without talents they can win levels 1 and 2, sometimes 3 and rarely a later one.
## Each level is tuned with only the defenses its kit offers (UNLOCKS).
const ROUNDS := 10
const STAGES := [
	# First Steps
	{
		"damage": 1.0,
		"shrine": 20,
		"health": Vector2(0.81, 0.942),
		"interval": Vector2i(800, 350),
		"enemies": {"grunt": Vector2i(5, 25)}
	},
	# Speed Threat
	{
		"damage": 1.0,
		"shrine": 45,
		"health": Vector2(1.25, 1.78),
		"interval": Vector2i(760, 310),
		"enemies": {"grunt": Vector2i(7, 23), "runner": Vector2i(1, 14)}
	},
	# Rush Defense
	{
		"damage": 1.0,
		"shrine": 60,
		"health": Vector2(1.61, 4.16),
		"rush": true,
		"interval": Vector2i(650, 300),
		"enemies": {"runner": Vector2i(5, 31), "grunt": Vector2i(6, 22)}
	},
	{
		"damage": 1.25,
		"shrine": 130,
		"health": Vector2(1.77, 4.34),
		"boss": "swarm_queen",
		"boss_health": 2.56,
		"interval": Vector2i(670, 380),
		"enemies":
		{
			# Heavy Units
			"swarm_queen": Vector2i(0, 1),
			"grunt": Vector2i(10, 34),
			"runner": Vector2i(3, 19),
			"tank": Vector2i(1, 9),
			"flyer": Vector2i(0, 9)
		}
	},
	{
		"damage": 1.5,
		"shrine": 200,
		"health": Vector2(3.27, 9.84),
		"boss": "frost_wyrm",
		"boss_health": 3.34,
		"interval": Vector2i(600, 350),
		"enemies":
		{
			# Mixed Army
			"frost_wyrm": Vector2i(0, 1),
			"grunt": Vector2i(11, 37),
			"runner": Vector2i(5, 26),
			"tank": Vector2i(1, 7),
			"flyer": Vector2i(2, 12),
			"healer": Vector2i(0, 4),
			"stealth": Vector2i(0, 10)
		}
	},
	{
		"damage": 2.0,
		"shrine": 250,
		"leak": 4,
		"health": Vector2(3.96, 11.1),
		"interval": Vector2i(600, 340),
		"enemies":
		{
			# Air Raid
			"flyer": Vector2i(5, 26),
			"tank": Vector2i(2, 9),
			"stealth": Vector2i(2, 10),
			"shielded": Vector2i(1, 7),
			"grunt": Vector2i(9, 35),
			"breaker": Vector2i(0, 4),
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
			"swarm": Vector2i(12, 62),
			"grunt": Vector2i(10, 37),
			"runner": Vector2i(6, 34),
			"flyer": Vector2i(2, 13),
			"splitter": Vector2i(0, 8),
			"tank": Vector2i(1, 10)
		}
	},
	{
		"damage": 3.0,
		"shrine": 400,
		"leak": 6,
		"health": Vector2(10.0, 20.7),
		"interval": Vector2i(540, 330),
		"enemies":
		{
			# Shadow Strike
			"stealth": Vector2i(4, 23),
			"grunt": Vector2i(12, 46),
			"tank": Vector2i(2, 15),
			"regen": Vector2i(1, 8),
			"healer": Vector2i(0, 6),
			"breaker": Vector2i(1, 6),
			"battering_ram": Vector2i(0, 3)
		}
	},
	{
		"damage": 4.0,
		"shrine": 500,
		"leak": 4,
		"health": Vector2(6.99, 18.9),
		"boss": "necromancer",
		"boss_health": 6.0,
		"interval": Vector2i(560, 390),
		"enemies":
		{
			# Siege
			"necromancer": Vector2i(0, 1),
			"breaker": Vector2i(3, 13),
			"grunt": Vector2i(13, 48),
			"tank": Vector2i(2, 16),
			"splitter": Vector2i(1, 11),
			"shielded": Vector2i(2, 13),
			"siege_golem": Vector2i(0, 3)
		}
	},
	{
		"damage": 4.0,
		"shrine": 400,
		"leak": 8,
		"health": Vector2(8.4, 19.6),
		"boss": "iron_colossus",
		"boss_health": 7.91,
		"interval": Vector2i(480, 310),
		"enemies":
		{
			# Boss Battle
			"iron_colossus": Vector2i(0, 1),
			"boss_golem": Vector2i(0, 4),
			"siege_golem": Vector2i(0, 1),
			"tank": Vector2i(3, 25),
			"breaker": Vector2i(3, 9),
			"grunt": Vector2i(15, 55),
			"runner": Vector2i(7, 39)
		}
	},
]

## Quick play: every defense and no talents, so it is tuned for a skilled player without any,
## taking a random card at each offer of omens.
## "gold" is what the attempt starts with.
const QUICK := {
	"gold": 1100,
	"damage": 1.5,
	"shrine": 250,
	"leak": 3,
	"health": Vector2(2.4, 5.1),
	"boss": "swarm_queen",
	"boss_health": 4.0,
	"interval": Vector2i(600, 340),
	"enemies":
	{
		"swarm_queen": Vector2i(0, 1),
		"grunt": Vector2i(10, 38),
		"runner": Vector2i(4, 24),
		"flyer": Vector2i(2, 13),
		"tank": Vector2i(1, 10),
		"stealth": Vector2i(0, 10),
		"shielded": Vector2i(0, 7),
		"splitter": Vector2i(0, 7),
		"healer": Vector2i(0, 4),
		"breaker": Vector2i(0, 5),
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
	if not offers_omens(level_number(level)):
		return BattleOmens.new()
	return BattleOmens.after_rounds(OMEN_ROUNDS, offer_seed)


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
		for id in stage.enemies:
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
	return waves
