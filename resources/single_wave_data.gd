class_name SingleWaveData
extends Resource

## Single wave configuration

@export var wave_number: int
@export var hp_multiplier := 1.0
## The enemy id of this wave's own boss. It takes boss_hp_multiplier instead of
## hp_multiplier when that is above 0. Other enemies, bosses or not, take hp_multiplier.
@export var boss_id := ""
@export var boss_hp_multiplier := 0.0
## Share of each enemy's gold this wave pays (x1000), so a wave can field more enemies for
## the same gold.
@export var bounty_share := 1000
@export var spawns: Array[WaveSpawnData] = []
@export var spawn_interval_ms: int = 800  # Time between spawns
@export var is_rush: bool = false  # Rush round (3x enemies, faster spawns)
@export var is_smash: bool = false  # Smash round (wall breakers)


func get_total_enemy_count() -> int:
	var total := 0
	for spawn in spawns:
		total += spawn.count
	return total


func health_multiplier_for(data: EnemyData) -> float:
	if data.id == boss_id and boss_hp_multiplier > 0.0:
		return boss_hp_multiplier
	return hp_multiplier


func get_enemy_types() -> Array[String]:
	var types: Array[String] = []
	for spawn in spawns:
		if spawn.enemy_id not in types:
			types.append(spawn.enemy_id)
	return types
