extends GutTest

## RoundBreak: the next wave starts by itself after 20 seconds of game time, or sooner for
## the part of an early call's gold that matches the time left.

const CAMPAIGN := CampaignHarness.CAMPAIGN
const TICKS := RoundBreak.LENGTH_MS / TickProcessor.TICK_MS

var _state: GameState
var _processor: TickProcessor


func before_each() -> void:
	_state = CampaignHarness.new_state(4, 1, null, CampaignHarness.RANDOM_OMENS)
	_processor = TickProcessor.new(_state)


## Ends round `number` with `kill_gold` earned in it.
func _clear(number: int, kill_gold := 0) -> void:
	_state.current_wave = number
	_state.wave_in_progress = true
	_state.wave_gold_earned = kill_gold
	_state.complete_wave()


func _wait(ticks: int) -> void:
	for tick in ticks:
		_processor.process_tick()


func test_the_first_wave_waits_for_the_player() -> void:
	_wait(TICKS * 2)

	assert_false(_state.wave_in_progress)
	assert_eq(RoundBreak.bonus(_state), 0)


func test_the_next_wave_starts_by_itself_after_twenty_seconds() -> void:
	_clear(1, 200)
	var gold := _state.gold
	_wait(TICKS - 1)
	var before := _state.wave_in_progress
	_wait(1)

	assert_eq(RoundBreak.LENGTH_MS, 20000)
	assert_false(before)
	assert_true(_state.wave_in_progress)
	assert_eq(_state.current_wave, 2)
	assert_eq(_state.gold, gold, "waiting pays nothing")


func test_starting_sooner_pays_for_the_time_left() -> void:
	_clear(1, 200)
	var gold := _state.gold
	var at_once := RoundBreak.bonus(_state)
	_wait(TICKS / 4)

	assert_true(RoundBreak.start_next(_state))
	assert_eq(at_once, 20)
	assert_eq(_state.gold, gold + 15)
	assert_false(RoundBreak.running(_state))


func test_kills_an_early_call_paid_on_are_not_paid_again() -> void:
	_clear(1)
	_state.wave_gold_earned = 200
	_state.wave_called_gold = 150

	assert_eq(RoundBreak.bonus(_state), 5)


func test_the_break_holds_until_an_omen_is_taken() -> void:
	_clear(CAMPAIGN.OMEN_ROUNDS[0], 200)
	var gold := _state.gold
	_wait(TICKS * 2)

	assert_eq(_state.break_ms, RoundBreak.LENGTH_MS)
	assert_false(RoundBreak.start_next(_state))
	assert_eq(_state.gold, gold, "a refused start pays nothing")

	OmenEffects.take(_state, _state.omens.offer(_state)[0])
	_wait(TICKS)
	assert_true(_state.wave_in_progress)


func test_no_break_after_the_last_wave_or_a_defeat() -> void:
	_clear(CAMPAIGN.ROUNDS)
	assert_false(RoundBreak.running(_state))

	_clear(1)
	_state.shrine.hp = 0
	assert_false(RoundBreak.running(_state))


func test_a_new_attempt_forgets_the_break() -> void:
	_clear(1)
	_state.initialize_with_config(_state.map_data, _state.wave_data, _state.balance_config, 1)

	assert_false(RoundBreak.running(_state))
