class_name RoundBreak
extends RefCounted

## The break between two rounds. The next wave starts by itself once LENGTH_MS of game time
## has passed, so the battle speed shortens the wait as well. Starting it sooner pays the
## gold of an early call (EarlyCall), less the share of the break already used.
##
## The first wave waits for the player, and the break holds while a choice is due. In a
## lesson every wave waits (WaveData.waits_for_player).

const LENGTH_MS := 20000


static func begin(state: GameState) -> void:
	var more := state.current_wave < state.wave_data.get_total_waves()
	state.break_ms = LENGTH_MS if more and not state.wave_data.waits_for_player else 0


static func running(state: GameState) -> bool:
	return state.break_ms > 0 and not state.wave_in_progress and not state.is_game_over()


## Whether the player has to choose an omen or a talent before the next wave.
static func choice_due(state: GameState) -> bool:
	return not state.omens.offer(state).is_empty() or not state.draft.offer(state).is_empty()


static func seconds_left(state: GameState) -> int:
	return ceili(state.break_ms / 1000.0)


static func tick(state: GameState, delta_ms: int) -> void:
	if not running(state) or choice_due(state):
		return
	state.break_ms = maxi(state.break_ms - delta_ms, 0)
	if state.break_ms == 0:
		state.start_wave(state.current_wave + 1)


## The gold that starting the next wave pays now: none before the first wave.
static func bonus(state: GameState) -> int:
	return EarlyCall.bonus(state) * state.break_ms / LENGTH_MS


## Starts the next wave at once, for the bonus.
static func start_next(state: GameState) -> bool:
	var gold := bonus(state)
	if not state.start_wave(state.current_wave + 1):
		return false
	state.gold += gold
	state.total_gold_earned += gold
	return true
