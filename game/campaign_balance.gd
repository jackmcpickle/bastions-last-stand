extends RefCounted

## A stage starts with no previous towers, walls or earned gold.
## Each row corresponds to one three-wave campaign stage.
const STAGES := [
	{"damage": 1.0, "shrine": 20},
	{"damage": 1.0, "shrine": 30},
	{"damage": 1.0, "shrine": 50},
	{"damage": 1.25, "shrine": 80},
	{"damage": 1.5, "shrine": 100},
	{"damage": 2.0, "shrine": 150},
	{"damage": 2.5, "shrine": 180},
	{"damage": 3.0, "shrine": 400},
	{"damage": 4.0, "shrine": 450},
	{"damage": 6.0, "shrine": 600},
]


static func for_level(level: LevelData) -> BalanceConfig:
	var config := BalanceConfig.new()
	config.starting_gold = 200
	if level:
		var skipped := level.wave_start - 1
		var stage: Dictionary = STAGES[skipped / 3]
		config.starting_gold += skipped * 85
		config.shrine_hp = stage.shrine
		config.tower_damage_multiplier = stage.damage
		config.wave_hp_scaling = true
	return config
