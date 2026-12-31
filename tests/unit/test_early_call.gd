extends GutTest

## EarlyCall: the next wave joins a round that is still being fought, for a tenth of the
## gold killed since the last call.

const NUMBER := 4

var _state: GameState


func before_each() -> void:
	_state = CampaignHarness.new_state(NUMBER, 1, null, CampaignHarness.RANDOM_OMENS)
	_state.start_wave(1)


func _enter_all() -> void:
	_state.process_spawns(1000000)


func test_can_call_only_once_every_enemy_has_entered() -> void:
	var before := EarlyCall.can_call(_state)
	_enter_all()

	assert_false(before)
	assert_true(EarlyCall.can_call(_state))


func test_call_sends_the_next_wave_and_keeps_the_enemies_on_the_board() -> void:
	_enter_all()
	var standing := _state.enemies.size()
	watch_signals(_state)

	assert_true(EarlyCall.call_wave(_state))

	assert_eq(_state.current_wave, 2)
	assert_eq(_state.enemies.size(), standing)
	assert_false(_state.spawn_queue.is_empty())
	assert_signal_emitted_with_parameters(_state, "wave_completed", [1])
	assert_signal_emitted_with_parameters(_state, "wave_started", [2])


func test_calls_never_pay_twice_for_the_same_kills() -> void:
	_enter_all()
	_state.wave_gold_earned = 200
	var gold := _state.gold

	EarlyCall.call_wave(_state)
	_enter_all()
	_state.wave_gold_earned += 100

	assert_eq(_state.gold, gold + 20)
	assert_eq(EarlyCall.bonus(_state), 10)


func test_a_leak_before_the_call_still_costs_the_perfect_bonus() -> void:
	_enter_all()
	_state.wave_gold_earned = 200
	_state.damage_shrine(1)
	EarlyCall.call_wave(_state)
	var gold := _state.gold

	_state.complete_wave()

	assert_eq(_state.gold, gold)


func test_cannot_call_past_a_choice_of_omens() -> void:
	_state.current_wave = CampaignHarness.CAMPAIGN.OMEN_ROUNDS[0]
	_enter_all()

	assert_false(EarlyCall.call_wave(_state))
	assert_eq(_state.current_wave, CampaignHarness.CAMPAIGN.OMEN_ROUNDS[0])


func test_cannot_call_between_waves_or_after_the_last() -> void:
	_enter_all()
	_state.current_wave = CampaignHarness.CAMPAIGN.ROUNDS
	var after_last := EarlyCall.can_call(_state)
	_state.current_wave = 1
	_state.wave_in_progress = false

	assert_false(after_last)
	assert_false(EarlyCall.can_call(_state))


func test_enemies_keep_the_bounty_of_the_wave_they_came_with() -> void:
	_state.wave_data.get_wave(1).bounty_share = 1000
	_state.wave_data.get_wave(2).bounty_share = 500
	_enter_all()
	var early := _state.enemies[0]
	EarlyCall.call_wave(_state)
	_enter_all()

	assert_eq(Economy.calculate_kill_reward(early, _state), early.gold_value)
	assert_eq(_state.enemies[-1].bounty_share, 500)
