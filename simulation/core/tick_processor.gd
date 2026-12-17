class_name TickProcessor
extends RefCounted

## Main game tick processor
## Runs the simulation at discrete time steps

enum TickResult {
	ONGOING,
	WAITING,
	WAVE_COMPLETE,
	GAME_OVER_WIN,
	GAME_OVER_LOSS,
}

const TICK_MS := 100  # 0.1 seconds per tick

var game_state: GameState


func _init(p_game_state: GameState) -> void:
	game_state = p_game_state


func process_tick() -> TickResult:
	## Process one tick of game time (100ms)
	## Returns result indicating game state

	# Check for game over conditions first
	if game_state.is_game_over():
		return TickResult.GAME_OVER_LOSS

	if game_state.is_victory():
		return TickResult.GAME_OVER_WIN

	# If wave not in progress, nothing to do
	if not game_state.wave_in_progress:
		return TickResult.WAITING

	# 1. Process enemy spawns
	game_state.process_spawns(TICK_MS)

	# 2. Move enemies
	for enemy in game_state.enemies:
		enemy.move(TICK_MS)

	# 2.5. Process wall breaker attacks
	SiegeCombat.process_wall_breaker_attacks(game_state, TICK_MS)

	# 2.6. Process siege attacks (no-path enemies attack blockers)
	SiegeCombat.process_siege_attacks(game_state, TICK_MS)

	# 2.7. Wall repair / tar auras (after damage so combat_idle resets apply)
	SiegeCombat.process_wall_effects(game_state, TICK_MS)

	# 3. Process status effects (DOTs, slow decay, etc.)
	Combat.process_status_effects(game_state, TICK_MS)

	# 3.3 Process healer effects
	EnemyAbilities.process_healer_effects(game_state, TICK_MS)

	# 3.4 Process boss abilities
	EnemyAbilities.process_boss_abilities(game_state, TICK_MS)

	# 3.5 Process ground effects
	_process_ground_effects(TICK_MS)

	# 3.6 Process delayed damage
	_process_delayed_damage(TICK_MS)

	# 3.7 Support tower auras (before attacks so buffs apply this tick)
	Combat.process_support_auras(game_state, TICK_MS)

	# 4. Tower attacks
	Combat.process_tower_attacks(game_state, TICK_MS)

	# 5. Remove dead enemies
	Combat.process_enemy_deaths(game_state)

	# 6. Handle enemies reaching shrine
	Combat.process_enemy_leaks(game_state)

	# 7. Check win/loss conditions
	if game_state.is_game_over():
		return TickResult.GAME_OVER_LOSS

	if game_state.is_wave_complete():
		game_state.complete_wave()
		return TickResult.WAVE_COMPLETE

	return TickResult.ONGOING


func run_wave(wave_number: int) -> WaveResult:
	## Runs a complete wave, returns result

	if not game_state.start_wave(wave_number):
		return WaveResult.new(false, 0, 0, 0)

	var ticks := 0
	var max_ticks := 10000  # Safety limit (1000 seconds)

	while ticks < max_ticks:
		var result := process_tick()
		ticks += 1

		match result:
			TickResult.WAVE_COMPLETE:
				return WaveResult.new(true, ticks, game_state.shrine.hp, game_state.gold)
			TickResult.GAME_OVER_LOSS:
				return WaveResult.new(false, ticks, game_state.shrine.hp, game_state.gold)
			TickResult.GAME_OVER_WIN:
				return WaveResult.new(true, ticks, game_state.shrine.hp, game_state.gold)

	# Timeout - treat as loss
	push_warning("Wave %d timed out after %d ticks" % [wave_number, max_ticks])
	return WaveResult.new(false, ticks, game_state.shrine.hp, game_state.gold)


func run_all_waves(before_wave := Callable()) -> GameResult:
	## Runs all waves until win or loss. `before_wave`, when given, is called with the game
	## state and the wave number before each wave, so a player or AI can build.
	var start := Time.get_ticks_msec()
	var total_waves := game_state.wave_data.get_total_waves()
	var waves: Array[WaveResult] = []
	var final_wave := 0
	for wave_num in range(1, total_waves + 1):
		if before_wave.is_valid():
			before_wave.call(game_state, wave_num)
		var wave_result := run_wave(wave_num)
		waves.append(wave_result)
		final_wave = wave_num
		if not wave_result.success:
			break
	var won := final_wave >= total_waves and game_state.shrine.hp > 0
	var result := GameResult.capture(game_state, won, final_wave)
	result.wave_results = waves
	result.start_time = start
	result.end_time = Time.get_ticks_msec()
	return result


## Result classes


class WaveResult:
	var success: bool
	var ticks: int
	var shrine_hp: int
	var gold: int

	func _init(p_success: bool, p_ticks: int, p_shrine_hp: int, p_gold: int) -> void:
		success = p_success
		ticks = p_ticks
		shrine_hp = p_shrine_hp
		gold = p_gold


func _process_ground_effects(delta_ms: int) -> void:
	## Process all ground effects and remove expired ones
	var expired: Array[int] = []

	for i in range(game_state.ground_effects.size()):
		var effect = game_state.ground_effects[i]
		var damage: int = effect.process(delta_ms, game_state.enemies)
		game_state.total_damage_dealt += damage

		if effect.is_expired():
			expired.push_front(i)

	for idx in expired:
		game_state.ground_effects.remove_at(idx)


func _process_delayed_damage(delta_ms: int) -> void:
	## Process delayed damage queue (barrage, etc)
	var triggered: Array[int] = []

	for i in range(game_state.delayed_damage_queue.size()):
		var entry: Dictionary = game_state.delayed_damage_queue[i]
		entry.time_ms -= delta_ms

		if entry.time_ms <= 0:
			triggered.push_front(i)
			_apply_delayed_damage(entry)

	for idx in triggered:
		game_state.delayed_damage_queue.remove_at(idx)


func _apply_delayed_damage(entry: Dictionary) -> void:
	## Apply AOE damage at position
	var pos: Vector2 = entry.position
	var damage: int = entry.damage
	var radius: float = entry.aoe_radius

	if radius <= 0:
		return

	game_state.blast_triggered.emit(pos, radius)
	var radius_sq := radius * radius

	for enemy in game_state.enemies:
		var dx := enemy.grid_pos.x - pos.x
		var dy := enemy.grid_pos.y - pos.y
		var dist_sq := dx * dx + dy * dy

		if dist_sq <= radius_sq:
			enemy.take_damage(damage)
			game_state.total_damage_dealt += damage
