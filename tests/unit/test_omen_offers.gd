extends GutTest

## When omens are offered, which cards come up and what a retry forgets.

const CAMPAIGN := preload("res://simulation/core/campaign_balance.gd")


func _level(number: int, offer_seed := 7) -> GameState:
	var state := CampaignHarness.new_state(number, 12345)
	state.omens = CAMPAIGN.omens_for(CampaignHarness.level(number), offer_seed)
	return state


func _cleared(number: int, round_number: int, offer_seed := 7) -> GameState:
	var state := _level(number, offer_seed)
	state.current_wave = round_number
	return state


func test_offers_come_only_after_rounds_three_and_six() -> void:
	for round_number in range(0, 11):
		var cards := _cleared(5, round_number).omens.offer(_cleared(5, round_number))

		assert_eq(cards.size(), 3 if round_number in [3, 6] else 0, "round %d" % round_number)


func test_levels_before_the_first_omen_level_offer_nothing_and_play_as_without() -> void:
	assert_eq(CAMPAIGN.OMEN_FIRST_LEVEL, 3)
	for number in range(1, CAMPAIGN.OMEN_FIRST_LEVEL):
		for round_number in CAMPAIGN.OMEN_ROUNDS:
			var state := _cleared(number, round_number)
			assert_eq(state.omens.offer(state).size(), 0, "level %d" % number)
			assert_true(state.start_wave(round_number + 1))
		var with := CampaignHarness.play_id(
			"planner", number, 12345, null, CampaignHarness.RANDOM_OMENS
		)
		assert_eq(with, CampaignHarness.play_id("planner", number), "level %d" % number)


func test_every_later_level_offers_three_distinct_cards_that_matter_twice() -> void:
	for number in range(CAMPAIGN.OMEN_FIRST_LEVEL, 11):
		for offer_seed in 20:
			var state := _cleared(number, 3, offer_seed)
			var first := state.omens.offer(state)
			_assert_cards(state, first, number)
			assert_true(OmenEffects.take(state, first[0]))
			assert_eq(state.omens.offer(state).size(), 0, "answered")
			state.current_wave = 6
			var second := state.omens.offer(state)
			_assert_cards(state, second, number)
			assert_does_not_have(second, first[0])


func _assert_cards(state: GameState, cards: Array[String], number: int) -> void:
	assert_eq(cards.size(), 3, "level %d" % number)
	for id in cards:
		assert_eq(cards.count(id), 1, id)
		assert_true(OmenEffects.matters(state, id), id)


func test_storm_pact_needs_lightning_and_flyers_to_come() -> void:
	var allowed: Array[int] = []
	for number in range(1, 11):
		if OmenEffects.matters(_cleared(number, 3), "storm_pact"):
			allowed.append(number)
	assert_eq(allowed, [4, 5, 6, 7] as Array[int])

	var state := _cleared(5, 3)
	for number in range(4, 11):
		var wave := state.wave_data.get_wave(number)
		wave.spawns = wave.spawns.filter(
			func(group: WaveSpawnData) -> bool: return group.enemy_id != "flyer"
		)
	assert_false(OmenEffects.matters(state, "storm_pact"))


func test_black_frost_needs_frost_towers() -> void:
	assert_false(OmenEffects.matters(_cleared(1, 3), "black_frost"))
	assert_true(OmenEffects.matters(_cleared(2, 3), "black_frost"))


func test_offers_repeat_for_a_seed_and_differ_between_seeds() -> void:
	var seen := {}
	for offer_seed in 20:
		var state := _cleared(7, 3, offer_seed)
		var cards := state.omens.offer(state)
		assert_eq(state.omens.offer(state), cards)
		var again := _cleared(7, 3, offer_seed)
		assert_eq(again.omens.offer(again), cards)
		seen[cards] = true
	assert_gt(seen.size(), 5)


func test_offers_never_touch_the_combat_random_stream() -> void:
	var state := _cleared(7, 3)
	state.omens.offer(state)
	OmenEffects.take(state, state.omens.offer(state)[0])

	assert_eq(state.rng.get_call_count(), 0)


func test_the_next_wave_waits_for_a_card_on_offer() -> void:
	var state := _cleared(5, 3)
	var cards := state.omens.offer(state)
	var others := OmenTable.OMENS.keys()
	for id in cards:
		others.erase(id)
	var absent: String = others[0]

	assert_false(state.start_wave(4))
	assert_false(OmenEffects.take(state, absent), "a card that is not on offer")
	assert_eq(state.omens.taken.size(), 0)
	assert_true(OmenEffects.take(state, cards[1]))
	assert_true(state.start_wave(4))


func test_endless_play_offers_three_times_in_every_ten_rounds_until_all_are_taken() -> void:
	var state := CampaignHarness.new_state(0, 7, null, CampaignHarness.RANDOM_OMENS)
	var offered: Array[int] = []
	for cleared in range(1, 41):
		state.current_wave = cleared
		var cards := state.omens.offer(state)
		assert_eq(state.omens.due(state), not cards.is_empty(), "round %d" % cleared)
		if cards.is_empty():
			continue
		offered.append(cleared)
		assert_eq(cards.size(), mini(3, OmenTable.OMENS.size() - state.omens.taken.size()))
		assert_true(OmenEffects.take(state, cards[0]))

	assert_eq(offered, [3, 6, 9, 13, 16, 19] as Array[int])
	assert_eq(state.omens.taken.size(), OmenTable.OMENS.size())


func test_level_one_and_a_lost_battle_offer_nothing() -> void:
	var none := CAMPAIGN.omens_for(CampaignHarness.level(1), 7)
	var state := _cleared(5, 3)
	state.omens = none
	assert_eq(none.offer(state).size(), 0)

	var lost := _cleared(5, 3)
	lost.shrine.hp = 0
	assert_eq(lost.omens.offer(lost).size(), 0)


func test_retry_starts_clean_and_waves_keep_their_authored_counts() -> void:
	var state := _cleared(7, 3)
	var counts := _counts(state.wave_data)
	for id: String in OmenTable.OMENS:
		OmenEffects.grant(state, id)
	for number in range(1, 11):
		OmenEffects.wave(state, number)
	assert_eq(_counts(state.wave_data), counts)

	state.initialize_with_config(state.map_data, state.wave_data, state.balance_config, 12345)

	assert_eq(state.omens.taken.size(), 0)
	assert_eq(OmenEffects.wave(state, 10), state.wave_data.get_wave(10), "the authored wave")
	state.gold = 1000
	var fresh := CampaignHarness.new_state(7, 12345)
	fresh.gold = 1000
	assert_eq(
		state.place_tower(Vector2i(5, 5), "flame").damage,
		fresh.place_tower(Vector2i(5, 5), "flame").damage
	)
	state.current_wave = 3
	assert_eq(state.omens.offer(state).size(), 3, "offers come again")


func _counts(waves: WaveData) -> Array:
	return waves.waves.map(
		func(wave: SingleWaveData) -> Array:
			return [
				wave.spawn_interval_ms,
				wave.spawns.map(func(group: WaveSpawnData) -> int: return group.count)
			]
	)
