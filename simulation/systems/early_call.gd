class_name EarlyCall
extends RefCounted

## Calling the next wave while the last enemies of this one still fight, for extra gold.
##
## The two waves become one round: it ends when both are beaten, and its perfect bonus needs
## a shrine unhurt by either, so a call never saves a bonus that a leak is about to cost.

const BONUS := 100  # Share of the wave's kill gold so far (x1000)


## Only once every enemy of this wave has entered, and never past a choice of omens or talents.
static func can_call(state: GameState) -> bool:
	return (
		state.wave_in_progress
		and not state.is_game_over()
		and not state.wave_data.waits_for_player
		and state.spawn_queue.is_empty()
		and not state.enemies.is_empty()
		and state.current_wave < state.wave_data.get_total_waves()
		and not state.omens.due(state)
		and not state.draft.due(state)
	)


## The gold a call pays now. Kills of an earlier called wave are not paid on twice.
static func bonus(state: GameState) -> int:
	return (state.wave_gold_earned - state.wave_called_gold) * BONUS / 1000


static func call_wave(state: GameState) -> bool:
	if not can_call(state):
		return false
	var gold := bonus(state)
	state.gold += gold
	state.total_gold_earned += gold
	state.wave_called_gold = state.wave_gold_earned
	state.wave_completed.emit(state.current_wave)
	WaveQueue.send(state, state.current_wave + 1)
	return true
