class_name WaveQueue
extends RefCounted

## Lines up the enemies of a wave at the gates.


static func send(state: GameState, wave_number: int) -> void:
	## GameState.start_wave opens a round with it, and
	## EarlyCall sends the next wave into a round that is still being fought.
	var wave := OmenEffects.wave(state, wave_number)
	state.current_wave = wave_number
	for structure: RefCounted in state.towers + state.walls:
		structure.build_phase_cost = 0
		structure.used = false
		structure.healed_from = 1.0
	state.spawn_queue.clear()

	# Build spawn queue (Rush uses BalanceConfig interval)
	var spawn_interval_ms := wave.spawn_interval_ms
	if wave.is_rush:
		spawn_interval_ms = state.balance_config.wave_spawn_interval_rush_ms

	var spawn_delay := 0
	for spawn_group in wave.spawns:
		spawn_delay += spawn_group.delay_ms
		for i in range(spawn_group.count):
			var spawn_point_idx := spawn_group.spawn_point_index
			if spawn_point_idx < 0:
				# Alternate between spawn points
				spawn_point_idx = i % state.map_data.spawn_points.size()

			state.spawn_queue.append(
				{
					"enemy_id": spawn_group.enemy_id,
					"spawn_point": state.map_data.spawn_points[spawn_point_idx],
					"delay_remaining": spawn_delay,
					"unpaid": i >= spawn_group.count - spawn_group.unpaid
				}
			)
			spawn_delay += spawn_interval_ms

	state.wave_enemies_remaining = state.spawn_queue.size()
	state.wave_started.emit(wave_number)
