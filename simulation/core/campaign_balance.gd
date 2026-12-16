extends RefCounted

## A stage starts with no previous towers, walls or earned gold.
## Interpolate the spawn interval (ms) and each enemy count from round 1 to 10.
## Round down so a 0-to-1 boss appears only in the finale.
const ROUNDS := 10
const STAGES := [
	# First Steps
	{
		"damage": 1.0,
		"shrine": 20,
		"health": Vector2(0.88, 1.05),
		"interval": Vector2i(800, 350),
		"enemies": {"grunt": Vector2i(5, 19)}
	},
	# Speed Threat
	{
		"damage": 1.0,
		"shrine": 30,
		"health": Vector2(1, 1.15),
		"interval": Vector2i(760, 310),
		"enemies": {"grunt": Vector2i(7, 18), "runner": Vector2i(1, 11)}
	},
	# Rush Defense
	{
		"damage": 1.0,
		"shrine": 50,
		"health": Vector2(1, 1.2),
		"rush": true,
		"interval": Vector2i(650, 300),
		"enemies": {"runner": Vector2i(5, 24), "grunt": Vector2i(6, 17)}
	},
	{
		"damage": 1.25,
		"shrine": 80,
		"health": Vector2(1, 1.5),
		"interval": Vector2i(670, 380),
		"enemies":
		{
			# Heavy Units
			"swarm_queen": Vector2i(0, 1),
			"grunt": Vector2i(10, 22),
			"runner": Vector2i(3, 12),
			"tank": Vector2i(1, 6),
			"flyer": Vector2i(0, 6)
		}
	},
	{
		"damage": 1.5,
		"shrine": 100,
		"health": Vector2(1.25, 1.65),
		"interval": Vector2i(600, 350),
		"enemies":
		{
			# Mixed Army
			"frost_wyrm": Vector2i(0, 1),
			"grunt": Vector2i(11, 23),
			"runner": Vector2i(5, 16),
			"tank": Vector2i(1, 5),
			"flyer": Vector2i(2, 8),
			"healer": Vector2i(0, 3),
			"stealth": Vector2i(0, 6)
		}
	},
	{
		"damage": 2.0,
		"shrine": 150,
		"health": Vector2(1.3, 1.7),
		"interval": Vector2i(600, 340),
		"enemies":
		{
			# Air Raid
			"flyer": Vector2i(5, 18),
			"tank": Vector2i(2, 6),
			"stealth": Vector2i(2, 7),
			"shielded": Vector2i(1, 5),
			"grunt": Vector2i(9, 24),
			"breaker": Vector2i(0, 6),
			"siege_golem": Vector2i(0, 1)
		}
	},
	{
		"damage": 2.5,
		"shrine": 180,
		"health": Vector2(1.5, 2.5),
		"rush": true,
		"interval": Vector2i(520, 300),
		"enemies":
		{
			# Swarm Onslaught
			"phase_phantom": Vector2i(0, 1),
			"swarm": Vector2i(12, 38),
			"grunt": Vector2i(10, 22),
			"runner": Vector2i(6, 21),
			"flyer": Vector2i(2, 8),
			"splitter": Vector2i(0, 5),
			"tank": Vector2i(1, 6)
		}
	},
	{
		"damage": 3.0,
		"shrine": 400,
		"health": Vector2(2.1, 2.5),
		"interval": Vector2i(540, 330),
		"enemies":
		{
			# Shadow Strike
			"stealth": Vector2i(4, 14),
			"grunt": Vector2i(12, 28),
			"tank": Vector2i(2, 9),
			"regen": Vector2i(1, 5),
			"healer": Vector2i(0, 4),
			"breaker": Vector2i(1, 8),
			"battering_ram": Vector2i(0, 2)
		}
	},
	{
		"damage": 4.0,
		"shrine": 450,
		"health": Vector2(2.1, 2.65),
		"interval": Vector2i(560, 390),
		"enemies":
		{
			# Siege
			"necromancer": Vector2i(0, 1),
			"breaker": Vector2i(3, 13),
			"grunt": Vector2i(13, 29),
			"tank": Vector2i(2, 10),
			"splitter": Vector2i(1, 7),
			"shielded": Vector2i(2, 8),
			"siege_golem": Vector2i(0, 2)
		}
	},
	{
		"damage": 4.0,
		"shrine": 600,
		"health": Vector2(2.25, 3.0),
		"interval": Vector2i(480, 310),
		"enemies":
		{
			# Boss Battle
			"iron_colossus": Vector2i(0, 1),
			"boss_golem": Vector2i(0, 3),
			"siege_golem": Vector2i(0, 2),
			"tank": Vector2i(3, 15),
			"breaker": Vector2i(3, 11),
			"grunt": Vector2i(15, 34),
			"runner": Vector2i(7, 24)
		}
	},
]

## Switch for the unlock schedule. While off, every battle allows everything.
const GATE_ON := false
## First campaign level, counted from 1, that offers each defense.
const UNLOCKS := {
	"archer": 1,
	"wall": 1,
	"frost": 2,
	"cannon": 3,
	"lightning": 4,
	"flame": 6,
	"support": 8,
}
## Provisional first level that offers tier-3 upgrades.
const TIER_THREE_LEVEL := 6


static func _stage_index(level: LevelData) -> int:
	return (level.wave_start - 1) / ROUNDS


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


static func for_level(level: LevelData) -> BalanceConfig:
	var config := BalanceConfig.new()
	config.starting_gold = 200
	if level:
		var index := _stage_index(level)
		var stage: Dictionary = STAGES[index]
		config.starting_gold += index * 255
		config.shrine_hp = stage.shrine
		config.tower_damage_multiplier = stage.damage
	return config


static func waves_for_level(level: LevelData) -> WaveData:
	if not level:
		return Waves1To10.create()
	var waves := WaveData.new()
	var stage: Dictionary = STAGES[_stage_index(level)]
	for i in ROUNDS:
		var progress := float(i) / (ROUNDS - 1)
		var wave := SingleWaveData.new()
		wave.wave_number = i + 1
		wave.hp_multiplier = lerpf(stage.health.x, stage.health.y, progress)
		wave.spawn_interval_ms = roundi(lerpf(stage.interval.x, stage.interval.y, progress))
		for id in stage.enemies:
			var counts: Vector2i = stage.enemies[id]
			var count := floori(lerpf(counts.x, counts.y, progress))
			if count > 0:
				var group := WaveSpawnData.new()
				group.enemy_id = id
				group.count = count
				wave.spawns.append(group)
		wave.is_rush = i == ROUNDS - 1 and stage.get("rush", false)
		wave.is_smash = "breaker" in wave.get_enemy_types()
		waves.waves.append(wave)
	return waves
