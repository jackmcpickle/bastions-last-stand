class_name Lessons
extends RefCounted

## Sets up the battle of a lesson from LessonTable, as CampaignBalance does for a campaign
## level. Lessons count from 1. They run without talents or omens, and every round waits for
## the player.


static func count() -> int:
	return LessonTable.LESSONS.size()


static func lesson(number: int) -> Dictionary:
	return LessonTable.LESSONS[number - 1]


static func map_for(number: int) -> MapData:
	return LessonMaps.create(lesson(number).map)


static func kit_for(number: int) -> DefenseKit:
	var kit := DefenseKit.new()
	kit.limited = true
	kit.defenses.assign(lesson(number).kit)
	kit.tier_three = lesson(number).tier_three
	return kit


## The gold comes with each round (LessonProgress), so the battle starts with none.
static func config_for(number: int) -> BalanceConfig:
	var config := BalanceConfig.new()
	config.starting_gold = 0
	config.shrine_hp = lesson(number).shrine
	config.tower_damage_multiplier = lesson(number).damage
	return config


static func waves_for(number: int) -> WaveData:
	var waves := WaveData.new()
	waves.waits_for_player = true
	for entry: Dictionary in lesson(number).rounds:
		var wave := SingleWaveData.new()
		wave.wave_number = waves.waves.size() + 1
		wave.hp_multiplier = entry.health
		wave.spawn_interval_ms = entry.interval
		for id: String in entry.enemies:
			var group := WaveSpawnData.new()
			group.enemy_id = id
			group.count = entry.enemies[id]
			wave.spawns.append(group)
		wave.is_smash = "breaker" in wave.get_enemy_types()
		waves.waves.append(wave)
	return waves


## Puts up what already stands on the lesson's map. It costs the player nothing.
static func prepare(state: GameState, number: int) -> void:
	var gold := state.gold
	for entry: Array in lesson(number).built:
		state.gold = Purchases.price(state, entry[0])
		var structure := Purchases.build(state, entry[1], entry[0])
		structure.build_phase_cost = 0
	state.gold = gold
	state.total_gold_spent = 0
