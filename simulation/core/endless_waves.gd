class_name EndlessWaves
extends WaveData

## Quick play's waves, which never run out. The authored opening comes first; every later
## wave is worked out from the last authored one, so a wave is the same in every attempt.
##
## Numbers grow by COUNT_STEP of the opening's finale each wave. Health compounds slowly on
## top, because a board can only hold so many towers but a wave of thousands would stall a
## phone. Enemies follow each other faster as they grow in number, and each pays less, so a
## wave takes about as long and earns only a little more than the one before.

## More than anyone can play. Code that compares with the last wave needs a number.
const FOREVER := 1000000
const COUNT_STEP := 0.04
const HEALTH_GROWTH := 1.13
const GOLD_STEP := 0.01
## Every BOSS_EVERY waves the next boss leads, and one more comes with every full round of
## BOSSES.
const BOSS_EVERY := 10
const BOSSES: Array[String] = [
	"swarm_queen", "frost_wyrm", "phase_phantom", "necromancer", "iron_colossus"
]

var _made := {}  # wave number -> SingleWaveData


func _init(opening: Array[SingleWaveData] = []) -> void:
	waves = opening


func is_endless() -> bool:
	return true


func get_total_waves() -> int:
	return FOREVER


func get_wave(wave_number: int) -> SingleWaveData:
	if wave_number <= waves.size():
		return super(wave_number)
	if not _made.has(wave_number):
		_made[wave_number] = _make(wave_number)
	return _made[wave_number]


func _make(number: int) -> SingleWaveData:
	var last := waves[-1]
	var past := number - waves.size()
	var crowd := 1.0 + COUNT_STEP * past
	var wave := SingleWaveData.new()
	wave.wave_number = number
	wave.hp_multiplier = last.hp_multiplier * pow(HEALTH_GROWTH, past)
	for group in last.spawns:
		if group.enemy_id not in BOSSES:
			wave.spawns.append(_group(group.enemy_id, floori(group.count * crowd)))
	wave.spawn_interval_ms = roundi(last.spawn_interval_ms / crowd)
	wave.bounty_share = roundi(last.bounty_share * (1.0 + GOLD_STEP * past) / crowd)
	wave.is_smash = last.is_smash
	if number % BOSS_EVERY == 0:
		var turn := number / BOSS_EVERY - 1
		wave.spawns.append(_group(BOSSES[turn % BOSSES.size()], 1 + turn / BOSSES.size()))
	return wave


static func _group(enemy_id: String, count: int) -> WaveSpawnData:
	var group := WaveSpawnData.new()
	group.enemy_id = enemy_id
	group.count = count
	return group
