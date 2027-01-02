class_name WaveData
extends Resource

## Wave configuration resource

@export var waves: Array[SingleWaveData] = []
## Every wave waits for the player: no countdown between rounds and no early calls.
@export var waits_for_player := false


func get_wave(wave_number: int) -> SingleWaveData:
	if wave_number < 1 or wave_number > waves.size():
		return null
	return waves[wave_number - 1]


func is_endless() -> bool:
	return false


func get_total_waves() -> int:
	return waves.size()
